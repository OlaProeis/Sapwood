# Selected subtree CSV export

Status-bar **Export subtree…** writes the selected folder and every descendant as a formula-prefixed CSV. It uses the same writer as other exports (`Write-CsvFile`). It does not write a `.fsnap` snapshot.

## Enablement and selection

`ExportSubtreeButton` starts disabled. **`Update-SapwoodExportSubtreeButton`** / **`Test-SapwoodUiExportSubtreeAvailable`** enable it only when **`Test-SapwoodUiCsvExportAvailable`** is true and **`Get-SapwoodExportSubtreeFolderIndex`** is ≥ 0.

Folder index resolution:

1. Folder Details selected row when `IsFolder` is true and `FolderIndex` ≥ 0.
2. Otherwise the tree `TreeViewItem` folder index.
3. Otherwise `SelectedFolderIndex` on the window scan context.

The button is refreshed with path-action updates, scan-state presentation, and main-window wiring.

## Rows and paths

**`Invoke-SapwoodUiHandleExportSubtree`** captures **`New-SapwoodCsvExportUiSnapshot`** with `-ForcedScopeKind SelectedSubtree` and `-UseExplicitFolderIndex`. Scope label is `SelectedSubtree` or `SelectedSubtree;Folder={path}` from **`Get-SapwoodCsvExportScopeLabel`**.

**`Get-SapwoodCsvExportSelectedSubtreeRowsFromSnapshot`** walks immediate children through **`Get-SapwoodChildFolderRange`** in range order (depth-first, first child before the next sibling). Full paths are built only forward: the selected folder path once, then **`Join-SapwoodReconstructedPathSegment`** for each child name. The walk sets `SubtreeFolderCount` on the snapshot (selected folder plus descendants).

| Column | Source |
|--------|--------|
| `FolderPath` | Forward-built full path |
| `SubtreeLogicalBytes`, `SubtreeFileCount`, `SubtreeFolderCount` | Subtree rollup lists |
| `OwnLogicalBytes`, `OwnFileCount` | Own-file lists |
| `CompressedSparseCount`, `Status` | Same display rules as folder totals |
| `LastActivity` | `Format-SapwoodCsvTimestampFromUtcTicks` on `FolderSubtreeNewestUtcTicks` (empty when ticks ≤ 0) |
| `Age0Bytes` … `AgeUnknownBytes` | Age subtree byte lists, raw integers |

Preamble (SelectedSubtree only) adds **`# SelectedFolderPath:`** and **`# SubtreeFolderCount:`** beside the usual export comments, including scan identity and UTC clocks from **`Add-SapwoodCsvExportScanSessionFieldsFromWindow`**.

Save dialog, overwrite confirm, and `TestOverride` keys match Export CSV (`ExportCsvPath`, `SaveFileDialogResultPath`, `CsvOverwriteConfirmed`, `ExportSnapshot`).

## Tests

- `tests/CsvExportSelectedSubtree.Tests.ps1`
- `tests/test_phase2_48_selected_subtree_export.py`
