# 任务32（Codex）：产品板只读内核内存快照 + 评审引证核对

- 版本：T32 **v4**，2026-12-02 13:25Z（取代 v3。v4：P4 第 2 项按内部口径的 vmalloc 算法从 vmallocinfo 精确复现，并给出原口径与修正口径；P4 增加第 9 项零页合并状态；输入包 r10。之前：v3 v2：§0 机型说明、P2 运行配置与机型信息、P4 第 6、7 项。v3：P4 第 2 项改为按已知的内部口径公式逐项计算；P2 增加 PID/栈扩展/保护值读取；P4 增加第 8 项）。下发人：Claude PM。本任务单可公开；产品数据只进 `vendor_local/task32/`。
- 输入包：r10（r9 之后的下一版，累积内容）。r6 → r7 → r9 由任务 31b 续 A 落地；r10 在本任务 A 部分按 `MANIFEST_r10.md` 落地（预期旧 SHA 为 r9 版本）。
- 产品板地址：`<PRODUCT_IP:PORT>`（用户在下发 Prompt 中给出）。
- 本任务**不需要 sudo**，与 31b 的构建可以并行（本任务只读板子和源码，不占构建资源）。

## 0. 目的

- P：在现有产品板上做一次**只读**的内核内存快照，回答：(1) 内核内存由哪些部分组成，按多种口径估算，并与内部资料中的两个参考值对照（参考值见 `vendor_local/pm/reviews/adjudication_v5_20261202.md` K1-5，公开文件不写数值）；(2) HighMem 中非 CMA 部分有多大、vmalloc/模块/内核栈的页实际落在哪个 zone；(3) SoC 模块内存的拆分；(4) zram/KSM/内核栈相关的实际状态。**用户 2026-12-02 确认：我们的产品板与总部研究的目标机型不是同一型号**（两者型号与配置差异见内部记录 `vendor_local/pm/sessions/20261202T1210Z_r8.md`）。产品板的内存大小以 MemTotal 与启动日志为准；结论一律标“测量板型，非目标机型；目标机型数值为换算估算”。
- V：在 SR 源码 0fac5de6 上逐条核对三份评审引用的源码行（只读）。

## 1. 先读

`docs/13_product_board_probe.md`（产品板只读规则与 PB1 流程先例）、`docs/30_kernel_memory_ledger.md`、`docs/31_size_matrix_plan.md` 第 6 节、`scripts/board/kmem_snapshot.sh`、本包 `docs/pm/reviews/adjudication_v5_20261202.md`（内部版在 `vendor_local/pm/reviews/`）。

## 2. 产品板规则（严格只读）

- 只用 sdb 连接 `<PRODUCT_IP:PORT>`；连接异常时按 RULES 第 4 项的 disconnect/connect 流程，最多 2 次宿主 SDB 服务重启，有其他设备则不重启。
- 身份断言（任何一项不符立即停止，不做任何读取以外的事）：`uname -m` 为 armv7l；`uname -r` **不含** rpi4；`/etc/os-release` 为 Tizen。记录 `uname -r`、`/proc/version`（编译器）、构建信息文件（脱敏后只存内部）。
- 允许 `sdb root on` 以读取需要 root 的接口（PB1 先例）；结束 `sdb root off` 并回读 uid。
- **禁止**：`sdb push`、在板上创建/写入/删除任何文件或目录、写 /proc 或 /sys、remount、安装、启停服务、重启、向任何进程发信号、`dmesg -c`、`echo 3 > drop_caches` 之类。所有采集都用宿主侧 `sdb shell cat <路径>` 或只读命令，把输出写到宿主 `$WS/temp/task32/`。
- 不运行板上的 `scripts/board/kmem_snapshot.sh`（它会在板上写目录，不适用于产品板）；按它的清单在宿主侧逐项读取。
- 板上的 memps 类工具（`vd_memps`、`memps`）：只在 `--help` 或 `-h` 表明它只是读取并打印报表时，才可以无参数运行一次并保存输出；需要额外参数、需要写文件、或无法判断时不运行，只记录工具路径与 `--help` 输出。

## 3. 步骤

### A. 确认 PM 记录

确认 r9 已落地后，按 `MANIFEST_r10.md` 落地 r10，提交 `docs: PM records r10 (task 32 v4)`，推送并核对。

### P. 产品板快照

