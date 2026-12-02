# 任务30：离线内核内存账本 v0 与配置审计

**任务31更正：本文保留v0历史试算。原K-A已废弃为K-A_v0；现工具采用reserved+Slab+KernelStack+PageTables+VmallocUsed，另有严格同启动的K-C_plus_reserved。见[31第5节](31_size_matrix_plan.md#5-账本v1c)。原六轮证据未覆盖。**

核对日期：2026-12-02（UTC）。仅使用既有本地产物和历史原始采集，未连接开发板、构建内核/软件包、修改设计v5或内核主工作树。PM评审入口已就绪；评审方文件未修改、未提交。

## 1. 输入、身份和数据缺口

SR = QB1218764（源码0fac5de6、本地base01）；B = QB1220670（本地vbase01）。六轮均为网络恢复后600秒的首个主快照，SR任务28 r3正式轮次idle_r3v3_1/2/3，B任务27b的idle_r2_1/2/3。先剔除OBS-BEGIN/END插入块，再取第一个FILE-BEGIN /proc/meminfo块；不取采集开销观测、memps前后读数或此前失败轮次。保留原始行号映射与原始SHA于本地snapshot_provenance.json；公开目录只留不含进程信息的规范化摘录。

每轮类别×路径的完整表：[inventory.json](../evidence/task30/inventory.json)。六轮均有meminfo、vmstat、zram mm_stat、CMA（meminfo）和V3D bo_stats；均缺同期vmallocinfo、slabinfo、modules、zoneinfo、buddyinfo及可绑定该轮boot_id的Memory行。没有借用任务5的旧采样填空。其他启动的同镜像Memory行作为单独参考：[boot_reference.txt](../evidence/task30/boot_reference.txt)。它们不是首快照，不能据此声称静态保留页是同轮实测。

历史启动日志中SR reserved=90852 KiB、B=90860 KiB；任务5的91372 KiB来自更早镜像，不能当作目前两套镜像统一常数。Memory行中的code/rodata/rwdata/bss与ELF逐段之和口径不同，前者有链接边界/对齐及KiB取整；两者不互相替换。

## 2. 静态段复算（普通版，构建产物字节）

最初BUILD目录已被模块构建替换；补查在各自已安装的devel树中找到保留静态段的vmlinux ELF：任务9/12构建根下boot/kernel/devel/kernel-devel-arm-rpi4-lko-{base01,vbase01}/vmlinux。使用各自只读GBS根的readelf -SW、size -A，经bwrap+qemu-arm运行；SHA和完整路径见[current_sections.json](../evidence/task30/current_sections.json)。只读检索部分root/cache目录权限不足，未提权；不影响已定位文件读取。

这两份devel载荷已经剥离debug段，表中debug=0仅指载荷中不存在，不表示构建未生成调试信息。它们为带本地版本后缀的构建，并非宣称与QB原内核逐字一致。静态段作为六轮账本的构建参考；没有把ELF文件大小当常驻物理内存。任务2 f240c280 GCC/LLVM vmlinux均仍在，已复算；与SR的源码差异是ARM_PMUV3配置一行。GCC=14.2.0，LLVM=22.1.8。

|分类 / B|SR本地LLVM|B本地LLVM|GCC f240|LLVM f240|
|---|---:|---:|---:|---:|
|resident|35629293|35689902|32930806|35600410|
|released|854564|856272|781896|854008|
|debug|0|0|371084669|294059724|

完整常驻逐段表如下；分类严格沿用06：SHF_ALLOC排除.init*、.exit.text和debug。kallsyms嵌在.text/.rodata等段中，不能另加一次；__mcount_loc位于init.data，启动后释放；.data..percpu是模板，不能直接当四CPU动态占用。

|常驻已分配段 / B|SR本地LLVM|B本地LLVM|GCC f240|LLVM f240|
|---|---:|---:|---:|---:|
|.ARM.unwind_idx|516176|517184|391416|515568|
|.ARM.unwind_tab|523164|524352|13152|522312|
|.BTF|6478374|6489103|6440894|6475431|
|.BTF_ids|1876|1876|1876|1876|
|.bss|589392|593936|589008|592912|
|.builtin_fw|0|0|0|0|
|.data|1874160|1877840|1874192|1870640|
|.data..percpu|46092|46156|46092|46092|
|.head.text|704|704|708|704|
|.notes|84|84|84|84|
|.pci_fixup|11024|11024|11024|11024|
|.rodata|5161197|5169713|5217374|5144813|
|.rodata1|0|0|0|0|
|.sbss|0|0|0|0|
|.stubs|848|848|848|848|
|.text|19870632|19901424|17808156|19862536|
|.vectors|32|32|32|32|
|.vectors.bhb.bpiall|32|32|32|32|
|.vectors.bhb.loop8|32|32|32|32|
|__bug_table|38220|38244|28620|38220|
|__ex_table|1736|1736|1680|1736|
|__init_rodata|0|0|0|0|
|__kcrctab|26188|26188|26184|26188|
|__kcrctab_gpl|28664|28672|28664|28664|
|__ksymtab|78564|78564|78552|78564|
|__ksymtab_gpl|85992|86016|85992|85992|
|__ksymtab_strings|287458|287490|277542|287458|
|__modver|792|792|792|792|
|__param|7860|7860|7860|7860|
|合计|35629293|35689902|32930806|35600410|

任务2复算常驻32930806/35600410 B，与06一致；LLVM相对GCC多2669604 B。这个编译器对照来自f240c280，不能把两种当前基线差异全部归因于编译器。

## 3. 三种定义与重叠

- **K-A**：static + reserved + Slab + KernelStack + PageTables + Percpu + VmallocUsed。
- **K-B**：K-A + zram mem_used_total + 驱动持有的CMA/GPU去重并集。
- **K-C**：MemTotal − MemFree − Active(file) − Inactive(file) − AnonPages − Shmem。

K-A按任务单保留为“名义公式”，**不是无重叠的物理总量**。源码0fac5de6 `mm/mm_init.c:2617–2626`，Memory reserved=physpages−totalram_pages−totalcma_pages，包含静态内核等保留页；把它再加静态映像会重复。VmallocUsed含模块页，动态percpu映射可能与Percpu重叠。SecPageTables单列，不悄悄改任务公式。详[源码摘录](../evidence/task30/accounting_and_thumb_sources.txt)。

K-B还缺驱动拥有的页面并集：CmaTotal−CmaFree不能区分驱动页和普通可迁移借用页，不能与V3D BO简单相加。Shmem/GEM/PSS、Mlocked/Unevictable也是重叠视图。zram的mem_used_total只是池占用，不包含全部槽位元数据和驱动成本。

K-C在MemTotal口径内，仅是未被这些大类扣掉的残差；包含slab、页表、内核栈、部分驱动页、异步变化及未拆清的页面，不能命名为“内核真实内存”。它不包含MemTotal之外的启动保留页。Used=MemTotal−MemAvailable也是容量估计，不是上述总账的守恒目标。

工具：[kmem_ledger.py](../tools/kmem_ledger/kmem_ledger.py)，纯Python标准库；每个数字都有来源文件:行号，缺输入为null且说明原因。输入一个规范化快照目录，输出JSON与Markdown；每文件只能包含一轮/一个GPU设备，重复meminfo字段或GPU别名不会被累计。8项单元测试通过（正常、缺文件/字段、单位、重复快照、ELF分类、空模块和GPU别名），见[日志](../evidence/task30/unit_tests.txt)。

## 4. 六轮试算

|基线|定义 / MiB|轮1|轮2|轮3|均值|极差|
|---|---|---:|---:|---:|---:|---:|
|sr|K-A|null|null|null|null|null|
|sr|K-B|null|null|null|null|null|
|sr|K-C|158.875|158.465|152.211|156.517|6.664|
|sr|Used|507.090|490.082|494.738|497.303|17.008|
|b|K-A|null|null|null|null|null|
|b|K-B|null|null|null|null|null|
|b|K-C|160.828|164.426|159.012|161.422|5.414|
|b|Used|489.934|492.617|505.426|495.992|15.492|

K-A均为null：缺该轮Memory reserved；K-B还缺可去重的驱动CMA/GPU并集。不给不完整总和填0，也不把其他启动的reserved补进来。完整每轮值与来源：evidence/task30/ledger_{sr,b}_{1,2,3}.{json,md}；统计：[ledger_statistics.json](../evidence/task30/ledger_statistics.json)。所有均值/极差以未四舍五入的字节计算，表格仅显示MiB。3轮预备数据不作优劣结论。

|类别 / MiB|SR均值|SR极差|B均值|B极差|
|---|---:|---:|---:|---:|
|Slab|48.909|0.719|50.473|0.297|
|SReclaimable|11.507|0.605|13.201|0.004|
|SUnreclaim|37.402|0.391|37.272|0.293|
|KernelStack|3.161|0.031|3.185|0.008|
|PageTables|4.889|0.156|5.008|0.125|
|SecPageTables|0.000|0.000|0.000|0.000|
|Percpu|1.047|0.000|1.047|0.031|
|VmallocUsed|20.512|0.016|25.872|0.008|
|module_core|null|null|null|null|
|zram_pool|1.457|0.215|0.668|0.000|
|cma_used|62.643|0.086|62.849|0.750|
|gpu_bo|238.061|18.328|241.180|2.930|
|Shmem|195.324|16.660|189.004|18.496|
|Unevictable|194.298|16.637|184.173|21.820|
|Mlocked|0.141|0.000|0.141|0.000|

BO在首个meminfo之后顺序读取，仍可能受采集期间图形活动影响；不把它称为原子快照。低端内存页归属、vmalloc调用者、slab对象和模块页未完整采到，是残差无法归属的具体缺口。

## 5. C1最终配置与编译器维度

四列来源：SR=evidence/task9/base01_arm-rpi4.config（与QB1211696普通版最终配置逐字相同）；B为任务12解出的最终devel配置（本地保留）；GCC/LLVM f240分别为evidence/task2/config_{gcc,llvm}_arm-rpi4.txt。完整文件路径、SHA、行号映射保存在本地configs.json。下表L为对应配置行号，未输出保留其状态，不能当数值0。表仅列SR公开树有声明的选项；完整内部清单单独保留。

|选项|SR LLVM|B LLVM|GCC f240|LLVM f240|
|---|---|---|---|---|
|ARM_LPAE|y (L414)|y (L414)|y (L415)|y (L414)|
|ARM_MODULE_PLTS|y (L501)|y (L501)|y (L503)|y (L501)|
|CC_IS_CLANG|y (L7)|y (L7)|未输出（非0）|y (L7)|
|CC_OPTIMIZE_FOR_PERFORMANCE|y (L217)|y (L217)|y (L218)|y (L217)|
|CC_OPTIMIZE_FOR_SIZE|n (L218)|n (L218)|n (L219)|n (L218)|
|CLANG_VERSION|220108 (L8)|220108 (L8)|0 (L8)|220108 (L8)|
|CMA|y (L849)|y (L854)|y (L852)|y (L849)|
|CMA_ALIGNMENT|8 (L6698)|8 (L6710)|8 (L6701)|8 (L6698)|
|CMA_AREAS|8 (L852)|8 (L857)|8 (L855)|8 (L852)|
|CMA_DEBUGFS|n (L850)|n (L855)|n (L853)|n (L850)|
|CMA_SIZE_MBYTES|256 (L6693)|256 (L6705)|256 (L6696)|256 (L6693)|
|CMA_SIZE_SEL_MAX|n (L6697)|n (L6709)|n (L6700)|n (L6697)|
|CMA_SIZE_SEL_MBYTES|y (L6694)|y (L6706)|y (L6697)|y (L6694)|
|CMA_SIZE_SEL_MIN|n (L6696)|n (L6708)|n (L6699)|n (L6696)|
|CMA_SIZE_SEL_PERCENTAGE|n (L6695)|n (L6707)|n (L6698)|n (L6695)|
|CMA_SYSFS|n (L851)|n (L856)|n (L854)|n (L851)|
|DEBUG_INFO_BTF|y (L6766)|y (L6778)|y (L6769)|y (L6766)|
|DEBUG_INFO_BTF_MODULES|y (L6770)|y (L6782)|y (L6772)|y (L6770)|
|DEBUG_KMEMLEAK|n (L6825)|n (L6837)|n (L6830)|n (L6825)|
|DEBUG_PAGEALLOC|n (L6817)|n (L6829)|n (L6822)|n (L6817)|
|FLATMEM|y (L832)|y (L834)|y (L835)|y (L832)|
|FUNCTION_GRAPH_TRACER|y (L6948)|y (L6960)|y (L6953)|y (L6948)|
|FUNCTION_TRACER|y (L6947)|y (L6959)|y (L6952)|y (L6947)|
|GCC_VERSION|0 (L6)|0 (L6)|140200 (L7)|0 (L6)|
|HZ|100 (L487)|100 (L487)|100 (L489)|100 (L487)|
|HZ_100|y (L481)|y (L481)|y (L483)|y (L481)|
|HZ_1000|n (L486)|n (L486)|n (L488)|n (L486)|
|HZ_200|n (L482)|n (L482)|n (L484)|n (L482)|
|HZ_250|n (L483)|n (L483)|n (L485)|n (L483)|
|HZ_300|n (L484)|n (L484)|n (L486)|n (L484)|
|HZ_500|n (L485)|n (L485)|n (L487)|n (L485)|
|HZ_FIXED|0 (L480)|0 (L480)|0 (L482)|0 (L480)|
|HZ_PERIODIC|n (L93)|n (L93)|n (L92)|n (L93)|
|KALLSYMS|y (L252)|y (L252)|y (L253)|y (L252)|
|KALLSYMS_ALL|y (L254)|y (L254)|y (L255)|y (L254)|
|KFENCE|n (L6845)|n (L6857)|n (L6850)|n (L6845)|
|KFENCE_NUM_OBJECTS|未输出（非0）|未输出（非0）|未输出（非0）|未输出（非0）|
|KPROBES|y (L605)|y (L605)|y (L609)|y (L605)|
|KSM|n (L845)|y (L847)|n (L848)|n (L845)|
|LATENCYTOP|y (L6923)|y (L6935)|y (L6928)|y (L6923)|
|LD_DEAD_CODE_DATA_ELIMINATION|n (L220)|n (L220)|n (L221)|n (L220)|
|LOCKDEP|未输出（非0）|未输出（非0）|未输出（非0）|未输出（非0）|
|LOG_BUF_SHIFT|17 (L156)|17 (L156)|17 (L155)|17 (L156)|
|LOG_CPU_MAX_BUF_SHIFT|12 (L157)|12 (L157)|12 (L156)|12 (L157)|
|LRU_GEN|y (L868)|y (L874)|y (L871)|y (L868)|
|LRU_GEN_ENABLED|y (L869)|y (L875)|y (L872)|y (L869)|
|LRU_GEN_STATS|n (L870)|n (L876)|n (L873)|n (L870)|
|MEM_ALLOC_PROFILING|n (L6838)|n (L6850)|n (L6843)|n (L6838)|
|MODULE_COMPRESS|n (L712)|n (L712)|n (L715)|n (L712)|
|MODULE_UNLOAD|y (L706)|y (L706)|y (L709)|y (L706)|
|PAGE_EXTENSION|n (L6816)|n (L6828)|n (L6821)|n (L6816)|
|PAGE_OWNER|n (L6820)|n (L6832)|n (L6825)|n (L6820)|
|PREEMPT|n (L117)|n (L117)|n (L116)|n (L117)|
|PREEMPTIRQ_DELAY_TEST|n (L6985)|n (L6997)|n (L6990)|n (L6985)|
|PREEMPTIRQ_TRACEPOINTS|y (L6941)|y (L6953)|y (L6946)|y (L6941)|
|PREEMPT_NONE|n (L115)|n (L115)|n (L114)|n (L115)|
|PREEMPT_RT|n (L118)|n (L118)|n (L117)|n (L118)|
|PREEMPT_VOLUNTARY|y (L116)|y (L116)|y (L115)|y (L116)|
|PREEMPT_VOLUNTARY_BUILD|y (L114)|y (L114)|y (L113)|y (L114)|
|SLUB_DEBUG|y (L6818)|y (L6830)|y (L6823)|y (L6818)|
|SLUB_DEBUG_ON|n (L6819)|n (L6831)|n (L6824)|n (L6819)|
|SPARSEMEM_MANUAL|n (L831)|n (L833)|n (L834)|n (L831)|
|STACKPROTECTOR|y (L648)|y (L648)|y (L652)|y (L648)|
|STACKPROTECTOR_PER_TASK|未输出（非0）|未输出（非0）|y (L511)|未输出（非0）|
|STACKPROTECTOR_STRONG|y (L649)|y (L649)|y (L653)|y (L649)|
|SWIOTLB|y (L6682)|y (L6694)|y (L6685)|y (L6682)|
|SWIOTLB_DYNAMIC|n (L6683)|n (L6695)|n (L6686)|n (L6683)|
|THUMB2_KERNEL|n (L489)|n (L489)|n (L491)|n (L489)|
|TRIM_UNUSED_KSYMS|n (L715)|n (L715)|n (L718)|n (L715)|
|UNWINDER_ARM|y (L6997)|y (L7009)|y (L7002)|y (L6997)|
|UNWINDER_FRAME_POINTER|n (L6996)|n (L7008)|n (L7001)|n (L6996)|
|VMAP_STACK|y (L679)|y (L679)|y (L681)|y (L679)|
|VMSPLIT_1G|n (L475)|n (L475)|n (L477)|n (L475)|
|VMSPLIT_2G|n (L474)|n (L474)|n (L476)|n (L474)|
|VMSPLIT_3G|y (L473)|y (L473)|y (L475)|y (L473)|
|ZRAM|y (L1687)|y (L1696)|y (L1690)|y (L1687)|
|ZRAM_BACKEND_842|n (L1692)|n (L1701)|n (L1695)|n (L1692)|
|ZRAM_BACKEND_DEFLATE|n (L1691)|n (L1700)|n (L1694)|n (L1691)|
|ZRAM_BACKEND_FORCE_LZO|y (L1693)|未输出（非0）|y (L1696)|y (L1693)|
|ZRAM_BACKEND_LZ4|n (L1688)|y (L1697)|n (L1691)|n (L1688)|
|ZRAM_BACKEND_LZ4HC|n (L1689)|n (L1698)|n (L1692)|n (L1689)|
|ZRAM_BACKEND_LZO|y (L1694)|n (L1702)|y (L1697)|y (L1694)|
|ZRAM_BACKEND_ZSTD|n (L1690)|y (L1699)|n (L1693)|n (L1690)|
|ZRAM_DEF_COMP|"lzo-rle" (L1697)|"zstd" (L1705)|"lzo-rle" (L1700)|"lzo-rle" (L1697)|
|ZRAM_DEF_COMP_LZ4|未输出（非0）|n (L1703)|未输出（非0）|未输出（非0）|
|ZRAM_DEF_COMP_LZO|n (L1696)|未输出（非0）|n (L1699)|n (L1696)|
|ZRAM_DEF_COMP_LZORLE|y (L1695)|未输出（非0）|y (L1698)|y (L1695)|
|ZRAM_DEF_COMP_ZSTD|未输出（非0）|y (L1704)|未输出（非0）|未输出（非0）|
|ZRAM_MEMORY_TRACKING|n (L1700)|n (L1708)|n (L1703)|n (L1700)|
|ZRAM_MULTI_COMP|n (L1701)|y (L1709)|n (L1704)|n (L1701)|
|ZRAM_TRACK_ENTRY_ACTIME|n (L1699)|n (L1707)|n (L1702)|n (L1699)|
|ZRAM_WRITEBACK|n (L1698)|n (L1706)|n (L1701)|n (L1698)|


同一f240c280 GCC/LLVM共32项文本差异：[逐项原因和源码](../evidence/task30/compiler_config_explanation.md)、[原值](../evidence/task30/compiler_config_diff.json)。大部分是能力探测/依赖可见性；**不是只有无行为影响的身份选项**：STACKPROTECTOR_PER_TASK在GCC为y，LLVM因CC_HAVE_STACKPROTECTOR_TLS门槛不可选，实际保护方式不同。两边STACKPROTECTOR_STRONG仍开启。PAHOLE_HAS_BTF_TAG受CC_IS_CLANG限制，不能猜成工具版本不一致；CPU_BIG_ENDIAN是显式n与不可见之差，不是字节序改变。未重跑每项编译器探测；根因细分只限源码能确认的部分。

历史裁剪数字仅作**估算（f240c280）**，不是当前两套重编实测节省：

|项|GCC普通估算B|LLVM普通估算B|出处/限制|
|---|---:|---:|---|
|嵌入BTF|6440894|6475431|06:248–255；依赖清单未闭合不能承诺关闭|
|KALLSYMS_ALL数据符号|1317999|1364583|06:218–220；LATENCYTOP select及重新压缩|
|追踪设施与插桩宽范围|892476|899483|06:242–255；共享设施，不是单开关收益|
|LATENCYTOP核心对象|8323|8610|06:231；不含动态占用，不能与ALL收益无条件叠加|

其他debug/tracer对象估算继续以06第5节为历史依据，当前未重编验证，不把默认n选项列为可省量。

## 6. C2 THUMB2配置解析

在git archive 0fac5de6导出的独立副本上，以SR最终配置+THUMB2_KERNEL=y fragment，经旧LLVM GBS根的平台merge_config.sh、make olddefconfig解析。复用既有平台fixdep/conf；HOSTCC/HOSTCXX/HOSTLD=/bin/false防止重编工具。首次因递归make未继承-o触发保护而退出2（没有编译）；把-o参数放入递归MAKE后通过。失败原文和最终日志均保留，不改原内核树或已有构建根。

**最终THUMB2_KERNEL=y**；5项差异：THUMB2_KERNEL n→y，HAVE_OPTPROBES、OPTPROBES从y变为未输出，OABI_COMPAT和UNWINDER_FRAME_POINTER从显式n变为未输出。`arch/arm/Kconfig:1137–1141`依赖CPU_V7/CPU_V7M且非CPU_V6/CPU_V6K，本配置满足；:125的select只在!THUMB2时提供HAVE_OPTPROBES；:1183–1185限制OABI；Kconfig.debug:57–61限制帧指针展开器。UNWINDER_ARM和FUNCTION_TRACER/GRAPH仍y，没有把不可见的n误报成关闭了已启用功能。

完整diff：[thumb2_diffconfig.txt](../evidence/task30/thumb2_diffconfig.txt)；完整配置留本地vendor_local/task30/thumb2_final.config；结果：[thumb2_result.json](../evidence/task30/thumb2_result.json)。arch/arm下匹配.arm或ARM(/THUMB(的文件50个：[文件与行号](../evidence/task30/arm_assembly_surface.json)，含注释匹配，只是审查面计数。**配置可选不等于编译、运行、安全和体积收益已验证**；本轮没有编译任何内核目标。

## 7. 后续只读采集建议及备份

未来板上账本应同轮保存：boot_id/uptime/身份、Memory启动行、meminfo、vmstat、vmallocinfo、slabinfo、modules、zoneinfo、buddyinfo、pagetypeinfo、iomem、CMA统计、zram mm_stat、驱动BO/GEM与页面归属证据；同时保存对应最终.config、vmlinux、SHA和编译器版本。原始进程/驱动明细按保密边界留本地。不在本任务追加板上采集。

A阶段公开提交5141e0bf4980bab50b5f685424812c91b125549e已推送并核对远端；22个输入文件全部校验/逐文件回读通过。两份评审Prompt哈希保持输入值；9个引用路径存在。内部PM快照23文件清单复核通过，15项恢复检查无路径缺口。内部快照是本机副本，**不是异地备份**；异地副本待用户提供获准存储位置，未把内部资料上传公开仓库。实际回执在本地，导入PM正文保持原样。

资源限制全程400% CPU/8GiB、nice10/ionice idle，最多4项并行；首次工具入口无执行位以bash显式调用纠正，未绕过资源限制。输出命令、退出码和哈希见本地commands.jsonl与本轮执行回执；原内核HEAD/状态与评审文件保护校验在收尾完成。
