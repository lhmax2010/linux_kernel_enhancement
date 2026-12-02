脱敏说明：原文SHA-256 c1a9c71877d4653be5f2f940484e1861484251ee3177c7eb4f720701ed2df90a；原文第11,127行已移除，其他正文保持原样。
# 设计文档 v5 评审意见（RP-v5-r1，2026-12-02）

评审人：kimi。被评审对象：`docs/10_design_v5.md`，固定提交 `76214f3f4758650aa235b07fe8fe543ed1c7937f`。只读评审；未构建、未连接开发板、未修改任何文件（本文件除外）。行号未注明出处的，指内核树 `0fac5de6`（6.12.80）；"实测"指本次在源码/配置中直接核实；"推测"明确标注；"无法核实"表示拿不到证据，不代表原文有错。29 已确认的 6 条修订（其"评审需要修订的 v5 判断"一节）不重复，仅在与它冲突或需要加深时提及。按要求未阅读 `docs/reviews/` 下 v5 相关评审文件。

## 1. 摘要：最重要的 5 条意见

1. **【重要｜A】** v5 3.10.2 的"共享页会被跳过"不成立：6.12 的 MADV_PAGEOUT 只在 PMD 大 folio 路径检查共享（mm/madvise.c），普通页路径既不跳过共享页也不区分冷热，选区间策略和 refault 指标必须改写。
2. **【重要｜A】** v5 3.11 写回实验用"loop 挂 /opt/usr 文件"会把写回数据放进页缓存（loop 默认缓冲 I/O，drivers/block/loop.c 实测），抵消写回的内存收益；必须用 direct-io loop 或独立分区。
3. **【重要｜A】** 6.12 的 recompress 没有 page_index 模式（只有 writeback 有，zram_drv.c:602/631–635 实测），Home 的冷页会被 zstd 二次压缩，"写回范围排除 Home"的保护逻辑在重压缩路径上落空，v5 未写明这一限制。
4. **【重要｜B/D】** K2 的 Thumb-2 条目可行但有三处平台事实要先写进设计：当前 LLVM .text 19.87MB 已超过 Thumb-2 BL 的 ±16MB 范围（需要链接器 veneer）；Thumb-2 下失去 HAVE_OPTPROBES（kprobe 变慢，直接影响 4.3 的测量设施）；3.1.1/3.1.2 的帧指针与栈保护结论全部是 ARM 模式的，Thumb 下必须重测。
[本行含内部信息，已移除；原文保存在内部目录]

## 2. 已读材料清单

| 材料 | 是否读完 |
| --- | --- |
| `docs/10_design_v5.md` | 全文（1,765 行） |
| `docs/29_readonly_inventory.md` | 全文 |
| `docs/RULES.md` | 前 80 行（含全部常规授权与历史裁决要点；其余为历史条目，未逐行读） |
| `docs/STATUS.md` | 前 50 行（任务 31 → 任务 17 区间） |
| `docs/06_static_footprint.md` | 全文（此前评审周期已读，本次复核其 §2、§5 引用） |
| `docs/07_llvm_text_growth.md` | 全文（同上前周期已读，复核 §4、§6） |
| `docs/27b_board_check.md` | 全文（145 行） |
| `docs/28_sr_board_idle.md` | 全文（166 行） |
| `docs/30_kernel_memory_ledger.md` | 全文 |
| `docs/pm/sessions/20261202T0743Z_takeover.md`（公开脱敏版） | 全文 |
| `docs/03_baseline_build.md`、`04`、`05`、`08`、`09` 及 evidence/task5/5b/5c | 前评审周期已读，本次用于交叉核对引用 |
| PM 内部材料附录所列四份内部材料 | 全文（内部内容只写入内部评审文件，见附录要求） |

未读：docs/01、02、11–26 正文；evidence/task30 的机器 JSON 明细（只读了 30 正文的引用汇总）；`docs/reviews/` 全部文件（按要求）。

