# 任务31b 续（Codex）v2.1：按实际空间调整构建验证 + Kimi 评审脱敏副本 + 产品型配置解析

- 版本：T31b-cont v1，2026-12-02（UTC）。下发人：Claude PM。本任务单可公开；产品型配置片段与解析结果只进 `vendor_local/`。
- 输入包：`~/Downloads/lko_pm_20261202_r7.zip`。前提：r6 已落地（任务 32 A）；若任务 32 尚未开始，本任务先按 `MANIFEST_r6.md` 落地 r6，再按 `MANIFEST_r7.md` 落地 r7。
- 背景：任务 31b v2 的 A、R 已完成（提交 `eec1bf57…`、`ea35c534…`）；B 在 B0 因可用空间 114.72 GiB < 300 GiB 停止，处理正确。本单取代 31b v2 的 B 部分。

## 0. PM 裁决

| # | 事项 | 裁决 |
|---|---|---|
| 1 | 完整 spec 参照格 | 取消新建 llvm/0 完整 spec 构建根。改用任务 9 的 base01 产物（同源码 0fac5de6、同配置、完整 spec）作为完整 spec 参照；与最小 spec 格比较时，凡来自构建时间、版本后缀、仓库漂移的差异逐项列出解释。 |
| 2 | 空间门槛 | 改为逐格门槛：B2 开始前可用 ≥ 80 GiB；B2 结束后实测构建根占用 S；B3 复用同一根，开始前可用 ≥ 20 GiB；B4（新根）开始前可用 ≥ S + 20 GiB。不满足即停止并报告。 |
| 3 | 旧构建根清理 | 代理不删除任何 root 所有的文件。只做：列出 `$WS/temp` 下历史 GBS 构建根（任务 2、9、12、15 等）的路径、大小、所有者，并把每个根中后续仍需要的产物（vmlinux、System.map、最终 .config、kernel/kernel-devel RPM、构建日志）复制到 `$WS/temp/archive_roots/<任务>/`（用户可读副本，核对 SHA）。然后给用户一份可直接执行的删除命令清单（需用户本人在终端用 sudo 执行），由用户决定是否删除。 |
| 4 | Kimi 公开评审 | 原文不提交。生成脱敏副本：`docs/reviews/design_v5_review_kimi_20261202.redacted.md` 与 `docs/reviews/design_v5_review_kimi.redacted.md`。只把保密检查命中的行替换为 `[本行含内部信息，已移除；原文保存在内部目录]`，其余逐字不变；文件头加一行说明脱敏行号与原文 SHA。原文复制到 `vendor_local/reviews/`（若已有同名同内容则不动）。脱敏副本再次通过保密检查后提交。 |
| 5 | 产品型配置 | 新增 C 部分：只做配置解析，不构建。片段为内部文件 `vendor_local/pm/inputs/p0_fragment_target_release_generic.config`；解析结果只放 `vendor_local/task31/p0/`。 |

## 1. 步骤

### A. r7 落地
按 `MANIFEST_r7.md`（预期旧 SHA 为 r6 版本）；规则同前；提交 `docs: PM records r7 (task 31b-cont)`；推送并核对；内部快照。

### K. Kimi 脱敏副本（不需要 sudo）
按裁决 4 执行；提交 `docs: add redacted Kimi v5 reviews`。

### S. 空间与旧根（不需要 sudo）
按裁决 3 执行；报告：每个旧根路径、大小、已复制产物清单与 SHA、建议删除命令。

### C. 产品型配置解析（不需要 sudo，可与 S 并行）
- C1：在 `git archive 0fac5de6` 导出的副本上，以 SR 普通版 defconfig 为起点，叠加 P0 片段，分别用 GCC 与 LLVM 平台工具 `olddefconfig`（`O=` 指向 temp）。输出：片段中每一项“已生效 / 被其他 select 或依赖覆盖 / SR 中不存在”的逐项表；P0 与 SR 原配置的完整 diffconfig。
- C2：定义可启动的 P0b：在 P0 上恢复 RPi4 启动和本项目测量必需的项（至少考虑 ARM_LPAE、MEMCG、BLK_DEV_INITRD、SWIOTLB、resourced 依赖的 cgroup 项、DT/固件相关项）。逐项写理由与依据（docs/11、14、23 等）。只解析，不验证启动。
- C3：在 P0 上解析以下变体（两种编译器），列出每个变体相对 P0 的 diffconfig 与意外连带变化：P1 `THUMB2_KERNEL=y`（应连带 UNWINDER_ARM）；P2 仅 `UNWINDER_ARM=y`（关 UNWINDER_FRAME_POINTER）；P3 `CC_OPTIMIZE_FOR_SIZE=y`（同时钉住与 -Os 联动的选项，列出被钉住的项）；P4 = P1+P3；P5 `LOG_BUF_SHIFT=17`；P6 `BASE_SMALL=y`；P7 `SLUB_CPU_PARTIAL=n`；P8 `SLUB_TINY=y`。
- 公开层只在 STATUS 写一句“产品型配置解析完成，详见本地”。

### B. 构建方法验证（需要用户 tmux 认证）
- B0：快照固定（同 31b v2 裁决 1）。
- B2：llvm/0 最小 spec，新构建根（门槛见裁决 2）。与任务 9 base01（完整 spec）比较：最终 .config、vmlinux 全部 SHF_ALLOC 段大小、`.cmd` 抽样参数；差异逐项解释。
- B3：同一构建根 `--noinit` 再构建 llvm/0 最小 spec，与 B2 比较；比较根内工具链 NVR。
- B4：gcc/0 最小 spec，新构建根（门槛见裁决 2）。
- 每格测量同 31b v2 第 0 节裁决 4（映像跨度与对齐填充）及任务 31 第 4 节；记录墙钟与构建根实测大小。
- 31c 之前不构建其他格。

## 2. 停止条件
同 31b v2；另：任何删除 root 所有文件的需要（交给用户）；P0 片段或其结果被暂存到公开路径。

## 3. 报告
A、K、S、C、B 各部分结果；S 的删除命令清单（供用户决定）；C 的逐项表摘要（内部，回复中可全文贴出供转交 PM）；B 的等价性结论与四项实测；备份回执。
