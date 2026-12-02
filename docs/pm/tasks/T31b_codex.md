# 任务31b（Codex）v2：公开评审入库 + 29 勘误 + 构建方法验证（4 格）

- 版本：T31b v2，2026-12-02（UTC）。取代 T31b v1（v1 未下发，从未执行）。下发人：Claude PM。本任务单可公开。
- 输入包：`~/Downloads/lko_pm_20261202_r5.zip`（含 `SHA256SUMS`、`MANIFEST_r5.md`）。若 Downloads 中还有 r4 包，不要使用。
- 与 v1 的区别：体积矩阵本身推迟到任务 31c。产品内部配置显示，原矩阵的若干变体在产品上已经不适用，需要先取得 1GB 目标机型的配置（另一渠道进行中），再定义“产品型基线”。本轮只验证构建方法，并建立两个编译器的 SR 参照格。
- 需要用户在 tmux 中做 sudo 认证（每个新建构建根一次，预计 3 次）。代理不直接 sudo、不处理密码、不发信号。

## 0. PM 裁决（沿用 v1 的第 0 节，矩阵部分推迟）

| # | 事项 | 裁决 |
|---|---|---|
| 1 | 仓库版本固定 | 新建 `config/gbs_gcc_t31.conf`、`config/gbs_llvm_t31.conf`（复制原文件，只把滚动仓库 URL 换为固定快照 URL）。优先使用 QB1218764 对应快照（`tizen-unified-toolchain_20261104.160709` 及其 base 快照），从 QB 元数据或既有证据确定，不猜。先只读核对 repodata：gcc 14.2.0、clang/lld 22.1.8；记录 URL 与 repomd.xml SHA-256。快照不可访问或版本不符：停止并报告备选。 |
| 2 | 最小 spec | 批准只用于本矩阵的最小 spec 补丁：只构建普通版内核与模块，跳过 RT、perf、bpftool 等；不改编译参数、配置来源和内核构建命令。作为 `lko/t31m-v0` 本地提交，不推送，不进任何部署包。须先通过 B2 等价性验证。 |
| 3 | 构建根复用 | 同一编译器可用 `--noinit` 复用构建根，须先通过 B3 验证。每格结束立即把所需产物复制到 `temp/task31/results/<compiler>_<id>[_tag]/`。不删除任何 root 所有的文件。 |
| 4 | 新增测量 | 映像跨度与对齐填充：从 System.map 取 `_text`、`_etext`、`__start_rodata`、`__init_begin`、`__init_end`、`_edata`、`__bss_start`、`__bss_stop`、`_end` 等，计算常驻跨度（`_end − _text` 减去启动后释放的 init 区）和各对齐边界前的填充字节；记录 STRICT_KERNEL_RWX、DEBUG_ALIGN_RODATA、ARM_LPAE 取值。 |
| 5 | ID3/ID6 闭包、ID4、ID9 | 裁决保留，但这些变体是否进入 31c 待产品型基线确定后再定。 |

## 1. 先读

`docs/31_size_matrix_plan.md`、`scripts/run_task31_build.sh`、`docs/RULES.md`、`docs/STATUS.md` 顶部、本包内 `docs/pm/sessions/20261202T1112Z_r5.md`。

## 2. 步骤

### A. r5 落地

同任务 31 A，按 `MANIFEST_r5.md` 执行：NEW 按规则放置；SUPERSEDES 先归档工作区现有版本，并核对“预期旧 SHA”（应等于任务 31 落地的 r3 版本），不符则停止该文件并报告 diff；提交 `docs: PM records r5 (task 31b)`，推送并核对；做内部快照与恢复检查。

### R. 公开评审入库与 29 勘误（不需要 sudo，先做）

