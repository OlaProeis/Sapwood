# Grid double-click and Enter navigation

Folder Details, Issues, Largest Files, Find, and Top Folders **DataGrid** rows support **double-click** and **Enter** (`PreviewKeyDown`) for primary navigation. Top Folders activate is `Invoke-SapwoodUiHandleTopFoldersGridActivate` (always select `FolderIndex` in the tree). See [top-folders-tab.md](./top-folders-tab.md), [find-tab.md](./find-tab.md), and [largest-files-view.md](./largest-files-view.md).

Handlers live in the **event handlers** section of `Sapwood.ps1`, registered from **`Invoke-SapwoodRegisterMainWindowEventHandlers`** alongside existing selection-changed wiring.

## Folder Details (`FolderDetailsGrid`)

**`Invoke-SapwoodUiHandleFolderDetailsGridActivate`** runs when the user double-clicks or presses Enter on the selected row:

| Row type | Action |
|----------|--------|
| Folder (`IsFolder` true) | **`Select-SapwoodFolderInTree`** with row `FolderIndex` and `FileIndex -1` |
| File | **`Update-SapwoodUiPathActionFromFolderDetailsSelection`**, then **`Invoke-SapwoodUiHandleOpenInExplorer`** (same Explorer reveal as the status-bar button) |

Enter sets `KeyEventArgs.Handled = $true` only when the activate handler reports `Handled = $true`.

Path toolbar and Show in tree button behavior are unchanged; this path does not require Show in tree to be enabled for file rows.

See also [path-action-toolbar.md](./path-action-toolbar.md), [show-in-tree.md](./show-in-tree.md), and [grid-materialization.md](./grid-materialization.md).

## Issues (`IssuesGrid`)

**`Invoke-SapwoodUiHandleIssuesGridActivate`** runs on double-click or Enter for the selected issue row:

1. Read **`Path`** from the selected row.
2. **`Resolve-SapwoodPathToFolderIndex`** against `UiModelLists`.
3. On success, **`Select-SapwoodFolderInTree`** with resolved `FolderIndex` and `FileIndex` (folder issues use `-1`).

When resolution fails, the handler returns `Handled = $false` and does not change the tree. Grid activate does not require the status-bar **Show in tree** button to be enabled; selection-time enablement is described in [show-in-tree.md](./show-in-tree.md).

See [path-resolution.md](./path-resolution.md) and [issues-view.md](./issues-view.md).

## Largest Files (`FilesGrid`)

**`Invoke-SapwoodUiHandleLargestFilesGridActivate`** runs on double-click or Enter for the selected heap row. Every row is a file:

1. **`Update-SapwoodUiPathActionFromLargestFilesSelection`**
2. **`Invoke-SapwoodUiHandleOpenInExplorer`** (Explorer reveal with `/select,`)

It does **not** call **`Select-SapwoodFolderInTree`**, so tree selection stays on the current folder. Parent navigation remains on the status-bar **Show in tree** button (`Invoke-SapwoodUiHandleShowInTree` and `Get-SapwoodShowInTreeTargetFromLargestFilesRow`). See [show-in-tree.md](./show-in-tree.md).

## Test overrides

Activate handlers accept **`TestOverride`** (forwarded from main-window registration when tests construct the window with overrides):

| Key | Use |
|-----|-----|
| `SelectFolderInTree` | Scriptblock `{ param($Window, $FolderIndex, $FileIndex) ... }` instead of **`Select-SapwoodFolderInTree`** |
| `SkipProcessStart`, `ProcessStartCallback`, `SuppressExplorerMessages` | Passed through to **`Invoke-SapwoodUiHandleOpenInExplorer`** for file-row tests |

## Tests

- `tests/GridNavigation.Tests.ps1` — STA Pester: Folder Details folder/file activate, Largest Files Explorer-only activate (tree selection unchanged), Issues path to access-denied folder selects in tree
- `tests/test_phase2_14_grid_navigation.py` — Folder Details/Issues script contract and full GridNavigation Pester runner
- `tests/test_phase2_51_largest_files_grid_navigation.py` — Largest Files handler wiring contract and filtered Pester runner
