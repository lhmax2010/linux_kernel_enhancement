#!/usr/bin/env python3
"""Offline, overlapping memory views; never treats missing inputs as zero.

Input directory: meminfo.txt (required for residuals), modules.txt,
zram_mm_stat.txt, bo_stats.txt, boot.log, elf_sections.txt (readelf -SW).
Optional driver_cma_gpu_union.txt: one integer byte count, supplied ONLY
after an independent page-ownership audit has deduplicated CMA and GPU.
All are optional: an absent observation produces null with an explanation.
Use one snapshot per directory. boot_id.txt and boot_log_boot_id.txt must
contain the same UUID to add reserved to K-C; boot_id_end.txt, when present,
must also match. Do not insert observations from another boot.
See docs/30_kernel_memory_ledger.md for the accounting boundary.
"""
import argparse
import json
from pathlib import Path
import re


def missing(reason):
    return {'bytes': None, 'sources': [], 'reason': reason}


def observation(value, source, note=None):
    result = {'bytes': value, 'sources': [source], 'reason': None}
    if note:
        result['note'] = note
    return result


def calculate(formula, terms):
    """terms is a sequence of (coefficient, measurement)."""
    sources = list(dict.fromkeys(s for _, m in terms for s in m['sources']))
    absent = [m['reason'] for _, m in terms if m['bytes'] is None]
    return {'bytes': None if absent else sum(c * m['bytes'] for c, m in terms),
            'sources': sources, 'reason': '; '.join(dict.fromkeys(absent)) if absent else None,
            'formula': formula}


def lines(directory, filename):
    path = directory / filename
    if not path.is_file():
        return []
    return list(enumerate(path.read_text().splitlines(), 1))


def parse_meminfo(directory):
    result = {}
    units = {'B': 1, 'kB': 1024, 'KiB': 1024, 'MB': 1024 ** 2,
             'MiB': 1024 ** 2, 'GB': 1024 ** 3, 'GiB': 1024 ** 3}
    for n, line in lines(directory, 'meminfo.txt'):
        match = re.fullmatch(r'([\w()]+):\s*(\d+)\s*(\S*)\s*', line)
        if not match:
            continue
        key, value, unit = match.groups()
        if key in result:
            raise ValueError(f'meminfo.txt:{n}: duplicate field {key}; select only the first snapshot')
        result[key] = (observation(int(value) * units[unit], f'meminfo.txt:{n}')
                       if unit in units else missing(f'meminfo.txt:{n}: unsupported or absent unit for {key}'))
    return result


def modules(directory):
    path = directory / 'modules.txt'
    if not path.is_file():
        return missing('modules.txt missing; cannot infer module memory from RPM sizes')
    total, sources = 0, []
    for n, line in lines(directory, 'modules.txt'):
        if not line.strip():
            continue
        fields = line.split()
        if len(fields) < 6 or not fields[1].isdigit():
            return missing(f'modules.txt:{n}: malformed /proc/modules row')
        total += int(fields[1]); sources.append(f'modules.txt:{n}')
    return {'bytes': total, 'sources': sources or ['modules.txt:1'], 'reason': None,
            'note': '/proc/modules reported size sum, including core/init memory when present; overlaps VmallocUsed, not additive'}


def zram(directory):
    rows = [(n, l) for n, l in lines(directory, 'zram_mm_stat.txt') if l.strip()]
    if len(rows) != 1:
        return missing('zram_mm_stat.txt missing or not exactly one device snapshot')
    n, line = rows[0]; values = line.split()
    if len(values) < 3 or not all(v.isdigit() for v in values):
        return missing(f'zram_mm_stat.txt:{n}: malformed mm_stat')
    return observation(int(values[2]), f'zram_mm_stat.txt:{n}',
                       'mem_used_total only; excludes slot metadata and other driver allocations')


def gpu(directory):
    rows = [(n, re.fullmatch(r'allocated bo size \(kb\):\s*(\d+)\s*', l))
            for n, l in lines(directory, 'bo_stats.txt')]
    rows = [(n, m) for n, m in rows if m]
    if len(rows) != 1:
        return missing('bo_stats.txt missing or ambiguous (do not sum aliases of the same device)')
    n, match = rows[0]
    return observation(int(match[1]) * 1024, f'bo_stats.txt:{n}',
                       'V3D allocated BO view; overlaps Shmem/GEM/PSS and possibly CMA; sampled later than meminfo')


