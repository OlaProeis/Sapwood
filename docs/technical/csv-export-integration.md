# CSV export UI integration (PRD §11)

Save dialog, overwrite confirmation, and scoped exports built on the core writer in `docs/technical/csv-export-format.md`. Implementation lives in the **export** section of `Sapwood.ps1`.

## User flow

1. **Export CSV** (`ExportCsvButton`) calls **`Invoke-SapwoodUiHandleExportCsv`** when enabled.
2. **`New-SapwoodCsvExportUiSnapshot`** captures a consistent UI-owned snapshot at click time (cloned `UiModelLists`, heap indices, issue samples, scan id/state, partial flags).
3. **`Invoke-SapwoodCsvSaveFileDialog`** shows **`Microsoft.Win32.SaveFileDialog`** (filter `*.csv`, `OverwritePrompt = $false` on the dialog — overwrite is handled separately).
4. If the target path already exists, **`Invoke-SapwoodUiPromptCsvOverwrite`** shows Yes/No before writing.
5. **`Export-SapwoodCsvFromSnapshot`** builds rows + metadata and calls **`Write-CsvFile`**.

**Enablement:** **`Test-SapwoodUiCsvExportAvailable`** / **`Update-SapwoodExportCsvButton`** — enabled when `UiModelLists` exists and scan state is not Idle or FailedBeforeStart (partial/in-progress exports allowed).

## Export scope

Active tab (or Help) selects scope via **`Get-SapwoodCsvExportScopeKindFromWindow`**; **`Get-SapwoodCsvExportScopeLabel`** sets `# ExportScope:` in metadata:

| Tab / context | Scope kind | Label pattern |
|---------------|------------|----------------|
| Folder Details | `FolderDetails` | `CurrentView:FolderDetails;Folder={path}` |
| Largest Files | `LargestFiles` | `CurrentView:LargestFiles` |
| Issues | `Issues` | `CurrentView:Issues` |
| Extensions | `Extensions` | `CurrentView:Extensions` |
| Find | `Find` | `CurrentView:Find` |
| Top Folders | `TopFolders` | `CurrentView:TopFolders` |
| Help/About | `FolderTotals` | `FolderTotals;Folder={path}` |
| Selected subtree | `SelectedSubtree` | `SelectedSubtree;Folder={path}` |

### Scan session metadata (all export scopes)

**`Add-SapwoodCsvExportScanSessionFieldsFromWindow`** copies **`ScanIdentity`**, **`ScanStartedUtcTicks`**, **`ScanFinishedUtcTicks`**, and **`ScanId`** (when set) from a window’s scan context into an export snapshot hashtable.

| Entry point | Window used |
|-------------|-------------|
| Main **Export CSV** | **`New-SapwoodCsvExportUiSnapshot`** → owner main window |
| **Compare** **Export CSV** | **`New-SapwoodCompareCsvExportSnapshot`** → **`CompareOwnerWindow`** (live scan identity/clocks, not snapshot file headers) |
| **Export subtree…** | **`New-SapwoodCsvExportUiSnapshot -ForcedScopeKind SelectedSubtree`** → main window (see **`docs/technical/selected-subtree-export.md`**) |

**`Get-SapwoodCsvExportMetadataFromSnapshot`** → **`New-SapwoodCsvExportMetadataCommentLines`** emit **`# ScanIdentity:`**, **`# ScanStartedUtc:`**, and **`# ScanFinishedUtc:`** (ISO 8601 via **`Format-SapwoodCsvTimestampFromUtcTicks`**) when those fields are on the snapshot. See **`docs/technical/scan-identity.md`** and **`docs/technical/scan-utc-clocks.md`**.

Row builders (raw byte values, full paths where applicable):

