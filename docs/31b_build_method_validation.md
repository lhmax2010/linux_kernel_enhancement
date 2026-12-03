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

## 2026-12-02 续2：固定源已建立，认证门槛停止

r10、r11分别完成SHA256SUMS校验、预期旧SHA核对、旧版归档和逐文件回读；提交分别为`300da9dcee32b795f2fea5195ac196c49137962a`、`8d1270de3b022d6d0137a44631ad7d75382c66b3`，已推送并核对。原始评审文件未改动。任务32更新仅落地。

按顺序查找同一官方快照路径，未找到可验证来源后采用PM批准的本地固定源：任务9实际已安装119包，RPM头逐项一致、0缺失；本地仓库共136包，位置`temp/task31/fixed_repo/task9_r11`。repomd SHA256为`41459f97ece2befdfbf9dd516bfca910a1c6c6554b851b4d39c39ce1cebd90d4`，build.conf SHA256为`4f9f17e1e3aa7d97b4018c7925491502882c3c1b767735e7b8bb3df1b9d4d489`。身份依据为任务9已安装包清单，不宣称与失效快照的元数据字节相同。GCC14.2.0、Clang/LLD22.1.8符合版本门槛。

B0′成立。随后在固定tmux同一窗格、先C-u再检查SUDO_OK，认证未通过，按任务单停止。未启动导出/GBS/构建，未删除任何目录。需用户在原窗格重新认证后再继续B2。

|格|df记录|结果|
|---|---|---|
|任务9完整参照|历史产物；未新建完整格|保留|
|B2 LLVM最小|认证停止时197108224000 B（183.571GiB）；尚无构建开始/结束读数|未运行|
|B3 LLVM复用|N/A，未到达|未运行|
|B4 GCC最小|N/A，未到达|未运行|

等价性和各格测量值仍为N/A，不能标为通过。固定源、配置解析与执行明细仅见本地记录；本轮没有板上操作或源码推送。

## 2026-12-02 续2：认证恢复后的B2启动

用户重新认证并自行临时延长时效5小时。固定窗格先C-u、再检查SUDO_OK，通过后立即启动B2；窗格文本未保存。最小spec本地提交`975b84700c51912a568fdbc2aa07f8149e706c8f`，以`0fac5de6`为基准，仅裁去RT、perf、bpftool及BTF头生成/打包；普通版内核配置合并和编译命令保持原样。主源码工作树未切换或修改。平台rpmspec（GCC/Clang）解析、bash -n和ShellCheck均通过。

固定本地源通过GBS的绝对目录路径引用，显式使用保全的build.conf；`--define '_smp_mflags -j4'`、`--threads 1`，资源scope限制400%CPU/8GiB，nice10/ionice3。B3拟复用同一根并加--noinit，B4新建独立GCC根；均受前一格结果和逐格空间门槛约束。

PM追加裁决：任务9内核.cmd未保存，不再寻找。B2改为与base01逐个SHF_ALLOC段大小/内容SHA-256及nm符号名/大小比较；预期时间、版本字符串、build-id差异单列解释，其余无法解释即停止。B2/B3比较20个C对象和全部汇编对象.cmd；B4仅留存。

### B2结果及等价性门槛停止

B2于2026-12-02 14:46:47 UTC启动、16:00:55 UTC完成（原始日志使用Asia/Shanghai）。export和kernel均OK、退出0；无CREDENTIAL-STOP、无ACTIVE-OR-RESIDUAL残留。导出审计AUDIT-EXIT=0，Issues为空。Clang/LLD均22.1.8。独立导出墙钟9:30.56、峰值RSS774,604KiB；GBS墙钟1:03:07、峰值RSS2,577,008KiB。

参照vmlinux来自保留的任务9devel安装树；其符号表使用任务9同次devel-debuginfo RPM补足，RPM SHA与任务9清单一致、两者build-id同为`a277cf6a873e2b8a112d48b6f9e76e3e342f7c1c`。未再查找任务9内核.cmd。

配置逐字一致，SHA256 `62e3b8512d8bd4a336410a9468afd8c1ed338b9030dc69c754dbccf888617ba5`。两边均37个SHF_ALLOC段：21个内容SHA相同、16个不同；只有.BTF大小减少48B，其余36个段大小相同。符号各113,193条，全部名称及数量一致；大小仅linux_banner 140→129B、vermagic 71→60B变化，均与版本后缀长度11字节相符。完整逐段大小/SHA和符号差异见[段表](../evidence/task31b_cont2/B2_alloc_sections.tsv)、[符号表](../evidence/task31b_cont2/B2_symbol_size_diff.tsv)。

