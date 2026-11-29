# Phase 2 regression and static compliance gate

End-of-phase verification ensures phase 2 work did not break the single-script runtime contract or PRD acceptance behavior. Cyclopsctl runs the full pytest suite after implementation; agents use targeted tests only during task cycles.

## Static compliance (PRD §12)

Text scan of `Sapwood.ps1` without execution:

| Entry | Role |
|-------|------|
| `tests/Compliance.Static.Tests.ps1` | Forbidden patterns, `Add-Type` shape, WPF assembly allowlist |
| `tests/test_task41_compliance_static.py` | Pytest wrapper that invokes the Pester file |

Detail: `docs/technical/compliance-static.md`.

Phase 2 adds no new approved assemblies, PowerShell `class` definitions in production script text, or `Import-Module`. `Add-Type` remains preflight-only with `-AssemblyName` on the four WPF assemblies.

## Hot-path `Sort-Object` policy

Scan traversal, immediate-child folder ordering, and the top-files heap snapshot (`Get-SapwoodTopFilesSnapshot`, every 4th worker batch) must not use `Sort-Object` on hot paths (`Array.Sort` on key arrays instead; scriptblock `Comparison[T]` delegates cost ~10 µs per comparison and are avoided too — see `docs/technical/top-files-heap.md`). Regression coverage:

- `tests/EnumerateSliceStarts.Tests.ps1` / `test_phase2_02_enumerate_slice_starts.py`
- `tests/SliceRequeueAcceptance.Tests.ps1` / `test_phase2_07_slice_requeue_acceptance.py`
- `docs/technical/immediate-child-folder-lookup.md`

UI grid default ordering and header-click sort may use `Sort-Object` or in-memory reorder helpers where documented (e.g. grid materialization, DataGrid sort handler).

## PRD §15 slice / requeue acceptance

Consolidated Pester and pytest driver:

- `tests/SliceRequeueAcceptance.Tests.ps1`
- `tests/test_phase2_07_slice_requeue_acceptance.py`

Detail: `docs/technical/slice-requeue-acceptance.md`.

## Full suite command

```bash
python -m pytest
```

Includes phase 1 and phase 2 pytest modules (each typically shells out to focused Pester files). Repeat-scan memory, signing, and Slow-tagged benchmarks live in the same run; see individual technical docs for budgets and skips.

## Repeat-scan memory under full suite

UI-hosted five-cycle working-set checks use a higher growth budget than headless medium scans because WPF retains presentation caches across phase 2 tabs. Sampling uses aggressive GC and min-to-max growth across samples. Detail: `docs/technical/repeat-scan-memory-tests.md`.
