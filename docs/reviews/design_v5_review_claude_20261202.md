# 设计 v5 及 v6 修订方向评审（Claude）

- 评审日期：2026-12-02。按 `docs/pm/prompts/design_v5_review_prompt.md`（RP-v5-r1）执行。
- 被评审对象：`docs/10_design_v5.md`，固定在提交 `76214f3f`；文件 SHA-256 `74ae02d2…851df3`，已核对与该提交一致。
- 方式：只读。没有构建、没有连接开发板，也没有修改除本文件以外的任何文件。
- 独立性：没有阅读 `docs/reviews/` 下其他评审方的 v5 评审（kimi、codex）。本人此前做过 v1–v3 评审，并在 v5 早期写过两份本地草稿；本文重新核对后独立成文，没有直接沿用。
- 内核行号以 `linux-rpi@0fac5de6`（6.12.80）为准；平台配置为 `evidence/task5b/qb_arm-rpi4.config`（下称“平台配置”）。
- 标注：**已确认**指源码或板上证据可直接核对；**推测**指推理所得、尚未验证；**估算**会写出算法。

---

## 1. 摘要：最重要的 5 条意见

1. **内核静态映像的节省按 2 MiB 取整（A1）。** 本配置同时开启了 STRICT_KERNEL_RWX、DEBUG_ALIGN_RODATA 和 LPAE（段大小 2 MiB），.text 结束处和只读区结束处都要对齐到 2 MiB。填充留在常驻映像中、不会释放，所以 06 的“常驻段字节之和”既不等于实际的低端内存占用，也不能把它的差值直接当作节省：按 f240c280 的地址，LLVM 映像的实际差值是 +2,107,072 B，而不是 +2,669,604 B。v6 的 K2 必须改用“映像跨度”口径，并考虑跨越 2 MiB 边界的效应。
2. **v5 中的 SWIOTLB 池大概率没有分配（A3）。** 在 ARM LPAE 上，只有当 RAM 超出 DMA 上限时才会建立 SWIOTLB 池（`arch/arm/mm/init.c:274-275`、`kernel/dma/swiotlb.c:364-365`）；任务 28 r3 的开机日志中也没有对应的输出。所以 3.3.4 的“缩池省约 8 MiB”可能不存在。这同时佐证了 2.3 中“DMA 区覆盖全部低端内存”的原因。
3. **K1 账本的口径要补三处（A5、C1、C2）。**
   - 启动日志 `Memory:` 行中的 reserved 包含随后会释放的 initrd（本板 14,336K）和 init 段，不是稳态值；
   - 每 CPU 空闲页链表上的页不计入 NR_FREE_PAGES，会被算成“已用”；
   - 内核静态映像和 memblock 保留量变小，会使 MemTotal 和 MemAvailable 同时增加，所以 MemTotal−MemAvailable 根本看不到这类节省。
4. **Thumb-2 方向下，3.1.1 的编译器补丁失效（A7、D 节）。** Clang 遇到 `-mthumb` 时，有效三元组会变为 thumb（`Clang.cpp:4835`，`Arch/ARM.cpp:263-330`），v5 补丁的条件 `getArch()==arm` 不再成立；内核侧的探测也把 THUMB2 排除在外。Thumb-2 本身在 6.12 中配置可选，模块 PLT 支持 Thumb 重定位，动态 ftrace 也有 Thumb 用的 NOP（都已确认）。但链接器 thunk、Clang 集成汇编器对内核汇编的处理和性能代价都还需要构建验证。
5. **v6 的 K1–K3 漏掉了几项已有证据、在 1GB 机型上量级可观的内核运行时内存（第 4 节）：**
   - LATENCYTOP 让每个 task_struct 增加约 1,924 B（低端 slab），按 1,000 个线程估算约 1.9 MB；
   - 动态 ftrace 记录在本板占 165 页（约 0.66 MB）；
   - memmap（每页 struct page）是 reserved 中最大的一项；
   - STRICT_MODULE_RWX 下模块各区按页取整。

---

## 2. 已读材料清单

| 路径 | 是否读完 | 说明 |
| --- | --- | --- |
| `docs/10_design_v5.md` | 读完 | 全文 |
| `docs/29_readonly_inventory.md` | 读完 | |
| `docs/RULES.md` | 读顶部至“板上常规授权”第 8 项 | 历史任务条目只扫读 |
| `docs/STATUS.md` | 读顶部至任务 11 | |
| `docs/06_static_footprint.md` | 读完（此前会话读过全文，本轮复核第 1–2、5 节） | |
| `docs/07_llvm_text_growth.md` | 读完（此前会话读过全文） | |
| `docs/27b_board_check.md` | 读到“三轮 Idle 结果”表 | 后半部分未逐行读 |
| `docs/28_sr_board_idle.md` | 读完 | |
| `docs/pm/sessions/20261202T0743Z_takeover.md` | 读完 | 公开版 |
| `docs/pm/sessions/20261202T0813Z_r2.md` | 读完 | 公开版 |
| `docs/30_kernel_memory_ledger.md` | 读完 | 用户另行指定，作为 B、C 两项的依据 |
| `evidence/task3/sections_{gcc,llvm}_arm-rpi4.txt` | 读取相关行 | 用于计算段地址和填充 |
| `evidence/task5/A_identity_memory.txt` | 读取相关行 | |
| 任务 28 r3 板上开机日志（本地原始日志） | 检索相关行 | 只引用不含进程信息的内核启动行 |
| 内核源码（0fac5de6）、LLVM 22.1.8 驱动源码 | 按需读取，行号见各条 | |

