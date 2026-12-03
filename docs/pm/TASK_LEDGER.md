# TASK_LEDGER（公开版）

- 版本：L-2026-12-03b（取代 a），Claude PM。历史任务 1–29 的详细结论以 `docs/STATUS.md` 和各报告为准，本表只做索引。
- 内部采集任务（产品内核相关）只在 `vendor_local/pm/TASK_LEDGER.md` 登记。

| 任务 | 目的 | 状态 | 报告/证据 | 身份 | 未闭合 |
|---|---|---|---|---|---|
| 1–8 | 盘点、Gerrit 重叠、GBS 基线、zram/FDO 静态、静态构成、LLVM 增长、sandbox 基线 | 完成 | docs/01–08，evidence/task1–8 | f240c280 → 0fac5de6 | — |
| 5/5b/5c | RPi4 只读采集、QB 来源、perf 实测 | 完成 | docs/09，evidence/task5* | QB1211696 | — |
| 9 | base01 构建与产物核验 | 完成 | docs/14 | 0fac5de6（-lko-base01） | — |
| 10/19 | 部署演练与 SR 基线早期采样 | 完成（采样仅参考） | docs/20 | — | — |
| 11、18、20、V1 | 厂商特性本地移植、SR 出镜像方法、本地集成 | 完成 | docs/18；详细仅本地报告 | — | — |
| 12 | vbase01 构建与核验 | 完成 | docs/15 | b11f669e | — |
| 13–16 | 内部 sandbox 快进；resourced 修复与推送 | 完成 | docs/16–17 | 94d346c3 | — |
| 17 | 两 QB 镜像静态核验 | 完成 | docs/19 | QB1218764/1218766 | — |
| 21–23 | 部署标签/权限根因与修正演练 | 完成 | docs/21–23 | — | — |
| 24–27 | 新镜像隔离→规则→准入→离线核验与上板 | 完成 | docs/24–27b | QB1220056→QB1220670 | 运行时标签挂账 |
| 28 r3 | SR 4GB Idle 三轮 | 完成（预备数据） | docs/28 | QB1218764 | 采集开销未闭合部分 |
| 29 | v5 阶段 0a 只读盘点（15 项） | 完成 | docs/29 | 0fac5de6/94d346c3 | 运行时 Home 元数据等 |
| 30 | PM 备份落地；内核内存账本 v0；配置审计（GCC/LLVM）与 THUMB2 可选性；产品模拟覆盖度盘点 | **完成，PM 验收通过** | docs/30；commits 5141e0bf、deb49f76；内部 vendor_local/task30/ | 76214f3f（仓库），0fac5de6，b11f669e | — |
| 31 | r3 落地；体积矩阵方案与脚本；账本 v1；板上采集脚本 | **完成，验收通过** | docs/31；commits e549f49b、454b5bda | 0fac5de6 | — |
| 31b v2 | 公开评审入库 + 29 勘误 + 构建方法验证 | **A、R 完成**（eec1bf57、ea35c534）；B 因空间不足停止 | `docs/pm/tasks/T31b_codex.md` | 0fac5de6；固定快照 | — |
| **31b 续 v2.1** | 逐格空间门槛的构建验证 + Kimi 脱敏副本 + 产品型配置解析 + **旧构建根清理（用户已授权删除）** | **A、K、S、C 完成并验收**（r6/r7/r9 落地，main b33da668；删除 7 个 scratch 根）；B 因固定快照 404 停止，由 31b 续2 接续 | `docs/pm/tasks/T31b_cont_codex.md`（v2.1；r8 在 r7 前置缺失处正确停止，改为 r6→r7→r9 落地） | 0fac5de6 | — |
| **31b 续2 v1.1** | r10、r11 落地；P0 r2 重解析；快照来源裁决；B2–B4 构建方法验证 | **A、C′、B0′、B2、B3 完成，B 门槛通过**（main f4ff0747；剩余差异来源已查明）；B4 转任务 33 | `docs/pm/tasks/T31b_cont2_codex.md`（v1.1） | 0fac5de6 | — |
| **33** | T32 数据离线深挖 + B4 + 体积矩阵第一阶段（6 格） | **待执行**（构建需 tmux 认证） | `docs/pm/tasks/T33_codex.md` | 0fac5de6 | — |
| **34** | 产品板场景采集（开机/首页空闲/播放/回首页） | **待执行**（需用户操作电视） | `docs/pm/tasks/T34_codex.md` | 产品板 | — |
| 31c（候选） | 产品型基线体积矩阵构建 | 待 31b 续 | — | — | — |
| **32 v4.1** | 产品板只读内核内存快照 + 12 条评审引证核对；增加运行配置/机型信息与内核栈换算 | **完成**（main f4ff0747；三轮只读快照与 12 项源码引证；内部结果见 `vendor_local/task32/`） | `docs/pm/tasks/T32_codex.md`（v4.1） | 0fac5de6；产品板（测量板型，非目标机型） | — |
| 33（候选） | 产品模拟第二批移植与配置对齐 | 待 NS-3、T32 | — | — | — |
| v5 外评 | Kimi、Claude Code、Codex 三份评审 | 完成并已裁决（ADJ-v5-r1）；公开版待 31b R 入库 | `docs/pm/prompts/design_v5_review_prompt.md` | 76214f3f | — |
