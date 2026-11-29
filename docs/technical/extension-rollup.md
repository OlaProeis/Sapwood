# Extension rollup (worker state)

Whole-scan extension totals (logical bytes and file counts per key) live on the scan worker only—not on the compact model. This document covers key derivation, ingest-time dictionary maintenance, batch publish cadence, UI snapshot fields, and headless JSON. The Extensions tab that reads this snapshot is in [extensions-tab.md](./extensions-tab.md).

## Key derivation

`Get-SapwoodFileExtensionKey -FileName` uses the file name only:

| Input pattern | Key |
|---------------|-----|
| No `.`, trailing `.`, or `.` only as first character (e.g. `.gitignore`, `README`) | `(none)` |
| Substring after the last `.` when that dot is not the first character | Lowercased with `ToLowerInvariant()` (e.g. `report.log` and `REPORT.LOG` → `log`) |
| Extension length &gt; 32, or any control character in the extension | `(other)` |

Constants: `SapwoodExtensionKey_None`, `SapwoodExtensionKey_Other`, `SapwoodExtensionKeyMaxLength` (32), `SapwoodExtensionKeyMaxDistinct` (512).

## Worker dictionaries

`Initialize-SapwoodWorkerExtensionRollup -WorkerState` runs when the worker model is created. It sets on the worker hashtable (same object passed as `-ScanClock` to traversal):

- `ExtensionRollupBytes` — `Dictionary[string,long]`
- `ExtensionRollupCounts` — `Dictionary[string,int]`
- `ExtensionRollupTruncated` — `[bool]`, initially `$false`

`Add-SapwoodExtensionRollupFile -WorkerState -FileName -LogicalBytes` updates bytes and counts for the resolved key. At most **512 distinct keys besides `(other)`**: when a file would introduce a new key and that cap is already reached, bytes and count go to `(other)` and `ExtensionRollupTruncated` becomes `$true`. Keys that already exist keep updating; inherent `(other)` keys (long or control extensions) do not consume a distinct slot.

## Ingest wiring

After each file’s `Add-SapwoodFolderOwnFileAggregate`, `Invoke-SapwoodScanTraversal` calls `Add-SapwoodExtensionRollupFile` when `ScanClock['ExtensionRollupBytes']` is present. The UI worker and `Invoke-SapwoodHeadlessScan` both initialize rollup via `Initialize-SapwoodWorkerExtensionRollup` on the object passed as `-ScanClock`.

## Batch publish cadence

`Send-SapwoodWorkerBatch` does **not** copy rollup dictionaries on every batch. Publish uses the same gate as the top-files heap snapshot: `Update-SapwoodHeapSnapshotThrottle` (and `ForceHeap` on the final forced batch). `Add-SapwoodExtensionRollupToBatchCounts` runs after `Get-SapwoodIssueStoreCountsForBatch` with `-IncludeExtensionRollup $includeHeap`.

When included, batch `Counts` carry:

| Key | Type | Notes |
|-----|------|--------|
| `ExtensionRollupIncluded` | `[bool]` | `$true` only on publish batches |
| `ExtensionRollupTruncated` | `[bool]` | Worker truncated flag at publish time |
| `ExtensionRollupBytes` | `Dictionary[string,long]` | Clone: `[Dictionary[string,long]]::new($source)` |
| `ExtensionRollupCounts` | `Dictionary[string,int]` | Clone: `[Dictionary[string,int]]::new($source)` |

When not included, only `ExtensionRollupIncluded = $false` is set (no dictionary copies).

Over a 5,000-file worker scan, batches with `ExtensionRollupIncluded = true` are at most heap-snapshot batches plus one; the final progress batch always includes rollup.

## UI snapshot

`Invoke-SapwoodUiDrainQueueTick` calls `Update-SapwoodUiExtensionRollupFromCounts` for each progress batch. The UI replaces `Window.Tag` fields only when `ExtensionRollupIncluded` is true:

- `UiExtensionRollupBytes`, `UiExtensionRollupCounts` — cloned dictionaries
- `UiExtensionRollupTruncated` — bool from batch counts

Cleared on new scan start and shutdown (same lifecycle as `LastHeapSnapshot`).

## Headless JSON

`Invoke-SapwoodHeadlessScan` returns `ExtensionRollupIncluded = $true` and cloned `ExtensionRollupBytes` / `ExtensionRollupCounts` plus `ExtensionRollupTruncated`. `New-SapwoodHeadlessScanResultSummary` maps these to camelCase JSON keys: `extensionRollupIncluded`, `extensionRollupTruncated`, `extensionRollupBytes`, `extensionRollupCounts` (hashtables for serialization).

## Verification

- `tests/ExtensionRollup.Tests.ps1` — key mapping, 512-key cap, 513th key → `(other)` + truncated, existing key still accumulates.
- `tests/test_phase2_34_extension_rollup.py` — function presence, traversal wiring, Pester runner.
- `tests/ExtensionRollupPublish.Tests.ps1` — 5000-file worker cadence bound, dictionary clone isolation, headless summary JSON, UI swap when flag true.
- `tests/test_phase2_35_extension_rollup_publish.py` — batch/UI/headless wiring checks and Pester runner.
