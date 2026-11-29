# Largest Files tab (heap snapshot materialization)

The **Largest Files** tab binds `FilesGrid` to the worker’s latest top-1000 heap snapshot (`Window.Tag.LastHeapSnapshot`). Rows are materialized on the UI thread from compact-model file indices via path reconstruction; heap maintenance stays in the scan worker (`docs/technical/top-files-heap.md`).

## APIs

| Function | Role |
|----------|------|
| `Get-SapwoodLargestFilesGridRows` | Builds up to `SapwoodTopFilesCap` (1000) `List[hashtable]` rows in heap snapshot order |
| `Get-SapwoodLargestFilesGridSignature` | Signature for `Set-SapwoodGridItemsSourceIfChanged` (indices + per-file logical/allocated/flags/UTC ticks + root logical + scan state) |
| `Get-SapwoodCompactModelFromLists` | Adapts `UiModelLists` dictionary for `Get-FilePath` |
| `Update-SapwoodLargestFilesGrid` | Refreshes `FilesGrid` when the tab is selected or on drain after heap/model changes |
| `Update-SapwoodLargestFilesTabPresentation` | Tab header `Largest Files (provisional)` while Scanning/Cancelling |
| `Test-SapwoodUiLargestFilesTabIsSelected` | True when `DetailViewsTabControl` selected tab header starts with `Largest Files` |

## Row shape

Each row is a `hashtable` bound to `FilesGrid` columns (Path, Logical, Allocated, % of Root, Modified, Flags). Modified formatting: `docs/technical/grid-detail-columns.md`.

| Key | Value |
|-----|--------|
| `Path` | Full path from `Get-FilePath` on list-backed model |
| `Logical` | `Format-SapwoodBinarySize` of file logical bytes |
| `LogicalBytes` | Raw `long` (tests / ordering) |
| `Allocated` | `Get-SapwoodFileAllocatedDisplayFromLists` or empty |
| `RootPercent` | `Format-SapwoodRootPercentDisplay` vs root folder subtree logical; suffix ` (provisional)` while Scanning/Cancelling |
| `Modified` | `Format-SapwoodLocalTimeFromUtcTicks` of `FileUtcTicks` (blank when ticks are 0) |
| `Flags` | `Format-SapwoodFileFlagsDisplay` |

Snapshot indices are already sorted descending by logical size (heap snapshot API); the grid does not re-sort.

## When rows refresh

- **Drain tick:** After a batch updates `LastHeapSnapshot`, signature is invalidated; `Update-SapwoodLargestFilesGrid` runs when the Largest Files tab is selected or when the heap changed (so switching tabs picks up the latest snapshot).
- **Tab selection:** `DetailViewsTabControl` `SelectionChanged` calls `Update-SapwoodLargestFilesGrid -ForceRefresh`.
- **Scan state:** `Update-SapwoodUiScanStatePresentation` updates the tab header and refreshes the grid if that tab is active (drops provisional labels when the scan completes).
- **New scan:** `Start-SapwoodUiHostedScan` clears `LastHeapSnapshot`, `LastFilesSignature`, and `FilesGrid.ItemsSource`.

PRD §6: top 1,000 **observed** entries by logical size; no completeness claim until scan completion (provisional tab header and percent labels during scan).

## Return-value note

`Get-SapwoodLargestFilesGridRows` returns `,$rows` (unary comma) so PowerShell does not unroll a single-row `List[hashtable]` into one hashtable (which would make `.Count` report key count instead of row count).

## Navigation

Double-click and Enter on a file row call **`Invoke-SapwoodUiHandleLargestFilesGridActivate`** (Explorer reveal only; tree selection unchanged). **Show in tree** is separate on the status bar. Detail: [grid-navigation.md](./grid-navigation.md).

## Tests

`tests/LargestFilesView.Tests.ps1`: cap ≤1000, descending logical order, path reconstruction, provisional root percent while Scanning. `tests/test_task30_largest_files_view.py` runs that suite and checks drain integration for `Update-SapwoodLargestFilesGrid`.
