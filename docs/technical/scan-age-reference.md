# Scan age reference (worker start ticks)

Phase 2 age buckets compare each file’s `LastWriteTimeUtc` ticks to a single **scan-start instant** captured in the worker. That reference is **not** stored on the compact model (avoid cloning it with `Copy-SapwoodCompactModelLists`). The same `[long]` tick drives elapsed time, files/s, and (later) age labels.

See [scan-utc-clocks.md](./scan-utc-clocks.md) for capture timing and UI/headless consumers of start/finish ticks. Bucket list layout: [compact-model-age-lists.md](./compact-model-age-lists.md).

## Capture and batches

`Invoke-SapwoodScanTraversal` sets `[long] $scanStartedUtcTicks` immediately before the enumerate loop and mirrors it on optional `-ScanClock` (MTA worker state).

Every progress batch includes the same value on **`Counts['ScanStartedUtcTicks']`** via `Get-SapwoodIssueStoreCountsForBatch` and `Send-SapwoodWorkerBatch`. Terminal batches do not carry `Counts`.

## UI first-seen storage

`Start-SapwoodUiHostedScan` clears `Window.Tag` **`ScanStartedUtcTicks`**. On drain, `Invoke-SapwoodUiDrainQueueTick` stores the first positive `Counts['ScanStartedUtcTicks']` on the window context. Summary elapsed, files/s, and future age UI all use that worker start—not the Scan click time.

## Own-file aggregate input (task 27 consumes)

On each file ingest, traversal calls **`Add-SapwoodFolderOwnFileAggregate`** with:

| Parameter | Source |
|-----------|--------|
| `ScanStartedUtcTicks` | Traversal local `$scanStartedUtcTicks` |
| `FileUtcTicks` | Entry `LastWriteTimeUtc.Ticks` (same value passed to `AddFile`) |

Optional parameters default to `0` for direct Pester calls that only exercise logical rollup (those files land in Unknown). Bucket selection is in [age-bucketing.md](./age-bucketing.md).

## Tests

- `tests/ScanAgeReference.Tests.ps1` — ScanClock ↔ batch counts, MTA worker batch ticks, UI drain context, aggregate parameters.
- `tests/test_phase2_26_scan_age_reference.py` — static traversal wiring plus Pester runner.
