#!/bin/bash
# Future authorized run only; NOT executed as part of T31.
# Usage: bash kmem_snapshot.sh <task-directory-name>
# Output only /opt/usr/<task-directory-name>/; refuse existing directories.
# Maximum payload: 64 MiB, <= 256 files, <= 2 MiB per observation.
# Truncations/errors are explicit; truncated input must not feed the ledger.
# Reads are sequential, not atomic. Driver views do not establish page ownership.
# After pulling and verifying hashes, remove ONLY this task directory manually.
# No remount, package/service/config changes, process signals or automatic cleanup.
set -uo pipefail
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
name=${1:-}
[[ $# == 1 && $name =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo 'Usage: kmem_snapshot.sh task-directory-name' >&2; exit 2; }
out=/opt/usr/$name
[[ ! -e $out && ! -L $out ]] || { echo 'Refusing existing output' >&2; exit 2; }
mkdir -- "$out" || exit 2
remaining=$((64 * 1024 * 1024 - 1048576))
entries=0
failed=0
finish() { printf '已结束 %s %s\n' "$(date -u +%FT%TZ)" "$1"; }
trap 'finish "失败（中断，不转发信号）"; exit 130' INT TERM HUP
# head reads the named file directly; it does not start a producer to kill.
collect() {
    local source=$1 target=$2 limit size rc
    if (( entries >= 256 || remaining <= 0 )); then
        printf 'BUDGET-EXHAUSTED %s\n' "$source" >> "$out/collection.log"
        failed=1; return
    fi
    entries=$((entries + 1))
    limit=$((2 * 1024 * 1024))
    (( remaining >= limit )) || limit=$remaining
    printf 'READ %s source=%s target=%s limit=%s\n' "$(date -u +%FT%TZ)" "$source" "$target" "$limit" >> "$out/collection.log"
    head -c "$limit" -- "$source" > "$out/$target" 2>> "$out/errors.txt"
    rc=$?
    size=$(wc -c < "$out/$target") || size=
    [[ -n $size && $size =~ ^[0-9]+$ ]] || { failed=1; return; }
    remaining=$((remaining - size))
    printf 'END exit=%s bytes=%s\n' "$rc" "$size" >> "$out/collection.log"
    if (( rc != 0 || size >= limit )); then
        printf 'UNUSABLE (error or possible truncation): %s\n' "$target" >> "$out/collection.log"
        mv -- "$out/$target" "$out/$target.unusable"
        failed=1
    fi
}
# First data read, before identity/boot/log/GPU queries.
collect /proc/meminfo meminfo.txt
collect /proc/sys/kernel/random/boot_id boot_id.txt
collect /proc/uptime uptime.txt
uname -a > "$out/uname.txt" 2>> "$out/errors.txt" || failed=1
collect /etc/os-release os-release.txt
collect /proc/version version.txt
for file in vmstat vmallocinfo slabinfo modules zoneinfo buddyinfo pagetypeinfo iomem; do
    collect "/proc/$file" "$file.txt"
done
# Consume dmesg fully even after limit to avoid signalling a producer via SIGPIPE.
# dmesg buffer request is bounded; retain only Memory accounting lines.
dmesg -s 1048576 2>> "$out/errors.txt" |
    { count=0; while IFS= read -r line; do
        case "$line" in *'Memory:'*)
            if (( count < 128 )); then printf '%s\n' "${line:0:4096}"; fi
            count=$((count + 1));;
        esac
    done; (( count <= 128 )); } > "$out/boot.log"
dmesg_rc=$?
if (( dmesg_rc != 0 )); then
    printf 'dmesg unavailable/truncated: see errors.txt\n' >> "$out/collection.log"
    mv -- "$out/boot.log" "$out/boot.log.unusable"
    failed=1
else
    collect /proc/sys/kernel/random/boot_id boot_log_boot_id.txt
fi
shopt -s nullglob
for path in /sys/block/zram*/mm_stat; do
    dev=${path%/mm_stat}; dev=${dev##*/}
    collect "$path" "${dev}_mm_stat.txt"
done
# zram0_mm_stat.txt has the ledger's zram_mm_stat.txt spelling, without a second read.
if [[ -f $out/zram0_mm_stat.txt ]]; then mv -- "$out/zram0_mm_stat.txt" "$out/zram_mm_stat.txt"; fi
for path in /sys/kernel/mm/cma/*/{alloc_pages_success,alloc_pages_fail,release_pages_success} \
    /sys/kernel/debug/cma/*/{base_pfn,count,order_per_bit,used} \
    /sys/kernel/debug/dri/*/{bo_stats,gem_names} /sys/kernel/debug/page_owner; do
    [[ -e $path ]] || continue
    safe=${path//\//_}
    collect "$path" "$safe.txt"
done
printf 'CMA=meminfo+CMA counters; BO/GEM may overlap; page_owner may be absent/disabled/truncated. No deduplicated page union asserted.\n' >> "$out/collection.log"
collect /proc/sys/kernel/random/boot_id boot_id_end.txt
collect /proc/uptime uptime_end.txt
cmp -s "$out/boot_id.txt" "$out/boot_id_end.txt" || { echo 'BOOT-ID-CHANGED' >> "$out/collection.log"; failed=1; }
# Manifest excludes itself. Metadata/log/boot reserve is 1 MiB for this bounded list.
(cd "$out" && for f in *; do [[ $f == SHA256SUMS || ! -f $f ]] || sha256sum -- "$f"; done) > "$out/SHA256SUMS"
if (( failed )); then finish '失败/部分数据不可读；保留输出并逐项审查'; exit 1; fi
finish '成功'
