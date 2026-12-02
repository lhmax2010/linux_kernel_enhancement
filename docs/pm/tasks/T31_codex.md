# 任务31（Codex）：K2 静态体积矩阵（GCC×LLVM）方案与脚本 + 账本工具口径修正 + 板上账本采集脚本 + PM 记录 r3 落地

- 版本：T31 v1，2026-12-02（UTC）。下发人：Claude PM。本任务单可公开。
- 输入包：`~/Downloads/lko_pm_20261202_r3.zip`（含 `SHA256SUMS`、`MANIFEST_r3.md`）。
- 本轮**不构建、不连板**：只产出方案、变体定义、脚本和静态检查，交 PM 审核后由用户在 tmux 启动构建（任务 31b）。

## 0. 目的

- A. PM 记录 r3 落地（新增文件 + 少数 PM 自有文件的新版本）。
- B. 设计 K2 静态体积矩阵：在 SR 内核上，GCC 与 LLVM 各自做同一组变体，回答：Thumb-2、-Os、函数追踪、Clang 帧指针、栈保护修复、配置裁剪各自对常驻段和模块的影响，以及 RPi4 上 LLVM 比 GCC 大的原因（K2.0）。
- C. 修正 `kmem_ledger.py` 的 K-A 口径（任务 30 已指出原公式重复计算）。
- D. 准备一次性板上账本采集脚本（供后续任务使用，本轮不上板）。
- E. 把任务 30 D 部分的结论表转给 PM（内部）。

## 1. 先读

`docs/RULES.md`、`docs/STATUS.md` 顶部、`docs/30_kernel_memory_ledger.md`、`docs/06`、`docs/07`、`docs/14`、`docs/15`、`docs/10_design_v5.md` 3.1.1–3.1.4、3.2；`docs/pm/HANDOFF_CURRENT.md`（r3 落地后）；任务 9/12 的构建脚本与日志（作为构建方法先例）。

## 2. 输入身份

| 项 | 值 |
|---|---|
| 仓库 main | `deb49f7670ff10be635e9cd6256ece2a31031a8e`（若更新，读新提交，无冲突则继续） |
| SR 内核 | `0fac5de6a63091d141ad1cd3ed9d9e92b8dde708` |
| 工具链 | Clang/LLD 22.1.8（LLVM GBS 配置 `config/gbs_llvm.conf`）；GCC 14.2.0（`config/gbs_gcc.conf`） |
| 现有 LLVM 基线产物 | 任务 9 base01（`…/kernel-devel-arm-rpi4-lko-base01/vmlinux`，见 docs/30 §2） |

## 3. 授权、保密、资源

- 一次性例外：仅本任务允许把 `~/Downloads/lko_pm_20261202_r3.zip` 移入 `$WS/temp/task31/incoming/`。
- 允许：在 `linux-rpi` 建本地分支 `lko/t31-*`（只基于 0fac5de6，不改 tizen 与 sandbox 分支，不推送）；在 `$WS/temp/task31/` 内 `git archive` 导出源码做配置解析；经 GBS 根平台工具做 `olddefconfig`（同任务 30 C2 方法，不编译）。**不运行 gbs build、不 sudo**。
- 保密与提交规则同任务 30（公开检查词表 `vendor_local/pm/public_check_patterns.txt`）。资源包装同前。

## 4. 步骤

### A. r3 落地

- A1 取包：移入 incoming，解压，`sha256sum -c SHA256SUMS` 全部 OK。
- A2 放置：按 `MANIFEST_r3.md`：标为 **NEW** 的文件按任务 30 规则放置（同名存在且内容不同则停止该文件）；标为 **SUPERSEDES** 的文件（PM 自有的 HANDOFF、DECISIONS、TASK_LEDGER、DOCUMENT_INDEX 等），先把工作区现有版本复制到 `vendor_local/pm/archive/<UTC>_pre_r3/`（同路径结构，含 SHA256SUMS），再覆盖；覆盖前确认现有版本的 SHA 等于 MANIFEST 记录的“预期旧 SHA”，不等则停止该文件并报告 diff（说明有人改过）。
- A3 公开检查、提交 `docs: PM records r3 (task 31a)`、推送、`ls-remote` 核对。A4 内部快照。A5 恢复检查（同任务 30）。

### B. 体积矩阵方案（不构建）

- **B1 变体**（所有变体基于 0fac5de6，普通版 arm-rpi4；每个变体 GCC 与 LLVM 各一份，除注明外）：