---

## 3. 意见表

为方便阅读，每条意见按“类别 / 严重度 / v5 位置 / 意见 / 证据 / 建议修改 / 最小验证实验”分项列出，等价于 Prompt 要求的表格各列。

### A 类：技术正确性

**A1 | A | 重要 | 2.1“内核静态常驻都占用低端内存……每一字节节省都是低端内存节省”；1.2“内存（内核静态）”；3.1、3.2 的全部体积收益**

- **意见**：本配置 STRICT_KERNEL_RWX=y、DEBUG_ALIGN_RODATA=y、ARM_LPAE=y，段大小为 2 MiB。链接脚本在 .text 之后、只读区（包括展开表）之后都对齐到 2 MiB。memblock 从 `_stext` 保留到 `_end`，启动后只释放 init 段，所以 .text 之后和展开表之后的填充永久占用低端内存。由此有两个后果：
  - 06 的“常驻段之和”低估了实际占用；
  - 体积变化按 2 MiB 取整。一次缩小 .text 1 MB 的改动，可能省 0，也可能省 2 MiB。
- **证据（已确认）**：
  - `arch/arm/kernel/vmlinux.lds.S:55-57,67-69,85-89,137-141`；
  - `arch/arm/include/asm/pgtable-3level.h:48`（SECTION_SHIFT 21）；
  - `arch/arm/mm/Kconfig:1125-1135`（帮助文本写明 “This padding may waste memory”）；
  - `arch/arm/include/asm/memory.h:137,139`（KERNEL_START=_stext、KERNEL_END=_end）；
  - `arch/arm/mm/init.c:187`（memblock_reserve 的范围）、`:469-475`（只释放 init 段）；
  - 平台配置 L433 DEBUG_ALIGN_RODATA=y、L683 STRICT_KERNEL_RWX=y。
- **证据（计算）**：用 `evidence/task3/sections_*_arm-rpi4.txt` 中的地址：
  - LLVM：.text 结束于 0xc14f1408，.rodata 从 0xc1600000 开始，填充 1,108,984 B；展开表结束于 0xc2294d00，init 从 0xc2400000 开始，填充 1,487,616 B；合计 2,596,600 B。
  - GCC：两处填充分别为 1,066,212 B 和 2,096,408 B（展开表只比 32 MiB 边界多出 744 B，因此多占了一整段），合计 3,162,620 B。
  - 去掉 init 段后的映像跨度：LLVM 38,153,360 B，GCC 36,046,288 B，差 2,107,072 B，不是 06 的 2,669,604 B。启动日志中的 “kernel code 20480K”（恰好 20 MiB）也印证了 .text 之后存在对齐。
- **建议修改**：
  - 1.2 的“内核静态”一行改为同时报告两个口径：段字节之和，以及“映像跨度 = `_end − _stext − (__init_end − __init_begin)`”。只有后者算作低端内存节省。
  - K2 的每个候选都要说明它让哪一段跨过了哪个 2 MiB 边界。
  - 2.1 删除“每一字节节省都是低端内存节省”。
- **最小验证实验**：不需要上板。对每个变体读取 System.map 中 `_stext`、`_etext`、`__init_begin`、`__init_end`、`_end` 五个符号；再用 `/sys/kernel/debug/memblock/reserved`（平台配置 ARCH_KEEP_MEMBLOCK=y、DEBUG_FS=y）核对一次保留范围。

**A2 | A | 重要 | 3.2（缺项）、v6 K2**

- **意见**：DEBUG_ALIGN_RODATA 是一个独立的配置裁剪候选。关闭后，.text 之后的 2 MiB 对齐会消失（`__start_rodata_section_aligned` 的处理见 vmlinux.lds.S:161-167）。按 A1 的地址估算，LLVM 和 GCC 都能省约 1.06–1.11 MB（估算：当前填充量）。代价是只读数据与代码之间不再按段拆分属性（安全加固减弱）。在两种编译器下方向相同，但数值都要以各自的映像跨度为准。
- **证据**：同 A1。
- **建议修改**：在 3.2 表中增加一行，标注为“安全取舍”，由产品决定。
- **最小验证实验**：只做配置解析和构建（不上板），比较两种编译器下的映像跨度；上板后用只读的 `/sys/kernel/debug/kernel_page_tables` 确认只读区的属性。

**A3 | A | 重要 | 2.3 表中“SWIOTLB”行；3.3.4；1.4 表中“跨区保护、vmalloc 区、SWIOTLB…”行**

