# 任务31：K2 静态体积矩阵方案、账本修正与采集入口

2026-12-02 UTC。**仅配置解析、脚本静态检查和离线账本试算完成；没有运行新构建/采集脚本，没有GBS、sudo、开发板或Gerrit操作。构建执行属于待PM审核的任务31b。** 设计v5及评审文件不改。

## 1. r3落地与恢复

输入r3 ZIP SHA-256：`b65800bd0e6198e73d07c820fcf9acffb538c6de74a9adfb8f762e98184bcd4f`；已移动，Downloads无副本。SHA256SUMS全部通过；29个清单文件逐文件cmp，8个SUPERSEDES逐一核对旧SHA后归档、7个NEW放置、14个UNCHANGED回读。旧版归档和30文件PM快照都通过sha256sum -c。

公开A提交 `e549f49b3b3084ac9b9b3266a78ae8c231666147` 已推送并ls-remote一致；公开关键词及韩文检查0命中，RULES/STATUS只查本次增加行。15项恢复路径存在，HANDOFF→DECISIONS→TASK_LEDGER→DOCUMENT_INDEX→会话→RULES/STATUS→设计/盘点链可用。r3原文的main SHA及“待备份”是PM成稿时的历史值，保留原件；本报告和本地回执记录实际完成状态。本机快照不等于异地备份，异地位置仍待用户指定。

## 2. 基线、工具与变体定义

全部分支基于SR `0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`，只创建本地`lko/t31-v*`引用；内核主工作树HEAD仍为`8c8f2429401d6b282373e58b73399801a9486d5b`且干净。未checkout、未修改tizen或sandbox。配置解析使用只读GBS根、平台qemu-arm/make/bash/python，复用平台fixdep/conf；HOSTCC/HOSTCXX/HOSTLD=/bin/false，禁止重编宿主工具。输入按spec普通版的defconfig（无RT片段）；本次没有调用任何内核编译目标。逐格完整配置及运行命令留本地，公开只提交差异和校验值。

只读平台版本实测：GCC14.2.0；Clang/LLD22.1.8。见[版本证据](../evidence/task31/gcc_gcc_version.txt)、[Clang](../evidence/task31/llvm_clang_version.txt)、[LLD](../evidence/task31/llvm_ld.lld_version.txt)。这证明配置解析所用工具，不证明未来新GBS根的版本。两个GBS配置均指向reference滚动仓库；任务31b必须先锁定/核实仓库工具链，不能仅用配置SHA相同代替版本一致性。

|ID|变化/适用|配置解析结果|相对各自编译器0的差异数|
|---|---|---|---:|
|0|GCC、LLVM基线|通过；LLVM配置与任务9base01逐字一致|0|
|1|THUMB2_KERNEL=y，两编译器|通过|5|
|2|CC_OPTIMIZE_FOR_SIZE=y，两编译器|通过|-Os choice共2|
|3|FUNCTION_TRACER=n，两编译器|需同时关闭STACK_TRACER，最终通过|13|
|4|LLVM全内核C对象追加-Xclang -mframe-pointer=none|配置不变；机器码待构建核验|0|
|5|LLVM TLS探测按实际架构补-march|CC_HAVE_STACKPROTECTOR_TLS与STACKPROTECTOR_PER_TASK均y|2|
|6|LATENCYTOP=n、KALLSYMS_ALL=n，两编译器|通过，另带出SCHEDSTATS=n|3|
|7|Thumb-2 + -Os，两编译器|通过|7|

实际14格结果和哈希：[config_results.json](../evidence/task31/config_results.json)。意外联动不能以“仅目标开关变化”掩盖，逐项如下：

