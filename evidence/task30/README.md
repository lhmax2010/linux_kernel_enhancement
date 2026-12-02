# Task30 public evidence

- `snapshots/{sr,b}_{1,2,3}/`: first-main-snapshot memory fields, one zram device,
  one V3D BO view, vmstat, and an explicitly identified local-build ELF reference.
  No process names or service contents are included. Original-line mappings and
  full raw-output hashes remain in the local task report.
- `ledger_*.json/.md`, `ledger_statistics.json`: reproducible tool outputs;
  values use bytes, including unrounded means. `inventory.json` lists missing inputs.
- `current_sections.json`, `*_current_{readelf,size}.txt`: local SR/B artifacts,
  obtained using each corresponding buildroot's platform tools.
- `historical_sections.json`, `{gcc,llvm}_f240_*.txt`: same-source compiler reference.
- `config_audit.md`: common public symbols, four configuration columns; `L` means
  the original configuration line number. Full internal audit stays local.
- `compiler_config_diff.json`, `compiler_config_explanation.md`,
  `compiler_config_sources.txt`: all 32 GCC/LLVM differences and source rationale.
- `thumb2_result.json`, `thumb2_diffconfig.txt`, `thumb2_olddefconfig*.log`:
  failed helper-rebuild guard and successful configuration-only retry.
  Complete generated config is retained locally; no kernel target was compiled.
- `arm_assembly_surface.json`: lexical assembly review surface, not a risk estimate.
- `accounting_and_thumb_sources.txt`: public SR source references.
- `unit_tests.txt`: eight standard-library tests; `validation.json` records checks.
- `SHA256SUMS`: hashes of public evidence files, excluding itself.

No board access, build, deployment or new runtime measurement occurred.
The detailed execution log, source coverage inventory, PM recovery checks and
backup receipts remain in `vendor_local/task30/`. See docs/30 for limitations.