## 3. 意见表

### A 类：技术正确性（29 的 6 条之外的新问题）

| 编号 | 类别 | 严重度 | v5 位置 | 意见 | 证据 | 建议修改 | 最小验证实验 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A-1 | A | 重要 | 3.10.2"实现方式" | "地址区间由 maps 选取（匿名私有区）；共享页会被跳过"不成立。`folio_likely_mapped_shared()` 只在 PMD 大 folio 路径（约 :383）和 large folio 批处理路径（约 :482）检查；普通 4KiB 页路径无共享检查。launchpad 派生进程间 COW 共享的匿名页会被一并换出、由共享方 refault。且范围内不做冷热筛选（young/referenced 清除只在 `!pageout` 的 COLD 路径，约 :519），只有回收路径 `shrink_folio_list()` 的引用检查兜底（其对 MGLRU folio 的行为未逐行核实，推测能拦部分热页）。 | mm/madvise.c `madvise_cold_or_pageout_pte_range()`（实测） | 原文改为："……共享页不会被跳过（普通页路径无共享检查），范围内也不区分冷热；区间选择优先目标进程独占的 VMA，共享页 refault 计入副作用指标。需要按冷热度选页时，先启用 IDLE_PAGE_TRACKING（当前 =n）读 page_idle 辅助选区间，作为单独变量评估。" | 两个 fork 共享匿名页的进程，对其一发 MADV_PAGEOUT，观察另一个 majflt；确认共享页确实被换出 |
| A-2 | A | 重要 | 3.11 第 1 步 | "后备设备用 /opt/usr 上的独立文件挂 loop"未指明 I/O 模式。loop 默认是缓冲 I/O：zram 写回的数据会作为脏页进入 F2FS 页缓存，在写回期间反而增加物理占用，并且给脏页写回路径叠加一次上层 I/O；直接违背写回的内存目的。 | drivers/block/loop.c:169、207–217（实测：LO_FLAGS_DIRECT_IO 可选，默认非 direct） | 后备设备改为：独立分区/空闲块设备优先；文件 loop 必须 `losetup --direct-io`；3.11 测量项增加"写回期间的页缓存增量与脏页回收"。 | 同一负载下 direct-io loop 与 buffered loop 各跑一次写回，比较写回期间 MemAvailable、Dirty、Writeback 曲线 |
| A-3 | A | 重要 | 3.4.2/3.4.4 与 3.11 的联动 | "写回范围排除 Home"是对的（writeback 有 `page_index=`，zram_drv.c:602、631–635），但同一逻辑也适用于重压缩：6.12 的 `recompress_store`（zram_drv.c:1842）只有 type/algo/priority/threshold/max_pages，没有按槽模式；Home 的冷页会被 zstd 二次压缩，返回 Home 时读回的是解压更慢的页。上游重构系列是否引入按槽重压缩，无法核实。 | zram_drv.c:602、1842（实测） | 3.4.4 末尾加"与 Home 保护的关系"段：写明 6.12 无法排除 Home 的槽，缓解手段=接受并把"长时间后台后返回 Home 耗时"列为重压缩方案的预登记终点（3.4.5 已有场景，需显式登记）；不可接受时退回 lzo-rle 重压缩或限制预算内页数。 | 3.4.5 场景中显式登记"后台停留 10/30/60 分钟后返回 Home 的耗时与主缺页"为重压缩方案终点 |
| A-4 | A | 一般 | 3.12"学习" | 训练清单没有地址规范化。Home 每次 exec 的映射地址因 ASLR 不同，pagemap 绝对地址不能跨轮次对齐。 | 机制常识（推测随机化强度未单独验证） | 学习一条末尾加："清单以 VMA（映射路径＋VMA 内页范围）记录，不按绝对地址；执行轮按当前 maps 重新定位同名 VMA 换算。无路径 VMA 以相对序号和大小特征匹配，失败时降级为整堆预换入或放弃本轮。" | 同一清单跨两次 Home 冷启动的命中率 |
| A-5 | A | 一般 | 3.10.1 方案第 2 条 | 29 已改正权限问题；补充一条时序事实：当前 resourced 先发 SIGTERM、重复处理时才 SIGKILL（29 §1），而 process_mrelease 要求目标已进入退出状态（task_will_free_mem，mm/oom_kill.c:847–918）；SIGTERM 处理路径（含用户态信号处理器）会拉长"发信号→可回收"的时序，设计要把 SIGTERM 阶段纳入竞态处理。 | mm/oom_kill.c（实测）、29 §1 | 3.10.1 竞态说明加："SIGTERM→SIGKILL 升级序列中，mrelease 只在确认 task_will_free_mem 后调用；-ESRCH 重试；不把 SIGKILL 发出当作目标已进入退出状态。" | 对一个带 SIGTERM 处理器的测试进程走完整序列，记录各阶段耗时与返回码 |
| A-6 | A | 一般 | 3.5.3 | 上游实际是 3 补丁系列（[PATCH v4 0/3]，2026-07-20）：1/3 把 `folio_referenced()` 转换为 `vma_flags_t`，3/3 依赖该接口；本树全树无 `vma_flags_t`（include/linux、mm 检索无匹配，实测），"改用 vm_flags"方向正确，但要把 vm_flags 沿 `walk_update_folio()→folio_update_gen()/lru_gen_set_refs()` 透传并处理 `folio_check_references()` 签名，略大于"只改一处"。上游最终提交 0ee06ee38aed（7.3）已由 29 §10 确认。 | LKML 在线核对 v4 3/3 全文；本树 grep（实测）；29 §10 | 方案第一条后加："上游为 3 补丁系列，1/3 是 vma_flags_t 转换（本树无该类型）；回移植按 3/3 的逻辑等价物用 vm_flags 透传改写，补丁说明写明接口差异。" | 修改后播放期间 workingset_refault_file 的下降幅度（文档已有，保留） |
| A-7 | A | 一般 | 1.2 低端分配失败计数 | mm_page_alloc tracepoint 在 memcg 计费失败回滚后也会以 NULL 页触发（mm/page_alloc.c:4876–4884），会被误计为分配失败。概率极低，但过滤规则应写明排除（或用 order/gfp 区分）。 | mm/page_alloc.c（实测）、include/trace/events/kmem.h（实测，失败 pfn=-1UL） | 1.2 计数方法末尾加："memcg 计费失败回滚的 NULL 触发单独标记，不计入判定类分配失败。" | 构造 memcg 超限分配，确认该事件形态 |
| A-8 | A | 一般 | 3.4.1 配置 diff | diff 中 `ZRAM_MEMORY_TRACKING` 在本树存在（drivers/block/zram/Kconfig:129，select ACTIME，实测），两行都有效——无误，仅确认。（写在此避免后续评审误以为该符号不存在。） | Kconfig（实测） | 无需修改 | — |
| A-9 | A | 一般 | 3.3.1 | "kswapd 判断时用不含 CMA 的空闲量并加 lowmem_reserve（mm/vmscan.c:6695–6706）"——机制核对通过：真正做判断的是 `__zone_watermark_ok()` 与 `__zone_watermark_unusable_free()`（mm/page_alloc.c:3198、3210–3254），对非 CMA 分配扣除 NR_FREE_CMA_PAGES；lowmem_reserve 名义值公式（:6090–6112）=其上区 managed 页和/ratio，DMA 档=816,128/256≈3,188 页≈12.4 MiB，与 2.3 的 12.5 MiB 一致。行号引用可换到 page_alloc.c 更精确的位置。 | mm/page_alloc.c、mm/vmscan.c（实测） | 3.3.1 的依据行改为引用 mm/page_alloc.c:3198、3210–3254、6090–6112 | — |

