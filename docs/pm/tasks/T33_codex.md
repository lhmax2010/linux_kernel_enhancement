# 任务33（Codex）：任务 32 数据离线深挖 + B4 + 31c 第一阶段体积矩阵

- 版本：T33 v1，2026-12-03 05:45Z。下发人：Claude PM。本任务单可公开；产品板数据、产品型配置及其构建结果只进 `vendor_local/`。
- 输入包：`~/Downloads/lko_pm_20261203_r13.zip`。
- sudo：继续使用会话 `t31bc`（规则不变：每条命令前先发 `C-u`；先检查 `sudo -n true && echo SUDO_OK`，不通过就停止，请用户重新认证；窗格内容不保存、不转述）。
- 依据：
  - B 门槛已通过（D-2026-12-03-05）；
  - 内部分析 `vendor_local/pm/analysis/T32_product_board_analysis_20261203.md`；
  - 产品型配置片段 r2（`vendor_local/pm/inputs/p0_fragment_target_release_generic.config`）。

## 0. PM 裁决

| # | 事项 | 裁决 |
|---|---|---|
| 1 | 统一构建标识 | B4 与 31c 的所有格一律使用同一套构建标识：`KBUILD_BUILD_TIMESTAMP='Tue Dec  1 00:00:00 UTC 2026'`、`KBUILD_BUILD_USER=lko`、`KBUILD_BUILD_HOST=lko-build`、`KBUILD_BUILD_VERSION=1`，spec 的 release 后缀固定为 `lko31c`。不同格之间的差异只能来自配置与编译器。 |
| 2 | 31c 第一阶段的格 | LLVM：P0（r2）、P1（Thumb-2）、P2（ARM 展开器）、P3（-Os）、P4（P1+P3）；GCC：P0（r2）。共 6 格，加上 B4 共 7 次构建。P5–P8 的静态体积变化很小，它们的效果在运行时，所以第一阶段不构建。 |
| 3 | 空间与顺序 | 串行执行：B4 → LLVM P0 → P1 → P2 → P3 → P4 → GCC P0。每格开始前可用空间 ≥ 40 GiB；每格开始前和结束后都记录 `df`。 |
| 4 | 结果分级 | B4 的结果可以公开。31c 各格的配置来自产品型片段，所以它们的体积结果、diffconfig 都只放 `vendor_local/task33/`。公开文档只写“已完成几格、是否成功”。 |

## 1. 步骤

### A. r13 落地
按 `MANIFEST_r13.md` 落地（预期旧 SHA 为 r12 版本），提交 `docs: PM records r13 (task 33, task 34)`，推送并核对。

### O. 任务 32 原始数据离线深挖（不连板、不需要 sudo，可与 B/C 并行）
数据来源：任务 32 已采集的内部原始数据（三轮）。结果写入 `vendor_local/task33/offline_analysis.md` 与同名 `.json`。
- **O1 slab**：每轮按“slab 数 × 每 slab 页数 × 4 KiB”排序列出前 30 个 cache，包括对象大小、活动/总对象数、利用率（活动对象字节 ÷ 占用字节），以及合计。注明 slab 合并可能造成的名称不准确。
- **O2 vmalloc**：只用 busy 行（与任务 32 相同的方法）。
  - 按类型分组（vmalloc / vpages / user / ioremap / vmap / vm_map_ram）。
  - 按调用地址归类：落在 `/proc/modules` 某个模块的地址范围内就归到该模块，否则归为内核本体。
  - 列出按页数排序的前 30 个调用者。
  - 如果 `vendor_local/pm/inputs/board_build/` 里有用户提供的该构建的 `System.map`，用它把地址符号化；没有就保留地址。
- **O3 dma-buf**：按导出者汇总对象数与字节数。
- **O4 进程**：原始数据里有各进程的 `VmPTE`/`VmRSS` 时，列页表前 20 名与 RSS 前 20 名；没有就写 N/A，不连板补采。

### B. B4（需要 sudo 会话）
gcc/0 最小 spec，新建 GCC 构建根，按裁决 1 设定构建标识；测量项同 31b 续 v2.1。`.cmd` 只留存。

### C. 31c 第一阶段（需要 sudo 会话）
按裁决 2、3 依次构建。每格以 SR `0fac5de6` 为源码，以 P0 r2 片段（加对应变体）生成配置，构建方式与 B2 相同（最小 spec、本地固定源）。
- 每格记录：最终 `.config` 的 SHA 与 diffconfig（相对同编译器的 P0）；全部 SHF_ALLOC 段大小；常驻段合计、常驻跨度、跨度减常驻段；`.text`/`.rodata`/`.data`/`.bss`/展开表；zImage；模块 ALLOC 合计；墙钟；构建根大小。
- 每格与同编译器的 P0 对比，列出变化最大的 10 个段。
- 本任务只做静态构建，不部署、不启动。

## 2. 停止条件
sudo 检查不通过；任一格构建失败（失败的格不重试，记录后继续下一格，但同一原因连续失败两格就停止）；空间门槛不满足；产品型数据或结果被暂存到公开路径。

## 3. 报告
A 的提交；O1–O4 的摘要（内部，回复中贴出供转交 PM）；B4 的结果；C 各格的结果表（内部）；各格 df 与墙钟；备份回执；结束后提醒用户删除临时 sudo 设置。