- P0：连接、身份断言、`uptime`。若 uptime < 10 分钟，等到 ≥10 分钟（不重启、不操作板子）。记录当前前台状态（是否在 Home、是否在播放），以用户告知为准。
- P1：Idle 快照，间隔 60 秒共 3 轮。每轮顺序：`/proc/meminfo`（首个）→ boot_id、uptime、`/proc/loadavg`（任务总数）→ `/proc/vmstat`、`/proc/zoneinfo`、`/proc/buddyinfo`、`/proc/pagetypeinfo`、`/proc/slabinfo`、`/proc/vmallocinfo`、`/proc/modules`、`/proc/iomem`、`/proc/cmdline`、`/proc/swaps`、`/proc/pressure/memory` → zram（`/sys/block/zram*/{disksize,mm_stat,comp_algorithm,recomp_algorithm}` 中存在的项）→ KSM（`/sys/kernel/mm/ksm/*` 只读）→ `/sys/kernel/mm/lru_gen/enabled` → debugfs（若可读）：`memblock/memory`、`memblock/reserved`、`cma/*/{count,used,bitmap 不读}`、`dma_buf/bufinfo`（只取汇总行与按 exporter 的合计，不保存进程名以外的明细）→ 结束 boot_id。
- P2：只读一次：`dmesg` 中的启动内存行（`Memory:`、`Zone ranges`、`Movable zone`、`Reserved memory`、`cma`、`Freeing`、`hash table entries`、`ftrace`、`percpu`、`HighMem`、`lowmem`、`vmalloc`、`SWIOTLB`/`IO TLB`）；`/proc/sys/vm/` 下全部可读项；`/sys/module/*/sections/.text` 等按模块的段地址（若可读，仅地址）；`ls /proc | wc` 与线程总数（`/proc/loadavg` 第 4 列）；运行配置：若 `/proc/config.gz` 存在，用 `sdb shell "zcat /proc/config.gz"` 读到宿主（只读，存内部）；机型与构建信息：`/proc/cmdline`、`/etc/info.ini` 或系统信息文件中的型号、构建号（只存内部）；`/proc/sys/kernel/pid_max`、当前最大 PID（`ls /proc` 中最大的数字目录名）；`dmesg` 中含 `STACK EXTENDED`、`STACK EARLY EXTENSION`、`stack pool` 的行数与前 5 行（只读 dmesg，不清空）。
- P3（可选，需用户在场）：若用户在板上启动 4K 视频播放并告知，播放稳定 2 分钟后按 P1 再采 1 轮，标注“播放中”。用户不启动则跳过。
- P4：分析（宿主侧，内部输出）：
  1. 用 `tools/kmem_ledger/kmem_ledger.py` 计算各定义（K-A、K-C、K-C_plus_reserved 等，同启动门槛照旧）。
  2. 按内部记录 `vendor_local/pm/analysis/NS4_keycode_analysis_20261202.md` §1 的口径公式，并按 `vendor_local/pm/analysis/NS5_NS6_analysis_20261202.md` §2 修正其中的 vmalloc 项，用同一轮的 /proc/meminfo 与 /proc/vmallocinfo 逐项计算（单位 KB）：
     - (a) vmalloc 项按内部算法精确复现：vmallocinfo 每行的 size 是虚拟跨度（含 guard 页）。全部行求和，减去 ioremap 与 vmap 标志的行，得到“原口径 vmalloc 项”。同时分列：线程栈区域合计（按调用者识别）、guard 页合计（行数 × 4KB，VM_NO_GUARD 除外）、vm_map_ram 合计、模块区域合计。
     - (b) 给出原口径合计，以及修正口径合计（扣除线程栈的虚拟重复与 guard 页，vm_map_ram 单列），并分别算出与内部参考值的差。
     - (c) “内核结构类”（前 4 项）与“页缓存类”（后 2 项）各自的小计，以及公式的“其他”项。
     - (d) 读取 `/proc/sys/` 下 vmallocinfo 开关类 sysctl 的当前值（只读，不修改），写明 /proc/meminfo 是否带有产品的 vmalloc 明细行；如果带有，与 (a) 交叉核对。
     数值只写内部报告。
  3. zone 布局：各 zone 的 present/managed/free/cma 页；HighMem 中非 CMA 的 managed 与已用；VmallocUsed 与 HighMem 非 CMA 已用的对比，判断 vmalloc/模块页是否已落在低端（标“推断”，写明依据）。
  4. SoC 模块拆分：/proc/modules 大小（按页取整）、vmallocinfo 中调用者带 `[模块名]` 的 pages 合计（ioremap 剔除）、模块私有 slab cache、dma_buf 按 exporter；四类合计与模块总数对照。
  5. zram：disksize、实际使用、固定元数据估算（槽数 × 每槽表项大小，表项大小从 SR 源码结构推算并标“估算”）；vmallocinfo 中 zram/zstd/zcomp 相关调用者的页数。
  6. 内核栈：KernelStack、线程总数、平均每线程栈大小；运行配置中小栈相关选项的值；/proc/meminfo 中的按需扩展栈计数行（若存在）与 dmesg 中栈扩展行数；若为小栈配置，估算“扩展过的线程比例”（平均栈 − 4KB）/ 4KB，并给出“同一负载在 8KB 栈配置下会多用多少”（线程数 × 8KB − KernelStack，标“估算”）。
  7. 启动日志中的各类 hash table 大小与 percpu 大小，作为“小规模内核数据结构”类选项的现状记录（只记录，不推算）；pid_max、当前最大 PID、线程总数。
  8. `/proc/zoneinfo` 各 zone 的 `protection:` 行，与内部记录中的保留值核对（是否为固定值，作用在哪个 zone）。
  9. 零页合并状态（只读）：`/sys/kernel/mm/ksm/` 下全部可读项（含 run、自动阈值类参数、pages_scanned、full_scans、zero 页计数等）；slabinfo 中 rmap_item 类 cache 的对象数与页数；ksmd 线程的累计 CPU 时间（`/proc/<pid>/stat` 第 14、15 列，相隔 60 秒读两次）；当时空闲内存占总内存的百分比。判断 ksmd 是否处于长期运行状态（标“推断”）。
