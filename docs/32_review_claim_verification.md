# 任务32：SR 源码评审引证核对

基准提交 `0fac5de6a63091d141ad1cd3ed9d9e92b8dde708`。全部结论为“源码确认”；没有运行回收、写回、冻结或信号实验。产品板原始数据与内部数值不在本文。

|项|判定|结论|
|---|---|---|
|1|成立|MGLRU 开启且超过软限制时，memcg1_update_tree 调用 lru_gen_soft_reclaim；后者把 memcg 移到 MEMCG_LRU_HEAD。它改变全局回收次序，不是旧软限制树的直接扫描。|
|2|成立|低层 zone 对上层累计 managed_pages 除以本层 ratio；ratio 降低会增大保护页数，ratio=0 或本层无 managed 页时清零。保护不是分配出去的占用。|
|3|成立|STRICT_KERNEL_RWX 与 DEBUG_ALIGN_RODATA 分别引入 section 对齐；后者依赖前者，并明确说明增加非执行保护可能浪费填充空间。|
|4|部分成立|ARM_LPAE 的默认调用按 max_pfn > arm_dma_pfn_limit 判断；但“仅在”过于绝对：swiotlb=force 可绕过无地址限制的早退，noforce 可禁用。没有启动参数证据不能断言实际分配。|
|5|成立（启动时点）|Memory 行 reserved=physpages−totalram_pages−totalcma_pages；尚未释放的 init 与 initrd 在该启动时点属于保留内存，随后释放会变化，不是稳态 reserved 常数。|
|6|成立|account_freepages 更新 NR_FREE_PAGES；从 buddy 取出补充 PCP 已扣账，PCP 自己入出只改 pcp->count，故 MemFree 不包含这些尚在 PCP 的页。不要将 PCP 空闲计为已用实体。|
|7|成立|ARM CALL/JUMP24 对 Thumb 地址返回 ENOEXEC；Thumb 的函数目标必须为 Thumb；同 ISA 的 THM_CALL/JUMP24 越界可经 PLT，PLT 不是跨 ISA 许可。|
|8|部分成立|legacy/PM freezer 的 refrigerator 不以 SIGKILL pending 为退出条件，OOM 通过 TIF_MEMDIE 和 __thaw_task 解冻。不能泛化为所有 freezer：cgroup v2 的 do_freezer_trap 使用可中断等待并先排除致命信号。|
|9|成立|writeback 与 recompress 共用 pp_in_progress 原子互斥；recompress 支持 type/threshold/max_pages/algo/priority，而无 page_index 选择且遍历全部槽位。写回成功后槽已失效或不再 IDLE 会跳到 next，绕过预算扣减，故预算不是硬介质写入量。|
|10|成立（普通 PTE 路径）|MADV_COLD 调用 folio_deactivate；MADV_PAGEOUT 的普通 PTE 遍历先跳过非 LRU 或 mapcount 不等于页数的 folio，避免影响共享映射。并不保证所有物理页都能回收。|
|11|部分成立（需区分 fault 上下文）|swap 预读新页先进入 swapcache，再 folio_add_lru；在普通 fault 上下文且非 PF_MEMALLOC 时会标 active，进 MGLRU 最年轻代。不能简单声称预读总进最老代；非 fault/未 active 页依 min_seq 与代数走最老或次老，workingset refault 也可能影响状态。|
|12|成立（有配置及边界条件）|free_unused_memmap 释放 bank 间空洞对应的 memmap；要求 HAVE_ARCH_PFN_VALID 且非 SPARSEMEM_VMEMMAP，按 pageblock/section 对齐，不能推广为所有 no-map 与零头都释放。|

## 1. 成立

MGLRU 开启且超过软限制时，memcg1_update_tree 调用 lru_gen_soft_reclaim；后者把 memcg 移到 MEMCG_LRU_HEAD。它改变全局回收次序，不是旧软限制树的直接扫描。

`mm/memcontrol-v1.c:210`（源码确认；核对行 210–212）：
```c
210: 	if (lru_gen_enabled()) {
211: 		if (soft_limit_excess(memcg))
212: 			lru_gen_soft_reclaim(memcg, nid);
```

`mm/vmscan.c:4301`（源码确认；核对行 4301–4303）：


## 2. 成立

低层 zone 对上层累计 managed_pages 除以本层 ratio；ratio 降低会增大保护页数，ratio=0 或本层无 managed 页时清零。保护不是分配出去的占用。

