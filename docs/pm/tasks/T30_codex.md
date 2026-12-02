# 任务30（Codex）：PM 记录双层备份落地 + 内核内存账本 v0（离线）+ 配置审计 + 类产品模拟覆盖度盘点

- 版本：T30 v2，2026-12-02（UTC）。取代 T30 v1（v1 未执行；若 Downloads 中有 `lko_pm_20261202.zip`，不要使用，以 `lko_pm_20261202_r2.zip` 为准）。下发人：Claude（新 PM）。状态：待执行。
- v2 变化：输入包改为 r2；新增 D 部分（类产品模拟覆盖度盘点）；C1/B2 增加编译器维度（GCC 与 LLVM 分开）；A 部分多放置评审 Prompt。
- 本任务单可公开（不含厂商/总部资料）；内部背景见 `vendor_local/pm/sessions/20261202T0743Z_takeover.md`。
- 任务号依据：最新 STATUS 为任务29，本任务为30。开始前若发现 main 上已有更新的任务号，停止并报告，不改号。

## 0. 目的与本轮不做的事

**目的**
- A. 建立 PM 记录的两层备份：公开层 `$WS/docs/pm/`，内部层 `$WS/vendor_local/pm/`；落盘本轮接任文件，核对 SHA-256，公开层推 GitHub main；做一次恢复检查。
- B. 为新主线“内核体积与运行时内存”建立**内核内存账本 v0**：工具 + 用既有本地产物和既有板上原始采集离线试算。
- C. 只读审计两套内核最终 .config 中的“内存代价型”选项，并检查 THUMB2_KERNEL 在当前配置下的 Kconfig 可选性（只做配置解析，不编译）；所有结论区分 GCC 与 LLVM（总部研究基于 GCC，本项目 RPi4 内核为 Clang 22.1.8）。
- D. 核对“用 SR 内核模拟产品内核”的完成度：类产品基线（b11f669e）相对 SR（0fac5de6）已移植了什么、还缺什么、产品配置是否对齐；只盘点，不移植。结果只写内部。

**本轮不做**：不连板、不重启/刷机；不编译内核或任何包、不触发 QB、不推 Gerrit；不修改 `linux-rpi` 工作树（不 checkout/reset/clean）；不改 v5；不访问 Native Server；不执行 sudo；不处理任何厂商/总部资料的公开化。

## 1. 先读

1. `docs/RULES.md`（新裁决覆盖旧条目）、`docs/STATUS.md` 顶部。
2. 本包内 `docs/pm/HANDOFF_CURRENT.md`、`docs/pm/DECISIONS.md`。
3. `docs/10_design_v5.md` 1.2、2.2、2.3、2.5、2.6、3.2；`docs/06_static_footprint.md`；`docs/29_readonly_inventory.md`。
4. 既有原始数据的位置：`evidence/task5/`、`docs/14`、`docs/15`、`docs/27b`、`docs/28`，以及 `vendor_local/task27b/`、`vendor_local/task28/r3/`（只读，内部）。

## 2. 输入身份（冻结）

| 项 | 值 |
|---|---|
| 结果仓库 | `$WS`=`/home/linhao/Toolchain/development/linux_kernel_optimization`，main 期望 HEAD `76214f3f4758650aa235b07fe8fe543ed1c7937f` |
| SR 内核 | `0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`（本地构建 base01，docs/14） |
| 类产品内核 | `b11f669e0cb1c1e26d878430b998d6486c5476a1`（本地构建 vbase01，docs/15） |
| 镜像 | SR QB1218764 / `tizen-unified-toolchain_20261104.160709`；类产品 QB1220670 / `tizen-unified-toolchain_20261106.063932` |
| 本轮输入包 | `~/Downloads/lko_pm_20261202_r2.zip`（用户保存），包内 `SHA256SUMS` |

## 3. 授权、保密、资源

