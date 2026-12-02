# Offline memory ledger

All values are bytes; views overlap.

|Item|Bytes|Sources|Reason / note|
|---|---:|---|---|
|Slab|51118080|meminfo.txt:27||
|SReclaimable|12132352|meminfo.txt:28||
|SUnreclaim|38985728|meminfo.txt:29||
|KernelStack|3301376|meminfo.txt:30||
|PageTables|5029888|meminfo.txt:31||
|SecPageTables|0|meminfo.txt:32||
|Percpu|1097728|meminfo.txt:41||
|VmallocUsed|21499904|meminfo.txt:39|Includes module mappings; may overlap dynamic percpu allocations; not a caller breakdown|
|Shmem|195465216|meminfo.txt:25|Overlaps GPU/GEM, PSS and Unevictable; do not add those views|
|Unevictable|194301952|meminfo.txt:13||
|Mlocked|147456|meminfo.txt:14|Subset/overlap of Unevictable, not additive|
|module_core|null||modules.txt missing; cannot infer module memory from RPM sizes|
|zram_pool|1523712|zram_mm_stat.txt:1|mem_used_total only; excludes slot metadata and other driver allocations|
|gpu_bo|239005696|bo_stats.txt:2|V3D allocated BO view; overlaps Shmem/GEM/PSS and possibly CMA; sampled later than meminfo|
|cma_used|65724416|meminfo.txt:42, meminfo.txt:43|Allocated CMA pages may be borrowed by ordinary allocations; not all driver-owned; overlaps GPU; CmaTotal - CmaFree|
|driver_cma_gpu_union|null||No deduplicated driver-owned CMA/GPU page union; cannot add CmaUsed to BO bytes|
|static_image|35629293|elf_sections.txt:6, elf_sections.txt:7, elf_sections.txt:8, elf_sections.txt:9, elf_sections.txt:10, elf_sections.txt:11, elf_sections.txt:12, elf_sections.txt:13, elf_sections.txt:14, elf_sections.txt:15, elf_sections.txt:16, elf_sections.txt:17, elf_sections.txt:18, elf_sections.txt:19, elf_sections.txt:20, elf_sections.txt:21, elf_sections.txt:22, elf_sections.txt:23, elf_sections.txt:24, elf_sections.txt:25, elf_sections.txt:26, elf_sections.txt:27, elf_sections.txt:28, elf_sections.txt:29, elf_sections.txt:38, elf_sections.txt:39, elf_sections.txt:40, elf_sections.txt:41, elf_sections.txt:42|SHF_ALLOC excluding debug/init/exit.text; ELF sum excludes padding and runtime allocations; percpu template included|
|memblock_reserved|null||No same-boot Memory reserved observation; no cross-boot imputation; Memory: reserved is an aggregate, not disjoint memblock ownership; includes kernel image/reservations|
|K-A|null|meminfo.txt:27, meminfo.txt:30, meminfo.txt:31, meminfo.txt:39|No same-boot Memory reserved observation; no cross-boot imputation; ; memblock_reserved + Slab + KernelStack + PageTables + VmallocUsed; Accounting view, not page ownership proof; static_image and Percpu are separate non-additive views. SecPageTables reported separately.|
|K-A_v0|null|elf_sections.txt:6, elf_sections.txt:7, elf_sections.txt:8, elf_sections.txt:9, elf_sections.txt:10, elf_sections.txt:11, elf_sections.txt:12, elf_sections.txt:13, elf_sections.txt:14, elf_sections.txt:15, elf_sections.txt:16, elf_sections.txt:17, elf_sections.txt:18, elf_sections.txt:19, elf_sections.txt:20, elf_sections.txt:21, elf_sections.txt:22, elf_sections.txt:23, elf_sections.txt:24, elf_sections.txt:25, elf_sections.txt:26, elf_sections.txt:27, elf_sections.txt:28, elf_sections.txt:29, elf_sections.txt:38, elf_sections.txt:39, elf_sections.txt:40, elf_sections.txt:41, elf_sections.txt:42, meminfo.txt:27, meminfo.txt:30, meminfo.txt:31, meminfo.txt:41, meminfo.txt:39|No same-boot Memory reserved observation; no cross-boot imputation; ; static_image + memblock_reserved + Slab + KernelStack + PageTables + Percpu + VmallocUsed; DEPRECATED: double counts static image in reserved and may double count Percpu in VmallocUsed.|
|K-B|null|meminfo.txt:27, meminfo.txt:30, meminfo.txt:31, meminfo.txt:39, zram_mm_stat.txt:1|No same-boot Memory reserved observation; no cross-boot imputation; No deduplicated driver-owned CMA/GPU page union; cannot add CmaUsed to BO bytes; ; K-A + zram_pool + driver_cma_gpu_union; Extends revised K-A; union unavailable unless ownership and overlap are measured; zram may overlap slab/vmalloc metadata.|
|K-C|166162432|meminfo.txt:1, meminfo.txt:2, meminfo.txt:11, meminfo.txt:12, meminfo.txt:23, meminfo.txt:25|MemTotal - MemFree - Active(file) - Inactive(file) - AnonPages - Shmem; Residual inside managed RAM, not kernel attribution; excludes reservations outside MemTotal; negative values are preserved|
|K-C_plus_reserved|null|meminfo.txt:1, meminfo.txt:2, meminfo.txt:11, meminfo.txt:12, meminfo.txt:23, meminfo.txt:25|boot_id.txt: missing or invalid boot UUID; ; K-C + memblock_reserved (same boot only); Managed-RAM residual plus same-boot reservations; still not unique kernel page ownership.|
|Used|513888256|meminfo.txt:1, meminfo.txt:3|MemTotal - MemAvailable (capacity estimate)|

Sequential reads are not atomic.
Do not sum categories to close Used.
Missing, unreadable and unmeasured are null, not zero.
K-A_v0 is deprecated. K-A/K-B remain accounting views, not physical page ownership totals.