`mm/page_alloc.c:6098`（源码确认；核对行 6098–6100）：
```c
6098: 			int ratio = sysctl_lowmem_reserve_ratio[i];
6099: 			bool clear = !ratio || !zone_managed_pages(zone);
6100: 			unsigned long managed_pages = 0;
```

`mm/page_alloc.c:6105`（源码确认；核对行 6105–6105）：

`mm/page_alloc.c:6107`（源码确认；核对行 6107–6110）：


## 3. 成立

STRICT_KERNEL_RWX 与 DEBUG_ALIGN_RODATA 分别引入 section 对齐；后者依赖前者，并明确说明增加非执行保护可能浪费填充空间。

`arch/arm/kernel/vmlinux.lds.S:55`（源码确认；核对行 55–57）：
```c
55: #ifdef CONFIG_STRICT_KERNEL_RWX
56: 	. = ALIGN(1<<SECTION_SHIFT);
57: #endif
```

`arch/arm/kernel/vmlinux.lds.S:67`（源码确认；核对行 67–69）：

`arch/arm/mm/Kconfig:1125`（源码确认；核对行 1125–1127）：

`arch/arm/mm/Kconfig:1133`（源码确认；核对行 1133–1135）：


## 4. 部分成立

ARM_LPAE 的默认调用按 max_pfn > arm_dma_pfn_limit 判断；但“仅在”过于绝对：swiotlb=force 可绕过无地址限制的早退，noforce 可禁用。没有启动参数证据不能断言实际分配。

`arch/arm/mm/init.c:273`（源码确认；核对行 273–275）：

`kernel/dma/swiotlb.c:364`（源码确认；核对行 364–366）：
```c
364: 	if (!addressing_limit && !swiotlb_force_bounce)
365: 		return;
366: 	if (swiotlb_force_disable)
```

`kernel/dma/swiotlb.c:199`（源码确认；核对行 199–202）：


## 5. 成立（启动时点）

Memory 行 reserved=physpages−totalram_pages−totalcma_pages；尚未释放的 init 与 initrd 在该启动时点属于保留内存，随后释放会变化，不是稳态 reserved 常数。

`mm/mm_init.c:2624`（源码确认；核对行 2624–2626）：
```c
2624: 		(init_data_size + init_code_size) / SZ_1K, bss_size / SZ_1K,
2625: 		K(physpages - totalram_pages() - totalcma_pages),
2626: 		K(totalcma_pages)
```

`arch/arm/mm/init.c:186`（源码确认；核对行 186–189）：

`init/main.c:1489`（源码确认；核对行 1489–1491）：

`arch/arm/mm/init.c:485`（源码确认；核对行 485–487）：


## 6. 成立

account_freepages 更新 NR_FREE_PAGES；从 buddy 取出补充 PCP 已扣账，PCP 自己入出只改 pcp->count，故 MemFree 不包含这些尚在 PCP 的页。不要将 PCP 空闲计为已用实体。

`mm/page_alloc.c:688`（源码确认；核对行 688–691）：
```c
688: 	if (is_migrate_isolate(migratetype))
689: 		return;
691: 	__mod_zone_page_state(zone, NR_FREE_PAGES, nr_pages);
```

`mm/page_alloc.c:2694`（源码确认；核对行 2694–2696）：

`mm/page_alloc.c:3098`（源码确认；核对行 3098–3100）：

`fs/proc/meminfo.c:61`（源码确认；核对行 61–61）：


## 7. 成立

ARM CALL/JUMP24 对 Thumb 地址返回 ENOEXEC；Thumb 的函数目标必须为 Thumb；同 ISA 的 THM_CALL/JUMP24 越界可经 PLT，PLT 不是跨 ISA 许可。

`arch/arm/kernel/module.c:130`（源码确认；核对行 130–133）：
```c
130: 			if (sym->st_value & 3) {
131: 				pr_err("%s: section %u reloc %u sym '%s': unsupported interworking call (ARM -> Thumb)\n",
133: 				return -ENOEXEC;
```

`arch/arm/kernel/module.c:282`（源码确认；核对行 282–284）：

`arch/arm/kernel/module.c:319`（源码确认；核对行 319–323）：


## 8. 部分成立

legacy/PM freezer 的 refrigerator 不以 SIGKILL pending 为退出条件，OOM 通过 TIF_MEMDIE 和 __thaw_task 解冻。不能泛化为所有 freezer：cgroup v2 的 do_freezer_trap 使用可中断等待并先排除致命信号。