- 输出：原始文件 `vendor_local/task32/raw/`（含 SHA256SUMS）；分析报告 `vendor_local/task32/product_board_ledger.md`。公开层只在 STATUS 写一句“产品板只读快照完成，详见本地报告”。

### V. 评审引证核对（SR 0fac5de6，只读，可与 P 并行）

用 `git -C $WS/linux-rpi show 0fac5de6:<文件>` 读取，逐条给出“成立 / 不成立 / 部分成立”与实际行号、引用原文不超过 3 行：

1. `mm/memcontrol-v1.c` `memcg1_update_tree()` 在 MGLRU 下调用 `lru_gen_soft_reclaim()`；`mm/vmscan.c` 的 `lru_gen_soft_reclaim()` 执行 `MEMCG_LRU_HEAD`。
2. `mm/page_alloc.c` 中 `lowmem_reserve = managed_pages / ratio`（方向）。
3. `arch/arm/kernel/vmlinux.lds.S` 与 `arch/arm/mm/Kconfig` 中 DEBUG_ALIGN_RODATA/STRICT_KERNEL_RWX 的对齐与“may waste memory”说明。
4. `arch/arm/mm/init.c` 中 SWIOTLB 仅在 RAM 超出 DMA 上限时建立。
5. `mm/mm_init.c` 中 Memory 行 reserved 的计算方式（是否含 initrd/init）。
6. `mm/page_alloc.c` 中 `account_freepages()` 只在伙伴链表计数（pcp 不计 MemFree）。
7. `arch/arm/kernel/module.c` 中 ARM→Thumb 互调拒绝（“unsupported interworking call”）及 THM_CALL/JUMP24 的 PLT 处理。
8. `kernel/freezer.c` 与 `mm/oom_kill.c`：被冻结任务收到 SIGKILL 不退出、OOM 会解冻。
9. `drivers/block/zram/zram_drv.c`：写回与重压缩共用 `pp_in_progress`；重压缩无 page_index 模式；写回中 I/O 完成后槽失效时跳过额度扣减的路径。
10. `mm/madvise.c`：MADV_COLD 走 `folio_deactivate()`；MADV_PAGEOUT 普通页路径对共享页的处理。
11. `include/linux/mm_inline.h`/`mm/swap_state.c`：swap cache 预读页在 MGLRU 中的代。
12. `mm/memblock.c`：`free_unused_memmap()` 释放内存条间空洞的 memmap。

输出：`docs/32_review_claim_verification.md`（公开，SR 源码事实）与 `evidence/task32/`。

## 4. 停止条件

身份断言失败；任何会写板子的操作；连接无法恢复；需要 sudo；公开检查命中。

## 5. 报告

A 步骤与提交；P0 身份（脱敏）；P4 的 1–6 项摘要（内部，回复中可全文给出供用户转交 PM）；V 的 12 条结论表；备份回执。
