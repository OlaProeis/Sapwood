# Memory guard (MaxFileRecords and working set)

Script parameters `-MaxFileRecords` (default 2,000,000) and `-MaxWorkingSetMiB` (default 1536) cap retained file metadata and sampled process working set during a scan. Breaching either limit stops traversal as **`FailedPartial`** with exactly one **`ResourceLimit`** issue; partial compact-model results are kept and close-time rollups still run. Records are never silently dropped—the file cap is enforced immediately before each `AddFile`.

## APIs (scan-worker section)

| Function | Role |
|----------|------|
| `New-SapwoodMemoryGuardState` | Builds guard state from limits; working-set sample interval defaults to `SapwoodMemoryGuardWorkingSetCheckIntervalDefault` (256, max 256) |
| `Test-SapwoodMemoryGuardFileRecordLimit` | Trips when `GetFileCount` ≥ `MaxFileRecords` (check before every new file) |
| `Test-SapwoodMemoryGuardWorkingSetSample` | Every N processed entries (or `-Force`), compares `Process.GetCurrentProcess().WorkingSet64` to `MaxWorkingSetMiB` |
| `Test-SapwoodMemoryGuardAfterBatch` | File-count check plus forced working-set sample—intended after each worker→UI batch (queue path) |
| `Invoke-SapwoodMemoryGuardTrip` | Sets `Tripped`, emits a single `ResourceLimit` issue via `Add-SapwoodIssue` (`Operation`: `MemoryGuard`) |

Guard state exposes `Tripped` and `ResourceIssueEmitted` so duplicate issues are not recorded.

## Traversal wiring

`Invoke-SapwoodScanTraversal` accepts `MaxFileRecords`, `MaxWorkingSetMiB`, and optional prebuilt `MemoryGuard`. When `MemoryGuard` is omitted, a new state is created from the limit parameters.

During the walk:

- Working set is sampled on the guard interval alongside cancellation checks. The traversal keeps the entries-since-sample counter in a local and writes it back to `MemoryGuard.EntriesSinceWorkingSetCheck` when the loop exits; the interval itself comes from the guard state.
- Before each file record the cap is checked. The reparse-policy path calls `Test-SapwoodMemoryGuardFileRecordLimit` directly; the inline plain-file path compares `FileNames.Count` to `MaxFileRecords` first and calls the same function only when the cap is reached, so the trip (issue, `Tripped`) is produced identically. On trip, enumeration stops (no further files or directory expansion) but **close** frames still invoke `Invoke-SapwoodCloseFolderRollup`.
- Final `ScanState`: **`FailedPartial`** if the guard tripped (overrides cancel and issue-only completion). Return object includes `MemoryGuard`.

## Headless entry (tests)

`Invoke-SapwoodHeadlessScan` validates the root with `Invoke-SapwoodValidateScanRoot`, then calls `Invoke-SapwoodScanTraversal` with the given limits. Invalid roots return `FailedBeforeStart` without a model. CLI `-Headless` and JSON output are documented in `docs/technical/headless-scan.md`.

## Tests

- `tests/MemoryGuard.Tests.ps1` — flat temp tree (>100 files), `-MaxFileRecords 100`, expects `FailedPartial`, one `ResourceLimit`, file count ≤ cap, consistent root subtree file count.
- `tests/test_task16_memory_guard.py` — static script checks and Pester runner.