- **意见**：v5 认为启动参数 `swiotlb=8192` 会在低端内存中建立 16 MiB 的池。但 ARM LPAE 只在 `max_pfn > arm_dma_pfn_limit` 时才申请 SWIOTLB，否则直接返回，`swiotlb=` 只决定池的大小。任务 28 r3 的开机日志中有 percpu、各类哈希表等早期内存行，却没有 SWIOTLB 申请成功时会打印的 “software IO TLB: mapped …” 行（推测：池没有分配）。
  - 由此可以推出：arm_dma_limit 不低于 RAM 上限，也就是实际匹配的是没有设置 dma_zone_size 的机器描述。这与 2.3 的第二种解释一致，而且日志中的 `Zone ranges: DMA [0-0x2fffffff], Normal empty` 也一致。
  - 如果这个推测成立，3.3.4 的“缩池省约 8 MiB”就不存在，2.3 表中的 SWIOTLB 一行也要删除。
- **证据**：
  - 已确认：`arch/arm/mm/init.c:274-275`；`kernel/dma/swiotlb.c:355-365`；
  - 日志：任务 28 r3 的本地开机日志，第 15–18 行为 Zone ranges，第 26 行为 percpu，全文没有 “IO TLB”。
- **建议修改**：
  - 2.3 中 SWIOTLB 一行改为“启动参数指定了 8192 个槽，但开机日志中没有建池记录，推测未分配，阶段 0a 用 debugfs 核实”；
  - 3.3.4 改为“先确认池是否存在；不存在时删除本项”；
  - 2.3 中“原因待确认”一句加入这条旁证。
- **最小验证实验**：只读，不需要 root 以外的权限：`dmesg | grep -i 'IO TLB'`；`ls /sys/kernel/debug/swiotlb/`；`cat /proc/cpuinfo` 的 Hardware 行。

**A4 | A | 重要 | 4.7 中 M1 的“启动参数 `cma=`”**

- **意见**：
  - 启动参数 `cma=` 会让内核跳过设备树中的 linux,cma 节点，设备树规定的 0–768 MiB 分配范围随之失效；而通用 CMA 预留代码没有固定基址时，会优先在 HighMem 中分配。所以在 M1 档位下，CMA 可能被放到 768 MiB 以上，显示和解码可能出问题（推测：下游设定 768 MiB 上限的原因无法核实）。
  - 另外，M1 改变 total_mem 后，reserved 的构成也会变化：memmap 随 RAM 线性缩小，initrd 大小不变（A5）。所以 M0 上的 K1 账本不能按比例缩放到 M1。
- **证据（已确认）**：`kernel/dma/contiguous.c:463-464`；`mm/cma.c:339-345`；`arch/arm/boot/dts/broadcom/bcm2711-rpi-ds.dtsi:82`。
- **建议修改**：
  - 4.7 改为只通过设备树覆盖层修改 CMA 大小，标定时断言 CMA 池的起始地址加大小不超过 0x30000000；
  - K1 账本在 M0、M1 上分别采集，不做换算。
- **最小验证实验**：在 M1 候选设置下，读取开机日志中的 “Reserved memory: created CMA memory pool at …” 行和 `/proc/zoneinfo`，并做一次显示加硬件解码的冒烟测试。

**A5 | A、C | 重要 | 1.2“启动日志 `Memory:` 行”；4.1；30 中的 K-A 定义**

- **意见**：
  - `Memory:` 行在 mem_init 时打印，此时 initrd 和 init 段都还没有释放。本板开机日志中先后出现 “Freeing initrd memory: 14336K” 和 “Freeing unused kernel image (initmem) memory: 2048K”，所以该行的 reserved（90,852K）中包含约 16 MiB 随后会归还的内存。
  - 30 已经指出 K-A 会重复计入静态映像；此外，它还把这部分暂时保留的内存当成了稳态。
- **证据**：
  - 已确认：`mm/mm_init.c:2584-2626`（mem_init_print_info 的计算方式）；
  - 日志：任务 28 r3 开机日志第 141 行（initrd）和第 381 行（initmem）。
- **建议修改**：K1 中把“memblock reserved（稳态）”定义为开机完成后读取 `/sys/kernel/debug/memblock/reserved` 的结果，再减去已释放的部分；`Memory:` 行只作开机瞬时参考。
- **最小验证实验**：开机后读取一次 memblock/reserved 并逐段归类（内核映像、memmap、设备树、页表、percpu、哈希表、CMA 位图），同时对比开机后 MemTotal 的变化。

**A6 | A | 重要 | 3.2“追踪设施与 -pg 插桩 约 0.90 MB”；06 第 5.3 节**

- **意见**：这一数字只是静态对象。开启动态 ftrace 后，开机时还要为每个插桩点分配记录：本板开机日志为 “ftrace: allocating 56017 entries in 165 pages”，即 675,840 B，常驻在低端内存中。06 第 74 行已说明“运行期间另有 ftrace 动态管理对象，本任务未测”。所以关闭 FUNCTION_TRACER 的总收益应该是静态 0.90 MB、运行时 0.66 MB、Clang 下的帧指针和展开表约 0.73 MB（3.1.1），再加上 A1 的对齐取整效应。
- **证据**：已确认：任务 28 r3 开机日志中两条 ftrace 行；`kernel/trace/ftrace.c` 中 ftrace_allocate_pages 的逻辑（按插桩点数分配整页）。
- **建议修改**：在 3.2 表中“追踪设施”一行的估算里注明“另有运行时约 0.66 MB（本板实测）”。
- **最小验证实验**：不需要上板，比较两种构建的开机日志 ftrace 行即可。