- ID1：THUMB2_KERNEL n→y；HAVE_OPTPROBES、OPTPROBES y→未输出；OABI_COMPAT、UNWINDER_FRAME_POINTER n→未输出。`arch/arm/Kconfig:125,1137–1141,1183–1185`及`arch/arm/Kconfig.debug:57–61`。n/不可见区别保留，ARM_UNWIND仍y。
- ID2：CC_OPTIMIZE_FOR_PERFORMANCE y→n与SIZE n→y是互斥choice（`init/Kconfig`）。
- ID3首次只关FUNCTION_TRACER，结果无差异，**不是成功关闭**；证据[initial](../evidence/task31/config_results_initial.json)。`kernel/trace/Kconfig:316–319`的STACK_TRACER select覆盖了请求。后续本地提交额外关STACK_TRACER，最终两项y→n；BUILDTIME_MCOUNT_SORT、DYNAMIC_FTRACE、DYNAMIC_FTRACE_WITH_REGS、FTRACE_MCOUNT_RECORD、FTRACE_MCOUNT_USE_RECORDMCOUNT、FUNCTION_GRAPH_TRACER、FUNCTION_PROFILER、TASKS_RUDE_RCU y→未输出；FTRACE_RECORD_RECURSION、FTRACE_SORT_STARTUP_TEST、KPROBE_EVENTS_ON_NOTRACE n→未输出。相关依赖见kernel/trace/Kconfig、kernel/rcu/Kconfig:109。FTRACE及KPROBES未整体关闭，不能把收益叫“全部追踪开销”。需PM接受这一不可分的最小关项组合。
- ID4：顶层Makefile原有`KBUILD_CFLAGS += $(KCFLAGS)`处末尾追加两个前端参数，只影响内核/模块C对象，不修改perf或spec；只允许LLVM格使用此分支。`.cmd`逐个核对最终有效参数，特别检查kernel/sched自有-fno-omit-frame-pointer；反汇编/IR和EHABI才是省略帧指针生效的证据。保留FUNCTION_TRACER=y。本轮未做对象级核验，不能承诺安全运行。T31指定从原基线单变量比较；v5要求在TLS修复后再测帧指针，**4+5组合未擅自加入**，需PM决定后续增补。
- ID5：arch/arm/Kconfig按v5 3.1.2三条default改写TLS探测，armv7和armv6k分支各带相应-march，其余保留原fallback，非手工强置隐藏符号。最终只新增CC_HAVE_STACKPROTECTOR_TLS=y、STACKPROTECTOR_PER_TASK=y。后续`.cmd`必须出现tls guard和实际任务偏移；反汇编核对TPIDRURO读取而非全局guard。
- ID6：lib/Kconfig.debug:1804–1813 LATENCYTOP select KALLSYMS_ALL/SCHEDSTATS；另一个select来自LOCKDEP(:1506)，本配置未开启；这次KALLSYMS_ALL确已n，SCHEDSTATS也n。该收益包含调度统计裁剪，不能全部归因于符号表。
- ID7：ID1和ID2的配置差异并集；体积收益是否可加仍需构建测量。

### 本地分支与完整diffconfig

|ID|本地分支|完整SHA|补丁|
|---|---|---|---|
|0|lko/t31-v0|`0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`|[diff](../evidence/task31/variant0.patch)|
|1|lko/t31-v1|`61272221b1a7d1ed3250bfb10bbf0511f45c8b1a`|[diff](../evidence/task31/variant1.patch)|
|2|lko/t31-v2|`b1af4ab244299a1b460884fd86e2877efa9cbe3a`|[diff](../evidence/task31/variant2.patch)|
|3|lko/t31-v3|`d2f08d9df616ad38c874ca05afd370ac708b218c`|[diff](../evidence/task31/variant3.patch)|
|4|lko/t31-v4|`79af6c798696a51845a9dc8e2d3a63a09db721a4`|[diff](../evidence/task31/variant4.patch)|
|5|lko/t31-v5|`d781c66e8f911a0112c1602421c61443e396deb5`|[diff](../evidence/task31/variant5.patch)|
|6|lko/t31-v6|`c79013d11b3ce367514ab247be31f9a281340350`|[diff](../evidence/task31/variant6.patch)|
|7|lko/t31-v7|`b6fbf1cff09c06988043edad3737828920d000b9`|[diff](../evidence/task31/variant7.patch)|

