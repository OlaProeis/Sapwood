# Keywords tab

`KeywordsTabItem` matches an operator-supplied keyword list against scanned **folder and file names** in one pass over the UI compact-model lists and groups the hits three ways: per keyword, per folder, and per file. The purpose is triage before data is moved: find areas of a share whose names suggest sensitive material. File contents are never read; the metadata-only rule in `docs/prd.md` holds.

## Keyword list

`KeywordsTextBox` is multi-line (one keyword per line). **Match** (`KeywordsRunButton`, or Ctrl+Enter in the box) runs `Invoke-SapwoodUiRunKeywords`. **Load list…** (`KeywordsLoadButton`, `Invoke-SapwoodUiHandleKeywordsLoad`) opens `Microsoft.Win32.OpenFileDialog`, reads the file with `Read-SapwoodKeywordFile`, replaces the box text with the normalized list, and runs the match when a scan is loaded. Test override: `OpenKeywordFileDialogResult` (path or `$null` for cancel).

`Get-SapwoodKeywordListFromText` normalizes the text: trim each line, drop blank lines and lines starting with `#`, drop lines shorter than `SapwoodKeywordMinLength` (2), de-duplicate ordinal-ignore-case keeping first occurrence, stop at `SapwoodKeywordsMaxKeywords` (500, `Truncated`). An empty result sets `SapwoodKeywordsEmptyStatus` on the status bar and leaves the grids unchanged. The list is kept in `Window.Tag.KeywordsList`; it is not persisted to disk and the box text survives a new scan.

## Match

`Invoke-SapwoodKeywordSearch -ModelLists -Keywords` walks `FolderNames` then `FileNames`. A compiled alternation of all escaped keywords (`New-SapwoodKeywordPrefilterRegex`, `IgnoreCase | CultureInvariant`) is the fast pre-filter per name; each candidate is then confirmed per keyword with `[string].IndexOf(keyword, OrdinalIgnoreCase)` (`Get-SapwoodKeywordIndicesForName`), so match semantics equal the Find box. Full paths are not searched.

The result object holds compact hit lists rather than rows: `FolderHitIndices` / `FolderHitKeywordIndices` (`List[int]`, `List[int[]]`), `FileHitIndices` / `FileHitKeywordIndices`, and per-keyword arrays `KeywordFolderHits`, `KeywordFileHits`, `KeywordFileBytes`. Rows are materialized only for the displayed slice.

## Views

| Grid | Rows | Default order | Cap |
|------|------|---------------|-----|
| `KeywordsSummaryGrid` | One per keyword: Keyword, Folders (name hits), Files, Logical (sum of matching file bytes). `KeywordIndex` on the row. | Keyword list order | none |
| `KeywordsFoldersGrid` | `Name match` (own name contains a keyword; `Keywords` column lists them) and `Hotspot` (any folder with hits below it). Columns: Folder, Kind, Keywords, Own hits, Subtree hits, Path, Subtree logical, Last activity. | Own hits desc, Subtree hits desc | 1,000 |
| `KeywordsFilesGrid` | Every matching file: Name, Keywords (joined `; `), Path, Logical, Modified. | Logical bytes desc | 1,000 |

`Get-SapwoodKeywordHitCounts` builds `Own[]` and `Subtree[]` per folder: a matching file adds one own hit to its parent and one subtree hit to the parent and every ancestor (`FolderParentIndices` walk); a matching folder name does the same starting at its parent, so a folder's own counts exclude itself. `Get-SapwoodKeywordFolderRows` ranks candidates with a composite `[long]` key (`own << 32 | subtree`) through `[Array]::Sort` and reads from the end; `Get-SapwoodKeywordFileRows` sorts hit positions by logical bytes the same way. Neither uses `Sort-Object`. Both return `Rows`, `TotalCount`, `IsCapped`.

Selecting a summary row (`Invoke-SapwoodUiHandleKeywordsSummarySelection`) sets `Window.Tag.KeywordsSelectedIndex` and rebuilds the folder and file grids filtered to that keyword (`Test-SapwoodKeywordHitMatchesFilter`); hotspot counts are recomputed for that keyword only. **All keywords** (`KeywordsShowAllButton`) clears the selection. Headers read `Folders for "x" — N shown of M`. `Get-SapwoodKeywordReport` wraps search plus both views for headless use.

