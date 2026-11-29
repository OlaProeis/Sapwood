# Show in tree

Status-bar **Show in tree** sits next to **Open in Explorer**. It expands the lazy folder tree to a folder index, selects that node, and scrolls it into view. Issues grid selection resolves issue paths into the same target store as other views (see below). The 2,000-child cap is in [folder-tree.md](./folder-tree.md): when the target was omitted, navigation inserts that one child before the overflow placeholder and selects it.

Implementation is in `Sapwood.ps1`: navigation next to `Expand-SapwoodFolderTreeItem`, button enablement in the path-action updaters. Tree item indices use `Get-SapwoodTreeItemFolderIndex` — see [folder-tree.md](./folder-tree.md).

## UI context

`Window.Tag` stores the navigation target independently of Explorer/Copy Path:

| Key | Role |
|-----|------|
| `ShowInTreeFolderIndex` | Folder to select, or `$null` when the button is disabled |
| `ShowInTreeFileIndex` | File to select in Folder Details after rebind, or `-1` |

**`Set-SapwoodUiShowInTreeTarget`**, **`Clear-SapwoodUiShowInTreeTarget`**, and **`Test-SapwoodUiShowInTreeTargetAvailable`** manage these fields. **`Clear-SapwoodUiPathActionTarget`** also clears the Show in tree target. **`Update-SapwoodPathActionButtons`** sets `ShowInTreeButton.IsEnabled` from the folder index (`0` is a valid root).

## When the button is enabled

| Selection | Folder index | File index |
|-----------|----------------|------------|
| Folder tree node | That folder | `-1` |
| Folder Details folder row | Row `FolderIndex` | `-1` |
| Folder Details file row | `FileParentFolderIndices` of row `FileIndex` | That file |
| Largest Files row | Parent of row `FileIndex` (rows include `FileIndex`). If `FileIndex` is absent, `Resolve-SapwoodPathToFolderIndex` on `Path` | Matched file, or disabled when the path is not a file in the scan |
| Issues row | **`Get-SapwoodShowInTreeTargetFromIssuesRow`**: `Resolve-SapwoodPathToFolderIndex` on row `Path` (access-denied folders in the model resolve) | Resolved file index, or `-1` for folder paths; disabled when resolution fails |
| Find grid row | Same as Folder Details folder/file rows via **`Get-SapwoodShowInTreeTargetFromFolderDetailsRow`** | Folder hit → that folder; file hit → parent + file |

**`Update-SapwoodUiPathActionFromIssuesSelection`** (Issues grid `SelectionChanged`, with path toolbar updates) sets or clears the Show in tree target via **`Get-SapwoodShowInTreeTargetFromIssuesRow`**. Explorer/Copy Path still use the issue path string; only Show in tree enablement depends on model resolution.

Folder Details **SelectionChanged** with no row does not clear the target (grid refresh clears selection; the tree selection still applies).

## Navigation

**`Select-SapwoodFolderInTree`** takes `-FolderIndex` and optional `-FileIndex`:

1. **`Get-SapwoodFolderIndexAncestorChain`** walks `FolderParentIndices` from the target to root. A cycle or a parent outside the name list fails.
2. From the root downward, each ancestor is expanded with **`Expand-SapwoodFolderTreeItem`** (looked up at call time) and `IsExpanded` is set so lazy children exist.
3. The target `TreeViewItem` is selected, `BringIntoView` is called, and `SelectedFolderIndex` is set. Tree selection refreshes Folder Details.
4. When `-FileIndex` is inside **`Get-SapwoodOwnFileRange`** for that folder and a grid row has that `FileIndex`, the row is selected. Otherwise the folder stays selected and the status text is `$script:SapwoodStatusFileMissingFromFolderDetails`.

**`Invoke-SapwoodUiHandleShowInTree`** (button click) uses the stored target. When the target is missing, the tree selection and `SelectedFolderIndex` stay as they were and the status text is `$script:SapwoodStatusPathNotInScanResults` (`The path is not in the scanned results.`).

`Get-SapwoodFolderDetailsGridRows` returns the row list with the unary comma operator so a one-row result stays a `List[hashtable]` when assigned to `ItemsSource`.

## Tests

- `tests/ShowInTree.Tests.ps1` — STA Pester: Largest Files file row selects the parent folder and the Folder Details file row; an unresolved path leaves the tree selection unchanged and sets the status text.
- `tests/IssuesShowInTree.Tests.ps1` — STA Pester: access-denied folder issue path enables and navigates; paths not in the model disable the button; failed Show in tree leaves the tree and sets `$script:SapwoodStatusPathNotInScanResults`.
- `tests/test_phase2_12_show_in_tree.py` — script contract and Pester runner for core Show in tree.
- `tests/test_phase2_15_issues_show_in_tree.py` — script contract and Pester runner for Issues path resolution.