|格|配置差异|exit|
|---|---|---:|
|gcc/0|[diffconfig](../evidence/task31/diffconfig_gcc_0.txt)|0|
|gcc/1|[diffconfig](../evidence/task31/diffconfig_gcc_1.txt)|0|
|gcc/2|[diffconfig](../evidence/task31/diffconfig_gcc_2.txt)|0|
|gcc/3|[diffconfig](../evidence/task31/diffconfig_gcc_3.txt)|0|
|gcc/6|[diffconfig](../evidence/task31/diffconfig_gcc_6.txt)|0|
|gcc/7|[diffconfig](../evidence/task31/diffconfig_gcc_7.txt)|0|
|llvm/0|[diffconfig](../evidence/task31/diffconfig_llvm_0.txt)|0|
|llvm/1|[diffconfig](../evidence/task31/diffconfig_llvm_1.txt)|0|
|llvm/2|[diffconfig](../evidence/task31/diffconfig_llvm_2.txt)|0|
|llvm/3|[diffconfig](../evidence/task31/diffconfig_llvm_3.txt)|0|
|llvm/4|[diffconfig](../evidence/task31/diffconfig_llvm_4.txt)|0|
|llvm/5|[diffconfig](../evidence/task31/diffconfig_llvm_5.txt)|0|
|llvm/6|[diffconfig](../evidence/task31/diffconfig_llvm_6.txt)|0|
|llvm/7|[diffconfig](../evidence/task31/diffconfig_llvm_7.txt)|0|

## 3. 推荐构建流程与资源预算（估算，待31b）

采用任务9已跑通的**本地commit + GBS普通初始化，每格独立root，串行**。源码路径仍是linux-rpi，但GBS显式--commit取本地变体，不切换主工作树。每格保留完整root和日志，不复用会覆盖上格同NVR产物的仓库；不使用未经本矩阵验证的--noinit。省去树外模块source/模块两包；这些用于部署ABI，不参与内核静态体积归因。本矩阵产物不能直接作为合格部署包。

不修改spec任何行为。原spec同时构建普通/RT、perf、bpftool、dtbs及打包；**本矩阵只分析普通版，RT仍是沿用spec产生的副产物**。跳过RT或perf虽然可能更快，但需要额外spec分支及新的等价性验证，不在本次实现；若PM要节省这部分时间，应另批最小spec补丁。perf内部-j20历史偏差保持不变，但受整个scope的4CPU/8GiB限制。

任务9实测完整kernel RPM墙钟2:09:25、最大单进程RSS2,607,444KiB（不是全进程总峰值）。本轮由-j10改-j4、CPUQuota400%，取保守估算每格3–6小时（普通/RT均构建、包含导出/依赖/打包）；Thumb/-Os/追踪/TLS等没有已测加速系数，均按同一区间，不把节省体积当作节省构建时间。14格合计42–84小时串行，认证等待另计。每格暂预留60–100GiB，14格保留合计840–1400GiB；这是容量预算不是实测，31b前先df及首格峰值复核，空间不足停止由PM安排分批归档，脚本不自动删除历史root。

两路并行在理论上可各-j2并共享4CPU/8GiB父scope，但链接峰值尚无总RSS证据，且两个子scope各8GiB会突破总预算；本版以全矩阵FD8锁强制串行。未来若验证可并行，必须共同父scope且总jobs不超过min(4,nproc/2)，不能简单开两个本脚本。

每格脚本前台仅一次sudo -v，由用户在tmux认证，最多14次认证调用；实际密码提示取决于缓存。GBS的3分钟认证维持依赖控制终端，须保持tmux会话。代理本轮不启动。失败/凭据提示/STOPPED-JOB/残留后不继续、不重跑、不发信号；残留观察5分钟，ACTIVE-OR-RESIDUAL不能当作完成。外部路径find无法覆盖root所有文件/已删/深层路径，输出不能证明绝无外部写入；导出trace才按flags/白名单严格判定。

LLVM0不复用任务9产物作为正式配对格：本次解析配置虽与base01相同，但base01有后缀、构建时刻/仓库漂移、全局环境与未来RPM可能不同，尚不能证明字节等价。任务9仅作历史参考，建议重建LLVM0。因此没有将f240c280的GCC旧产物冒充0fac基线。

### 启动脚本与门槛

[run_task31_build.sh](../scripts/run_task31_build.sh)仅准备。示例（**31b批准后**，在tmux中）：

```bash
/usr/bin/bash /home/linhao/Toolchain/development/linux_kernel_optimization/scripts/run_task31_build.sh gcc 0
```