多数代码/数据差异可对应到相同字符串或符号的地址变化；平台反汇编样本支持ARM MOVW/MOVT装载地址发生变化。但没有完整证明所有差异仅由版本串/时间戳引起：.rodata、BTF内容以及少量代码差异尚未闭合。**因此B2构建成功，但等价性未证明；按PM停止条件，不生成equivalence.OK，不启动B3/B4，不重跑。** 这不等于已证实内核语义不同。后续需PM决定是否进一步审查版本字符串引发的链接布局/BTF类型去重，或另行批准同release的对照；本轮未执行额外构建。

|测量项|任务9 base01|B2最小spec|
|---|---:|---:|
|常驻段合计 B|35,629,293|35,629,245|
|常驻跨度 B|40,217,744|40,217,744|
|跨度减常驻段 B|4,588,451|4,588,499|
|.text B|19,870,632|19,870,632|
|.rodata B|5,161,197|5,161,197|
|.ARM.unwind_tab B|523,164|523,164|
|.ARM.unwind_idx B|516,176|516,176|
|.BTF B|6,478,374|6,478,326|
|zImage B|14,906,368|14,906,840（+472）|
|52个树内模块ALLOC合计 B|本轮未复测|1,411,760|

跨度减段和不是独立证明的纯对齐填充，包含链接布局中的空隙；逐段间隔与System.map锚点仅本地测量JSON。B2未新增任何配置优化，48B不能作为优化收益。zImage SHA256 `194f9bce892c44ba02cf76519013a236951cbba15121eb1d9d2bde0db535f8eb`。产物保全位于`temp/task31/results/llvm_0_min/`：6,582个文件逐项源/副本SHA核对，包括6,518份.cmd和52个.ko；7个RPM（含SRPM）记录NVR/VCS/SHA。

|格|开始可用空间|结束可用空间|结论|
|---|---:|---:|---|
|B2|220839100416 B（205.672GiB）|508355428352 B（473.443GiB）|构建OK，等价性门槛未闭合|
|B3|N/A|N/A|未启动|
|B4|N/A|N/A|未启动|

本轮未删除目录；df变化属于共享文件系统，不能归为本任务释放。普通用户du遇到root、var/cache/ldconfig、usr/share/upgrade三个不可读目录，当前根占用只取得下界6289244160B（5.857GiB），不能作为完整S或B4空间门槛。未为此增加sudo操作。构建警告原文与结束状态见[evidence/task31b_cont2](../evidence/task31b_cont2/B2_summary.json)。

## r12 / B3：构建标识匹配与等价性门槛（2026-12-03 UTC）

r12的SHA256SUMS全部通过，71个清单条目回读核对，11个SUPERSEDES条目先核对r11旧SHA并归档（公开6、内部5），其余相同内容保持。公开落地提交`6961f73e61ab48d33ec705fdcf1bdc151e38db15`已推送核对。r12判B2为布局等价，覆盖上节历史停止记录，允许B3；不等同于B2字节等价。

在独立最小spec工作树建立本地`lko/t31m-v0-identity`，提交`f7e9cb42154d713b0fcc8f119715326bd3c784e7`。只修改spec中的版本后缀、标识及对应RPM路径，不改内核源码或配置；主linux-rpi工作树未切换。与base01一致的标识是`-lko-base01`、`abuild@linhao-linux`、构建序号1、`Tue Nov  3 16:48:07 UTC 2026`。启动脚本仅为B3选择这个本地提交/ref，其余格仍固定原最小spec提交。bash -n通过；本轮shellcheck未安装，未宣称重新执行。

用户已认证；固定t31bc:0.0中先C-u再检查SUDO_OK，通过后立即启动B3。窗格内容未保存或转述。构建仍使用本地固定源，在B2同一根加`--noinit`，CPUQuota400%、MemoryMax8GiB、nice10、ionice3、单GBS线程、make -j4。

### 结果

2026-12-03 04:08:49–04:50:06 UTC，整体41分17秒。export/kernel均OK、退出0；导出审计AUDIT-EXIT=0；结束后原进程组无活跃成员、credential_seen=0。独立导出time墙钟5:22.80、峰值RSS796416KiB；GBS墙钟35:07.00、峰值RSS2574448KiB。平台clang/ld.lld均22.1.8；B2/B3实际安装包NVR多重集合均130条、零差异。