**A7 | A、D | 重要 | 3.1.1 编译器补丁示意与内核探测**

- **意见**：v6 要做 Thumb-2 内核。Thumb-2 构建时 arch/arm/Makefile 加 `-mthumb`，Clang 驱动据此把有效三元组的架构改为 thumb；v5 补丁的条件 `Triple.getArch() == llvm::Triple::arm` 因此不成立，`-pg` 与 `-fomit-frame-pointer` 一起出现时仍然报错。内核侧的探测条件也写了“THUMB2_KERNEL=n”。所以按 v5 的写法，Thumb-2 内核得不到帧指针方面的收益，而 Clang 在 Thumb 下会用 r7 作帧指针，占用的是 8 个低寄存器之一，代价可能比 ARM 模式更大（推测）。
- **证据（已确认）**：
  - `arch/arm/Makefile:141-143`；
  - LLVM 22.1.8 `clang/lib/Driver/ToolChains/Clang.cpp:4835`（`Triple` 是有效三元组）；
  - `clang/lib/Driver/ToolChains/Arch/ARM.cpp:263-330`（有 `-mthumb` 时设置 thumb 架构名，见 313-316）；
  - `clang/lib/Basic/Targets/ARM.cpp:326-330`（MCountName 对 arm 和 thumb 相同）。
- **建议修改**：补丁条件改为 `(Triple.isARM() || Triple.isThumb())`，并保留 `-meabi gnu` 的限制；内核探测去掉“THUMB2_KERNEL=n”，改为 Thumb 和 ARM 两种构建分别做验收。3.1.1 的验证中增加“Thumb-2 内核加 function_graph 加 EHABI 回溯”一项。
- **最小验证实验**：用 `clang --target=arm-linux-gnueabi -mthumb -march=armv7-a -meabi gnu -pg -fomit-frame-pointer -### -c x.c` 验证驱动（修改前应报错，修改后不报错并生成 `-mframe-pointer=none`）；对一个对象文件反汇编，确认没有 `mov r7, sp` 一类的帧建立指令。

**A8 | A | 一般 | 3.1.2 探测补丁在 Thumb-2 下**

- **意见**：探测命令没有带 `-mthumb`，而实际构建带。在 ARMv7 Thumb-2 下 `-mtp=cp15` 应该同样可用（推测），但最好分开探测。
- **证据（已确认）**：`arch/arm/Makefile:141-143`；`arch/arm/Kconfig:1376-1377`。
- **建议修改**：在 3.1.2 的 diff 中增加一条只在 THUMB2_KERNEL 下生效的 default，探测参数带 `-mthumb`，放在 CPU_32v7 那一条之前。
- **最小验证实验**：用平台 Clang 对两组参数各执行一次 cc-option 探测。

**A9 | A | 重要 | 3.10.1、3.13：被冻结的进程与 SIGKILL**

- **意见**：被 cgroup v1 冻结的进程处于 TASK_FROZEN，收到 SIGKILL 后不会退出，直到被解冻；只有内核 OOM 会主动解冻它选中的进程。resourced 已有冻结器的包装层（29 第 2 节）。如果 3.13 冻结了后台进程，3.10 又要杀它，内存要等解冻后才会释放。process_mrelease 可以先回收它的私有页（因为 SIGKILL 已经设置了组退出标志），但它持有的文件描述符和 GPU 缓冲仍然要等退出。29 没有涉及这一点。
- **证据（已确认）**：`kernel/freezer.c:62-95`（只在不再冻结时退出循环）；`kernel/signal.c:759-771`；`mm/oom_kill.c:781`（OOM 会解冻受害者）。
- **建议修改**：3.10.1 的杀进程流程固定为“发 SIGKILL → process_mrelease → 若被冻结则解冻”；3.13 的风险中写明这一交互。
- **最小验证实验**：在测试 cgroup 中冻结一个进程，发 SIGKILL，确认它不退出；解冻后确认退出（可以在本地 ARM 虚拟机或开发板上进行）。

**A10 | A | 重要 | 3.14 路径 A 的替代方案**

- **意见**：29 已经推翻了软限制路径；v5 和 PM 修订清单中的 R5 都没有给出可用的替代。不依赖 memcg 的最小替代是：对后台进程的匿名区域调用 `process_madvise(MADV_COLD)`。它会调用 `folio_deactivate()`，而这个函数在 MGLRU 启用时，对非 active 的页同样生效。目标机型是否有 memcg，见内部材料第 3 节。
- **证据（已确认）**：`mm/madvise.c:422,543`；`mm/swap.c:703-710`；`mm/madvise.c:1222-1232`（远程调用允许的值）。
- **建议修改**：路径 A 改为“resourced 在应用转入后台时，对其匿名私有区调用 `MADV_COLD`”；在 MGLRU 下实际移到哪一代，通过 `/sys/kernel/debug/lru_gen` 的代际计数核对（推测：移到较老的一代）。
- **最小验证实验**：对一个后台测试进程执行 MADV_COLD，制造一次全局内存压力，比较该进程与对照进程被换出的页数。