`kernel/freezer.c:80`（源码确认；核对行 80–82）：
```c
80: 		spin_lock_irq(&freezer_lock);
81: 		freeze = freezing(current) && !(check_kthr_stop && kthread_should_stop());
82: 		spin_unlock_irq(&freezer_lock);
```

`kernel/freezer.c:43`（源码确认；核对行 43–47）：

`mm/oom_kill.c:775`（源码确认；核对行 775–781）：

`kernel/signal.c:2594`（源码确认；核对行 2594–2596）：

`kernel/signal.c:2600`（源码确认；核对行 2600–2602）：


## 9. 成立

writeback 与 recompress 共用 pp_in_progress 原子互斥；recompress 支持 type/threshold/max_pages/algo/priority，而无 page_index 选择且遍历全部槽位。写回成功后槽已失效或不再 IDLE 会跳到 next，绕过预算扣减，故预算不是硬介质写入量。

`drivers/block/zram/zram_drv.c:648`（源码确认；核对行 648–650）：
```c
648: 	/* Do not permit concurrent post-processing actions. */
649: 	if (atomic_xchg(&zram->pp_in_progress, 1)) {
650: 		up_read(&zram->init_lock);
```

`drivers/block/zram/zram_drv.c:1922`（源码确认；核对行 1922–1924）：

`drivers/block/zram/zram_drv.c:1954`（源码确认；核对行 1954–1956）：

`drivers/block/zram/zram_drv.c:755`（源码确认；核对行 755–759）：

`drivers/block/zram/zram_drv.c:768`（源码确认；核对行 768–770）：


## 10. 成立（普通 PTE 路径）

MADV_COLD 调用 folio_deactivate；MADV_PAGEOUT 的普通 PTE 遍历先跳过非 LRU 或 mapcount 不等于页数的 folio，避免影响共享映射。并不保证所有物理页都能回收。

`mm/madvise.c:512`（源码确认；核对行 512–514）：
```c
512: 		if (!folio_test_lru(folio) ||
513: 		    folio_mapcount(folio) != folio_nr_pages(folio))
514: 			continue;
```

`mm/madvise.c:540`（源码确认；核对行 540–543）：


## 11. 部分成立（需区分 fault 上下文）

swap 预读新页先进入 swapcache，再 folio_add_lru；在普通 fault 上下文且非 PF_MEMALLOC 时会标 active，进 MGLRU 最年轻代。不能简单声称预读总进最老代；非 fault/未 active 页依 min_seq 与代数走最老或次老，workingset refault 也可能影响状态。

`mm/swap_state.c:527`（源码确认；核对行 527–531）：

`mm/swap_state.c:684`（源码确认；核对行 684–690）：

`mm/swap.c:510`（源码确认；核对行 510–512）：
```c
510: 	if (lru_gen_enabled() && !folio_test_unevictable(folio) &&
511: 	    lru_gen_in_fault() && !(current->flags & PF_MEMALLOC))
512: 		folio_set_active(folio);
```

`include/linux/mm_inline.h:246`（源码确认；核对行 246–248）：

`include/linux/mm_inline.h:251`（源码确认；核对行 251–253）：

`include/linux/mm_inline.h:254`（源码确认；核对行 254–255）：


## 12. 成立（有配置及边界条件）

free_unused_memmap 释放 bank 间空洞对应的 memmap；要求 HAVE_ARCH_PFN_VALID 且非 SPARSEMEM_VMEMMAP，按 pageblock/section 对齐，不能推广为所有 no-map 与零头都释放。

`mm/memblock.c:2078`（源码确认；核对行 2078–2080）：
```c
2078: 	if (!IS_ENABLED(CONFIG_HAVE_ARCH_PFN_VALID) ||
2079: 	    IS_ENABLED(CONFIG_SPARSEMEM_VMEMMAP))
2080: 		return;
```

`mm/memblock.c:2099`（源码确认；核对行 2099–2106）：

`mm/memblock.c:2113`（源码确认；核对行 2113–2119）：

## 范围与限制

源码读取、原始文件 SHA 与摘录见 `evidence/task32/`。第4项保留强制SWIOTLB例外，第8项区分v1/v2 freezer，第11项区分fault上下文，不能将条件结论扩展成无条件结论。产品板快照单列本地报告；本公开文档不含设备地址、机型、内部服务和运行数值。
