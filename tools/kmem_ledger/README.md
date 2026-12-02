# Offline kernel memory ledger

This tool does not collect data or access a board. It consumes one normalized
snapshot directory and writes overlapping memory views with byte units and
file:line provenance. Missing fields are `null`, never implicit zero.

```sh
python3 tools/kmem_ledger/kmem_ledger.py evidence/task30/snapshots/sr_1 --json temp/task30/example.json --markdown temp/task30/example.md
python3 -m unittest discover -s tools/kmem_ledger -v
```

Use the project's resource wrapper for execution. For example, prefix the
commands above with `systemd-run --user --scope -p CPUQuota=400% -p MemoryMax=8G nice -n 10 ionice -c3`.
Set `TMPDIR` to a task directory when running the tests.

Input filenames:

| File | Contents |
|---|---|
| meminfo.txt | A single `/proc/meminfo` read; duplicate keys are rejected |
| modules.txt | `/proc/modules`; a present empty file means no modules; absent means unknown |
| zram_mm_stat.txt | One device's one-line `mm_stat`; third field is bytes of pool allocation |
| bo_stats.txt | One V3D device's `bo_stats`; do not concatenate aliases |
| boot.log | One matching boot's `Memory:` line; never substitute an older boot silently |
| elf_sections.txt | Platform `readelf -SW` output; artifact identity must be recorded separately |
| driver_cma_gpu_union.txt | Optional independently audited union of driver-owned CMA/GPU pages, expressed as one integer byte count. Do not put `CmaUsed + BO` here. |

The six T30 examples use local-build ELF as an explicitly identified static
reference; they do not assert that those artifacts are byte-identical to the
running image. A same-boot reserved value and driver page union are unavailable,
so K-A and K-B remain null. K-C is an accounting residual, not kernel attribution.

Even with all inputs, the requested K-A formula overlaps kernel reservations,
static image and some vmalloc/percpu mappings. The tool preserves that formula
and its warning; it does not claim a deduplicated physical total. Do not add
Slab to its reclaimable/unreclaimable components, Mlocked to Unevictable,
module memory to VmallocUsed, or GPU/GEM to Shmem without ownership evidence.

See [the T30 report](../../docs/30_kernel_memory_ledger.md) for the full method,
compiler/configuration audit and current limitations.
