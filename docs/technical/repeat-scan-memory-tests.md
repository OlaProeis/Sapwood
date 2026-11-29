# Repeated-scan memory regression tests

Pester suite **`tests/RepeatScan.Memory.Tests.ps1`** guards against runspace leaks and unbounded working-set growth when scans or UI window cycles repeat on the same process.

## Headless medium fixture

Five synchronous **`Invoke-SapwoodHeadlessScan`** runs against a generated flat-dir package (5000 files in one directory; manifest verified via **`Test-SapwoodExpectedLogicalManifest`**). **`Resolve-SapwoodFlatDir5000Package`** reuses `tests/fixtures/flat-dir-5000` or `tests/fixtures/flat-dir-throughput-*` when one is already on disk, and otherwise runs `Generate-FlatDir.ps1`. Those trees are gitignored.

After each iteration:

- Scan state is **`Completed`**.
- **`SapwoodScanWorker`** runspace count is **0** (headless traversal is in-process; no worker runspaces should remain).

Working set is sampled with **`Process.WorkingSet64`** before the loop and after each scan. **`Get-SapwoodProcessWorkingSetBytes`** runs three **`GC.Collect`** / **`WaitForPendingFinalizers`** rounds, then a forced Gen2 collect when supported, so ephemeral post-scan allocations do not inflate growth readings.

## UI window cycles

Five full UI-hosted scans on **`tests/fixtures/standard-tree`** (small tree for fast cycles):

1. **`Invoke-SapwoodPreflight`** with **`SkipStaCheck`** (same as other UI Pester suites).
2. **`Start-SapwoodUiHostedScan`** → drain with **`Invoke-SapwoodUiDrainQueueTick`** until the worker session is disposed and scan state is terminal with results → **`Close-SapwoodUiHostedScan`**.
3. Assert **`Completed`**, worker runspace count **0**, and total runspace count unchanged from before the loop.

## Growth assertions

Shared helper **`Assert-SapwoodRepeatScanWorkingSetSamples`**:

- Growth is **max sample minus min sample** across the series (not first-to-last only), so a low baseline sample does not overstate leak signal.
- **Headless** cycles: growth must be **&lt; 60 MiB** (`SapwoodRepeatScanMaxWorkingSetGrowthBytes`; budget accounts for 18 parallel folder list columns including age subtree byte lists).
- **UI window** cycles: growth must be **&lt; 64 MiB** (`SapwoodRepeatScanUiMaxWorkingSetGrowthBytes`; phase 2 WPF tabs and presentation caches above the headless budget).
- If working set **strictly increases on every** consecutive sample **and** total growth reaches the budget, the test fails (monotonic leak pattern).

Out of scope: 1M-entry soak or benchmark runs (manual validation only).

## Running

```powershell
pwsh -NoProfile -STA -Command "Invoke-Pester -Path tests/RepeatScan.Memory.Tests.ps1 -Output Detailed"
```

STA is required for the UI window cycle describe block.

## Pytest driver

**`tests/test_task43_repeat_scan_memory.py`** runs the Pester file when PowerShell 7.4+ (`pwsh`) is available.

## Related docs

- Headless API: `docs/technical/headless-scan.md`
- UI worker lifecycle: `docs/technical/ui-worker-lifecycle.md`
- Flat-dir fixture (5000 files): `docs/technical/cancel-throughput-tests.md`
- Memory guard (working-set sampling during scan): `docs/technical/memory-guard.md`