### B 类：K1–K3 主线重排

K1–K3 的分类本身完整、层级合理（账本→静态→运行时），30 的 v0 账本已经把 K-A/K-B/K-C 三定义与重叠规则落地，建议直接作为 v6 的计量基础。遗漏项见第 4 节补充项表。对"哪些项在 GCC 与 LLVM 下结论可能相反"的回答（对应 PM 的 GCC/LLVM 双维要求）：

| 项 | GCC | LLVM | 依据 |
| --- | --- | --- | --- |
| -pg 强制帧指针 + unwind 表膨胀 | 不存在（fp 指令仅 1,741 处） | +0.23MB（fp）+0.5MB（unwind_tab），3.1.1 | 07（实测） |
| rt2800lib/r8152 内联膨胀 | — | 两对象 +0.38MB | 07（实测） |
| 栈保护 per-task | 正常（TLS guard） | 探测失败退回全局 guard（3.1.2，未修复） | 03、07（实测） |
| BTF、KALLSYMS_ALL、配置裁剪、DCE、TRIM_UNUSED_KSYMS、Thumb-2、-Os | 方向一致 | 方向一致（幅度可能不同） | 06、30（实测/解析） |
| 其余 .text 差（约 69% 未归因部分） | — | +1.43MB 归因未完成 | 07 §"可量化范围与归因限制"（实测：前三类互斥记账占 30.35%，其余未分离） |

