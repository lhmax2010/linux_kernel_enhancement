# 同一f240c280普通版：GCC 14.2.0 vs Clang 22.1.8

32项文本差异；缺行按<absent>保留，不用缺行冒充显式n。依据行号为0fac5de6（与f240c280只差ARM_PMUV3 defconfig一行，Kconfig相同）。

|选项|GCC|LLVM|原因/影响|源码依据|
|---|---|---|---|---|
|AS_IS_GNU|y|<absent>|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:35|
|AS_IS_LLVM|<absent>|y|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:38|
|AS_VERSION|24300|220108|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:41|
|CC_CAN_LINK|y|<absent>|用户态链接探测不同；只确认最终探测值，不把缺行等同内核链接失败。根因细分未重跑探测。|init/Kconfig:85|
|CC_HAS_COUNTED_BY|<absent>|y|属性编译探测与Clang版本门槛；GCC14不提供此能力。|init/Kconfig:126|
|CC_HAS_MIN_FUNCTION_ALIGNMENT|y|<absent>|GCC -fmin-function-alignment探测；Clang以另一条规则提供严格对齐，不能说Clang所有函数未对齐。|arch/Kconfig:1672|
|CC_HAS_RANDSTRUCT|<absent>|y|-frandomize-layout-seed-file能力探测；实际RANDSTRUCT_FULL仍未开启。|security/Kconfig.hardening:305|
|CC_HAS_ZERO_CALL_USED_REGS|y|<absent>|-fzero-call-used-regs=used-gpr能力探测不同；实际ZERO_CALL_USED_REGS未开启。|security/Kconfig.hardening:258|
|CC_HAVE_STACKPROTECTOR_TLS|y|<absent>|ARM -mtp=cp15 / guard=tls探测；旧树Clang探测失败，详07第5节；不是关闭所有栈保护。|arch/arm/Kconfig:1376; arch/riscv/Kconfig:1053|
|CC_IMPLICIT_FALLTHROUGH|"-Wimplicit-fallthrough=5"|"-Wimplicit-fallthrough"|警告选项按编译器区别，GCC=5级与Clang无级别版本。|init/Kconfig:908|
|CC_IS_CLANG|<absent>|y|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:27|
|CC_IS_GCC|y|<absent>|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:19|
|CC_NO_ARRAY_BOUNDS|y|<absent>|数组边界警告支持/抑制探测不同；编译选项能力。|init/Kconfig:918|
|CC_NO_STRINGOP_OVERFLOW|y|<absent>|stringop-overflow警告支持/抑制探测不同；编译选项能力。|init/Kconfig:926|
|CC_VERSION_TEXT|"gcc (Tizen GCC 14.2.0 20240801 4.7) 14.2.0"|"clang version 22.1.8"|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:2|
|CFI_CLANG|<absent>|n|依赖CC_IS_CLANG的可见性；n/缺行均未开启CFI。|arch/Kconfig:824|
|CLANG_VERSION|0|220108|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:30|
|CPU_BIG_ENDIAN|n|<absent>|ARM依赖!LD_IS_LLD；GCC显式n、LLVM不可见，并非运行字节序变化。|arch/arc/Kconfig:162; arch/arm/mm/Kconfig:756; arch/arm64/Kconfig:1463; arch/m68k/Kconfig:43; arch/microblaze/Kconfig:58; arch/mips/Kconfig:1186; arch/openrisc/Kconfig:45; arch/parisc/Kconfig:99; arch/powerpc/platforms/Kconfig.cputype:603; arch/s390/Kconfig:5; arch/sh/Kconfig.cpu:14; arch/sparc/Kconfig:117; arch/xtensa/Kconfig:104|
|DEBUG_SECTION_MISMATCH|n|<absent>|依赖CC_IS_GCC，GCC显式n、LLVM不可见。|lib/Kconfig.debug:484|
|GCC_VERSION|140200|0|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:22|
|HAVE_CFI_ICALL_NORMALIZE_INTEGERS_CLANG|<absent>|y|Clang整数正规化能力探测；CFI未开启。|arch/Kconfig:855|
|HAVE_KCSAN_COMPILER|y|<absent>|线程sanitizer与volatile区分能力探测不同；不等于KCSAN已启用。|lib/Kconfig.kcsan:6|
|LD_IS_BFD|y|<absent>|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:47|
|LD_IS_LLD|<absent>|y|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:55|
|LD_VERSION|24300|0|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:50|
|LLD_VERSION|0|220108|编译器/汇编器/链接器身份与版本探测。|init/Kconfig:58|
|PAHOLE_HAS_BTF_TAG|<absent>|y|pahole版本门槛且depends on CC_IS_CLANG；不能归因于两边pahole版本不同。|lib/Kconfig.debug:395|
|RANDSTRUCT_FULL|<absent>|n|依赖GCC_PLUGINS或CC_HAS_RANDSTRUCT，后者不同导致choice可见性变化；均未开启。|security/Kconfig.hardening:340|
|READABLE_ASM|n|<absent>|依赖CC_IS_GCC；GCC显式n、LLVM不可见。|lib/Kconfig.debug:464|
|STACKPROTECTOR_PER_TASK|y|<absent>|实质功能差异：GCC开启每任务canary，LLVM由TLS探测门槛导致不可选。两边STACKPROTECTOR/STRONG仍y。|arch/arm/Kconfig:1379; arch/arm64/Kconfig:2319; arch/riscv/Kconfig:1056|
|TOOLS_SUPPORT_RELR|<absent>|y|编译器/链接器/objcopy组合的脚本能力探测不同；不等于本内核已使用RELR。|init/Kconfig:117|
|ZERO_CALL_USED_REGS|n|<absent>|由CC_HAS_ZERO_CALL_USED_REGS控制可见性；GCC显式n、LLVM缺行，不是开启状态变化。|security/Kconfig.hardening:264|
