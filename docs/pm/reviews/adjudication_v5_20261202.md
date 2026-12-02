# 设计 v5 评审裁决（公开脱敏版）

- 版本：ADJ-v5-r1-pub，2026-12-02，Claude PM。内部完整版在 `vendor_local/pm/reviews/`（含内部材料相关裁决，不入库）。
- 评审：Kimi、Claude Code、Codex 三份（公开版见 `docs/reviews/design_v5_review_*_20261202.md`）。
- 标记：采纳 / 部分采纳 / 不采纳 / 待核。“PM已核”指 PM 用上游源码独立核对；其余引证由任务 32 V 部分在 0fac5de6 上逐条核对。

## 0. 总体结论

采纳“v5 需要大改后冻结”。三份评审一致同意内核内存/体积第一主线。冻结前须定稿：账本口径、统计门槛（不降级）、H 线控制机制边界、Thumb-2 分层门控，并取得目标机型配置与产品板只读数据。

## 1. PM 错误登记

| 原记录 | 更正 | 依据 |
|---|---|---|
| R5：MGLRU 下软限制无效、删除 3.14 路径 A | 撤回；软限制以全局回收 memcg 顺序偏置生效 | PM已核：上游 v6.12.60 `mm/memcontrol-v1.c:210–213`、`mm/vmscan.c:4297–4304` |
| lowmem_reserve：“降低 ratio 表现为节省” | 方向相反：`lowmem_reserve = managed_pages / ratio`，ratio 降低则保护增大、MemAvailable 下降 | PM已核：上游 v6.12.60 `mm/page_alloc.c:6028–6040` |
| N7 memmap 开销可达数 MB | 过高；空洞 memmap 开机已释放，只剩内存条内部 no-map 区与零头；降为账本固定项 | 评审引证 `mm/memblock.c:2073` |
| 任务 30 K-A 公式 | 重复计算，任务 31 已改 | 任务 30 §3 |

## 2. 主要裁决

**K1 账本**：采纳物理页主账 + 属性旁账 + 容量结果三层；稳态 reserved 用开机后 memblock/reserved（启动行含随后释放的 initrd 与 init 段）；pcp 页不计 MemFree；MemTotal−MemAvailable 看不到静态节省；参数分保留量类（计节省）/水位类（按容量与稳定性验收）/边界类（按容量与性能验收）；“允许 HighMem”不等于“实际在 HighMem”，按实际 zone 统计。

**K2 静态体积**：采纳映像跨度与 section 对齐取整口径（31b 已纳入）；DEBUG_ALIGN_RODATA=n 为带安全取舍的候选；Thumb-2 的硬约束是全部模块同 ISA 重编，另需处理 OPTPROBES 丢失、远跳 thunk、Thumb 栈保护探测、EHABI/ftrace；新增“帧指针展开器 → EHABI 展开器”候选；全局 -Os 变体须钉住 LZ4 快速解压选项；TRIM_UNUSED_KSYMS 不必两遍构建；静态字节为确定值，不做统计检验。

**K3 运行时**：采纳 zram 按 disksize 预分配的固定元数据、模块页取整、哈希表、日志缓冲、LATENCYTOP 每任务开销、动态 ftrace 记录等账本项；KSM 以用户页净节省与内核元数据成本分列，定级 P2，以全部非劣门槛定成败。

**H 线**：保留 3.14 路径 A（仅在启用 memcg 的配置）；新增不依赖 memcg 的 process_madvise(MADV_COLD) 路径并优先；杀进程流程处理被冻结进程（SIGKILL 后需解冻）；3.11 写回降为受控机制实验（pagemap 不能硬排除保护进程、writeback_limit 不是硬写入预算、loop 需 direct I/O、写回与重压缩互斥、6.12 重压缩无 page_index）；预换入、冻结协议、预算口径按评审修订；新增退出播放时媒体缓冲释放协同候选。

**测量统计**：硬终点不降级、布局噪声不扩大容差；M1 改称受限容量机制验证档，CMA 用 DT overlay 而非 `cma=`；H2 按 Home 是否存活分层；RPi4 的 SWIOTLB 池大概率未分配，3.3.4 删除。

## 3. v6 撰写顺序

输入：目标机型配置、任务 31b 映像跨度与 GCC/LLVM 参照、任务 32 产品板只读快照与引证核对。先写 K1/K2，再按本裁决修订 H 线，并新增“产品落地流程”（SR 验证 → 产品补丁 → 产品镜像 → 产品板测量）。