K2.0（解释 RPi4 与产品方向相反）的候选因子排序建议：先排除两个口径因子——①产品侧"kernel code"（启动日志 Memory 行）与 RPi4 的 .text 不是同一口径；②产品是否启用 FUNCTION_TRACER（若关，LLVM 的 fp+unwind 劣势直接消失）。两者都只用配置和日志就能排除，先于任何消融构建。

### C 类：计量口径

原则本身正确：reserve/边界参数不释放任何物理页。但有四个例外必须写明，否则按 v6 的 K 主线会出现两类相反方向的误判：

| 编号 | 严重度 | 内容 |
| --- | --- | --- |
| C-1 | 重要 | **例外一：目标口径若是 MemAvailable 派生，这类参数确实会移动该指标。** lowmem_reserve 只改 totalreserve_pages，min_free_kbytes 只改水位，两者都直接改变 MemAvailable 而物理占用不变（mm/mm_init.c:2617–2626、mm/page_alloc.c:6046–6067，实测）。所以"不计为节省"的正确表述是"不计为物理节省；只有当目标指标不是 MemAvailable 派生时才不计为指标收益"。在产品目标公式（内部材料 Q1）拿到之前，这类条目不应记任何 MB 收益，验收指标只能是非 CMA 低端低谷与分配失败计数。 |
| C-2 | 重要 | **例外二：vmalloc=、VMSPLIT 移动边界，收益与代价都是真实但不同类的。** LowTotal/LowFree 的变化是真实的容量转移（不是假节省），但代价同样真实（vmalloc 容量、用户地址空间、HighMem 容量）。它们是"重排"，验收必须双向（低端低谷改善 vs 对侧失败计数），不能只报低端侧。 |
| C-3 | 一般 | **例外三：真实的物理节省在 MemAvailable 派生口径下与"假节省"不可区分。** BTF 裁剪释放的是真实物理页，MemAvailable 同样上升——所以该口径无法分辨真节省与口径游戏；这是用 30 的 K-A/K-B/K-C 账本口径取代派生口径的最强理由。 |
| C-4 | 一般 | MemTotal−MemAvailable 派生口径还会把下列变化误计：zram 重压缩（真实节省，正确计入）；KSM 合并（真实，正确计入）；min_free_kbytes 上调（无物理变化，显示为"回退"）；lowmem_reserve 下调（无物理变化，显示为"节省"）；内存档位 total_mem 变化（物理容量变化，不是优化）。后三类必须在报告中单独标注为"口径变化"。 |