- **一次性例外（PM 授权，写入 RULES）**：仅本任务允许读取 `~/Downloads/lko_pm_20261202_r2.zip`，先移动到 `$WS/temp/task30/incoming/`，Downloads 不留副本。其他工作区外文件规则不变。
- 允许：读 `$WS` 内所有既有产物（含 vendor_local，只读）；在 `$WS/temp/task30/` 下用 `git -C $WS/linux-rpi archive <SHA>` 导出干净源码副本做配置解析；按任务4方法经 GBS 根平台工具（qemu-arm）运行 `scripts/kconfig/merge_config.sh` / `make olddefconfig`（`O=` 指向 temp，不编译）。GBS 根或平台工具缺失：C2 跳过并报告，不改用宿主工具链，不 sudo 安装。
- 保密：`docs/pm/`、`docs/30_*`、`tools/`、`evidence/task30/` 只放 RPi4/Tizen 公开内容；内部包内容只进 `vendor_local/pm/`；`vendor_local/` 被忽略不等于已备份，禁止 `git add -f`。
- 公开层保密检查（A3）：对将提交的文件执行 `grep -nP '[\x{AC00}-\x{D7AF}]'`（韩文）以及 `grep -niEf $WS/vendor_local/pm/public_check_patterns.txt`（内部词表，随本包提供，不入库），任何命中即停止该文件提交并报告（`docs/RULES.md`、`docs/STATUS.md` 的既有内容不在检查范围，只查本次新增/修改的行）。
- 资源：重负载用 `systemd-run --user --scope -p CPUQuota=400% -p MemoryMax=8G nice -n 10 ionice -c3 <命令>`；最多 4 项并行；机制不可用则停止报告。
- GitHub：仅普通 `git push` 到 main，作者/提交者 `Hao Lin <hao.lin@samsung.com>`（`git -c`），不开 PR、不 force、不提交他人未跟踪文件（例如 `docs/reviews/design_v5_review_kimi.md` 本轮不动）。

## 4. 步骤

### A. PM 记录落地与备份

- **A0 预检**：`git -C $WS status --porcelain`、`git rev-parse HEAD`、`git fetch` 后比较 `origin/main`。HEAD≠期望且有新提交：读新提交，若与本任务无冲突继续并记录，否则停止。检查 `docs/pm/`、`vendor_local/pm/` 是否已存在；已存在则不覆盖同名文件。
- **A1 取包**：只取 r2 包（旧 r1 包留在原处不动、不使用）；移动 zip 到 `temp/task30/incoming/`；`unzip -l`；解到 `temp/task30/incoming/x/`；`sha256sum -c SHA256SUMS` 全部 OK 才继续，否则停止。
- **A2 放置**：`x/docs/pm/**` → `$WS/docs/pm/`；`x/vendor_local/pm/**` → `$WS/vendor_local/pm/`。逐文件 `cmp` 回读。同名已存在：不覆盖，记录 diff 并停止该文件。
- **A3 公开检查与提交**：按第 3 节检查；更新 `docs/STATUS.md` 顶部一行（任务30 A 部分落地、PM 记录路径）；`docs/RULES.md` 追加“任务30一次性 Downloads 例外”一条；`git add` 仅限 `docs/pm/`、`docs/STATUS.md`、`docs/RULES.md`；`git diff --cached --stat` 与文件列表写入报告；提交信息 `docs: add PM handoff records (task 30a)`；推送后用 `git ls-remote origin refs/heads/main` 核对等于本地 HEAD。B/C 完成后另起提交。
- **A4 内部快照**：`vendor_local/pm/archive/<UTC时间>_t30a/` 存放本轮 `vendor_local/pm/` 与 `docs/pm/` 的副本及 `SHA256SUMS`（`sha256sum` 生成后 `-c` 复核）。不复制 GBS 根或大日志。
- **A5 恢复检查**：只依据 `vendor_local/pm/HANDOFF_CURRENT.md` 与 `DOCUMENT_INDEX.md`，逐项定位：RULES、当前设计、最新任务单（T30、NS-1）、DECISIONS、最新执行报告（29）、证据目录、两套基线 SHA/BUILD_ID、下一步。每项给出实际路径与是否存在；缺项记为恢复缺口，不当场补写正文，报告给 PM。

### B. 内核内存账本 v0

