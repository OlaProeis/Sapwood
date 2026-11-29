# DataGrid header-click sort

Folder Details, Largest Files, Issues, Extensions, and Find take over `DataGrid.Sorting`. The handler sets `e.Handled = $true`, sorts the current row list in code, and assigns a new `ItemsSource`. There is no `ICollectionView` and no `SortDescriptions`.

## Sort keys

`Initialize-SapwoodMainWindowDataGridBindings` sets each column `SortMemberPath` to the raw row key, not the display string:

| Display | Sort key | First click |
|---------|----------|-------------|
| Logical, % of Root | `LogicalBytes` | Descending |
| Allocated | `AllocatedBytes` | Descending |
| Modified | `UtcTicks` | Descending |
| Last activity | `NewestUtcTicks` | Descending |
| Stale | `StaleBytes` | Descending |
| Files, Subfolders, Compressed/Sparse | count fields | Descending |
| Issues Timestamp | `TimestampUtcTicks` | Descending |
| Find Modified / Last activity | `ActivityUtcTicks` | Descending |
| Name, Path, Flags, Status, Category, Operation, Message | text | Ascending |

Numeric and time keys use `Get-SapwoodDataGridFirstClickDirection` (descending). Text uses ordinal ignore-case. The tiebreak is Name on Folder Details, Path on Largest Files and Issues, and Extension on Extensions, ascending. A second click on the same column flips direction. `Column.SortDirection` is set after `ItemsSource` assignment so the header glyph survives the rebind.

Row builders store the raw keys beside the display strings (`LogicalBytes`, `AllocatedBytes`, `UtcTicks`, `NewestUtcTicks`, `StaleBytes`, `TimestampUtcTicks`).

## Persistence

`Window.Tag.DataGridSortStates` holds one entry per grid (`SortMemberPath`, `Direction`, `Header`). `Invoke-SapwoodApplyPersistedDataGridSort` reapplies that order when a drain rebuild replaces rows. With no entry, Folder Details and Largest Files stay on the builder default (logical descending, name ascending) and the Logical header shows the descending glyph. Issues stay in sample order.

`Reset-SapwoodDataGridSortState` clears the map, restores default glyphs, and re-sorts Folder Details, Largest Files, Extensions, and Find to logical descending. `Start-SapwoodUiHostedScan` and `Clear-SapwoodUiInMemoryScanResults` both call it.

Return row lists with the unary comma (`return ,$Rows`). A one-item `List[T]` otherwise unwraps to the row, and `ItemsSource` rejects it.

Find is wired (`FindGrid`, tie-break `Name`, activity key `ActivityUtcTicks`). Top Folders is wired (`TopFoldersGrid`, tie-break `Path`; numeric keys `OwnLogicalBytes`, `OwnFiles`, `SubtreeLogicalBytes`, `Subfolders`, `ActivityUtcTicks`). Compare folder delta is wired (`CompareFolderGrid`, tie-break `RelativePath`; numeric keys `BaselineSubtreeLogicalBytes`, `CurrentSubtreeLogicalBytes`, `DeltaSubtreeLogicalBytes`, and the matching file-count fields). Compare extension delta is wired (`CompareExtensionGrid`, tie-break `Extension`; numeric keys `BaselineExtensionLogicalBytes`, `CurrentExtensionLogicalBytes`, `DeltaExtensionLogicalBytes`). Extensions tab is wired (`ExtensionsGrid`, tie-break `Extension`). Scope changes clear the Top Folders sort entry. See [top-folders-tab.md](./top-folders-tab.md) and [compare-snapshots.md](./compare-snapshots.md).

## Tests

`tests/DataGridSort.Tests.ps1` (STA): two Logical header clicks on Folder Details end ascending with `e.Handled` and an empty `SortDescriptions`; a signature-changing drain rebuild keeps that order; reset restores logical descending. `tests/test_phase2_31_datagrid_sort.py` runs that file.