### D 类：Thumb-2 内核（6.12 armv7l + Clang 22）

| 编号 | 严重度 | 内容（已确认=源码/ABI 事实；推测=需实测） |
| --- | --- | --- |
| D-1 | 重要 | **内联/手写汇编**："NEON、SMC 不可用"的说法不准确（已确认）：Thumb-2 支持 NEON（含 VFP 指令集）与 SMC 编码；真正的工作面是只按 ARM 模式书写的手写汇编与内联汇编（30 在 arch/arm 下扫描到 50 个匹配文件，含注释，只是审查面）。上游用统一语法与 `ARM()/THUMB()/W()` 宏覆盖大部分路径，Clang 的 multi_v7+THUMB2 构建在上游 CI 中长期存在——构建可行性高，但这 50 个文件要逐个归类"已统一/需改写"。 |
| D-2 | 重要 | **BL ±16MB**：已确认。Thumb-2 的 B/BL 立即数范围 ±16MB；ARM 模式为 ±32MB。当前 LLVM .text 为 19,870,632B（30 的 current_sections 汇总）>16MiB，Thumb-2 下跨段调用需要链接器 veneer（LLD/GNU ld 都会生成），带来少量体积与开销，并影响 ftrace NOP 补丁点（veneer 符号也要可补丁）。模块侧：加载器处理 R_ARM_THM_CALL/JUMP24（arch/arm/kernel/module.c:271–272）及 MOVW/MOVT（:348–351），module-plts.c 有 Thumb PLT 路径（:16–17），ARM_MODULE_PLTS=y 已在配置——已确认支持。需要实测 veneer 的数量和字节（最小实验：Thumb 构建后按 map 统计 veneer 符号与大小）。 |
| D-3 | 重要 | **optprobes 丢失**：已确认。HAVE_OPTPROBES 只在 !THUMB2_KERNEL 时 select（arch/arm/Kconfig:125），30 的 diffconfig 证实打开 Thumb-2 后 HAVE_OPTPROBES/OPTPROBES 消失。kprobe 退回普通断点实现，每次命中/返回的代价更高——4.3 用 kprobe_events 做换入抽查、29/30 的测量都依赖它；性能评估里要写"Thumb 下 kprobe 类测量开销上升，测量自身的 A/A 要重做"。 |
| D-4 | 重要 | **帧指针/展开表必须重测**：已确认机制差异。THUMB2_KERNEL select ARM_UNWIND，而 UNWINDER_FRAME_POINTER 只在 !THUMB2 下可选（arch/arm/Kconfig.debug:57–61）——Thumb 下展开器被统一为 ARM_UNWIND，这消除了 3.1.1 的一部分顾虑；但 Clang 的 `-pg` 强制帧指针是架构无关检查（CommonArgs.cpp:75），在 Thumb 下同样生效；Thumb 的 push/pop 编码与 unwind opcode 不同，0.5MB 的 unwind_tab 增量数字不能在 Thumb 下沿用，3.1.1 的整套消融实验必须在 Thumb 变体上重做。 |
| D-5 | 一般 | **栈保护探测（3.1.2）在 Thumb 下**：内核按 `-mthumb` 编译（arch/arm/Makefile:142–143，CFLAGS_ISA），而 Kconfig 的 cc-option 探测不带该参数——探测只验证 ARM 模式。cp15 的 mrc 在 Thumb-2 可编码（推测大概率通过），但探测应加一个 `-mthumb` 变体再下结论。 |
| D-6 | 一般 | **BPF JIT**：已确认。32 位 JIT 只发 ARM 指令（bpf_jit_32.c:2226 注释），经 ARM/Thumb 互操作（BX 按 bit0 切态，emit_bx 路径 :492）在 Thumb 内核下功能正常；模式切换成本可忽略。板上 bpf_jit_enable=0，无运行时影响；记录即可。 |
| D-7 | 一般 | **文件大小 ≠ 驻留**：内部材料中的 uImage 数字是压缩文件大小。驻留收益按解压后 .text 估算：Thumb-2 代码密度相对 ARM 典型节省 25%–35%（推测，ABI 文献值），RPi4 LLVM .text 19.87MB → 估算约少 5–7MB 驻留；以 Thumb 变体的实际逐段表为准。uImage 压缩文件的差与驻留差要分列，不能互相换算。 |
| D-8 | 一般 | **性能代价量级**：推测。Thumb-2 在 A72 上的 IPC 差异文献值在 ±2% 以内（部分指令需 IT 块或多指令展开，代码密度带来取指/缓存收益对冲）；必须以按工作量归一的 cycles/instructions 和关键场景墙钟实测，GCC/LLVM 各做一次。 |