def driver_union(directory):
    rows = lines(directory, 'driver_cma_gpu_union.txt')
    if len(rows) != 1 or not rows[0][1].strip().isdigit():
        return missing('No deduplicated driver-owned CMA/GPU page union; cannot add CmaUsed to BO bytes')
    return observation(int(rows[0][1]), 'driver_cma_gpu_union.txt:1',
                       'Externally audited page union; ledger does not derive ownership from CMA or BO totals')


def boot(directory):
    out = {}
    for n, line in lines(directory, 'boot.log'):
        if 'Memory:' not in line:
            continue
        for key, label in [('code', 'kernel code'), ('rodata', 'rodata'), ('rwdata', 'rwdata'),
                           ('bss', 'bss'), ('init', 'init'), ('reserved', 'reserved'), ('cma_reserved', 'cma-reserved')]:
            m = re.search(r'(?:[ (]|, )(\d+)K ' + re.escape(label) + r'(?:,|\))', line)
            if m:
                if key in out:
                    raise ValueError('Multiple Memory lines; select one boot explicitly')
                out[key] = observation(int(m[1]) * 1024, f'boot.log:{n}')
    return out


def elf(directory):
    rows = lines(directory, 'elf_sections.txt')
    if not rows:
        return missing('elf_sections.txt missing')
    total, sources, recognized = 0, [], 0
    for n, line in rows:
        m = re.match(r'\s*\[\s*\d+\]\s+(\S+)\s+\S+\s+[0-9a-fA-F]+\s+[0-9a-fA-F]+\s+([0-9a-fA-F]+)\s+\S+\s+(\S+)', line)
        if not m:
            continue
        name, size, flags = m.groups(); recognized += 1
        if 'A' in flags and not name.startswith(('.debug_', '.init')) and name != '.exit.text':
            total += int(size, 16); sources.append(f'elf_sections.txt:{n}')
    if not recognized:
        return missing('elf_sections.txt: no readelf -SW section rows recognized')
    return {'bytes': total, 'sources': sources, 'reason': None,
            'note': 'SHF_ALLOC excluding debug/init/exit.text; ELF sum excludes padding and runtime allocations; percpu template included'}


def same_boot(directory):
    """Require explicit provenance; directory co-location alone is not proof."""
    names = ['boot_id.txt', 'boot_log_boot_id.txt']
    if (directory / 'boot_id_end.txt').exists():
        names.append('boot_id_end.txt')
    values, sources = [], []
    for name in names:
        rows = lines(directory, name)
        if len(rows) != 1 or not re.fullmatch(r'[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}', rows[0][1].strip()):
            return {'verified': False, 'reason': f'{name}: missing or invalid boot UUID', 'sources': sources}
        values.append(rows[0][1].strip().lower())
        sources.append(f'{name}:1')
    ok = len(set(values)) == 1
    return {'verified': ok, 'reason': None if ok else 'boot UUID mismatch; cross-boot addition refused',
            'sources': sources}