配置仍逐字一致（SHA256 `62e3b8512d8bd4a336410a9468afd8c1ed338b9030dc69c754dbccf888617ba5`）。6518份.cmd、52个树内.ko及vmlinux/System.map/Module.symvers/zImage等已经保全，源/副本SHA逐项核对。新zImage为14,906,432B，比base01多64B，SHA256 `96d5cc65b15013e58ec58cf3324aaff374b68fe1419c229940ab2b3a574f1288`；不能以压缩文件体积接近替代等价性。

|检查|结果|判定|
|---|---|---|
|37个SHF_ALLOC段大小|36相同，.BTF少24B|仅大小不足以通过|
|37个段内容|24相同、13不同，其中10个不在允许例外中|不通过|
|113193条符号名/大小及数量|全部相同|通过|
|B2/B3 .cmd：20个C对象、全部78个汇编对象|98个命令逐字相同，0新增汇编对象|通过|
|平台pahole排序结构体输出|两边7,494,737B逐字相同|仅覆盖其结构体输出|
|完整BTF类型图及多重集合|145996对145995，少一个111元素数组类型|不通过，不能只解释为类型顺序|

不在允许例外中的10段为：`.text`、`.rodata`、`.data`、`.init.text`、`.init.data`、`.init.arch.info`、`.init.proc.info`、`__ksymtab`、`__ksymtab_gpl`、`__param`。另外`.BTF`、`.BTF_ids`、`.notes`不同。完整大小/内容SHA见[B3段表](../evidence/task31b_cont2/B3_alloc_sections.tsv)，[符号差异表](../evidence/task31b_cont2/B3_symbol_size_diff.tsv)仅表头。

**依r12硬门槛停止：B3构建OK，但不具备字节等价验收；没有生成B3的equivalence.OK，不启动B4，不追加构建或修改源码重试。** 这也不等于已证明运行语义不同。

### 已定位的一项标识副作用

`0fac5de6:init/Makefile:30–49`用相同KBUILD变量生成临时`init/utsversion-tmp.h`，而55–61行仅对最终`include/generated/utsversion.h`补自动版本/时间。`init/version.c:44–54`先定义weak版本，再由`init/version-timestamp.c`提供最终strong版本。因此，统一export时间/序号同时改变了临时弱数据，不仅改变最终展示的构建串。

实际`.rodata`偏移111处：base01临时串以`# SMP`结尾（含NUL共111B），B3临时串也带最终序号/日期，变成140B；偏移1152508处的最终strong串两边同为140B且相同。这与B3少掉的111元素BTF数组类型吻合。证据见[标识差异](../evidence/task31b_cont2/B3_identity_explanation.json)。这解释了具体差异来源，但未逐字闭合全部段，不豁免停止条件。

后续若PM允许再验证，需要只固定最终UTS版本目标，保留临时weak版本的原始生成方式；本轮仅记录方向，没有执行该改法。B2的48B差异也包含111与140元素的两个数组记录，不应把全部BTF差异直接归因为并行顺序。

pahole为v1.29。已记录的make -j4、CONFIG_PAHOLE_VERSION=129及Makefile.btf规则推导出`pahole -J -j4 --btf_features=encode_force,var,float,enum64,decl_tag,type_tag,optimized_func,consistent_func,decl_tag_kfuncs --lang_exclude=rust .tmp_vmlinux1`（LLVM_OBJCOPY=llvm-objcopy）；未用`--reproducible_build`。15秒进程轮询没有捕获短时pahole argv，因此此处明确为日志/源码复原，不冒充进程trace。BTF kfunc标注和辅助工具Missing build-id提示也出现在B2，未作源码修复；警告原文单独保全。

|格|开始可用空间|结束可用空间|结果|
|---|---:|---:|---|
|B3|473436753920B（440.922GiB）|473220440064B（440.721GiB）|构建OK，等价性失败|
|B4|N/A|N/A|因B3门槛未通过而未启动|

本轮未删除任何目录。普通用户du仍有三个不可读目录，复用根占用只取得下界6,289,084,416B；没有用此下界作B4门槛，也没有追加sudo查询。所有停点、日志、产物与私有分析留存；用户应撤销本次临时sudo有效期配置`/etc/sudoers.d/lko-tmp`。
