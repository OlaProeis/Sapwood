# Compare snapshots

Help/About **Compare snapshots…** (`CompareSnapshotsButton`, `Show-SapwoodCompareWindow`) opens a second window parsed from `Get-SapwoodCompareWindowXaml`. It is not modal. `Window.Owner` is set only when the main window is already visible.

The window keeps a baseline side and a current side. Each side is a root path, folder rows (`RelativePath`, `SubtreeLogicalBytes`, `SubtreeFileCount`), and whole-scan extension rollup dictionaries (`ExtensionBytes`, `ExtensionCounts`). **Browse…** reads a `.fsnap` file with `Read-SapwoodSnapshotFile` (`Get-SapwoodCompareSideFromSnapshot` copies the Extensions table into rollup dictionaries). **Use current scan** builds the current side from the owner window’s `UiModelLists`, `ActiveScanRootPath`, and `UiExtensionRollupBytes` / `UiExtensionRollupCounts` via `Get-SapwoodCompareSideFromModelLists`. That button is disabled while the owner scan state is `Scanning`, and while there is no completed in-memory model (`Test-SapwoodCompareUseCurrentScanEnabled`). `Update-SapwoodUiScanStatePresentation` refreshes the button when a compare window is open.

## Folder delta

`Get-SapwoodCompareFolderRows` matches folders on `Get-SapwoodCompareRelativePathKey` with `StringComparer.OrdinalIgnoreCase`. Delta is current minus baseline subtree logical bytes.

| Condition | Change |
|-----------|--------|
| Path only on the current side | Added |
| Path only on the baseline side | Removed |
| Delta logical bytes > 0 | Grew |
| Delta logical bytes < 0 | Shrank |
| Delta logical bytes = 0 | Unchanged |

The summary line counts every change type, including hidden unchanged rows. **Show unchanged** is off by default and applies to **both** grids (`Select-SapwoodCompareFolderRows`). Folder rows are `pscustomobject` values so the grid binds property paths. Sort keys are the raw longs (`DeltaSubtreeLogicalBytes` and the baseline/current byte and file-count fields). `CompareFolderGrid` uses the shared header-click handler; the tie-break is `RelativePath`.

## Extension delta

`Get-SapwoodCompareExtensionRows` unions extension keys from both sides with `StringComparer.Ordinal`. Keys present on only one side use **0** logical bytes on the missing side. Each row exposes formatted baseline/current/delta columns plus sort keys `BaselineExtensionLogicalBytes`, `CurrentExtensionLogicalBytes`, and `DeltaExtensionLogicalBytes`. Rows also carry a `Change` value (same rules as folders) so the shared unchanged filter applies. `CompareExtensionGrid` is the second grid below the folder grid; it uses the same header-sort handler with tie-break `Extension`.

## Compare CSV export

**Export CSV…** (`CompareExportCsvButton`, enabled when both sides are loaded and compare rows exist) calls **`Invoke-SapwoodCompareUiHandleExportCsv`**. It captures visible folder and extension grid rows at click time (respecting **Show unchanged**) via **`New-SapwoodCompareCsvExportSnapshot`**, then **`Export-SapwoodCsvFromSnapshot`** with scope kind **`Compare`** and label **`CurrentView:Compare`**. Scan identity and UTC clocks in the CSV preamble come from the **owner** main window’s live scan context (**`Add-SapwoodCsvExportScanSessionFieldsFromWindow`**), not from imported `.fsnap` headers.

The export file uses the normal CSV writer (formula prefix on cells, UTF-8 BOM, metadata preamble). Preamble includes **`# CompareIncludeUnchanged:`** (`true` / `false`). Data is two tables in one file: folder compare columns (raw longs), a blank separator row, then extension compare columns (raw longs). Builder: **`Get-SapwoodCsvExportCompareRowsFromSnapshot`**.

Test overrides match the main window export path: `ExportCsvPath`, `CsvOverwriteConfirmed`, and optional `ExportSnapshot`.

## Different roots

`Test-SapwoodCompareRootsMatch` compares normalized roots (ordinal ignore case, trailing separator trimmed, drive roots kept as `D:\`). When they differ, compare runs only after Yes on the confirm dialog. `TestOverride.ConfirmRootMismatch` (`$true` or `$false`) skips the dialog. Declining clears both grids.

File-picker tests pass `CompareBaselinePath` and `CompareCurrentPath` instead of `OpenFileDialog`.

## Tests

`tests/CompareSnapshots.Tests.ps1`, `tests/test_phase2_46_compare_snapshots.py`, and `tests/test_phase2_47_compare_extensions.py`.
