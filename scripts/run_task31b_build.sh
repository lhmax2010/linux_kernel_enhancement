#!/usr/bin/bash
# T31b-cont2: authorized B2/B3/B4 only; run in the authenticated t31bc pane.
# Adapted from Task9 supervisor, with Task2's unchanged export trace parser.
# Usage in authenticated tmux: bash scripts/run_task31b_build.sh B2|B3|B4
# One invocation = export audit + one ordinary kernel RPM build.
set -uo pipefail
readonly WS=/home/linhao/Toolchain/development/linux_kernel_optimization
cell=${1:-}
case "$cell" in
    B2) compiler=llvm; tag=llvm_0_min ;;
    B3) compiler=llvm; tag=llvm_0_reuse ;;
    B4) compiler=gcc; tag=gcc_0_min ;;
    *) echo 'Usage: run_task31b_build.sh B2|B3|B4'; exit 2 ;;
esac
shift
readonly SCRIPT="$WS/scripts/run_task31b_build.sh"
readonly WORK="$WS/temp/task31/builds/$tag"
if [[ $cell == B3 ]]; then
    readonly ROOT="$WS/temp/task31/builds/llvm_0_min/GBS-ROOT"
    reuse_args=(--noinit)
else
    readonly ROOT="$WORK/GBS-ROOT"
    reuse_args=()