## Presentation and reset

`Update-SapwoodKeywordsTabPresentation` sets the header to `Keywords (provisional)` while Scanning or Cancelling and shows `KeywordsBannerText` with `SapwoodKeywordsProvisionalBanner` and/or `SapwoodKeywordsCapBanner`. Drain ticks do not rerun the match. `Clear-SapwoodUiKeywordsResults` (called from `Clear-SapwoodUiInMemoryScanResults` and the new-scan reset) drops `KeywordsSearch`, selection, and grid rows but keeps the typed list.

Sorting: all three grids use `Register-SapwoodDataGridSortingHandler`; `FolderHits`, `FileHits`, `OwnHits`, `SubtreeHits` are numeric first-click-descending keys; tie-breaks are Keyword, Path, and Name. `Reset-SapwoodDataGridSortState` resets glyphs only and keeps the computed rank order; the folders grid default glyph is Own hits descending.

## Row actions and navigation

Folder and file rows reuse the Folder Details row shape (`IsFolder`, `FolderIndex`, `FileIndex`, `Path`). `Window.Tag.KeywordsActiveGridName` tracks which of the two detail grids last had a selection (`Set-SapwoodUiKeywordsActiveGrid`, which also clears the other grid's selection). `Get-SapwoodUiKeywordsActiveGrid` feeds `Get-SapwoodUiActivePathListGrid`, so **Open in Explorer**, **Copy Path**, **Show in tree** (`Update-SapwoodUiPathActionFromKeywordsSelection`) and **Copy list** (`GridKind` `Keywords`) follow the active grid. Double-click / Enter (`Invoke-SapwoodUiHandleKeywordsGridActivate`): folder row selects it in the tree; file row reveals it in Explorer.

## CSV export (`CurrentView:Keywords`)

With the tab active the export scope is `Keywords` → `CurrentView:Keywords`. The snapshot copies the three grids into `KeywordsSummaryRows`, `KeywordsFolderRows`, `KeywordsFileRows` plus `KeywordsList`, `KeywordsSelected`, `KeywordsIsCapped`. Preamble adds `# Keywords:` (joined `; `), `# KeywordsSelected:` when filtered, and `# KeywordsResultsCapped:`. `Get-SapwoodCsvExportKeywordsRowsFromSnapshot` writes one table with header `Kind, Name, Keywords, Path, LogicalBytes, Modified, FolderHits, FileHits, OwnHits, SubtreeHits`; `Kind` is `Keyword`, `Name match`, `Hotspot`, or `File`, and unused columns are blank per kind.

## Headless `-KeywordFile`

`-KeywordFile <path>` with `-Headless` runs `Get-SapwoodHeadlessKeywordReport` after the scan and adds a `keywords` object to the JSON: `keywordFile`, `keywords`, `skippedShort`, `skippedDuplicate`, `keywordListTruncated`, `folderNameMatchCount`, `fileMatchCount`, `folderRowTotal`, `fileRowTotal`, `capped`, `perKeyword[]` (`keyword`, `folderHits`, `fileHits`, `fileBytes`), `folders[]` (`path`, `kind`, `keywords`, `ownHits`, `subtreeHits`, `logicalBytes`; capped at 1,000) and `files[]` (`path`, `keywords`, `logicalBytes`; capped at 1,000). A missing or unreadable file yields `keywordsError` instead and does not change `ScanState` or the exit code. The entry point serializes with `ConvertTo-Json -Depth 5` so the nested arrays stay objects.

## Tests

- `tests/KeywordsTab.Tests.ps1` — list parsing; per-keyword counts and bytes; hotspot ranking and name-match marking; per-keyword filtering and joined keyword names; 1,200 hits → 1,000 rows with exact totals; UI match / filter / All keywords / provisional / clear / Load list…; Show in tree and Copy list from both grids; grid activation; `CurrentView:Keywords` CSV; headless block and `keywordsError`.
- `tests/test_phase2_52_keywords.py` — static contract (controls, functions, no content reads in the search), real `-KeywordFile` CLI run against `tests/fixtures/standard-tree`, missing-file error, Pester wrapper.
