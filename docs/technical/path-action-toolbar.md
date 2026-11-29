# Path action toolbar (Open in Explorer, Copy Path)

Status-bar **Open in Explorer** and **Copy Path** use the current UI selection. Paths come from compact-model reconstruction (`Get-FolderPath` / `Get-FilePath`) or issue/largest-file row text. **Copy list** (multi-path clipboard from the active grid) is documented in [copy-list-action.md](./copy-list-action.md). **Export CSV** is out of scope here.

Implementation lives in the **event handlers** section of `Sapwood.ps1`. Explorer process launch remains in the **export** section — see [explorer-launcher.md](./explorer-launcher.md).

## UI context

`Window.Tag` (UI scan context) stores the active target:

| Key | Role |
|-----|------|
| `PathActionPath` | Full path string, or `$null` when none |
| `PathActionIsFile` | `$true` for file reveal (`/select,`); `$false` for folder open |

**`Clear-SapwoodUiPathActionTarget`**, **`Set-SapwoodUiPathActionTarget`**, and **`Get-SapwoodUiPathActionTarget`** manage these fields.

**`Update-SapwoodPathActionButtons`** sets `OpenInExplorerButton.IsEnabled` and `CopyPathButton.IsEnabled` when `PathActionPath` is non-empty.

## Selection sources

| Control | Updater | Path / `IsFile` |
|---------|---------|-----------------|
| `FolderTree` | `Update-SapwoodUiPathActionFromFolderTreeSelection` | `Get-FolderPath` for `TreeViewItem.Tag` folder index; folder |
| `FolderDetailsGrid` | `Update-SapwoodUiPathActionFromFolderDetailsSelection` | Row `FolderIndex` / `FileIndex` via `Get-SapwoodPathActionTargetFromFolderDetailsRow` |
| `FilesGrid` (Largest Files) | `Update-SapwoodUiPathActionFromLargestFilesSelection` | Row `Path`; always file |
| `IssuesGrid` | `Update-SapwoodUiPathActionFromIssuesSelection` | Row `Path`; `Test-SapwoodUiExplorerTargetIsFile` when path exists on disk |

Tree selection also sets `SelectedFolderIndex` and calls **`Update-SapwoodFolderDetailsGrid`** (shared with the drain tick). Folder-details **SelectionChanged** with no row selected does **not** clear the path target (grid refresh clears selection; tree selection still applies).

Folder Details rows include **`FolderIndex`** / **`FileIndex`** (invalid index `-1`) for reconstruction — see [grid-materialization.md](./grid-materialization.md).

## User actions

| Handler | Behavior |
|---------|----------|
| **`Invoke-SapwoodUiHandleCopyPath`** | **`Set-SapwoodClipboardText`** → WPF `Clipboard.SetText` with short retries; optional **`TestOverride.SetClipboardText`** callback after set |
| **`Invoke-SapwoodUiHandleOpenInExplorer`** | **`Start-ExplorerReveal -Path -IsFile`**; MessageBox for `ErrorMessage` / `UserNotice` unless **`TestOverride.SuppressExplorerMessages`**; forwards **`SkipProcessStart`** / **`ProcessStartCallback`** to the launcher |

Handlers are registered in **`Invoke-SapwoodRegisterMainWindowEventHandlers`** together with selection changed handlers on tree and grids.

## Tests

- `tests/PathActions.Tests.ps1` — STA Pester: buttons disabled with no target, Copy Path clipboard, mock Explorer `ArgumentList` for a selected file row
- `tests/test_task36_path_actions.py` — script contract + Pester runner