### E 类：统计与测量

| 编号 | 严重度 | 内容 |
| --- | --- | --- |
| E-1 | 重要 | σ≈10MiB 来自 n=3 的极差，估计太弱（n=3 时极差/σ≈1.69，σ 更接近 6MiB；文档按 10 取值偏保守但置信度低）。冻结样本量前应先做 5–8 轮正式 A/A 试点再定 σ，或用 1.3 已预留的序贯方法；否则 60 轮/组的预算可能系统性过量或不足。 |
| E-2 | 重要 | 板时间现实性：一轮 ≈ 重启+600s 静置+采集 ≈ 12–20 分钟；60 轮/组、两组交错 ≈ 24–40 小时/指标类。只有 1.3 的"分层验收"（先低噪声指标筛选）能把这个预算压下来；建议 v6 给每个 K/H 终点显式登记板时间预算，并把 Idle 类终点优先级排到场景类之后（Idle σ 大、分辨率差，投入产出最低）。 |
| E-3 | 一般 | p99 的 ≥1,000 事件条件、0.8^(1/k) 的多终点检出力设计、bootstrap 配对块——数学上都成立（本次复核）。H1 存活率的二项终点已写明"另行估算"，建议补一句：用正态近似或 Wilson 区间预登记，与 1.3 的 bootstrap 框架对齐。 |
| E-4 | 一般 | "布局噪声约 1%"是文献值。v5 已计划布局扰动 A/A——建议把它从"建议项"提升为体积类变体的强制前置：布局扰动噪声幅度的实测值直接写入判定阈值，否则体积类变体的 2% 判定会被布局噪声淹没。 |
| E-5 | 一般 | 采集抬内存问题：28 r3 的阶段边界记录已把增量定位到 smaps_rollup 遍历窗口，且观察到该窗口 V3D BO 与 Shmem 同步 +10.8MiB、4 秒无遍历对照窗口无变化；但"仍有约 10MiB 未唯一归因"。机制候选（均为推测）：①遍历停顿后合成器补帧重新分配 GEM/shmem；②DRM debugfs/connector 读取触发 detect→模式重建；③短生进程峰值漏捕。下一步（零内核改动）：mm_page_alloc 分配追踪（GEM shmem 由 ioctl 触发，可按进程名归属）+ 把 connector/DRM 读取移到采集末尾做一次，看增量是否消失。 |
| E-6 | 一般 | 4.7 的 M1 档位只对齐了容量与 CMA 比例，没有对齐总部汇总第 2 节记录的产品回收行为参数（swappiness、page-cluster 等），而 M1 的定位是"对照总部 1GB 机型"。3.9 对 page-cluster 的判断（SWP_SYNCHRONOUS_IO 快路径在引用计数为 1 时跳过 swapcache 与预读，mm/memory.c 约 :4277，实测）说明 page-cluster 影响面小，但 swappiness 差异有实质影响。建议 0c 增加一组"产品参数镜像"参考组（只用于对照，不作判定组），判定仍在固定参数组内进行（与 1.5 #6 一致）。 |