**A11 | A | 一般 | 3.11 写回的后备设备与 3.4 重压缩的互斥**

- **意见**：
  - 同一个 zram 设备上，写回和重压缩共用 `pp_in_progress`，同一时刻只能执行一种（1.5 #10 和 3.11 都没有写）；
  - 后备设备如果是挂在 F2FS 文件上的 loop 设备，不开 direct I/O 时，写出去的数据会同时留在该文件的页缓存中，抵消内存收益（推测：loop 的标准行为）。
- **证据（已确认）**：`drivers/block/zram/zram_drv.c:649,1923`。
- **建议修改**：3.11 第 1 步中写明 loop 必须开 direct I/O，并核对 `/sys/block/loopN/loop/dio`；写回与重压缩由同一个调度器排期。
- **最小验证实验**：写回 1,000 页后，比较 Cached 的增量与 `bd_stat` 中的写回页数。

**A12 | A | 一般 | 3.12 预换入的页在 MGLRU 中的位置**

- **意见**：通过 `MADV_WILLNEED` 读回的匿名页处在 swap cache 中、尚未映射，MGLRU 会把它们放进最老或次老的一代。内存紧张时它们会先被回收，可能在 Home 用到之前又被换出。
- **证据（已确认）**：`include/linux/mm_inline.h:248-254`；`mm/swap_state.c:528-531`。
- **建议修改**：3.12 分小批跟进 Home 的恢复进度；“预读后、使用前又被回收的页数”作为必报指标。
- **最小验证实验**：预读完成后，读取一次 pagemap，统计仍然处于换出状态的页。

### C 类：计量口径

**C1 | C | 重要 | 1.2 口径说明；PM 修订清单 R11、R12**

- **意见**：“只改变水位或保留量的参数、只改变地址空间边界的参数，不计为内存节省”这一原则正确，但要补齐例外和反向情形：
  1. **能真正改变 memblock 保留量的启动参数，属于真实节省，应当计入**：例如 `cma=`（CMA 大小）、`swiotlb=`（在池确实建立的前提下，见 A3）、initrd 的大小（开机后会释放，只计入开机峰值）、`dhash_entries=`/`ihash_entries=`（本板的哈希表合计约 0.6 MB）、`log_buf_len=`、crashkernel。它们会改变 MemTotal。
  2. **lowmem_reserve、min_free_kbytes、watermark_scale_factor、watermark_boost**：不占用物理页，但会改变 totalreserve_pages 和低水位，从而改变 MemAvailable。如果查杀策略由 MemAvailable 驱动（29 第 1、5 节），这些参数会通过改变查杀时机改变真实的内存行为（存活数、查杀次数），并且可能把低端内存让给本可以用 HighMem 的分配，导致内核分配失败。它们应该用“容量和稳定性”指标验收，不计为节省，也不能计为回退。
  3. **vmalloc= 和 VMSPLIT**：在 FLATMEM 下，memmap 覆盖的是 RAM 本身，与边界无关，所以不产生节省；但它们改变低端内存容量和 kmap 开销，属于容量和性能类。
- **证据（已确认）**：`mm/show_mem.c:32-72`（si_mem_available 的计算）；`mm/mm_init.c:1604-1626`（memmap 按节点范围分配）。
- **建议修改**：在 1.2 的口径说明中，把参数分成三类写明：保留量类（计入）、水位类（只按容量和稳定性验收）、边界类（只按容量和性能验收）。
- **最小验证实验**：不需要上板，在参数表中逐项归类。

**C2 | C | 重要 | 1.2 中各处派生口径；30 的 K-C 和 Used**

- **意见**：MemTotal−MemAvailable 派生口径会在以下情况下误判：
  - **看不到节省**：内核静态映像或 memblock 保留量减少时，MemTotal 和 MemAvailable 同时增加，差值不变，节省不可见（与 v5 对 LowTotal−LowFree 的批评是同一个问题）。
  - **误计为节省**：提高或降低 totalreserve_pages（C1 第 2 类）；页缓存在“低水位上限”附近变化，因为 MemAvailable 只计入一半页缓存，并以低水位为上限。
  - **误计为回退**：每 CPU 空闲页链表上的页不计入 NR_FREE_PAGES（只在页进出伙伴系统时计数），所以改变 pcp 的 batch/high 或 CPU 数，会表现为“已用”增加；CMA 中空闲的页计入 MemFree 和 MemAvailable，但不可移动分配用不上，所以改变 CMA 大小会让 MemAvailable 产生名义上的变化。
  - K-C 还会把未映射的 swap cache 页、未进入文件 LRU 的不可回收文件页算成“内核”。
