# Scan UTC clocks (worker start and finish ticks)

One worker-owned clock drives scan timing: start at traversal entry, finish after the walk returns. The UI and headless JSON read those ticks; they do not start a separate clock when Scan is clicked or on the first drain tick.

## Traversal (`Invoke-SapwoodScanTraversal`)

Immediately before the enumerate `while` loop (after root close/enumerate frames are pushed), the worker captures:

```powershell
[long] $scanStartedUtcTicks = [DateTime]::UtcNow.Ticks
```

Optional `-ScanClock` (hashtable) receives `ScanStartedUtcTicks` at capture time and `ScanFinishedUtcTicks` after the loop completes. The function return object includes both properties on every completed walk.

Invalid roots that throw during normalization are out of band; headless validation failures never run traversal and omit tick fields.

## MTA worker batches and terminal

`Invoke-SapwoodScanWorkerCore` passes `-ScanClock $script:SapwoodActiveWorkerState` into traversal. `Send-SapwoodWorkerBatch` puts the stored start tick on every batch via `Get-SapwoodIssueStoreCountsForBatch` → `Counts['ScanStartedUtcTicks']`.

After traversal, `Send-SapwoodWorkerTerminal` sets `ScanFinishedUtcTicks` from `$result.ScanFinishedUtcTicks`. Terminal batches use `Kind = 'Terminal'` and do not carry `Counts`.

See also `docs/technical/scan-worker-runspace.md` and `docs/technical/scan-result-queue.md`.

## Headless JSON

`Invoke-SapwoodHeadlessScan` runs the same traversal on the caller thread. `New-SapwoodHeadlessScanResultSummary` adds camelCase keys when present on the result:

| JSON field | Source |
|------------|--------|
| `scanStartedUtcTicks` | Traversal return |
| `scanFinishedUtcTicks` | Traversal return |

Finish tick is always ≥ start tick on a completed scan.

## UI window context

On scan start, `Start-SapwoodUiHostedScan` clears `ScanStartedUtcTicks` and `ScanFinishedUtcTicks`; it does **not** set `ScanStartedUtc` locally.

During `Invoke-SapwoodUiDrainQueueTick`, the first batch with `Counts['ScanStartedUtcTicks']` stores **`ScanStartedUtcTicks`** on the window context (positive tick only).

Terminal batches set **`ScanFinishedUtcTicks`**. **`Update-SapwoodUiDrainSummary`** uses start ticks for the elapsed begin instant and the finish tick (when set) as the end instant, so **elapsed and files/s freeze** after completion. Rate and elapsed formatting: `docs/technical/summary-panel.md`. Age bucketing uses the same start reference on the own-file aggregate path; see [scan-age-reference.md](./scan-age-reference.md).

## Tests

- `tests/ScanUtcTicks.Tests.ps1` — headless JSON ticks and MTA terminal finish tick.
- `tests/test_phase2_18_scan_utc_ticks.py` — static placement in `Sapwood.ps1` plus Pester runner.
- `tests/FilesPerSecondRate.Tests.ps1` / `tests/test_phase2_19_files_per_second.py` — summary elapsed/rate freeze and em dash before 1s (see `docs/technical/summary-panel.md`).
- `tests/ScanAgeReference.Tests.ps1` / `tests/test_phase2_26_scan_age_reference.py` — batch/UI age reference and aggregate tick wiring (see [scan-age-reference.md](./scan-age-reference.md)).
