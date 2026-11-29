# Top Folders tab

`TopFoldersTabItem` lists folders from the UI compact-model lists. The scope combo (`TopFoldersScopeComboBox`, `Window.Tag.TopFoldersScope`) picks one of three scopes. `SapwoodTopFoldersMaxRows` is 1000. Index selection uses `[int[]]` and `[Array]::Sort` with a `Comparison[int]`. There is no `Sort-Object` and no path built until a row is shown.

| Scope tag | Label | Set | Order |
|-----------|--------|-----|--------|
| `LargestOwnSize` | Largest own size | Every folder | `FolderOwnLogicalBytes` descending, folder name ordinal |
| `MostOwnFiles` | Most own files | Every folder | `FolderOwnFileCounts` descending, folder name ordinal |
| `Empty` | Empty | Own files 0, subtree files 0, subtree folders 0, `FolderStatusBytes` 0 | Full path ordinal ascending |

Own bytes and own file counts are the folder's direct files, not descendants. A parent whose bytes live only in a child stays below a folder that holds those bytes itself.

## Empty while scanning

Empty is only final for closed folders. While Scanning or Cancelling, `Get-SapwoodTopFoldersView` drops `Window.Tag.TopFoldersOpenFolderIndex` and every ancestor (`Get-SapwoodTopFoldersOpenAncestorSet`). The worker copies `OpenFolderIndex` onto each scan batch (`New-SapwoodScanBatch`); the drain stores it on the UI context. A non-zero status byte (access denied and any other incomplete status) is excluded in every state.

`TopFoldersBannerText` is used only for Empty. The qualified count is the full match count, not the capped row count: `1,500 empty folders (showing 1,000)` (`N0`, invariant culture). While scanning, the banner also includes `SapwoodTopFoldersEmptyScanningNotice`.

## Columns and actions

Columns: Path, Own logical (`OwnLogicalBytes`), Own files, Subtree logical (`SubtreeLogicalBytes`), Subfolders, Last activity (`ActivityUtcTicks` from `FolderSubtreeNewestUtcTicks`), Status. Rows set `IsFolder`, `FolderIndex`, and `FileIndex` `-1`.

`TopFoldersGrid` is registered with `Register-SapwoodDataGridSortingHandler`. Tie-break is Path. Changing scope clears that grid's persisted sort and restores the scope glyph (own logical descending, own files descending, or path ascending).

Selection updates Open in Explorer, Copy Path, Show in tree, and Copy list (`GridKind` `TopFolders`). Double-click and Enter call `Invoke-SapwoodUiHandleTopFoldersGridActivate`, which selects `FolderIndex` in the tree.

## Refresh

`Get-SapwoodTopFoldersView` runs when the tab is selected, the scope changes, **Refresh** is clicked (`Invoke-SapwoodUiRefreshTopFolders`), or `Update-SapwoodUiScanStatePresentation` runs in a non-provisional state while the tab is selected. Drain ticks do not rebuild the grid. The header is `Top Folders (provisional)` while Scanning or Cancelling. A new scan clears the grid, the banner, and `TopFoldersOpenFolderIndex`.

## CSV export (`CurrentView:TopFolders`)

With the Top Folders tab active, export scope is **`CurrentView:TopFolders`** (`Get-SapwoodCsvExportScopeKindFromWindow`). The snapshot copies visible grid rows into **`TopFoldersResultRows`** and metadata adds **`# TopFoldersScope:`**, **`# TopFoldersQualifiedCount:`**, **`# TopFoldersShownCount:`**, and **`# TopFoldersResultsCapped:`** (from **`Get-SapwoodTopFoldersView`** at click time). Data columns: `Path`, raw own/subtree byte counts, `OwnFiles`, `Subfolders`, ISO **`Modified`**, and **Status**. See **`docs/technical/csv-export-integration.md`**.

## Tests

`tests/TopFolders.Tests.ps1` and `tests/test_phase2_40_top_folders.py`: own-size ranks direct bytes over a child-only parent; 50,000 zero-byte own files win most-files; Empty omits access-denied and the open folder's ancestors while scanning; 1,500 empty folders show 1,000 rows and the banner count; a scanning presentation pass does not reorder until Refresh.

`tests/CsvExportTopFolders.Tests.ps1` and `tests/test_phase2_41_top_folders_csv_export.py`: capped Empty export preamble and **`CurrentView:TopFolders`** scope label.
