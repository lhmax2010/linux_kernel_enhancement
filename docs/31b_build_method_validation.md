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