其内部自动进入systemd user scope（CPUQuota400%、MemoryMax8G、nice10、ionice-c3）；每格命令形式如下，变量来自脚本固定映射，用户无需修改路径：

```text
cd $WS/linux-rpi
HOME=$WS/temp/gbs-home GIT_CONFIG_NOSYSTEM=1 GBP_CONF_FILES=$WS/temp/gbs-home/.gbp.conf time -v gbs -c $WS/config/gbs_<gcc|llvm>.conf build -P tizen_unified_standard -A armv7l -B $WS/temp/task31/builds/<compiler>_<id>/GBS-ROOT --threads 1 --define '_smp_mflags -j4' --commit <上表固定SHA>
```

构建前另执行一次相同commit的gbs export，在strace -f -yy下审计；解析器主体与任务2逐字相同，包含unfinished/resumed拼接、外部配置拒绝、任意外部mkdir拒绝、写标志拒绝及仅/dev/null<char 1:3>例外。导出保留不删。完整gbs build的提权后代不能被普通用户strace完整覆盖，仍沿用任务9进程组/外部路径观测，不夸称完整构建系统调用审计。

与任务9的差异：三包变成export+单内核包；参数compiler/ID映射代替共同lko/base01断言；GBS显式commit且不checkout；每格独立root/锁/输出；新增全矩阵锁、资源scope、Task2导出审计；前台打印进度命令后wait后台worker以保持scope生命周期（disown -h防HUP，用户detach tmux）；-j4替代-j10；构建后新增编译器/链接器版本门槛；去掉树外包。本次不改变GBS隔离、stdin=/dev/null、进程组、time-v、日志硬链接与封存、BUILD-END/ALL-END、五分钟残留规则、不处理其他进程的机制。不设置umask。

脚本校验：本地ref SHA/0fac祖先、主工作树干净、两份config固定SHA、隔离HOME/GBP注释文件、root新空目录、锁/旧PGID/已有日志拒绝覆盖、nproc一半限制、环境覆盖、已有root进程。每个阶段重新检查source/config。实际构建后若GCC非14.2.0或Clang/LLD非22.1.8则该格FAILED、产物无效；**此事后门槛不替代31b前固定仓库**。运行期还须按任务9每10分钟观察无增长及工作进程，30分钟无增长门槛不通过时停止监控并报告，不发信号。脚本自身保留运行直到自然结束或凭据/停止/残留判据，不冒充能无信号终止卡住的构建。

`bash -n`两脚本、ShellCheck0.9.0均exit0。宿主未安装shellcheck，本轮仅从已配置APT来源下载deb、解包到temp/task31/lint运行，没有安装；包SHA和来源见evidence/task31。只对复用trace解析器保留两类局部lint豁免：SC2034原始未用局部变量、SC1003字面反斜线匹配，函数主体逐字比较通过；其他警告已修正。完整结果[static_checks.json](../evidence/task31/static_checks.json)。新入口未运行；静态通过不等于GBS实跑通过。

## 4. 测量预登记（31b构建后）

|输出|统一口径/验收|
|---|---|
|身份|source SHA、config SHA、编译器/链接器版本、RPM NVR/SHA、实际CC/LD和compile.h、完整命令/time-v|
|resident逐段|平台readelf -SW；所有SHF_ALLOC排除.init*、.exit.text和.debug_*，含BSS；沿用06口径，按字节；不得用ELF文件大小替代|
|released/debug|另列.init*/.exit.text；.debug_*不加载；kallsyms在其他段内部不能另加一次|
|zImage|文件字节/SHA；压缩体积不是常驻RAM|
|模块|全部构建出的=m .ko各自文件字节、SHF_ALLOC之和；未strip构建版与RPM剥离版分开；=y内建对象已进vmlinux，无单独.ko，不重复加总|
|Thumb veneer/thunk|System.map匹配veneer/thunk及ARM链接器stub命名，报告工具规则和完整匹配列表，反汇编复核；不能单凭名字数当字节数|
|ID3/4帧指针|全.text反汇编统计建立帧指针的mov/add到r11/r7序列，按函数去重、保留ARM/Thumb规则和局限；代表对象核对实际.cmd/IR；记录.ARM.unwind_tab/.ARM.unwind_idx字节|
|ID5 canary|核对内核实际对象含TLS参数与偏移，反汇编TPIDRURO/mrc及task偏移；不可只凭Kconfig宣称安全等价|
|警告/耗时|完整log警告行和去重种类分开；time-v墙钟/最大单进程RSS，非所有并行进程总和；记录spec内部-j20|