- **B1 数据盘点（只读）**：列出既有本地数据中可用于账本的文件（每套基线、每轮）：`/proc/meminfo`、`/proc/vmallocinfo`、`/proc/slabinfo`、`/proc/modules`、`/proc/zoneinfo`、`/proc/buddyinfo`、`/proc/vmstat`、`/sys/kernel/debug` 或 `/proc` 的 CMA 统计、zram `mm_stat`、启动日志 `Memory:` 行、GPU/V3D 统计。输出表：文件类别 × 基线 × 轮次 → 路径或“无”。按 v5 2.6 规则只用**每轮首个快照**作可比数据。
- **B2 静态段**：定位 base01、vbase01 本地构建的 `vmlinux`（按 docs/14、15 记录的路径，找不到则标“无”，不猜）；用对应 GBS 根平台 `readelf`/`size` 复算 06 第 2 节的常驻段表（两套）；另从既有启动日志取 `Memory:` 行（kernel code/rodata/rwdata/bss/reserved/cma-reserved）。若任务2的 GCC 基线构建产物（f240c280）仍在本地，同样复算一列作为 GCC 参照，并标明它与 0fac5de6 只差 ARM_PMUV3；不在则引用 06 的既有数值并标“历史值”。
- **B3 工具**：`tools/kmem_ledger/kmem_ledger.py`（仅 Python 标准库），输入一个快照目录，输出 JSON 与 Markdown。必须包含：
  - 类别：静态映像（来自 ELF 或 Memory 行）、memblock reserved、Slab（SReclaimable/SUnreclaim）、KernelStack、PageTables/SecPageTables、Percpu、VmallocUsed（注明含模块页）、模块 core 合计（/proc/modules）、zram 池（mem_used_total）、CMA 已用、GPU/驱动 BO、Shmem（注明与 GPU GEM 重叠）、Unevictable/Mlocked。
  - 至少三种“内核内存”定义并列输出，公式写进输出：K-A 仅内核自身（静态+reserved+Slab+KernelStack+PageTables+Percpu+VmallocUsed）；K-B = K-A + zram 池 + 驱动持有的 CMA/GPU（标重叠）；K-C = MemTotal − MemFree − (Active+Inactive 文件页) − AnonPages − Shmem 的残差法（标明这是残差，不是账目）。
  - 重叠与缺失：任何输入缺失时该类别输出 `null` 和原因，不以 0 代替；每个数字带来源文件:行号。
  - 单元测试 `tools/kmem_ledger/test_kmem_ledger.py`：合成快照覆盖正常、缺文件、字段缺失、单位换算。测试必须通过。
- **B4 试算**：对 SR 与类产品各 3 轮（任务27b、28 r3 的首快照）运行；给出每轮值、均值、极差。只作预备数据，不作优劣结论（同 v5 2.5）。
- **B5 报告**：`docs/30_kernel_memory_ledger.md`（公开）：方法、三种定义、两套 RPi4 数值、无法归属的残差及原因、对产品板只读快照需要采集的文件清单（不写产品数值）。按进程明细若需引用，只放 `vendor_local/task30/`。

### C. 配置审计（只读）

- **C1**：对两套最终 .config（来源路径写入报告，例如 `evidence/task5b/qb_arm-rpi4.config` 及 vbase01 构建根中的最终 .config），列出以下选项的取值：DEBUG_INFO_BTF(_MODULES)、KALLSYMS/KALLSYMS_ALL、LATENCYTOP、FUNCTION_TRACER/GRAPH、KPROBES、KFENCE(_NUM_OBJECTS)、PAGE_OWNER、PAGE_EXTENSION、SLUB_DEBUG(_ON)、DEBUG_KMEMLEAK、LOCKDEP、MEM_ALLOC_PROFILING、DEBUG_PAGEALLOC、LOG_BUF_SHIFT、LOG_CPU_MAX_BUF_SHIFT、KSM、ZRAM*、LRU_GEN*、CMA*、SWIOTLB*、VMAP_STACK、STACKPROTECTOR*、CC_OPTIMIZE_FOR_*、LD_DEAD_CODE_DATA_ELIMINATION、TRIM_UNUSED_KSYMS、THUMB2_KERNEL、ARM_LPAE、VMSPLIT_*、FLATMEM/SPARSEMEM*、MODULE_UNLOAD、MODULE_COMPRESS*、ARM_MODULE_PLTS、UNWINDER_*、HZ*、PREEMPT*。已有 06/v5 估算的附上估算值并标“估算（f240c280）”。每个配置文件注明编译器（CC_IS_CLANG/CLANG_VERSION/GCC_VERSION）；若任务2的 GCC 最终 .config 仍在，列出 GCC 与 LLVM 最终配置的差异（预期只有编译器探测类选项），逐项说明。
- **C2 THUMB2_KERNEL 可选性**：在 `temp/task30/src_sr/`（`git archive 0fac5de6` 导出）中，以 SR 最终 .config 为输入，`O=temp/task30/thumb2_cfg`，通过平台工具执行：开启 THUMB2_KERNEL 后 `olddefconfig`。报告：THUMB2_KERNEL 最终是否为 y；若不能，给出阻止它的依赖链（Kconfig 文件:行号）；若能，给出与原配置的完整 diffconfig（哪些选项随之改变，例如展开器、帧指针、FUNCTION_TRACER 相关）。另统计 `arch/arm` 下含 `.arm` 指令或 `ARM(`/`THUMB(` 宏的文件数作为汇编迁移面参考（只计数与列文件，不评判）。不编译。

