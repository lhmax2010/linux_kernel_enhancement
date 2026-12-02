# 任务31b v2：评审落地与构建门槛记录

记录日期：2026-12-02（UTC）。执行依据：[任务单](pm/tasks/T31b_codex.md)。

## A：r5落地

只使用r5输入包，移入temp/task31/incoming_r5，SHA256SUMS全部通过。38个文件逐字回读通过：8个SUPERSEDES先验证预期旧SHA并归档，9个NEW、21个UNCHANGED。未使用r4包。
公开PM记录提交eec1bf57315bceb33ab410e86a79d67de8258dea已推送并核对远端；39个PM文件的本地快照与14个恢复入口检查通过。本机快照不等于异地备份，异地备份仍待指定。

## R：评审与勘误

|公开文件（docs/reviews/）|结果|命中行号|
|---|---|---|
|design_v5_review_claude_20261202.md|通过；正文不改|无|
|design_v5_review_codex_20261202.md|通过；正文不改|无|
|design_v5_review_kimi_20261202.md|不提交；保持未跟踪原件|11、127|
|design_v5_review_kimi.md|不提交；保持未跟踪原件|11|

四份韩文检查均无命中。公开证据只记检查结果和行号，不公布敏感命中内容。身份与检查结果见[review_admission.json](../evidence/task31b/review_admission.json)。三份内部评审仅记录路径、字节数和SHA，未复制、未暂存或提交。根目录ToolChain.cpp不存在。

[任务29勘误](29_readonly_inventory.md)仅追加新节，原文保留：MGLRU软限制仍影响全局回收的memcg遍历顺序，不能等同于按超额量定向回收。[固定源码证据](../evidence/task31b/soft_limit_source_excerpt.txt)来自0fac5de6。

## B：停在空间门槛

2026-12-02T11:37:52.204781+00:00：可用123180019712字节（114.72GiB），门槛322122547200字节（300GiB），不足185.28GiB。见[df原始输出](../evidence/task31b/disk_gate.txt)和[结构化结果](../evidence/task31b/disk_gate.json)。按B0停止条件未继续；未清理已有目录。

固定快照URL、repomd SHA和工具链NVR：未执行本轮核对，不能把旧构建根记录当成本轮结果。未创建新配置或最小spec提交，未启动tmux、GBS或sudo认证，未发送信号。

|格|结果|resident/span/align_pad|text/rodata/unwind_tab/unwind_idx/BTF|zImage/模块ALLOC|墙钟/磁盘占用|
|---|---|---|---|---|---|
|llvm/0完整|未运行：B0停止|N/A|N/A|N/A|N/A|
|llvm/0精简|未运行：B0停止|N/A|N/A|N/A|N/A|
|llvm/0复用精简环境|未运行：B0停止|N/A|N/A|N/A|N/A|
|gcc/0精简|未运行：B0停止|N/A|N/A|N/A|N/A|

B2/B3等价性、GCC/LLVM逐段差异没有新产物可比较；不宣称通过，不以零代替缺失值。31c其他格未运行。需要先满足可用空间门槛再继续本轮构建任务。


## 2026-12-02 续 v2.1：当前执行结果

r8已按用户指令丢弃；r6、r7、r9各自SHA256SUMS通过，逐版按预期旧SHA归档和放置，分别提交后统一推送并核对。任务32 v3仅落地，等待产品板IP，不执行。

|包|提交|
|---|---|
|r6|d2a9931（完整SHA见Git历史）|
|r7|2bff477（完整SHA见Git历史）|
|r9|9fab5b13782fdcda7e2633fe0513a77bb132d5dd|

K：两份Kimi原文原样备份到内部目录；仅替换先前命中的第11/127行和第11行，并加原文SHA/行号头说明，其他正文逐字不变。脱敏副本韩文和内部词表扫描均零命中，提交948ade7。原先三份内部评审未改动。

S：两次历史df可用空间下降7,944,429,568字节（7.3988266GiB）。扫描工作区现存文件的mtime/ctime，窗口内命中项当前分配共1,228,800字节，不能解释7.40GiB下降；缺少旧目录大小快照，另有44个不可读路径，无法唯一归属。df统计整个/home文件系统；不能把同分区其他任务当作已证明原因。完整前10路径组、大小/所有者/mtime与命令输出仅保存在本地执行报告。

8个历史根已登记，任务9强制保留；7个候选根的285个文件已复制到temp/archive_roots，合计3,089,286,848字节，每项源/副本SHA一致，源size/mtime未变化。候选根可读范围未找到另放的Git仓库/证据等非构建数据，但root等普通用户不可读目录还需确认；不据此擅自删除。

固定tmux已创建，用户尚未回复“已认证”；未向其发送sudo命令，删除清单为空。待认证后按用户规定先在同一窗格执行sudo -n true并观察SUDO_OK，再完成不可读路径核对和逐根删除；禁止在会话外sudo、禁止发信号。缓存、仓库、工具链和归档均未删除。当前不是任务完成状态。

B0：既有证据evidence/task24/tool_packages.json对应的固定base地址：
`https://download.tizen.org/snapshots/TIZEN/Tizen/Tizen-Base-Toolchain/tizen-base-toolchain_20261030.120529/repos/standard/packages/repodata/repomd.xml`
在2026-12-02T13:08:38Z返回HTTP404。按快照不可访问停止条件停止B，未下载到repomd，未验证本轮工具链NVR，未生成固定仓库配置、最小spec或启动构建。可选后续由PM提供相同快照的有效固定镜像地址并核对元数据，或另行批准新的固定快照后重新做工具链/参照差异核验；本轮未自行选择。

本轮不再新建完整spec参照根；B2/B3/B4均未运行，等价性、resident/span/align_pad、各ALLOC段、zImage、模块ALLOC、耗时和构建根增量全部N/A。不能以静态配置解析替代完整构建验证。

## 2026-12-02 续 v2.1：S清理收尾

上述等待认证记录为历史状态。用户随后完成认证，固定会话检测SUDO_OK通过；七个候选scratch构建根逐个删除，退出码均0、删除后路径均不存在。每次删除前重验源/副本SHA及进程引用、挂载；此前不可读范围未发现额外非构建资料。任务9参照根保留，GBS父级仓库/缓存、独立工具链、源码和archive_roots保留。未操作其他任务进程或发送信号。

共保全285个文件、3,089,286,848字节。删除前可用92729995264 B（86.362GiB），最后一根删除后121528315904 B（113.182GiB），净增加26.821GiB；共享文件系统有其他活动，此差值不是独占释放量。完整逐根路径、df、退出码和SHA在本地执行报告。

A/K/S完成。B0固定快照仍为HTTP404停止，B2/B3/B4未执行、等价性未验证；不会自动换源。任务32仍等待产品板IP。
