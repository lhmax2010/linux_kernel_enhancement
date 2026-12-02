import tempfile
from pathlib import Path
import unittest
import kmem_ledger as ledger


class LedgerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.p = Path(self.tmp.name)

    def write(self, name, text):
        (self.p / name).write_text(text)

    def test_normal_and_overlap(self):
        self.write('meminfo.txt', 'MemTotal: 1000 kB\nMemFree: 100 kB\nActive(file): 200 kB\nInactive(file): 50 kB\nAnonPages: 300 kB\nShmem: 100 kB\nSlab: 40 kB\nKernelStack: 2 kB\nPageTables: 3 kB\nPercpu: 1 kB\nVmallocUsed: 4 kB\nCmaTotal: 100 kB\nCmaFree: 20 kB\n')
        self.write('boot.log', 'Memory: 1K/2K available (8K kernel code, 2K rwdata, 3K rodata, 1K init, 1K bss, 20K reserved, 10K cma-reserved, 0K highmem)\n')
        self.write('modules.txt', 'one 4096 0 - Live 0x0\ntwo 8192 0 - Live 0x0\n')
        self.write('zram_mm_stat.txt', '1000 200 4096 0 0 0 0 0 0\n')
        self.write('bo_stats.txt', 'allocated bo size (kb): 20\n')
        r = ledger.build(self.p)
        self.assertEqual(r['definitions']['K-C']['bytes'], 250 * 1024)
        self.assertEqual(r['definitions']['K-A']['bytes'], 69 * 1024)
        self.assertEqual(r['definitions']['K-A_v0']['bytes'], 84 * 1024)
        self.assertIn('DEPRECATED', r['definitions']['K-A_v0']['warning'])
        self.assertIsNone(r['definitions']['K-C_plus_reserved']['bytes'])
        uid = '01234567-89ab-cdef-0123-456789abcdef'
        self.write('boot_id.txt', uid + '\n')
        self.write('boot_log_boot_id.txt', uid + '\n')
        self.assertEqual(ledger.build(self.p)['definitions']['K-C_plus_reserved']['bytes'], 270 * 1024)
        self.write('boot_id_end.txt', '11234567-89ab-cdef-0123-456789abcdef\n')
        self.assertIsNone(ledger.build(self.p)['definitions']['K-C_plus_reserved']['bytes'])
        self.assertIsNone(r['definitions']['K-B']['bytes'])
        self.assertEqual(r['categories']['module_core']['bytes'], 12288)
        self.assertEqual(r['categories']['zram_pool']['bytes'], 4096)
        self.assertEqual(r['categories']['cma_used']['bytes'], 80 * 1024)
        self.assertIn('meminfo.txt:1', r['definitions']['K-C']['sources'])
        self.write('driver_cma_gpu_union.txt', '1024\n')
        self.assertEqual(ledger.build(self.p)['definitions']['K-B']['bytes'], 74 * 1024)

    def test_revised_ka_does_not_require_static_or_percpu(self):
        self.write('meminfo.txt', 'Slab: 40 kB\nKernelStack: 2 kB\nPageTables: 3 kB\nVmallocUsed: 4 kB\n')
        self.write('boot.log', 'Memory: 1K/2K available (20K reserved, 10K cma-reserved)\n')
        r = ledger.build(self.p)
        self.assertEqual(r['definitions']['K-A']['bytes'], 69 * 1024)
        self.assertIsNone(r['definitions']['K-A_v0']['bytes'])

    def test_cross_boot_and_malformed_identity(self):
        self.write('boot_id.txt', '01234567-89ab-cdef-0123-456789abcdef\n')
        self.write('boot_log_boot_id.txt', '11234567-89ab-cdef-0123-456789abcdef\n')
        self.assertFalse(ledger.same_boot(self.p)['verified'])
        self.write('boot_log_boot_id.txt', 'not-a-uuid\n')
        self.assertFalse(ledger.same_boot(self.p)['verified'])

    def test_missing_files(self):
        r = ledger.build(self.p)
        for m in r['definitions'].values():
            self.assertIsNone(m['bytes']); self.assertTrue(m['reason'])
        self.assertIsNone(r['categories']['module_core']['bytes'])

    def test_missing_field_not_zero(self):
        self.write('meminfo.txt', 'CmaTotal: 64 kB\nSlab: 0 kB\n')
        r = ledger.build(self.p)
        self.assertIsNone(r['categories']['cma_used']['bytes'])
        self.assertEqual(r['categories']['Slab']['bytes'], 0)

    def test_units_and_unknown_unit(self):
        self.write('meminfo.txt', 'Slab: 2 MiB\nPercpu: 1 KiB\nKernelStack: 3 B\nPageTables: 7 weird\n')
        r = ledger.build(self.p)['categories']
        self.assertEqual(r['Slab']['bytes'], 2097152)
        self.assertEqual(r['Percpu']['bytes'], 1024)
        self.assertEqual(r['KernelStack']['bytes'], 3)
        self.assertIsNone(r['PageTables']['bytes'])

    def test_repeated_snapshot_rejected(self):
        self.write('meminfo.txt', 'MemTotal: 1 kB\nMemTotal: 2 kB\n')
        with self.assertRaises(ValueError): ledger.build(self.p)

    def test_elf_excludes_init_debug_and_unallocated(self):
        self.write('elf_sections.txt', '\n'.join([
            ' [ 1] .text PROGBITS 00000000 000100 000010 00 AX 0 0 4',
            ' [ 2] .init.text PROGBITS 00000000 000110 000020 00 AX 0 0 4',
            ' [ 3] .bss NOBITS 00000000 000130 000030 00 WA 0 0 4',
            ' [ 4] .debug_info PROGBITS 00000000 000130 000060 00 0 0 1']))
        self.assertEqual(ledger.build(self.p)['categories']['static_image']['bytes'], 64)

    def test_empty_modules_is_known_zero_bad_row_is_not(self):
        self.write('modules.txt', '')
        self.assertEqual(ledger.modules(self.p)['bytes'], 0)
        self.write('modules.txt', 'Permission denied\n')
        self.assertIsNone(ledger.modules(self.p)['bytes'])

    def test_duplicate_gpu_alias_is_rejected(self):
        self.write('bo_stats.txt', 'allocated bo size (kb): 12\nallocated bo size (kb): 12\n')
        self.assertIsNone(ledger.gpu(self.p)['bytes'])


if __name__ == '__main__':
    unittest.main()