- **证据（已确认）**：`mm/show_mem.c:47-67`；`mm/page_alloc.c:683-691`（`account_freepages()` 只在伙伴链表上计数）。
- **建议修改**：K1 的主口径用“分类直接计数”（slab、页表、内核栈、vmalloc、percpu、模块、zram、驱动持有页），MemTotal−MemAvailable 只作辅助；报告时同时给出 pcp 页数（`/proc/zoneinfo` 中 pagesets 的 count 之和）。
- **最小验证实验**：在同一快照中读取 zoneinfo 各 CPU 的 count 之和，与 K-C 的残差对照。

### D 类：Thumb-2 内核（6.12 armv7l + Clang 22）

**D1 | D | 一般 | v6 K2（Thumb-2）**

- **已确认的事实**：
  1. **配置可选**：THUMB2_KERNEL 依赖 CPU_V7 且不含 V6 和 V6K，并会 select ARM_UNWIND（`arch/arm/Kconfig:1137-1145`）；30 已经用 olddefconfig 确认可以选上，同时 OPTPROBES 和 UNWINDER_FRAME_POINTER 不再可用（`arch/arm/Kconfig:125`；`arch/arm/Kconfig.debug:57-61`）。
  2. **模块 PLT 支持 Thumb 重定位**：`arch/arm/kernel/module-plts.c:17,124-127,169-170` 和 `arch/arm/kernel/module.c:271-272,319-322` 都处理 R_ARM_THM_CALL 和 R_ARM_THM_JUMP24，并在超出范围时改用 PLT。
  3. **动态 ftrace**：Thumb-2 下的 NOP 是 `add.w sp, sp, #4`，替换时按 Thumb 指令编码（`arch/arm/kernel/ftrace.c:39-40,103-104`）；function_graph 在 UNWINDER_ARM 下走 EHABI，与 ARM 模式相同。
  4. **编译参数**：Thumb-2 构建时加 `-mthumb`，以及 `-Wa,-mimplicit-it=always`（`arch/arm/Makefile:141-143`）。
  5. **ARM 模式编译的模块不能加载到 Thumb-2 内核上**：加载器遇到 R_ARM_CALL 或 R_ARM_JUMP24 的目标是 Thumb 符号时，直接报 “unsupported interworking call (ARM -> Thumb)” 并返回 -ENOEXEC（`arch/arm/kernel/module.c:128-134`）。所以树外模块和第三方以二进制形式提供的模块，都必须用 Thumb-2 重新编译；只能拿到二进制的模块，会直接阻断 Thumb-2 方案。
- **推测，需要构建验证**：
  1. **跳转范围**：Thumb-2 的 BL 范围是 ±16 MB，ARM 模式是 ±32 MB。LLVM ARM 模式的 .text 为 19.87 MB，按 Thumb-2 缩小 20%–30% 估算为 13.9–15.9 MB，接近 16 MB；超出时 LLD 会插入范围扩展 thunk，增加体积和间接跳转。
  2. **集成汇编器**：Clang 集成汇编器对 `-mimplicit-it=always` 的支持，以及内核汇编中 `ARM()`、`THUMB()`、`W()` 宏的处理，需要构建验证（30 统计了 50 个相关文件作为审查范围）。
  3. **性能**：Thumb-2 的代码密度更高，但 IT 块和 32 位编码会带来一些开销。公开的厂商资料一般称性能与 ARM 模式接近，本平台没有数据，只能实测。
  4. 帧指针问题见 A7；栈保护问题见 A8。
- **建议修改**：3.1 新增一节“Thumb-2 内核”，分两步：先做构建（体积、thunk 数量、链接 map），再上板验证（开机、ftrace 和 function_graph、oops 回溯、kprobe、模块加载卸载，以及性能微基准和 1.3 规定的场景）。体积按 A1 的映像跨度计算。
- **最小验证实验**：构建 Thumb-2 和 ARM 两个变体，统计链接 map 中的 thunk 数量和映像跨度，用 `readelf -u` 检查展开表的覆盖范围。

### E 类：统计与测量

**E1 | E | 重要 | 1.3、4.8、第 5 节**

- **意见**：板子时间不现实，需要分层。以 v5 1.3 自己的公式估算：每个终点检出力 97.8%（k=10）、变异系数 3%、δ=2% 时，每组约 27·(3/2)² ≈ 60 轮；每轮重启加 600 秒静置再加场景，约 20 分钟；两组共约 40 小时。也就是一个变体占用约两天的板子时间（估算）。第 5 节列出的变体有几十个，单板排不下。
- **建议修改**：
  1. **体积类结论不需要统计**：映像跨度和 memblock 保留量是确定值，按 A1 的方法静态得出即可，不占用板子；
  2. 只有通过静态筛选、而且可能影响性能的变体，才进入板上统计；
  3. 每周的板上变体数量预先登记；
  4. 布局噪声的 A/A 每种编译器只做一次，测出噪声幅度后复用，不对每个变体重做。
- **最小验证实验**：先用 10 轮 A/A 测出各终点的变异系数，再据此给出板子时间预算表。

**E2 | E | 一般 | 4.7、4.9**