fi
readonly -a reuse_args
if [[ $compiler == gcc ]]; then toolchain=gcc; else toolchain=clang; fi
readonly KERNEL="$WS/linux-rpi"
readonly GBS_HOME="$WS/temp/gbs-home"
readonly CONF="$WS/config/gbs_${compiler}_t31.conf"
readonly LOCK="$WORK/run_task31_build.lock"
readonly SCOPE="lko-task31b-${cell}.scope"
export TMPDIR="$WS/temp/task31" PYTHONDONTWRITEBYTECODE=1
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
# Enter the bounded scope before heavy preflight/builds; preserve tmux's tty.
if [[ ${1:-} != --scoped ]]; then
    [[ $# == 0 ]] || exit 2
    exec /usr/bin/systemd-run --user --scope --unit="$SCOPE" -p CPUQuota=400% -p MemoryMax=8G \
        /usr/bin/nice -n 10 /usr/bin/ionice -c3 /usr/bin/bash "$SCRIPT" "$cell" --scoped
fi
shift
# Refuse direct use of the internal flag outside the intended bounded scope.
/usr/bin/grep -Fq "/$SCOPE" /proc/self/cgroup || { echo 'Missing bounded scope'; exit 2; }
limits=$(/usr/bin/systemctl --user show "$SCOPE" -p MemoryMax -p CPUQuotaPerSecUSec) || exit 2
[[ -n $limits ]] || exit 2
/usr/bin/grep -qx 'MemoryMax=8589934592' <<< "$limits" || exit 2
/usr/bin/grep -qx 'CPUQuotaPerSecUSec=4s' <<< "$limits" || exit 2
# No automatic reuse or cleanup; separate immutable evidence per matrix cell.
[[ ! -L $WORK && ! -L ${WORK%/*} ]] || exit 2
/usr/bin/mkdir -p -- "$WORK" "$ROOT" || exit 2
readonly -a phases=(export kernel)
declare -Ar conf_sha=([gcc]=3421427571b4461f6e72ae06aa7c11eb86aef828318d722745ae60fc5624750e [llvm]=abb7a570d8113a75cd3bfe38095f918d892316fd370cfac28410849efcd3ec4c)
readonly CONF_SHA=${conf_sha[$compiler]}
if [[ $cell == B3 ]]; then
    readonly COMMIT=f7e9cb42154d713b0fcc8f119715326bd3c784e7
    readonly SOURCE_REF=refs/heads/lko/t31m-v0-identity
else
    readonly COMMIT=975b84700c51912a568fdbc2aa07f8149e706c8f
    readonly SOURCE_REF=refs/heads/lko/t31m-v0
fi
declare -Ar source_dir=([export]="$KERNEL" [kernel]="$KERNEL")
declare -Ar expected=([export]="$COMMIT" [kernel]="$COMMIT")
# Do not set umask. Keep the caller's terminal/session for GBS sudo timestamps.
stamp() { TZ=Asia/Shanghai /usr/bin/date --iso-8601=seconds; }
declare -A result=([preflight]=PENDING [kernel]=PENDING [export]=PENDING)
declare -A code=([preflight]=- [kernel]=- [export]=-)
declare -A started=([preflight]=- [kernel]=- [export]=-)
declare -A ended=([preflight]=- [kernel]=- [export]=-)
declare -A sealed=([kernel]=0 [export]=0)
status_file="$WORK/preflight.$$.status"
current=preflight
handoff=0
interrupted=0
owns_run=0
active_pid=
command_rc=UNKNOWN
known_outside=0
credential_seen=0

write_status() {
    local phase status_tmp="${status_file}.new.$$"
    {
        printf 'TASK31 UPDATED %s\n' "$(stamp)"
        for phase in preflight "${phases[@]}"; do
            printf 'STAGE %s result=%s exit=%s start=%s end=%s\n' \
                "$phase" "${result[$phase]}" "${code[$phase]}" "${started[$phase]}" "${ended[$phase]}"
        done
        [[ -z $active_pid ]] || printf 'ACTIVE-OR-RESIDUAL PGID=%s; raw log may still grow; no signal sent\n' "$active_pid"
        if [[ ${1:-} == final ]]; then
            printf 'ALL-END %s export=%s kernel=%s\n' \
                "$(stamp)" "${result[export]}" "${result[kernel]}"
        fi
    } > "$status_tmp" && /usr/bin/mv -- "$status_tmp" "$status_file"
}
# During a build log and raw are hardlinks: output is visible immediately.
# Seal by replacing only log's directory entry; lingering writers keep raw open.
seal_log() {
    local phase=$1 exit_code=$2 note=$3
    local log="$WORK/build_${1}.log" raw="$WORK/build_${1}.log.raw" tmp="$WORK/build_${1}.log.seal.$$"
    (( sealed[$phase] == 0 )) || return 0
    if [[ -f $raw ]]; then
        /usr/bin/cp -- "$raw" "$tmp" || return 1
    else
        printf 'BUILD-NOT-STARTED %s\n' "$phase" > "$tmp" || return 1
    fi
    printf '\n%s\nBUILD-END %s %s exit=%s\n' "$note" "$phase" "$(stamp)" "$exit_code" >> "$tmp" || return 1
    /usr/bin/mv -- "$tmp" "$log" || return 1
    sealed[$phase]=1
}
finish() {
    local rc=$? phase
    trap - EXIT
    (( handoff == 0 )) || return
    /usr/bin/df -B1 "$WS" > "$WORK/df_end.txt" || :
    if [[ ${result[$current]} == RUNNING || ${result[$current]} == PENDING ]]; then
        result[$current]=FAILED
        (( rc != 0 )) || rc=125
        code[$current]=$rc; ended[$current]=$(stamp)
    fi
    for phase in "${phases[@]}"; do
        if [[ ${result[$phase]} == PENDING ]]; then
            result[$phase]=SKIPPED; code[$phase]=125; ended[$phase]=$(stamp)
        fi
        if (( owns_run && sealed[$phase] == 0 )); then
            seal_log "$phase" "${code[$phase]}" \
                "RESULT=${result[$phase]}; 125 for SKIPPED means not run. Abnormal exit may leave raw writers; inspect process log/status." || \
                printf 'ERROR: cannot seal %s log\n' "$phase" >&2
        fi
    done
    printf '已结束 %s export=%s kernel=%s\n' "$(stamp)" "${result[export]}" "${result[kernel]}"
    write_status final || printf 'ERROR writing status; ALL-END %s export=%s kernel=%s\n' \
        "$(stamp)" "${result[export]}" "${result[kernel]}" >&2
}
fail() {
    local rc=$1; shift
    printf 'FAILED %s: %s\n' "$current" "$*" >&2
    result[$current]=FAILED; code[$current]=$rc; ended[$current]=$(stamp)
    exit "$rc"
}
on_interrupt() {
    interrupted=1
    printf 'INTERRUPTED %s phase=%s; no signals forwarded; active build may continue naturally\n' "$(stamp)" "$current" >&2
    [[ $1 != foreground ]] || exit 130
    write_status || fail 93 'cannot update status'
}
within_ws() { [[ $1 == "$WS" || $1 == "$WS/"* ]]; }
group_rows() {
    /usr/bin/ps -eo pid=,ppid=,pgid=,user=,stat=,args= |
        /usr/bin/awk -v group="$1" '$3 == group && $5 !~ /^Z/ {print}'
}
group_snapshot() {
    printf 'PROCESS-GROUP %s PGID=%s\n' "$(stamp)" "$1"
    group_rows "$1"
}
observe_output_paths() {
    local group=$1 out=$2 rows pid _ppid _pgid _owner _state _args fd target
    rows=$(group_rows "$group") || return 1
    [[ -n $rows ]] || return 0
    while read -r pid _ppid _pgid _owner _state _args; do
        [[ -n $pid ]] || continue
        for fd in 1 2; do
            target=$(/usr/bin/readlink -- "/proc/$pid/fd/$fd" 2>/dev/null) || continue
            [[ -n $target ]] || continue
            target=${target% (deleted)}
            case "$target" in /dev/*|/proc/*|/sys/*) continue ;; /*) ;; *) continue ;; esac
            if ! within_ws "$target"; then
                printf '%s PID=%s PGID=%s fd=%s path=%s\n' "$(stamp)" "$pid" "$group" "$fd" "$target" >> "$out"
                known_outside=1
            fi
        done
    done <<< "$rows"
}
wait_residuals() {
    local group=$1 log=$2 deadline=$((SECONDS + 300)) rows
    rows=$(group_rows "$group") || return 1
    if [[ -n $rows ]]; then
        printf 'Residuals/stopped job: wait five minutes; no signals or sudo cleanup.\n' >> "$log"
        while [[ -n $rows ]] && (( SECONDS < deadline )); do
            /usr/bin/sleep 5
            rows=$(group_rows "$group") || return 1
        done
    fi
    group_snapshot "$group" >> "$log" || return 1
    [[ -z $rows ]]
}
credential_prompt() {
    LC_ALL=C /usr/bin/grep -Eiq \
        '(\[sudo\].*password|password for |a password is required|a terminal is required|no tty present|incorrect password|failed to request passwd|authentication failure|sorry, try again|username for |enter passphrase)' "$1"
}
scan_external() {
    local phase=$1 rc path user
    user=$(/usr/bin/id -un) || return 1
    [[ -n $user ]] || return 1
    /usr/bin/find /var/tmp /tmp /home/linhao -maxdepth 3 -user "$user" \
        -newer "$WORK/build_marker_$phase" -not -path "$WS/*" \
        > "$WORK/${phase}.external_paths.txt" 2>/dev/null
    rc=$?
    {
        printf 'FIND-END %s exit=%s; permission errors suppressed; root/deeper/deleted files not covered\n' "$(stamp)" "$rc"
        printf 'Names/time alone cannot attribute concurrent writes; no files removed.\n'
        while IFS= read -r path; do
            [[ -n $path ]] || continue
            case "$path" in
                *gbs*|*depanneur*|*GBS-ROOT*) printf '疑似构建相关，无法归属\t%s\n' "$path" ;;
                *) printf '无法归属\t%s\n' "$path" ;;
            esac
        done < "$WORK/${phase}.external_paths.txt"
        printf '\nDirect observations of this process group:\n'
        /usr/bin/cat "$WORK/${phase}.observed_outside.txt"
    } > "$WORK/${phase}.external_review.txt"
}
check_source() {
    local phase=$1 ref dirty
    ref=$(/usr/bin/git -C "$KERNEL" rev-parse "$SOURCE_REF") || fail 92 'missing local variant ref'
    [[ -n $ref && $ref == "${expected[$phase]}" ]] || fail 92 'variant ref changed'
    /usr/bin/git -C "$KERNEL" merge-base --is-ancestor 0fac5de6a63091d141ad1cd3ed9d9e92b8dde708 "$ref" || fail 92 'wrong source ancestry'
    dirty=$(/usr/bin/git -C "$KERNEL" status --porcelain) || fail 92 'cannot inspect source'
    [[ -z $dirty ]] || fail 92 'source worktree dirty; do not change it'
    # GBS exports --commit, never the main worktree HEAD. No checkout performed.
}
check_config() {
    local digest
    [[ -f $CONF && ! -L $CONF ]] || fail 92 'missing/nonregular LLVM config'
    digest=$(/usr/bin/sha256sum -- "$CONF") || fail 92 'cannot hash config'
    [[ -n $digest && ${digest%% *} == "$CONF_SHA" ]] || fail 92 'LLVM config SHA mismatch'
}
run_managed() {
    local phase=$1 log=$2; shift 2
    local pid state actual_group rc=125 monitor_rc=0 last_scan=$SECONDS scan_rc
    local group_log="$WORK/${phase}.processes.log" raw_log="${log}.raw"
    known_outside=0; credential_seen=0; command_rc=UNKNOWN
    printf 'BEFORE %s\n' "$(stamp)" > "$group_log"
    /usr/bin/ps -eo pid=,ppid=,pgid=,user=,stat=,args= >> "$group_log" || return 125
    : > "$WORK/${phase}.observed_outside.txt"
    printf 'BUILD-START %s %s\nSOURCE=%s\nCOMMIT=%s\nCOMMAND=' "$phase" "$(stamp)" "${source_dir[$phase]}" "${expected[$phase]}" > "$raw_log"
    printf '%q ' "$@" >> "$raw_log"; printf '\n' >> "$raw_log"
    /usr/bin/ln -- "$raw_log" "$log" || return 125
    set -m
    "$@" >> "$raw_log" 2>&1 < /dev/null &
    pid=$!; active_pid=$pid
    printf '%s\n' "$pid" > "$WORK/task31_${phase}.pgid"
    actual_group=$(/usr/bin/ps -o pgid= -p "$pid" 2>/dev/null) || actual_group=
    actual_group=${actual_group//[[:space:]]/}
    if [[ -n $actual_group && $actual_group != "$pid" ]]; then
        printf 'Unexpected PGID=%s; no signals; do not start later stages.\n' "$actual_group" >> "$raw_log"
        monitor_rc=125
    fi
    group_snapshot "$pid" >> "$group_log" || monitor_rc=125
    write_status || fail 93 'cannot update status'
    while :; do
        if credential_prompt "$raw_log"; then
            credential_seen=1; monitor_rc=126
            printf 'CREDENTIAL-STOP %s: no input/retry; five-minute residual observation only.\n' "$(stamp)" >> "$raw_log"
            break
        else
            scan_rc=$?
            (( scan_rc == 1 )) || { monitor_rc=125; break; }
        fi
        state=$(/usr/bin/ps -o stat= -p "$pid" 2>/dev/null) || state=
        state=${state//[[:space:]]/}
        [[ -n $state && $state != Z* ]] || break
        if [[ $state == *T* || $state == *t* ]]; then
            printf 'STOPPED-JOB %s: possible terminal authentication; no resume/signal.\n' "$(stamp)" >> "$raw_log"
            monitor_rc=125; break
        fi
        if (( SECONDS - last_scan >= 15 )); then
            observe_output_paths "$pid" "$WORK/${phase}.observed_outside.txt" || monitor_rc=125
            last_scan=$SECONDS
        fi
        /usr/bin/sleep 5
    done
    # Do not call blocking wait on a running/stopped credential request.
    # Only reap after this group's processes have gone; otherwise seal as incomplete.
    if wait_residuals "$pid" "$group_log"; then
        wait "$pid"; rc=$?
        command_rc=$rc; active_pid=
    else
        printf 'INCOMPLETE: group still live after five minutes (or inspection failed); raw may grow.\n' >> "$raw_log"
        (( monitor_rc != 0 )) || monitor_rc=125
    fi
    # A last prompt could have been emitted after the leader's last status check.
    if credential_prompt "$raw_log"; then
        credential_seen=1; monitor_rc=126
    else
        scan_rc=$?
        (( scan_rc == 1 )) || monitor_rc=125
    fi
    observe_output_paths "$pid" "$WORK/${phase}.observed_outside.txt" || monitor_rc=125
    printf 'COMMAND-EXIT %s time=%s exit=%s credential_seen=%s\n' "$phase" "$(stamp)" "$command_rc" "$credential_seen" >> "$raw_log"
    (( monitor_rc == 0 )) || return "$monitor_rc"
    (( interrupted == 0 )) || return 130
    (( rc == 0 )) || return "$rc"
    (( known_outside == 0 )) || return 90
    return 0
}
runtime_path() {
    # Caller first rejects write/create flags, even for these runtime paths.
    case "$1" in
        /usr|/usr/*|/lib|/lib/*|/lib32|/lib32/*|/lib64|/lib64/*|/libx32|/libx32/*)
            allow_reason='installed tool/library tree (/usr or /lib*)' ;;
        /proc|/proc/*|/sys|/sys/*|/dev|/dev/*)
            allow_reason='system runtime tree (/proc, /sys or /dev), read-only' ;;
        /etc/gnutls/config) allow_reason='explicit /etc/gnutls/config: TLS library runtime configuration' ;;
        /etc/gss/mech.d) allow_reason='explicit /etc/gss/mech.d: GSSAPI library runtime directory' ;;
        /etc/ldap/ldap.conf) allow_reason='explicit /etc/ldap/ldap.conf: LDAP library runtime configuration' ;;
        /run/systemd/resolve/stub-resolv.conf)
            allow_reason='explicit /run/systemd/resolve/stub-resolv.conf: resolved /etc/resolv.conf target' ;;
        /tmp|/var/tmp)
            if [[ "|$2|" == *'|O_RDONLY|'* && -d $1 && ! -L $1 ]]; then
                allow_reason='explicit /tmp or /var/tmp: O_RDONLY on a directory; no write/create flags'
            else
                return 1
            fi ;;
        /|/etc|/etc/ld.so.cache|/etc/ld.so.preload|/etc/passwd|/etc/group|/etc/nsswitch.conf|\
        /etc/localtime|/etc/locale.alias|/etc/locale.conf|/etc/locale.gen|/etc/default/locale|\
        /etc/hosts|/etc/hostname|/etc/host.conf|/etc/resolv.conf|/etc/gai.conf|\
        /etc/ssl/openssl.cnf|/etc/ssl/certs|/etc/ssl/certs/*|/etc/pam.d/*|\
        /etc/sudoers|/etc/sudoers.d/*)
            allow_reason="explicit system-runtime allowlist: $1 (loader/NSS/locale/DNS/TLS/PAM/sudo)" ;;
        *) return 1 ;;
    esac
}
# strace -yy supplies resolved fd paths for successful opens. Track cwd and fork
# inheritance for successful relative mkdirs. Unknown/truncated/escaped paths
# fail closed, rather than guessing that they were inside the workspace.
# The tested Task2 parser is byte-identical below; unused locals and literal
# backslash matches are intentional legacy syntax, not escaped quotes.
# shellcheck disable=SC2034,SC1003
trace_audit() {
    local trace=$1 summary=$2 coverage=${3:-calls}
    local line pid body prefix call path parent target child returned flags allow_reason n=0 bad=0 first_pid=
    local line_no=0 syscall_line=0 null_count=0 null_first=
    local re_null_device='=([[:space:]]*)[0-9]+</dev/null<char 1:3>>[[:space:]]*$'
    local re_line='^([0-9]+)[[:space:]]+(.*)$'
    local re_open='^[[:space:]]*(open|openat)\('
    # -yy may show e.g. 3</dev/null<char 1:3>>; stop at the next angle bracket.
    local re_fd='=[[:space:]]*[0-9]+<([^<>]+)'
    local re_flags='"([^"\\]|\\.)*",[[:space:]]*([A-Z0-9_|]+)[[:space:]]*(,|\))'
    local re_write='(^|\|)(O_WRONLY|O_RDWR|O_CREAT|O_TRUNC)(\||$)'
    local re_ok='=[[:space:]]*0[[:space:]]*$'
    local re_child='=[[:space:]]*([0-9]+)[[:space:]]*$'
    local re_mkdir='^mkdir\("([^"]*)"'
    local re_mkdirat='^mkdirat\(([^,]*),[[:space:]]*"([^"]*)"'
    local re_chdir='^chdir\("([^"]*)"'
    local re_angle='<([^>]+)>'
    declare -A cwd=() pending=() pending_line=() a=() b=() c=() issues=()
    local -a resumed_opens=()
    [[ -s $trace ]] || return 91
    while IFS= read -r line; do
        ((line_no+=1)); syscall_line=$line_no
        [[ $line =~ $re_line ]] || { issues["Unparsed trace line: $line"]=1; bad=1; continue; }
        pid=${BASH_REMATCH[1]}; body=${BASH_REMATCH[2]}
        if [[ -z $first_pid ]]; then first_pid=$pid; cwd[$pid]=$KERNEL; fi
        if [[ $body == *'<unfinished ...>'* ]]; then
            pending[$pid]=${body%'<unfinished ...>'*}; pending_line[$pid]=$line_no; continue
        fi
        if [[ $body == '<... '* ]]; then
            if [[ -z ${pending[$pid]+yes} ]]; then
                issues["Unmatched resumed syscall: $line"]=1; bad=1; continue
            fi
            prefix=${pending[$pid]}
            # strace inserts padding before <unfinished ...>. Trim only that
            # trailing whitespace; preserve spaces inside quoted arguments.
            prefix=${prefix%"${prefix##*[![:space:]]}"}
            body=$prefix${body#*resumed>}
            syscall_line=${pending_line[$pid]}
            unset 'pending[$pid]' 'pending_line[$pid]'
        fi
        case "$body" in
            '+++ '*|'--- '*) continue ;;
        esac
        if [[ $body =~ ^(clone|clone3|fork|vfork)\( && $body =~ $re_child ]]; then
            child=${BASH_REMATCH[1]}
            [[ -z ${cwd[$pid]+yes} ]] || cwd[$child]=${cwd[$pid]}
        elif [[ $body =~ $re_chdir && $body =~ $re_ok ]]; then
            [[ $body =~ $re_chdir ]]; target=${BASH_REMATCH[1]}
            if [[ $target != /* ]]; then target=${cwd[$pid]:-UNKNOWN}/$target; fi
            if [[ $target == /* && $target != *'\'* ]]; then cwd[$pid]=$(/usr/bin/realpath -m -- "$target"); else unset 'cwd[$pid]'; fi
        elif [[ $body == fchdir\(* && $body =~ $re_ok ]]; then
            if [[ $body =~ $re_angle ]]; then cwd[$pid]=${BASH_REMATCH[1]}; else unset 'cwd[$pid]'; fi
        fi
        if [[ $body =~ $re_open ]]; then
            # Failed opens are retained in raw trace but are not successful reads.
            [[ $body == *'= -1 '* ]] && continue
            if [[ ! $body =~ $re_fd ]]; then issues["Unresolved successful open: $line"]=1; bad=1; continue; fi
            path=${BASH_REMATCH[1]}; path=${path% (deleted)}
            if [[ $path != /* || $path == *'\'* ]]; then issues["Unresolved open path: $line"]=1; bad=1; continue; fi
            if [[ ! $body =~ $re_flags ]]; then
                issues["Unresolved open flags: $line"]=1; bad=1; continue
            fi
            flags=${BASH_REMATCH[2]}
            if (( syscall_line != line_no )); then
                resumed_opens+=("lines=$syscall_line/$line_no PID=$pid path=$path flags=$flags")
            fi
            case "${path##*/}" in *gbs.conf*|*gbp.conf*|*gitconfig*|*rpmmacros*)
                a[$path]=1; within_ws "$path" || { issues["External config: $path"]=1; bad=1; } ;;
            esac
            if ! within_ws "$path"; then
                if [[ $flags =~ $re_write ]]; then
                    # Exact returned FD path AND strace -yy device identity are
                    # mandatory. Never infer this exception from the syscall's
                    # input name, a wildcard, or a later filesystem lookup.
                    if [[ $path == /dev/null && $body =~ $re_null_device ]]; then
                        ((null_count+=1))
                        if [[ -z $null_first ]] || (( syscall_line < null_first )); then
                            null_first=$syscall_line
                        fi
                        b["$path | flags=$flags"]='按 PM 裁决放行：精确路径 /dev/null，strace -yy 字符设备 1:3'
                    else
                        b["$path | flags=$flags"]='DENIED: external successful write/create open'
                        issues["External write/create open: $path flags=$flags"]=1; bad=1
                    fi
                elif runtime_path "$path" "$flags"; then
                    b["$path | flags=$flags"]=$allow_reason
                else
                    b["$path | flags=$flags"]='DENIED: no matching runtime allowlist entry'
                    issues["Unapproved external open: $path flags=$flags"]=1; bad=1
                fi
            fi
            ((n+=1))
        elif [[ $body == mkdir\(* || $body == mkdirat\(* ]]; then
            # Any outside mkdir attempt is forbidden, including EEXIST/failure.
            path=; parent=
            if [[ $body =~ $re_mkdir ]]; then
                path=${BASH_REMATCH[1]}; parent=${cwd[$pid]:-UNKNOWN}
            elif [[ $body =~ $re_mkdirat ]]; then
                parent=${BASH_REMATCH[1]}; path=${BASH_REMATCH[2]}
                if [[ $parent =~ $re_angle ]]; then parent=${BASH_REMATCH[1]}
                elif [[ $parent == AT_FDCWD ]]; then parent=${cwd[$pid]:-UNKNOWN}
                else parent=UNKNOWN; fi
            fi
            [[ $path == /* ]] || path=$parent/$path
            if [[ $path != /* || $path == *'\'* ]]; then issues["Unresolved mkdir: $line"]=1; bad=1; continue; fi
            path=$(/usr/bin/realpath -m -- "$path") || { bad=1; continue; }
            if [[ $body =~ $re_ok ]]; then c[$path]=1; fi
            within_ws "$path" || { issues["External mkdir attempt: $path"]=1; bad=1; }
        fi
    done < "$trace"
    (( ${#pending[@]} == 0 )) || { issues['Unfinished syscalls at trace EOF']=1; bad=1; }
    (( n > 0 )) || { issues['Missing successful open coverage']=1; bad=1; }
    # A complete export must exercise config reads and directory creation.
    # Small offline syscall fixtures need not contain either event; their path,
    # flag, device and reconstruction decisions are otherwise identical.
    if [[ $coverage == export ]]; then
        (( ${#a[@]} > 0 && ${#c[@]} > 0 )) || { issues['Missing export config/mkdir coverage']=1; bad=1; }
    fi
    {
        printf 'Export audit %s; successful opens checked by flags; all mkdir attempts checked; c lists successful mkdir only.\n' "$(stamp)"
        printf '\na. Configuration paths:\n'; for path in "${!a[@]}"; do printf '%s\n' "$path"; done | /usr/bin/sort
        printf '\nb. External opened paths, flags and allowlist reason (or denial):\n'; for path in "${!b[@]}"; do printf '%s | %s\n' "$path" "${b[$path]}"; done | /usr/bin/sort
        printf '\n/dev/null 带写标志成功打开：count=%s first_trace_line=%s；按 PM 裁决放行（精确返回路径及字符设备 1:3；0次时首次行号为none）。\n' \
            "$null_count" "${null_first:-none}"
        printf '\nc. Created directories:\n'; for path in "${!c[@]}"; do printf '%s\n' "$path"; done | /usr/bin/sort
        printf '\nd. Successfully parsed resumed opens (original trace lines):\n'
        if (( ${#resumed_opens[@]} )); then printf '%s\n' "${resumed_opens[@]}"; fi
        printf '\nCOVERAGE mode=%s opens=%s configs=%s created_dirs=%s\n' "$coverage" "$n" "${#a[@]}" "${#c[@]}"
        printf '\nIssues:\n'; for path in "${!issues[@]}"; do printf '%s\n' "$path"; done | /usr/bin/sort
        printf 'AUDIT-EXIT %s\n' "$bad"
    } > "$summary"
    (( bad == 0 ))
}


run_build() {
    local phase=$1 rc audit_rc=0
    current=$phase; result[$phase]=RUNNING; started[$phase]=$(stamp); write_status || fail 93 'cannot start stage'
    check_source "$phase"; check_config
    (( interrupted == 0 )) || fail 130 'interrupted; no next stage'
    cd "$KERNEL" || fail 94 'cannot enter source'
    /usr/bin/touch "$WORK/build_marker_$phase" || fail 93 'cannot create marker'
    if [[ $phase == export ]]; then
        run_managed "$phase" "$WORK/build_${phase}.log" \
            /usr/bin/env HOME="$GBS_HOME" GIT_CONFIG_NOSYSTEM=1 GBP_CONF_FILES="$GBS_HOME/.gbp.conf" \
            /usr/bin/time -v /usr/bin/strace -f -yy -s 65535 \
            -e trace=openat,open,mkdir,mkdirat,chdir,fchdir,clone,clone3,fork,vfork \
            -o "$WORK/export.strace" /usr/bin/gbs -c "$CONF" export . -o "$WORK/export" \
            --outdir-directly --spec linux-rpi.spec --commit="$COMMIT"
        rc=$?
        if [[ -z $active_pid ]]; then
            trace_audit "$WORK/export.strace" "$WORK/export_audit.txt" export || audit_rc=91
        else audit_rc=91; fi
        (( rc != 0 || audit_rc == 0 )) || rc=$audit_rc
    else
        run_managed "$phase" "$WORK/build_${phase}.log" \
            /usr/bin/env HOME="$GBS_HOME" GIT_CONFIG_NOSYSTEM=1 GBP_CONF_FILES="$GBS_HOME/.gbp.conf" \
            /usr/bin/time -v /usr/bin/gbs -c "$CONF" build -P tizen_unified_standard -A armv7l -B "$ROOT" \
            --threads 1 --define '_smp_mflags -j4' --define "_toolchain_override $toolchain" "${reuse_args[@]}" --commit "$COMMIT"
        rc=$?
        # Version checks are a post-build validity gate, not proof of toolchain pinning.
        if (( rc == 0 )); then check_built_toolchain || rc=97; fi
    fi
    scan_external "$phase" || { (( rc != 0 )) || rc=125; }
    (( interrupted == 0 || rc != 0 )) || rc=130
    ended[$phase]=$(stamp); code[$phase]=$rc
    if (( rc == 0 )); then result[$phase]=OK; else result[$phase]=FAILED; fi
    seal_log "$phase" "$rc" "RESULT=${result[$phase]}; GBS/time exit=$command_rc; active_or_residual=${active_pid:-none}" || fail 125 'cannot seal log'
    write_status || fail 93 'cannot update status'
    (( rc == 0 )) || fail "$rc" 'stage failed; retain all files; no cleanup/retry or later cells'
}
check_built_toolchain() {
    local root="$ROOT/local/BUILD-ROOTS/scratch.armv7l.0" exe wanted
    if [[ $compiler == llvm ]]; then exe=clang; wanted=22.1.8; else exe=gcc; wanted=14.2.0; fi
    /usr/bin/bwrap --unshare-user --unshare-pid --uid 0 --gid 0 --ro-bind "$root" / \
        --proc /proc --dev /dev --chdir / --clearenv --setenv PATH /usr/bin:/bin \
        -- /usr/bin/qemu-arm -L / "/usr/bin/$exe" --version > "$WORK/compiler_version.txt" 2>&1 || return 1
    /usr/bin/grep -Fq "$wanted" "$WORK/compiler_version.txt" || return 1
    if [[ $compiler == llvm ]]; then
        /usr/bin/bwrap --unshare-user --unshare-pid --uid 0 --gid 0 --ro-bind "$root" / \
            --proc /proc --dev /dev --chdir / --clearenv --setenv PATH /usr/bin:/bin \
            -- /usr/bin/qemu-arm -L / /usr/bin/ld.lld --version > "$WORK/linker_version.txt" 2>&1 || return 1
        /usr/bin/grep -Fq '22.1.8' "$WORK/linker_version.txt" || return 1
    fi
}
worker() {
    status_file="$WORK/status.txt"; owns_run=1
    result[preflight]=OK; code[preflight]=0; started[preflight]=$1; ended[preflight]=$2
    trap finish EXIT
    trap 'on_interrupt worker' INT TERM HUP
    run_build export
    run_build kernel
    exit 0
}
# Internal handoff requires the inherited descriptor for the launcher lock.
if [[ ${1:-} == --worker ]]; then
    lock_target=$(/usr/bin/readlink "/proc/$$/fd/9" 2>/dev/null) || lock_target=
    [[ $# == 4 && ${2:-} == "${expected[kernel]}" && -n $lock_target && $lock_target == "$LOCK" ]] || exit 96
    worker "$3" "$4"
fi

# Preflight never authenticates. Duplicate/unsafe attempts get a separate status;
# they must not overwrite a running/completed invocation's status.txt or logs.
resolved_work=$(/usr/bin/realpath -e -- "$WORK" 2>/dev/null) || resolved_work=
if [[ -z $resolved_work || $resolved_work != "$WORK" || ! -d $WORK || ! -w $WORK ]]; then
    printf 'FAILED: task31 directory missing/unwritable/redirected\nALL-END %s export=SKIPPED kernel=SKIPPED\n' "$(stamp)" >&2
    exit 1
fi
[[ ! -e $status_file && ! -L $status_file ]] || { printf 'FAILED: preflight status exists\nALL-END %s export=SKIPPED kernel=SKIPPED\n' "$(stamp)" >&2; exit 1; }
trap finish EXIT
trap 'on_interrupt foreground' INT TERM HUP
result[preflight]=RUNNING; started[preflight]=$(stamp); write_status || fail 93 'cannot create preflight status'
[[ $# == 0 ]] || fail 2 'no user arguments accepted'
for tool in strace bwrap systemd-run nice ionice bash gbs sudo git find ps date awk readlink realpath nproc flock sha256sum cmp touch mv cp ln sleep env time cat id tee grep; do
    [[ -x /usr/bin/$tool ]] || fail 2 "missing installed tool /usr/bin/$tool"
done
[[ ! -L $LOCK && ( ! -e $LOCK || -f $LOCK ) ]] || fail 2 'lock must be a regular file, never a symlink/device'
[[ ! -L $WS/temp/task31/matrix.lock ]] || fail 2 'matrix lock is a symlink'
exec 8>> "$WS/temp/task31/matrix.lock" || fail 2 'cannot open matrix lock'
/usr/bin/flock -n 8 || fail 2 'another matrix cell is active; serial builds only'
exec 9>> "$LOCK" || fail 2 'cannot open task31 lock'
/usr/bin/flock -n 9 || fail 2 'task31 lock still held; no authentication or process changes'
for phase in supervisor "${phases[@]}"; do
    pgfile="$WORK/task31_${phase}.pgid"
    [[ ! -e $pgfile && ! -L $pgfile ]] && continue
    [[ -f $pgfile && ! -L $pgfile ]] || fail 2 "invalid old PGID file: $pgfile"
    old_group=$(< "$pgfile")
    [[ -n $old_group && $old_group =~ ^[1-9][0-9]*$ ]] || fail 2 "empty/invalid PGID: $pgfile"
    old_rows=$(group_rows "$old_group") || fail 2 'cannot inspect old process group'
    [[ -z $old_rows ]] || fail 2 "old task31 PGID $old_group still live; preserve all processes"
done
for file in export export.strace export_audit.txt compiler_version.txt linker_version.txt status.txt run_task31_build.log build_kernel.log build_export.log build_kernel.log.raw build_export.log.raw; do
    [[ ! -e $WORK/$file && ! -L $WORK/$file ]] || fail 2 "preserving existing $file; no automatic rerun/overwrite"
done
for phase in "${phases[@]}"; do
    for suffix in processes.log observed_outside.txt external_paths.txt external_review.txt; do
        [[ ! -e $WORK/$phase.$suffix && ! -L $WORK/$phase.$suffix ]] || fail 2 "preserving prior $phase.$suffix"
    done
    [[ ! -e $WORK/build_marker_$phase && ! -L $WORK/build_marker_$phase ]] || fail 2 "preserving prior marker $phase"
done
[[ ! -e $WORK/existing_processes.txt && ! -L $WORK/existing_processes.txt ]] || fail 2 'preserving existing process snapshot'
previous_status=$status_file
status_file="$WORK/status.txt"
/usr/bin/mv -- "$previous_status" "$status_file" || fail 2 'cannot promote preflight status'
owns_run=1
resolved_root=$(/usr/bin/realpath -e -- "$ROOT" 2>/dev/null) || resolved_root=
[[ -n $resolved_root && $resolved_root == "$ROOT" && $ROOT == "$WS/temp/task31/builds/"* && -d $ROOT && -w $ROOT && ! -L $ROOT ]] || fail 2 'independent task31 build root missing/unwritable/redirected'
# First launch must use the fresh empty directory created during task31 preparation.
root_entry=$(/usr/bin/find "$ROOT" -mindepth 1 -maxdepth 1 -print -quit) || fail 2 'cannot inspect root contents'
if [[ $cell == B3 ]]; then
    [[ -n $root_entry ]] || fail 2 'B3 requires completed B2 root'
    [[ -f $WS/temp/task31/results/llvm_0_min/equivalence.OK ]] || fail 2 'B2 equivalence not accepted'
else
    [[ -z $root_entry ]] || fail 2 'new root is not empty; no cleanup/retry'
fi
/usr/bin/df -B1 "$WS" > "$WORK/df_start.txt" || fail 2 'df failed'
available=$(/usr/bin/awk 'NR==2 {print $4}' "$WORK/df_start.txt") || fail 2 'df parse failed'
[[ -n $available && $available =~ ^[0-9]+$ ]] || fail 2 'empty df'
case "$cell" in
 B2) required=$((80*1024*1024*1024)) ;;
 B3) required=$((20*1024*1024*1024)) ;;
 B4)
  [[ -f $WS/temp/task31/results/llvm_0_min/root_allocated_bytes.txt ]] || fail 2 'B2 root size missing'
  read -r root_size < "$WS/temp/task31/results/llvm_0_min/root_allocated_bytes.txt"
  [[ -n $root_size && $root_size =~ ^[0-9]+$ ]] || fail 2 'invalid B2 size'
  required=$((root_size+20*1024*1024*1024)) ;;
esac
(( available >= required )) || fail 2 'insufficient disk for this cell'
for phase in "${phases[@]}"; do check_source "$phase"; done
check_config
resolved_home=$(/usr/bin/realpath -e -- "$GBS_HOME" 2>/dev/null) || resolved_home=
[[ -n $resolved_home && $resolved_home == "$GBS_HOME" ]] || fail 2 'isolated HOME missing or redirected'
[[ -f $GBS_HOME/.gbs.conf && ! -L $GBS_HOME/.gbs.conf ]] || fail 2 'invalid isolated gbs config'
/usr/bin/cmp -s "$GBS_HOME/.gbs.conf" <(printf '[general]\ntmpdir = /home/linhao/Toolchain/development/linux_kernel_optimization/temp\n') || fail 2 'isolated gbs config differs from approved two lines'
[[ -f $GBS_HOME/.gbp.conf && ! -L $GBS_HOME/.gbp.conf && -r $GBS_HOME/.gbp.conf && -s $GBS_HOME/.gbp.conf ]] || fail 2 'invalid isolated GBP config'
while IFS= read -r config_line || [[ -n $config_line ]]; do
    [[ $config_line =~ ^[[:space:]]*# ]] || fail 2 'GBP config must contain comments only'
done < "$GBS_HOME/.gbp.conf"
[[ ! -e /etc/gbs.conf && ! -L /etc/gbs.conf ]] || fail 2 '/etc/gbs.conf exists'
processors=$(/usr/bin/nproc) || fail 2 'cannot read nproc'
[[ -n $processors && $processors =~ ^[1-9][0-9]*$ ]] || fail 2 'empty/invalid nproc'
(( processors / 2 >= 4 )) || fail 2 '-j4 exceeds half of nproc'
for var in GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS XDG_CONFIG_HOME XDG_CACHE_HOME TIZEN_BUILD_ROOT VIRTUAL_ENV; do
    [[ -z ${!var:-} ]] || fail 2 "unreviewed environment override: $var"
done
processes=$(/usr/bin/ps -eo pid=,ppid=,pgid=,user=,stat=,args=) || fail 2 'cannot snapshot existing processes'
[[ -n $processes ]] || fail 2 'empty process snapshot'
if /usr/bin/grep -Fq -- "$ROOT" <<< "$processes"; then fail 2 'a process already references this build root; no process modified'; fi
printf 'Existing GBS/build processes (display only):\n'
/usr/bin/awk '$0 ~ /(^|[ /])(gbs|depanneur)([ :/]|$)|\/usr\/bin\/build([ ]|$)/ {print}' <<< "$processes" |
    /usr/bin/tee "$WORK/existing_processes.txt"
# Sole direct sudo invocation; user authenticates in the foreground terminal.
if (( EUID != 0 )); then
    printf 'Noninteractive check of user-authenticated sudo; no password input.\n'
    /usr/bin/sudo -n true || fail 3 'sudo validation failed; no background build launched'
fi
(( interrupted == 0 )) || fail 130 'interrupted before handoff'
result[preflight]=OK; code[preflight]=0; ended[preflight]=$(stamp); write_status || fail 93 'cannot record preflight completion'
set -m
/usr/bin/bash "$SCRIPT" "$cell" --scoped --worker "${expected[kernel]}" "${started[preflight]}" "${ended[preflight]}" \
    > "$WORK/run_task31_build.log" 2>&1 < /dev/null &
worker_pid=$!
printf '%s\n' "$worker_pid" > "$WORK/task31_supervisor.pgid"
handoff=1
disown -h "$worker_pid"
printf 'Background supervisor PID/PGID=%s. Keep this tmux/terminal session open for GBS sudo authentication.\n' "$worker_pid"
printf 'ALL-END records supervisor completion; inspect stage results and ACTIVE-OR-RESIDUAL before assuming success.\n'
# These are deliberately the last two foreground output lines.
printf '/usr/bin/tail -F %s/build_export.log %s/build_kernel.log %s/status.txt\n' "$WORK" "$WORK" "$WORK"
printf '/usr/bin/grep ALL-END %s/status.txt\n' "$WORK"

# Keep the bounded scope leader alive; the worker still owns its separate PGID.
# Detach tmux, not this shell. No signals are forwarded on interruption.
wait "$worker_pid"