### F 类：v5 第 8 节 1–7 项的残余意见

- 第 8 节第 1 项（对应关系与优先级）：与 K 主线重排（D-04）叠加后，3.0 的优先级列建议增加"主线归属"列（K/H），否则 P1–P3 与新主线并行时会出现双重排序。
- 第 8 节第 2 项（与总部方向的关系）：补充——总部方向 #10 的重压缩流程按时间标记空闲（需要 ACTIME=y），与 3.4.1 的实验配置（ACTIME=n）不同；正面对比时对照组要含 ACTIME 的槽表成本（每 GiB 约 3MiB，04 已核），否则比较不公平。
- 第 8 节第 6 项（v4 保留部分）：无新增矛盾（本次复核 v4/v5 的 1.2–1.4、第 7 章 7.1–7.17 一致性）。

## 4. K1–K3 补充项表

| 项 | 机制 | 量级估算方法 | GCC/LLVM 差异 | 风险 | 最小实验 | 停止条件 |
| --- | --- | --- | --- | --- | --- | --- |
| S-1 memmap 对空洞/no-map 预留区的开销 | FLATMEM 为整个物理段（含空洞与 carveout）分配 struct page（32B/页） | /proc/iomem：RPi4 空洞 0x3b400000–0x40000000=76MiB→19,456 页×32B≈608KiB（估算）；产品 carveout 需产品内存图 | 无 | SPARSEMEM 切换风险高；只评估不改 | 读 iomem + 配置即可出账 | 产品无显著空洞/carveout |
| S-2 coherent_pool=1M 启动参数 | 为原子上下文 DMA 一致性分配预留 1MiB 低端内存（bootargs 记录于 06） | 固定 1MiB 低端；利用率无现成统计（推测部分未用） | 无 | 缩池后原子 DMA 分配失败 | 降为 256KiB + USB/SD I/O 压力 | 出现 DMA 分配失败 |
| S-3 printk 静态缓冲 | LOG_BUF_SHIFT=17→`__log_buf` 128KiB 静态低端（kernel/printk/printk.c:525–528，实测） | 读 .config 即得 128KiB；LOG_CPU_MAX_BUF_SHIFT=12 另有每 CPU 缓冲 | 无 | 早期崩溃日志容量减少 | 降为 64KiB，boot + 日志压力 | 影响崩溃诊断 |
| S-4 内存代价型选项审计（补充 N2） | SLUB_DEBUG=y（两配置实测）只增加编译进代码（标志默认关）；KFENCE/PAGE_OWNER/MEM_ALLOC_PROFILING/LOCKDEP 已 n | 逐选项读 .config；代码成本按 06 口径估 | 无 | 误关需要的诊断 | 配置 diff + 体积表 | 选项已在产品需要清单 |
| S-5 基线 KSM 不对称 | B 配置 KSM=y、SR 配置 KSM=n（30 配置审计表，实测） | 账本对比时 KSM 相关项（Slab、rmap 成本）不可跨基线比 | 无 | 错误归因 | 账本对比时单列说明 | — |
| S-6 两套基线 VmallocUsed 不对称 | B 均值 25.87MiB vs SR 20.51MiB（30 账本，实测） | 按调用者拆 /proc/vmallocinfo（v5 3.3.2 方法） | 无 | 3.3.2 的 vmalloc= 实验输入失真 | 同轮采集 vmallocinfo 归属 | 归因完成前不动 vmalloc= |
| S-7 内核栈/线程量级 | VMAP_STACK=y，每线程 2 页+guard，经 vmalloc（允许 HighMem） | KernelStack 均值约 3.2MiB（30 账本） | 无 | — | 已是账本项，不另立 | — |
| S-8 -Os 与 LZ4 快速解压默认值联动 | 3.4.2 的 LZ4_DECOMPRESS_FAST_LOOP 默认条件为 CPU_V7 && !CC_OPTIMIZE_FOR_SIZE；全局 -Os 会翻转默认值 | 配置解析即可复现（30 的方法） | 无（两者均受影响） | 解压性能悄然变化 | -Os 变体上显式钉住该选项 | — |