### D. 类产品模拟覆盖度盘点（只读，输出仅内部）

- **D1 已移植内容**：`git -C $WS/linux-rpi log --reverse --format='%H %ad %an | %s' --date=short 0fac5de6a63091d141ad1cd3ed9d9e92b8dde708..b11f669e0cb1c1e26d878430b998d6486c5476a1`；逐提交 `git show --stat --format=` 的文件清单；两个提交上 Kconfig 符号集合之差（`git grep -h -E '^[[:space:]]*(menu)?config ' <SHA> -- '*Kconfig*'` 后 sort/comm）。只用 log/show/grep/ls-tree，不 checkout、不改工作树。
- **D2 配置差异**：SR 与类产品两份最终 .config 的 diffconfig（平台工具或纯文本比较），每个差异项标注来自哪个移植提交（能对应则写，不能则写“未对应”）。
- **D3 来源与范围**：读 `vendor_local/V1_report.md`、`V2_report.md`（及其引用的本地清单），整理：厂商代码/补丁当时从哪里取得（路径、方式、日期）；第一批移植了哪些特性；当时明确“未移植/推迟/不适用”的特性及原因；“产品配置仍待核实”（任务11）后来是否有结论。找不到的写“报告中未记载”，不猜。
- **D4 结论表**：`特性 | 已移植(提交) / 未移植 / 不确定 | 是否影响内存或体积 | 是否在 RPi4 上可用(有无硬件依赖) | 证据`。另写一段：现有类产品基线能代表产品内核的哪些方面、不能代表哪些方面。
- 输出：`vendor_local/task30/sim_coverage.md` 及原始清单；公开层只在 STATUS 写一句“类产品模拟覆盖度盘点完成，详见本地报告”。产品侧新增 Kconfig 与改动清单由 PM 另经内部渠道取得，PM 负责交叉对照，Codex 本轮不需要也无法访问。

## 5. 收集与证据要求

- 每一步记录：命令、退出码、输出文件路径、SHA-256；估算与实测分开标注。
- 公开证据（<1MB 文本）放 `evidence/task30/`；内部明细放 `vendor_local/task30/`。
- 结论附 文件:行号 或命令输出；拿不到的写明原因与已尝试的命令。

## 6. 停止条件

- 输入包 SHA 不符；目标路径已有同名且内容不同的文件；公开检查命中；推送被拒；需要 sudo 或凭据；资源包装不可用；发现 main 上有更新任务号。
- B2 找不到 vmlinux、C2 缺平台工具：该子项标“无法完成”并继续其他子项。

## 7. 清理

- 只删除本任务新建的 `temp/task30/src_sr/`、`temp/task30/thumb2_cfg/`、`temp/task30/incoming/x/`；保留 zip 原件与所有证据。不清理其他任务的产物。

## 8. 推送与产物

- 公开：`docs/pm/**`、`docs/30_kernel_memory_ledger.md`、`tools/kmem_ledger/**`、`evidence/task30/**`、`docs/STATUS.md`、`docs/RULES.md`。两次提交（A；B+C+D 的公开部分），均普通推送 main。
- 内部：`vendor_local/pm/**`（含 archive 快照）、`vendor_local/task30/**`（含 D 部分 sim_coverage.md）。

## 9. 最终报告格式

1. 步骤表：A0–A5、B1–B5、C1–C2、D1–D4，每项 状态（完成/部分/跳过/停止）、关键输出路径、退出码。
2. 账本结果表（两套 × 三定义 × 3 轮，含 null 及原因）与残差说明。
3. C1 选项表（含编译器列）；C2 结论与 diffconfig 路径。
3b. D4 结论表摘要（只写在内部报告中；公开报告只写一句）。
4. **备份回执**：(1) 已保存文件路径与版本；(2) GitHub commit SHA 与 `ls-remote` 核对结果；(3) 内部快照路径与 SHA256SUMS 复核结果；(4) 未备份项及原因；(5) A5 恢复检查结果（逐项）。
5. 未确认项、偏差、需要 PM 裁决的问题。
