# Find tab

The toolbar row under the scan-root bar has `FindTextBox` and `FindButton`. Enter in the box or the button runs `Invoke-SapwoodUiRunFind` and selects `FindTabItem`. `Ctrl+F` still only focuses the box.

## Match

`Get-SapwoodFindResultRows` walks `FolderNames`, then `FileNames`, and keeps a name when `[string].IndexOf(term, OrdinalIgnoreCase)` is at least 0. Full paths are not searched. A term shorter than `SapwoodFindMinTermLength` (2) sets `SapwoodFindMinLengthStatus` on the status bar and does not replace the grid.

The walk stops after `SapwoodFindMaxResults` (1000) kept matches. A later match sets `FindIsCapped` and the banner `Showing first 1,000 matches; narrow the term.` Paths for kept rows use `Get-FolderPath` / `Get-FilePath`.

## Rows and sort

Columns: Name, Kind (`Folder` / `File`), Path, Logical (folder subtree bytes or file logical bytes), Modified / Last activity (`Activity`, sort key `ActivityUtcTicks` from subtree newest ticks or file UTC ticks). Default order is logical bytes descending, then name. `FindGrid` uses `Register-SapwoodDataGridSortingHandler`; `ActivityUtcTicks` is a numeric first-click-descending key. Tie-break is Name.

## Snapshot

Search reads `Window.Tag.UiModelLists` at click time and stores `FindHasRun`, `FindIsCapped`, and `FindTerm`. `Invoke-SapwoodUiDrainQueueTick` does not call find again. While Scanning or Cancelling, `Update-SapwoodFindTabPresentation` sets the header to `Find (provisional)` and, after a search has run, adds `Results are from a running scan.` A new scan and `Clear-SapwoodUiInMemoryScanResults` clear the grid and those flags.

## Row actions and navigation

Find rows reuse the Folder Details row shape (`IsFolder`, `FolderIndex`, `FileIndex`, `Path`, etc.). **`Update-SapwoodUiPathActionFromFindSelection`** (on `FindGrid` selection and when the Find tab is selected) drives status-bar **Open in Explorer**, **Copy Path**, and **Show in tree** via **`Get-SapwoodPathActionTargetFromFolderDetailsRow`** and **`Get-SapwoodShowInTreeTargetFromFolderDetailsRow`**: folder hit → that folder; file hit → parent folder + file index for Show in tree.

**Copy list** uses the active grid when the Find tab is selected (`Get-SapwoodUiActivePathListGrid` → `FindGrid`; **`Get-SapwoodCopyListGridKindFromGrid`** → `Find`).

**Double-click / Enter** on `FindGrid` call **`Invoke-SapwoodUiHandleFindGridActivate`**: folder row → **`Select-SapwoodFolderInTree`** for that `FolderIndex`; file row → Explorer reveal (`/select,` on the row path), same pattern as Folder Details grid activation.

## CSV export

With the Find tab active, export scope is **`CurrentView:Find`** (`Get-SapwoodCsvExportScopeKindFromWindow`). The snapshot copies visible grid rows into **`FindResultRows`** and metadata adds **`# FindTerm:`** and **`# FindResultsCapped:`** (from `FindTerm` / `FindIsCapped`). Data columns: `Name`, `Kind`, `Path`, `LogicalBytes`, **`Modified`** (ISO from `ActivityUtcTicks`). See **`docs/technical/csv-export-integration.md`**.

## Tests

- Search: `tests/FindTab.Tests.ps1` and `tests/test_phase2_38_find.py` — `Report` matches `report.log` and `REPORTS` but not `repor`; one-character term; 1,200 hits → 1,000 rows and cap banner, unchanged after drain.
- Row actions / export: same Pester describe `Find row actions and export`; **`tests/test_phase2_39_find_row_actions.py`** — contract + filtered Pester (Show in tree folder vs file parent, grid activate, CSV preamble).
