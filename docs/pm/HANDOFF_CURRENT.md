# HANDOFF_CURRENT（公开脱敏版）

- 版本：H-2026-12-02b-pub（取代 a）。更新：2026-12-02 08:13Z，Claude PM（第 2 轮）。
- 内部完整版在 `vendor_local/pm/HANDOFF_CURRENT.md`（不入库）。本版不含总部/产品资料。

## 1. 现状

- 设计 v5（`docs/10_design_v5.md`）已发布，阶段 0a 仅完成任务 29 的 15 项；0b、0c 未开始；尚无候选方案实现。
- 用户 2026-12-01 调整主目标：面向 1GB 级电视的内核，降低内核体积与运行时内存、提升性能。**2026-12-02 用户批准 v6**：内核内存/体积为第一主线，v5 的 H1–H3 为第二主线。体积类结论分 GCC/LLVM；Custom MLGO 不在范围；可修改系统代码（含 LLVM、glibc），证明更好后可向 SR 提案。
- 产品内核模拟只完成第一批特性移植；任务 30 D 部分盘点后决定第二批（候选任务 32）。
- 会话记录：`docs/pm/sessions/20261202T0743Z_takeover.md`、`20261202T0813Z_r2.md`。任务 30 v2（`docs/pm/tasks/T30_codex.md`）与 v5 评审 Prompt（`docs/pm/prompts/design_v5_review_prompt.md`）已交用户。

## 2. 角色

用户 Hao Lin：负责人与最终决策。Claude：PM。Codex：开发与测试（工作区 `$WS`，RPi4、GBS）。另有内部信息采集渠道，细节见内部版。

## 3. 基线

| 项 | SR | 类产品 |
|---|---|---|
| 镜像 | QB1218764，`tizen-unified-toolchain_20261104.160709` | QB1220670，`tizen-unified-toolchain_20261106.063932` |
| 内核 | `0fac5de6a63091d141ad1cd3ed9d9e92b8dde708` | `b11f669e0cb1c1e26d878430b998d6486c5476a1` |
| resourced | `94d346c306233803661e8eab8557596549d82be4` | `3a5a94271cb26fbb89e62a752bc966c63473c98b` |

仓库 main 在本记录时为 `76214f3f4758650aa235b07fe8fe543ed1c7937f`。两套 uname 相同，判别用 BUILD_ID、zImage 哈希、/proc/version、vermagic/CRC。

## 4. 下一步

1. 任务 30（Codex）：PM 记录两层备份落地并推送；内核内存账本 v0（离线）；两套 .config 的内存代价选项审计与 THUMB2_KERNEL 可选性。
2. 任务 31（候选）：SR 内核体积矩阵构建（GCC×LLVM；THUMB2、-Os、配置裁剪、栈保护修复），依赖任务 30。
3. v6 设计撰写（方向已批准；待任务 30、产品侧盘点与 v5 外评结果）。
4. 任务 32（候选）：产品模拟第二批移植与配置对齐。

## 5. 恢复顺序

`docs/pm/HANDOFF_CURRENT.md` → `docs/pm/DECISIONS.md` → `docs/pm/TASK_LEDGER.md` → `docs/pm/DOCUMENT_INDEX.md` → 最新会话记录 → `docs/RULES.md` → `docs/STATUS.md` → `docs/10_design_v5.md` → `docs/29_readonly_inventory.md`。

## 6. 备份状态

公开层：待备份（任务 30 A3 推送后更新）。内部层：待备份。异地：未完成。