- **`Get-SapwoodCsvExportFolderDetailsRowsFromSnapshot`** — immediate children grid columns.
- **`Get-SapwoodCsvExportLargestFilesRowsFromSnapshot`** — heap top-N file rows.
- **`Get-SapwoodCsvExportIssuesRowsFromSnapshot`** — issue sample rows (ISO8601 timestamps via **`Format-SapwoodCsvTimestampFromUtcTicks`**).
- **`Get-SapwoodCsvExportExtensionsRowsFromSnapshot`** — Extensions tab grid via **`Get-SapwoodExtensionScopeView`** (same scope/rollup inputs as the UI).
- **`Get-SapwoodCsvExportFolderTotalsRowsFromSnapshot`** — one subtree totals row for the tree-selected folder (includes age and last activity; see below).
- **`Get-SapwoodCsvExportFindRowsFromSnapshot`** — Find tab grid rows at export click (not a re-search).
- **`Get-SapwoodCsvExportTopFoldersRowsFromSnapshot`** — Top Folders tab grid rows at export click (not a recompute for row order).

### Find (`CurrentView:Find`)

When the Find tab is active, **`New-SapwoodCsvExportUiSnapshot`** copies **`FindTerm`**, **`FindIsCapped`**, and the current **`FindGrid`** `ItemsSource` into **`FindResultRows`**. Metadata adds **`# FindTerm:`** and **`# FindResultsCapped:`** (`true` / `false`). See **`docs/technical/find-tab.md`**.

| Scope | CSV columns (data header order) |
|-------|----------------------------------|
| `CurrentView:Find` | `Name`, `Kind`, `Path`, `LogicalBytes`, **`Modified`** |

### Extensions (`CurrentView:Extensions`)

When the Extensions tab is active, **`New-SapwoodCsvExportUiSnapshot`** also copies **`ExtensionsScope`**, manual-summarize allowance, and the UI extension rollup dictionaries (`UiExtensionRollupBytes` / `Counts` / truncated flag). Metadata adds **`# ExtensionsScope:`** with the human label from **`Get-SapwoodExtensionScopeLabel`** (Whole scan, This folder, or This folder and subfolders). See **`docs/technical/extensions-tab.md`** for scope behavior.

| Scope | CSV columns (data header order) |
|-------|----------------------------------|
| `CurrentView:Extensions` | `Extension`, `LogicalBytes`, `Files`, `RootPercent` |

**LogicalBytes** and **RootPercent** are raw numeric export values (not **`Format-SapwoodBinarySize`** or provisional percent suffixes from the grid). **Extension** cells use the same formula-safe **`Format-CsvCell`** path as other exports (keys starting with `=`, `+`, etc.).

### Top Folders (`CurrentView:TopFolders`)

When the Top Folders tab is active, **`New-SapwoodCsvExportUiSnapshot`** copies **`TopFoldersScope`**, cap counts from **`Get-SapwoodTopFoldersView`** (`TopFoldersQualifiedCount`, `TopFoldersShownCount`, `TopFoldersIsCapped`), and the current **`TopFoldersGrid`** `ItemsSource` into **`TopFoldersResultRows`**. Metadata adds **`# TopFoldersScope:`** (human label from **`Get-SapwoodTopFoldersScopeLabel`**), **`# TopFoldersQualifiedCount:`**, **`# TopFoldersShownCount:`**, and **`# TopFoldersResultsCapped:`** (`true` / `false`). See **`docs/technical/top-folders-tab.md`**.

| Scope | CSV columns (data header order) |
|-------|----------------------------------|
| `CurrentView:TopFolders` | `Path`, `OwnLogicalBytes`, `OwnFiles`, `SubtreeLogicalBytes`, `Subfolders`, **`Modified`**, `Status` |

**OwnLogicalBytes** and **SubtreeLogicalBytes** are raw numeric values (not grid size formatting). **Modified** uses **`Format-SapwoodCsvTimestampFromUtcTicks`** on row **`ActivityUtcTicks`**. **Status** is the grid display string.

### Folder totals (`FolderTotals`)

Help/About export uses scope kind **`FolderTotals`**. One data row for the tree-selected folder.