def build(directory):
    directory = Path(directory)
    mem = parse_meminfo(directory)
    def get(name):
        return mem.get(name, missing(f'meminfo.txt: {name} absent'))
    cats = {key: get(key) for key in ['Slab', 'SReclaimable', 'SUnreclaim', 'KernelStack',
            'PageTables', 'SecPageTables', 'Percpu', 'VmallocUsed', 'Shmem', 'Unevictable', 'Mlocked']}
    cats['VmallocUsed']['note'] = 'Includes module mappings; may overlap dynamic percpu allocations; not a caller breakdown'
    cats['Shmem']['note'] = 'Overlaps GPU/GEM, PSS and Unevictable; do not add those views'
    cats['Mlocked']['note'] = 'Subset/overlap of Unevictable, not additive'
    cats['module_core'] = modules(directory)
    cats['zram_pool'] = zram(directory)
    cats['gpu_bo'] = gpu(directory)
    cats['cma_used'] = calculate('CmaTotal - CmaFree', [(1, get('CmaTotal')), (-1, get('CmaFree'))])
    cats['cma_used']['note'] = 'Allocated CMA pages may be borrowed by ordinary allocations; not all driver-owned; overlaps GPU'
    cats['driver_cma_gpu_union'] = driver_union(directory)
    b = boot(directory)
    cats['static_image'] = elf(directory)
    if cats['static_image']['bytes'] is None:
        cats['static_image'] = calculate('boot code + rodata + rwdata + bss (excludes init)',
            [(1, b.get(k, missing(f'boot.log: {k} absent'))) for k in ['code', 'rodata', 'rwdata', 'bss']])
    cats['memblock_reserved'] = b.get('reserved', missing('No same-boot Memory reserved observation; no cross-boot imputation'))
    cats['memblock_reserved']['note'] = 'Memory: reserved is an aggregate, not disjoint memblock ownership; includes kernel image/reservations'
    ka_v0 = calculate('static_image + memblock_reserved + Slab + KernelStack + PageTables + Percpu + VmallocUsed',
                   [(1, cats[k]) for k in ['static_image', 'memblock_reserved', 'Slab', 'KernelStack', 'PageTables', 'Percpu', 'VmallocUsed']])
    ka_v0['warning'] = 'DEPRECATED: double counts static image in reserved and may double count Percpu in VmallocUsed.'
    ka = calculate('memblock_reserved + Slab + KernelStack + PageTables + VmallocUsed',
                   [(1, cats[k]) for k in ['memblock_reserved', 'Slab', 'KernelStack', 'PageTables', 'VmallocUsed']])
    ka['warning'] = 'Accounting view, not page ownership proof; static_image and Percpu are separate non-additive views. SecPageTables reported separately.'
    kb = calculate('K-A + zram_pool + driver_cma_gpu_union', [(1, ka), (1, cats['zram_pool']), (1, cats['driver_cma_gpu_union'])])
    kb['warning'] = 'Extends revised K-A; union unavailable unless ownership and overlap are measured; zram may overlap slab/vmalloc metadata.'
    kc = calculate('MemTotal - MemFree - Active(file) - Inactive(file) - AnonPages - Shmem',
        [(1, get('MemTotal'))] + [(-1, get(k)) for k in ['MemFree', 'Active(file)', 'Inactive(file)', 'AnonPages', 'Shmem']])
    kc['warning'] = 'Residual inside managed RAM, not kernel attribution; excludes reservations outside MemTotal; negative values are preserved'
    proof = same_boot(directory)
    kc_reserved = calculate('K-C + memblock_reserved (same boot only)', [(1, kc), (1, cats['memblock_reserved'])])
    if not proof['verified']:
        kc_reserved['bytes'] = None
        kc_reserved['reason'] = proof['reason']
    kc_reserved['sources'] += proof['sources']
    kc_reserved['warning'] = 'Managed-RAM residual plus same-boot reservations; still not unique kernel page ownership.'
    return {'schema_version': 2, 'boot_identity': proof, 'unit': 'bytes', 'categories': cats,
            'definitions': {'K-A': ka, 'K-A_v0': ka_v0, 'K-B': kb, 'K-C': kc, 'K-C_plus_reserved': kc_reserved},
            'context': {'Used': calculate('MemTotal - MemAvailable (capacity estimate)', [(1, get('MemTotal')), (-1, get('MemAvailable'))])},
            'warnings': ['Sequential reads are not atomic.', 'Do not sum categories to close Used.',
                         'Missing, unreadable and unmeasured are null, not zero.',
                         'K-A_v0 is deprecated. K-A/K-B remain accounting views, not physical page ownership totals.']}


def markdown(result):
    out = ['# Offline memory ledger', '', 'All values are bytes; views overlap.', '',
           '|Item|Bytes|Sources|Reason / note|', '|---|---:|---|---|']
    for k, m in {**result['categories'], **result['definitions'], **result['context']}.items():
        note = '; '.join(str(m.get(s) or '') for s in ['reason', 'note', 'formula', 'warning']).strip('; ')
        out.append(f'|{k}|{m["bytes"] if m["bytes"] is not None else "null"}|{", ".join(m["sources"])}|{note}|')
    out += ['', *result['warnings']]
    return '\n'.join(out) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('--json', required=True, type=Path)
    parser.add_argument('--markdown', required=True, type=Path)
    args = parser.parse_args()
    result = build(args.snapshot)
    args.json.write_text(json.dumps(result, indent=2) + '\n')
    args.markdown.write_text(markdown(result))


if __name__ == '__main__':
    main()
