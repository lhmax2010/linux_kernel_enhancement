# HANDOFF_CURRENT（公开脱敏版）

- 版本：H-2026-12-02i-pub（取代 h）。更新：2026-12-02 13:00Z，Claude PM（第 9 轮）。
- 内部完整版在 `vendor_local/pm/HANDOFF_CURRENT.md`（不入库）。本版不含总部/产品资料。

## 1. 现状

- 设计 v5（`docs/10_design_v5.md`）已发布，阶段 0a 仅完成任务 29 的 15 项；0b、0c 未开始；尚无候选方案实现。
- 用户 2026-12-01 调整主目标：面向 1GB 级电视的内核，降低内核体积与运行时内存、提升性能。**2026-12-02 用户批准 v6**：内核内存/体积为第一主线，v5 的 H1–H3 为第二主线。体积类结论分 GCC/LLVM；Custom MLGO 不在范围；可修改系统代码（含 LLVM、glibc），证明更好后可向 SR 提案。
- 产品内核模拟只完成第一批特性移植；任务 30 D 部分盘点后决定第二批（候选任务 32）。
- 会话记录：`docs/pm/sessions/` 下 takeover、r2、r3。任务 30 已完成并验收（docs/30，账本 v0）；v5 评审 Prompt 已在工作区。任务 31 完成并验收（docs/31）；任务 31b v2（公开评审入库、29 勘误、构建方法验证）已下发；体积矩阵推迟到 31c，改用产品型基线。v5 评审已裁决（`docs/pm/reviews/adjudication_v5_20261202.md`）；任务 32（产品板只读快照 + 评审引证核对）已下发。31b v2 的 A、R 完成，构建因空间不足停止，已下发“31b 续”。第 8 轮：用户授权删除历史构建根（31b 续 v2）；用户确认产品板与总部目标机型是不同型号，规划改为“目标配置 + 测量配置”双配置，产品板实测与目标机型换算分开标注；任务 32 升到 v2。第 9 轮：r8 因缺前置包未落地，由 r9 取代（r6 → r7 → r9 依次落地）；内部口径已知，内核内存逐项报告并区分页缓存类与内核结构类；任务 31b 续 v2.1、任务 32 v3。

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

1. 任务 31b 续 v2.1（Codex，r6/r7/r9 包，用户 tmux 认证）：r6 → r7 → r9 落地、Kimi 脱敏、旧构建根复制后删除、产品型配置解析、构建方法验证。
2. 任务 32 v3：产品板只读快照 + 评审引证核对（待产品板 IP）。
3. 任务 31c（候选）：产品型基线体积矩阵；之后撰写 v6。
3. v6 设计撰写（方向已批准；待任务 30、产品侧盘点与 v5 外评结果）。
4. 任务 32（候选）：产品模拟第二批移植与配置对齐。

## 5. 恢复顺序

`docs/pm/HANDOFF_CURRENT.md` → `docs/pm/DECISIONS.md` → `docs/pm/TASK_LEDGER.md` → `docs/pm/DOCUMENT_INDEX.md` → 最新会话记录 → `docs/RULES.md` → `docs/STATUS.md` → `docs/10_design_v5.md` → `docs/29_readonly_inventory.md`。

## 6. 备份状态

公开层：r6/r7/r9 待备份（31b 续 A 推送后更新）。内部层：待备份。异地：未完成。