| Scope | CSV columns (data header order) |
|-------|----------------------------------|
| `FolderTotals` | `FolderPath`, `SubtreeLogicalBytes`, `SubtreeFileCount`, `SubtreeFolderCount`, `CompressedSparseCount`, `Status`, **`LastActivity`**, **`Age0Bytes`**, **`Age1Bytes`**, **`Age2Bytes`**, **`Age3Bytes`**, **`AgeUnknownBytes`** |

**LastActivity** uses **`Format-SapwoodCsvTimestampFromUtcTicks`** on **`FolderSubtreeNewestUtcTicks`** (empty when ticks ≤ 0). Age columns are raw subtree bucket byte totals from **`FolderAgeSubtreeBytes0`**–**`Unknown`** (not size-formatted).

### CurrentView column schemas (Folder Details and Largest Files)

Exports align with the on-screen grids (`docs/technical/grid-detail-columns.md`). **Modified** uses export ISO timestamps, not the grid’s local `yyyy-MM-dd HH:mm zzz` display.

| Scope | CSV columns (data header order) |
|-------|----------------------------------|
| `CurrentView:FolderDetails` | `EntryType`, `Path`, `LogicalBytes`, `AllocatedBytes`, `RootPercent`, **`Modified`**, `Files`, `Subfolders`, `CompressedSparseCount`, `Flags`, `Status` |
| `CurrentView:LargestFiles` | `Path`, `LogicalBytes`, `AllocatedBytes`, `RootPercent`, **`Modified`**, `Flags` |

**`Get-SapwoodCsvExportFileModifiedCell`** reads `FileUtcTicks` for a file index and returns **`Format-SapwoodCsvTimestampFromUtcTicks`** (empty when ticks ≤ 0). Folder Details leaves **Modified** blank for folder rows; file rows use the same ticks as the grid. Largest Files applies it per heap snapshot file index.

**Formula-safe cells:** row builders pass raw strings; **`Write-CsvFile`** → **`Format-SapwoodCsvRowLine`** → **`Format-CsvCell`** adds the leading `'` only in the written file (see `docs/technical/csv-export-format.md`). Snapshot assembly does not mutate model paths.

Partial scans: snapshot sets **`IsPartialResults`** when state is Scanning/Cancelling or terminal partial states; metadata preamble reflects **`PartialResults: true`**.

## Test overrides

**`Invoke-SapwoodUiHandleExportCsv -TestOverride`** supports:

| Key | Purpose |
|-----|---------|
| `ExportCsvPath` / `SaveFileDialogResultPath` | Skip dialog; write to this path |
| `CsvOverwriteConfirmed` | Mock overwrite Yes/No |
| `ExportSnapshot` | Replace captured snapshot (integration tests) |

## Tests

- **`tests/CsvExportIntegration.Tests.ps1`** — byte-identical export vs **`tests/fixtures/csv-export-integration.golden.csv`**; overwrite confirm/cancel.
- **`tests/CsvExportColumns.Tests.ps1`** — Modified ISO8601 vs ticks 0 blank; formula prefix on exported path cells (`CurrentView:FolderDetails`).
- **`tests/test_task38_csv_export.py`** — integration contract checks + Pester runner.
- **`tests/test_task10_csv_export_columns.py`** — Modified column contract + `CsvExportColumns` Pester runner.
- **`tests/CsvExportExtensions.Tests.ps1`** — Extensions scope preamble, raw bytes, formula prefix on `=(none)` keys; **`tests/test_phase2_37_extensions_csv_export.py`** runner.
- **`tests/FindTab.Tests.ps1`** (describe `Find row actions and export`) and **`tests/test_phase2_39_find_row_actions.py`** — Find term/cap preamble and grid row export snapshot.
- **`tests/CsvExportTopFolders.Tests.ps1`** — Top Folders scope preamble (scope label, qualified/shown counts, cap flag) for a 1,500-folder Empty fixture; **`tests/test_phase2_41_top_folders_csv_export.py`** runner.
- **`tests/CsvExportScanMetadata.Tests.ps1`** — Scan identity/UTC clock preamble smoke for every export scope, compare owner propagation, FolderTotals age/last-activity columns; **`tests/test_phase2_49_csv_export_scan_metadata.py`** runner.