## 5. 对 R1–R14 的评价

| # | 评价 | 理由/补充 |
| --- | --- | --- |
| R1 | 同意 | D-04 已由用户批准；3.0 增加"主线归属"列（F 类） |
| R2 | 同意 | 30 的 K-A/K-B/K-C 直接采用为 v6 计量基础；要求每轮同采 vmallocinfo/slabinfo/zoneinfo/modules 填补 K-A/K-B 的 null（30 §4） |
| R3（仅内部版有） | 同意 | 详见内部评审文件 |
| R4 | 同意，需补三处 | Thumb-2 加入 D-2（veneer）、D-3（optprobes）、D-4（帧指针/展开重测）；3.1.2 注明 Thumb 探测变体（D-5）；全局 -Os 要显式钉住 LZ4 快速解压默认值（S-8） |
| R5 | 同意 | 路径 A 按 29 §6 删除。可选补充：路径 B 之外还有一条不改内核的替代——利用本树 vendor 的 memory.force_reclaim（67 个 memcg 均有该接口，2.2 实测）由 resourced 对超预算组做定向回收，恢复 Acclaim FAE 的部分效果；该接口为同步阻塞循环（mm/memcontrol-v1.c:2425–2450，实测），resourced 侧必须异步分批 |
| R6–R10 | 同意 | 29 已核实；A-5 补充 R6 的时序细节；A-6 补充 R8 的回移植范围 |
| R11/R12 | 同意，按 C 类细化 | "不计为节省"的正确表述是"不计为物理节省；是否为指标收益取决于目标公式"（C-1）；验收指标统一为非 CMA 低端低谷 + 分配失败计数 |
[本行含内部信息，已移除；原文保存在内部目录]
| R14 | 同意 | 建议同时登记每个终点的板时间预算（E-2） |

无"错误"条目；R3 在公开脱敏版中缺失属正常（内部内容不公开）。

## 6. 不确定、需上板或需产品资料的问题清单

1. 145→80 目标指标的计量公式与场景（内部材料 Q1）——决定 C-1 的最终判定；
2. 产品内核当前配置（是否 THUMB2、FUNCTION_TRACER、BTF、KALLSYMS_ALL、KSM、DEBUG 类选项）与编译器（CC_IS_CLANG/GCC_VERSION）——决定 K2 各项在产品侧的成立性；
3. 产品内核 .text 与 Memory 行的实际值（K2.0 的口径排除）；
4. 产品 CMA 的来源与池结构、内存图（S-1）；
5. 产品 SoC 模块清单与各模块 code/rodata/data/运行时分配（K3 模块项的最大头）；
6. Home 在所有生命周期是否总带保护元数据（29 §1 标"未确认"，需上板）；
7. Home 首帧标记（29 §15：OnCreate 日志不是首帧），需渲染完成/present 或视觉校准；
8. 通用 uinput 注入工具的授权与可用性（29 §15 标"未确认"）；
9. direct-io loop 在 F2FS 上的行为与开销（A-2，需上板）；
10. Thumb-2 变体的 veneer 数量、体积与 ftrace 补丁点（D-2，需构建）；
11. 重压缩是否在上游重构系列中获得按槽模式（A-3，未逐补丁核实）；
12. `shrink_folio_list()` 的引用检查对 MGLRU folio 的实际行为（A-1，未逐行核实）；
13. vd_memps 与本板 memps 的实现一致性（4.10 已列待核对）；
14. 采集抬内存的剩余约 10MiB 归因（E-5，需分配追踪轮次）；
15. Barry Song 系列 fix 的最终状态（29 §10：mm-unstable 曾同日移除，最终 SHA/版本未确认）。
