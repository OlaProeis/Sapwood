# Folder details grid materialization

The **Folder Details** tab shows immediate child folders and files for `Window.Tag.SelectedFolderIndex` (default root index 0). Row building and sort run on the UI thread against the drain snapshot (`UiModelLists`), not via `ICollectionView` on large collections.

## APIs

| Function | Role |
|----------|------|
| `Get-SapwoodFolderDetailsGridRows` | Builds `List[hashtable]` rows for child folders + immediate files |
| `Get-SapwoodFolderDetailsGridSignature` | Stable signature for `Set-SapwoodGridItemsSourceIfChanged` |
| `Set-SapwoodGridItemsSourceIfChanged` | Assigns `FolderDetailsGrid.ItemsSource` only when signature changed |

Child folders and immediate files are iterated only through **`Get-SapwoodChildFolderRange`** and **`Get-SapwoodOwnFileRange`** on `SelectedFolderIndex` (reader rule: [slice-range-helpers.md](./slice-range-helpers.md)). Row loops use `start` + `length` offsets; when `length` is 0 they do not read file or folder name lists at index 0. Neither function walks full `FolderParentIndices` or `FileParentFolderIndices` lists.

Child folder rows use contiguous folder indices from the child slice (scan order). Final display order still merges folders and files and sorts by logical size descending, then name ascending (see below). Tree expansion uses **`Get-SapwoodImmediateChildFolderIndices`** for the same sort keys via `[Array]::Sort` ([immediate-child-folder-lookup.md](./immediate-child-folder-lookup.md)).

## Row shape

Each row is a lightweight `hashtable` (virtualization-friendly; no per-row PSObject types):

| Key | Folder child | Immediate file |
|-----|--------------|----------------|
| `Name` | Folder name | File name |
| `Logical` | Formatted subtree logical size | Formatted logical size |
| `LogicalBytes` | Sort key (`long`) | Sort key (`long`) |
| `Allocated` | Empty | Formatted allocated or empty when unknown/unavailable |
| `RootPercent` | vs root index 0 subtree logical | Same |
| `Modified` | Empty | `Format-SapwoodLocalTimeFromUtcTicks` (`FileUtcTicks`) |
| `LastActivity` / `Stale` | Empty placeholders | Empty placeholders |
| `Files` / `Subfolders` / `CompressedSparseCount` | Subtree counts | Empty strings |
| `Flags` | Empty | Compressed/Sparse/NonLinkReparse labels |
| `Status` | `Format-SapwoodFolderStatusDisplay` | Empty |
| `IsFolder` | `$true` | `$false` |
| `FolderIndex` | Child folder index | `-1` |
| `FileIndex` | `-1` | File index in compact model |

Default sort (PRD §6): **logical size descending**, then **name ascending** (stable ties). Implemented with `Sort-Object` on `LogicalBytes` and `Name` before returning the list.

Root percentage uses `Format-SapwoodRootPercentDisplay`; zero root total shows `0%`.

Allocated cells use `Get-SapwoodFileAllocatedDisplayFromLists` (respects `Get-AllocationCapability`; unknown storage sentinel stays blank). Global column collapse, summary capability line, and tooltips: `docs/technical/grid-allocated-column.md`.

## Drain integration

**`Update-SapwoodFolderDetailsGrid`** compares `Get-SapwoodFolderDetailsGridSignature` to `LastFolderDetailsSignature` and assigns rows via `Set-SapwoodGridItemsSourceIfChanged`. **`Invoke-SapwoodUiDrainQueueTick`** and tree selection both call this helper. **Largest Files** heap binding is separate: `docs/technical/largest-files-view.md`.

Path toolbar actions read folder/file indices from selected grid rows: `docs/technical/path-action-toolbar.md`.

## Tests

`tests/GridMaterialization.Tests.ps1`: mixed folder/file sort order, stable name ties at equal logical size, 10k file rows under root in under 2 seconds; hand-built models set `FolderOwnFileStartIndices` / `FolderChildFolderStartIndices` like scanned trees. `tests/FolderDetailsSliceRanges.Tests.ps1`: probe lists assert empty-child selection does not full-walk parent-index arrays. `tests/test_phase2_05_folder_details_slice_ranges.py` — static contract (range helpers in grid functions, no full-list file loops), slice Pester, and GridMaterialization regression. `tests/test_task28_grid_materialization.py` runs the materialization suite and checks script contract (no `ICollectionView`).