- R1：只对**公开**评审文件做保密检查（韩文字符 + `vendor_local/pm/public_check_patterns.txt`）：`docs/reviews/design_v5_review_kimi_20261202.md`、`docs/reviews/design_v5_review_claude_20261202.md`、`docs/reviews/design_v5_review_codex_20261202.md`、早先未跟踪的 `docs/reviews/design_v5_review_kimi.md`。命中的文件不提交，报告命中行号。只提交，不改评审正文。
- R2：**内部评审不进 GitHub。** `vendor_local/reviews/*_internal.md` 三份保持原位，不复制到 docs/、不提交、不推送。只在报告中列出三份的路径、字节数、SHA-256，供用户直接作为附件发给 PM。
- R3：确认工作区根目录没有残留 `ToolChain.cpp`；若仍存在，不删除，报告路径与 SHA。
- R4：在 `docs/29_readonly_inventory.md` 末尾追加“勘误（2026-12-02）”一节，原文不改：第 6 节“MGLRU 开启时软限制不生效，不是部分生效”不完整。0fac5de6 的 `memcg1_update_tree()`（mm/memcontrol-v1.c）在 `lru_gen_enabled()` 时对超出软限制的 memcg 调用 `lru_gen_soft_reclaim()`，后者（mm/vmscan.c）执行 `lru_gen_rotate_memcg(lruvec, MEMCG_LRU_HEAD)`，即在全局回收的 memcg LRU 中把该 memcg 移到所在代某个随机 bin 的头部（include/linux/mmzone.h 中 MEMCG_NR_GENS 注释的事件 1）。结论改为：软限制回收入口直接返回，但软限制仍以“调整全局回收中 memcg 的顺序”的方式生效；只影响全局回收，只是顺序偏置，不按超额量定向回收。用 0fac5de6 的实际行号核对后写入；依据注明为 codex 评审中对应条目及 PM 用上游 v6.12.60 的核对。
- R5：提交 `docs: add design v5 reviews and task 29 erratum`，推送并核对。

### B. 构建方法验证（需要用户 tmux 认证）

- B0：`df -h $WS`，可用空间 < 300 GiB 时停止；完成裁决 1 的快照固定与版本核对。
- B1：`llvm/0` 完整 spec，新构建根（参照格）。
- B2：`llvm/0` 最小 spec，新构建根。与 B1 比较：最终 .config 逐字一致；vmlinux 全部 SHF_ALLOC 段大小一致（版本串、时间戳等已知差异逐项列出并解释）；`.cmd` 编译参数一致（抽查 20 个 C 对象 + 全部汇编对象的参数集合）。有无法解释的差异：停止，后续用完整 spec，并报告。
- B3：在 B2 的构建根中用 `--noinit` 再构建一次 `llvm/0`（最小 spec），与 B2 同样比较；并比较构建根内工具链包 NVR 前后一致。不一致：后续每格用新构建根。
- B4：`gcc/0` 最小 spec，新构建根（GCC 参照格）。
- 每格复制产物（vmlinux、System.map、.config、zImage、全部 .ko、构建日志、`.cmd` 抽样、RPM NVR/SHA），按任务 31 第 4 节和本单裁决 4 测量。GCC0 与 LLVM0 的对照用于 K2.0（解释两种编译器的体积差）。
- **31c 之前不再构建其他格。**

## 3. 停止条件

快照无法固定或版本不符；空间不足；任何格构建失败（保留日志、不重跑）；B2/B3 等价性失败（改用保守方式并报告）；凭据提示以外的交互；残留进程超过 5 分钟；任何需要代理自己 sudo 的情况；任何内部评审文件被暂存或提交。

## 4. 报告

1. A、R 步骤结果与提交 SHA；三份内部评审的路径、字节数、SHA-256。
2. 快照固定：URL、repomd SHA、工具链 NVR。
3. B2、B3 等价性结论与证据路径。
4. 四格结果表：{resident、span、align_pad、.text、.rodata、.ARM.unwind_tab、.ARM.unwind_idx、.BTF、zImage、模块 ALLOC 合计}；GCC0 与 LLVM0 的逐段差异及解释。
5. 每格墙钟时间与磁盘占用实测（用于 31c 预算）。
6. 备份回执。