- **意见**：
  - 改变 total_mem 会同时改变 memmap、页缓存规模和水位（min_free_kbytes 按低端内存重新计算），所以 M0 上测得的噪声不能用于 M1；
  - Idle 噪声主要来自图形（28：PSS 的极差很小，Shmem 和 V3D BO 的极差与 Used 相当）。体积类变体的“运行时内存”验收应该看 MemTotal 和 memblock 保留量，而不是 Idle 的 Used。
- **建议修改**：在 4.9 中写明，体积类变体以“MemTotal 增量 + 映像跨度”判定，Idle Used 只作为副作用检查。
- **最小验证实验**：两个只差一个体积改动的内核各开机 3 次，确认 MemTotal 的差值稳定、等于映像跨度之差（取整到页）。

### F 类：v5 原评审重点

**F1 | F | 一般 | 第 8 节第 3 项（3.10–3.15）**

- **意见**：29 已经覆盖了大部分问题；补充 A9（冻结与杀进程）、A10（3.14 的替代方案）、A11、A12。另外，4.8 把基线的 Home 被杀概率标定在 30%–70%，会让“返回 Home 的耗时”成为双峰分布（Home 被杀时冷启动，存活时热恢复）。这样改变存活率的方案，会通过改变两个峰的比例来“改善”耗时，与真正加快恢复的方案混在一起。应当按 Home 是否存活分层报告。
- **证据**：4.8 的标定规则与 1.2“同一存活应用集合”的要求相互矛盾。
- **建议修改**：4.8 的判定中，H2 按 Home 的状态分层；存活率作为 H1 的终点单独报告。
- **最小验证实验**：不需要额外实验，只修改分析脚本。

**F2 | F | 一般 | 第 8 节第 6 项（第 5 节顺序）**

- **意见**：PM 修订清单的 R14 正确，静态项应当先做。根据 A1，K2 的第一步应当是“映像跨度工具”，而不是体积矩阵本身，否则矩阵的结论会被 2 MiB 取整效应误导。
- **建议修改**：K2.0 之前增加 K2.−1：用 System.map 计算映像跨度和填充，把它作为体积矩阵的输出列。
- **最小验证实验**：对现有 f240c280 两个构建先算一遍，结果应与 A1 一致。

---

## 4. 对 v6 K1–K3 的补充项表

| 项 | 机制 | 量级估算方法 | GCC/LLVM 差异 | 风险 | 最小实验 | 停止条件 |
| --- | --- | --- | --- | --- | --- | --- |
| K1+ 映像对齐填充 | STRICT_KERNEL_RWX + DEBUG_ALIGN_RODATA + LPAE 2 MiB 段（A1） | 根据 System.map 中五个符号计算；f240 上 LLVM 2.60 MB、GCC 3.16 MB | 有差异，而且非单调：GCC 因为恰好越过边界，填充反而更大 | 无 | 对现有构建离线计算 | 不适用（这是口径，必须做） |
| K2+ 关闭 DEBUG_ALIGN_RODATA | 去掉 .text 之后的 2 MiB 对齐 | 当前 .text 之后的填充量，约 1.06–1.11 MB | 两种编译器都有，数值不同 | 只读数据的执行属性拆分减弱，需要安全评审 | 一次构建，比较映像跨度 | 产品安全要求必须保留时停止 |
| K1+ memblock 保留量的稳态拆分 | reserved 中含 memmap、initrd（开机后释放）、设备树、页表、percpu、哈希表（A5） | memmap ≈ 现有页数 × sizeof(struct page)；本板 1,012,736 页 × 32 B ≈ 31.6 MB（估算：struct page 取 32 B，需用 DWARF 或 debugfs 核实） | 无 | 无 | 开机后读取 `/sys/kernel/debug/memblock/reserved` | 不适用 |
| K3+ memmap 的结构性节省 | ARM 在 HAVE_ARCH_PFN_VALID 下会释放内存条之间空洞对应的 memmap，但设备树中位于内存条内部的 no-map 预留区仍然有 struct page | 统计内存条内部 no-map 区的大小 × 32 B / 4 KiB | 无 | 改用 SPARSEMEM 有风险；把预留区放在内存条之外依赖产品内存图 | 读取 memblock 的 memory 和 reserved 两张表，计算内存条内部 no-map 区的总量 | 内部 no-map 区小于 64 MiB（对应约 0.5 MB）时停止 |
| K3+ 动态 ftrace 记录 | 每个插桩点一条记录，开机时分配整页（A6） | 本板实测 165 页（约 0.66 MB） | 插桩点数不同（GCC 略多，06 第 242 行） | 关闭会失去函数追踪 | 读取两种构建开机日志中的 ftrace 行 | 产品必须保留函数追踪时，只作计量 |
| K3+ LATENCYTOP 的每线程开销 | task_struct 内嵌 32 条延迟记录；ARM32 上每条 12×4+4+4+4=60 B，合计约 1,924 B，位于低端 slab | 线程数 × 1,924 B（估算）；1,000 个线程约 1.9 MB | 无 | 失去 latencytop；同时可以去掉 KALLSYMS_ALL 的 select | 离线比较 `/sys/kernel/slab/task_struct/object_size`，或用 pahole 读两种配置下的结构大小 | 产品已经关闭时停止 |
| K3+ SCHEDSTATS 和 SCHED_DEBUG | task_struct 中的 sched_statistics（`include/linux/sched.h:499-538`），以及调度器调试设施 | 字段大小之和 × 线程数（估算每个任务约 0.3 KB） | 无 | 失去调度统计 | 同上 | 同上 |
| K3+ 模块的页取整 | STRICT_MODULE_RWX=y 时，模块的各个内存区分别按页分配 | 模块数 × 区数 × 平均半页；52 个模块约 0.3–0.5 MB（估算） | Thumb-2 下代码区变小，但取整损失不变 | 无 | 用 `/sys/module/*/sections` 的地址对照 `/proc/vmallocinfo` | 损失小于 0.2 MB 时停止 |
| K3+ 每 CPU 空闲页链表 | pcp 页不计入 MemFree（C2） | 读取 zoneinfo 中各 CPU pagesets 的 count | 无 | 调小 pcp 会增加 zone 锁竞争 | 只读采集 | 只作口径修正 |
| K3+ 内核哈希表 | 大小随低端内存自动确定，从 memblock 分配 | 开机日志各 “hash table entries” 行，本板合计约 0.6 MB | 无 | 调小会增加哈希冲突 | 读取开机日志 | 合计小于 1 MB 时只作计量 |
| K2+ 映像跨度的边界效应 | 体积改动只有跨过 2 MiB 边界才会节省 | 计算每个候选距离边界的余量 | 有差异 | 无 | 体积矩阵中增加“距边界余量”一列 | 不适用 |