| ID | 变化 | 目的 |
|---|---|---|
| 0 | 无（基线）。LLVM 用现有 base01 产物，若能证明与新构建方法等价可不重建；GCC 需在 0fac5de6 新建 | 配对基线 |
| 1 | `THUMB2_KERNEL=y` | Thumb-2 体积 |
| 2 | `CC_OPTIMIZE_FOR_SIZE=y` | 全局 -Os 上界 |
| 3 | `FUNCTION_TRACER=n`（依赖项由 olddefconfig 决定，列出全部连带变化） | 追踪设施与 -pg 成本；K2.0 |
| 4 | 仅 LLVM：保留 FUNCTION_TRACER，全部内核对象追加 `-Xclang -mframe-pointer=none`（v5 3.1.1 快速实验） | Clang -pg 强制帧指针的成本；K2.0 |
| 5 | 仅 LLVM：v5 3.1.2 栈保护 TLS 探测修复（STACKPROTECTOR_PER_TASK=y） | 新 LLVM 基线候选（安全对齐） |
| 6 | `LATENCYTOP=n` + `KALLSYMS_ALL=n`（检查是否还有其他 select） | 配置裁剪 A |
| 7 | 1+2 组合 | 组合是否可加 |

  BTF 关闭本轮不做（会影响 spec 的 vmlinux.h 导出，另行设计）。

- **B2 配置解析**：对每个变体在 temp 中做 olddefconfig，输出 diffconfig；任何“意外连带变化”（不在表中的选项改变）逐项列出。变体 4、5 是编译参数/源码补丁，不是配置；写出实现方式（KCFLAGS、spec 宏或本地提交）及如何在 `.cmd` 文件中验证生效。
- **B3 构建方法**：评估并推荐一种合规且最省时的方法（参考任务 9/12 的脚本；例如本地分支 + GBS 构建、复用构建根、`--noinit` 等），给出：每变体预计墙钟时间、磁盘、可否两路并行（不超过 nproc 一半、CPUQuota/MemoryMax 包装）、sudo 认证次数（用户在 tmux 中认证），以及失败时的保留与停止规则。不允许修改 spec 的其他行为；若必须改 spec，写清楚改动并标为待 PM 批准。外部模块（linux-tizen-modules）本矩阵不构建，说明理由。
- **B4 测量清单（预登记，构建后执行）**：每变体：常驻段表（06 口径）、zImage 大小、内建模块 .ko 文件大小与 SHF_ALLOC 段和、`System.map` 中链接器 veneer/thunk 符号数（变体 1）、帧指针建立指令计数与 `.ARM.unwind_tab` 大小（变体 3、4）、反汇编确认 canary 读取方式（变体 5）、构建警告数、构建时间。结果表固定为“变体 × 编译器 × 段”，Δ 相对同编译器基线。
- **B5 脚本**：`scripts/run_task31_build.sh`（或同等），`bash -n` 与 shellcheck 通过；含任务 9/12 的隔离、进程组、日志和 trace 审计规则；只在用户启动时执行。
- **B6 输出**：`docs/31_size_matrix_plan.md`（公开）；变体分支只在本地创建，记录 SHA，不推送。

### C. 账本口径修正

- 把 K-A 改为：`memblock_reserved + Slab + KernelStack + PageTables + VmallocUsed`（reserved 已含静态映像；Percpu 与 static_image 单列，不加入）。保留原输出字段名 `K-A_v0` 作为历史对照并标“已废弃，重复计算”。
- 增加 `K-C_plus_reserved = K-C + memblock_reserved`（同一次启动才计算）。
- 增加单元测试覆盖新公式；重跑任务 30 的六轮（K-A 仍可能为 null），提交公开证据。

### D. 板上账本采集脚本（不上板）

- `scripts/board/kmem_snapshot.sh`：一次采集 docs/30 §7 所列全部文件，顺序为：先 `/proc/meminfo`（首快照），再其余；记录 boot_id、uptime、身份、`dmesg` 中 Memory 行（若不可读则记录原因）；输出到 `/opt/usr/<任务目录>/`；单次输出上限与清理步骤写在脚本头。只做静态检查（`bash -n`、shellcheck），不推送到板。

### E. 转交任务 30 D 部分结论

- 在最终回复中，把 `vendor_local/task30/sim_coverage.md` 的 D4 结论表和“能代表/不能代表”一段**全文**贴出（内部资料，由用户转交 PM，不写入公开文件）。

## 5. 停止条件

输入包 SHA 不符；SUPERSEDES 文件的现有 SHA 与预期不符；公开检查命中；推送被拒；任何需要 sudo 的步骤（本轮不得出现）；olddefconfig 无法在无 sudo 下完成（该变体标“无法解析”，继续其他）。

## 6. 最终报告

1. A 步骤表与备份回执（同任务 30 第 9 节第 4 项）。
2. B：变体表（含 diffconfig 路径、意外连带变化）、推荐构建方法与时间/磁盘估算、脚本路径与静态检查结果。
3. C：新旧 K-A 对照、测试结果。
4. D：脚本路径与静态检查结果。
5. E：D4 结论表全文（内部）。
6. 需要 PM 裁决的问题。