结果固定`variant,compiler,section,bytes,baseline_bytes,delta_bytes,delta_pct,source_sha,config_sha`，缺格为null不补0；Δ只相对**同编译器ID0**，跨编译器另外呈现且解释TLS/能力配置差异。ID7相加性用Δ7−(Δ1+Δ2)，不得把不同compiler混算。两编译器的ID3/6收益都包含前述连带关项。BTF关闭、LTO、树外模块部署验收、性能/运行安全不在本矩阵。

## 5. 账本v1（C）

新K-A=`memblock_reserved+Slab+KernelStack+PageTables+VmallocUsed`；static_image与Percpu单列不加入。旧公式保留为`K-A_v0`，明确DEPRECATED/double counting。K-B引用新K-A，仍要求外部已审计的CMA/GPU去重并集，不能自动相加。

新增`K-C_plus_reserved`，只有boot_id.txt与boot_log_boot_id.txt是相同有效UUID且可选boot_id_end.txt一致才计算；缺失、格式错或跨启动返回null，并给原因。目录相同本身不是同启动证据；这些ID须由可信同次采集产生，不能手工补另一次启动的ID。

10项测试通过，包括新K-A不依赖static/Percpu、旧公式保留、同boot加总、缺身份及跨boot/结束boot变化拒算。合成样本新K-A=69KiB、旧K-A_v0=84KiB、K-C+reserved=270KiB。重跑原六轮：新旧K-A、K-B、K-C+reserved仍全null（缺同期reserved/ownership），K-C未变：SR均值156.517MiB/极差6.664MiB，B均值161.422MiB/极差5.414MiB。不从旧启动借reserved。见[六轮统计](../evidence/task31/ledger_statistics.json)及ledger_*.json/.md，原T30数据不覆盖。

## 6. 未来板上采集（D，本轮不执行）

[scripts/board/kmem_snapshot.sh](../scripts/board/kmem_snapshot.sh)顺序为首个meminfo→boot_id/uptime/身份→vmstat/vmallocinfo/slabinfo/modules/zoneinfo/buddyinfo/pagetypeinfo/iomem→dmesg Memory→CMA/zram/BO/GEM/page_owner→结束boot_id。不存在/权限不足/可能截断均记录；不可用文件改后缀.unusable，避免把失败的空modules误作0。首尾boot_id变化判失败。只读数据写到未来授权的/opt/usr/任务目录，拒绝已有目录；每项2MiB，最多256项，总payload预算64MiB（含1MiB日志/启动行预留），脚本头写明拉回核验后手工删除自身目录的步骤，不自动清理或发信号。

没有重启/挂载/服务/参数写入；本轮未推板。它是候选采集工具，不替代下次任务的身份断言/写入授权。CMA计数和BO/GEM是可能重叠的视图，page_owner缺失/关闭时不能伪造物理归属；模块对应的ELF/config/SHA仍由宿主配套保存。原始明细按本地保密边界保存，不能直接全量公开。采集是顺序读取，非原子快照；多个GPU别名要先确认唯一设备再归一为工具输入bo_stats.txt。

## 7. 待PM决定

1. 31b执行窗口、磁盘预算及滚动仓库固定方式；当前没有开始构建。
2. 接受ID3额外关闭STACK_TRACER及ID6的SCHEDSTATS联动，或另定义比较目标。
3. ID4先按本矩阵对原LLVM0，还是另加4+5安全对齐组合；现有14格不偷偷换基线。
4. 保留完整spec的普通/RT与工具构建，还是另批跳过RT/perf的最小spec方案（后者本轮未实现）。
5. 内部PM快照异地保存目的地。

任务30内部覆盖度表仅在本地和最终回复交付，不写入本公开报告。