GCC 和 LLVM 下结论可能相反的项：
- Clang 下 `-pg` 强制帧指针和展开表膨胀只存在于 LLVM；
- 映像对齐填充的大小取决于各段的长度，不随编译器单调变化（f240 上 GCC 的填充更大）；
- Thumb-2 下，Clang 和 GCC 的代码生成质量与 thunk 数量可能不同（推测）；
- 栈保护在 GCC 下按任务隔离，在 Clang 下需要 3.1.2 的修复才一致（30 第 5 节）。

---

## 5. PM 修订清单 R1–R14 中错误或不完整的条目

- **R5（3.14 路径 A）**：“改为关闭 MGLRU 的对照，或直接进入路径 B 的评估”不可取。关闭 MGLRU 会改变全部回收行为，不能作为对照组；路径 B 要改内核，成本高。应改为 A10 的 `MADV_COLD`。
- **R11、R12（保留量与边界参数）**：方向正确，但需要按 C1 区分三类参数，否则会把 `cma=`、initrd 这类真实的保留量变化也排除在“节省”之外。
- **R4（3.1 新增 Thumb-2 和 -Os）**：缺少 A7。3.1.1 的补丁在 Thumb-2 下不生效，必须一起修改。还要加上 A1 的映像跨度口径和 A2 的 DEBUG_ALIGN_RODATA，否则体积矩阵的结论不可靠。
- **R13（KSM 升为候选）**：可以，但前提要写明：`ksm_rmap_item` 和稳定树节点都占用低端 slab，净收益必须减去这部分；开机和起播期间暂停扫描。
- **清单中缺少的修订**：
  - A3：SWIOTLB 池可能不存在，3.3.4 要删除或改写；
  - A4：4.7 不能用 `cma=`；
  - A5：K1 的 reserved 要用稳态值；
  - A9：冻结与杀进程的交互；
  - F1：H2 按 Home 是否存活分层。
- 其余条目（R1、R2、R6–R10、R14）同意。

---

## 6. 不确定、需要上板或需要产品资料才能回答的问题

1. SWIOTLB 池是否真的没有分配（A3）：需要读取 debugfs 和 dmesg，只读即可。
2. struct page 在本配置下的实际大小，以及 memblock/reserved 的稳态构成（K1）：需要 DWARF 或上板读取 debugfs。
3. Thumb-2 构建能否通过、thunk 数量、Clang 集成汇编器对内核汇编的兼容性（D1）：需要构建。另外需要产品资料：是否存在只以二进制形式提供、无法重新编译的模块（D1 第 5 点）。
4. Thumb-2 和 -Os 的性能代价：需要上板做基准和场景测试。
5. 产品内核是否开启 STRICT_KERNEL_RWX、DEBUG_ALIGN_RODATA、LPAE，以及它的 SECTION_SHIFT（决定 A1 在产品上的取整粒度）：需要产品配置。
6. 产品的 RAM 内存条和 no-map 预留区布局（决定 memmap 结构性节省的上限）：需要产品资料。
7. 产品的线程数（决定 LATENCYTOP 和 SCHEDSTATS 运行时开销的量级）：需要产品板只读数据。
8. 产品的查杀策略是否由 MemAvailable 驱动（决定 C1 第 2 类参数的行为影响）：需要产品资料。
9. 产品是否启用 memory cgroup（决定 3.14、3.15 的可用路径）：需要产品资料。
