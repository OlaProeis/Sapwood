# Copy list action

Status-bar **Copy list** copies plain text to the clipboard: one full path per line, no CSV quoting. **Copy Path** (single selection) is unchanged — see [path-action-toolbar.md](./path-action-toolbar.md).

## UI

| Control | Name | Enablement |
|---------|------|------------|
| Status bar | `CopyListButton` | Same scan states as **Export CSV** (`Test-SapwoodUiCsvExportAvailable`); **disabled** on **Help/About** |

Registered in **`Invoke-SapwoodRegisterMainWindowEventHandlers`**; **`Update-SapwoodCopyListButton`** runs on tab change and with scan presentation updates.

## Active grid

**`Get-SapwoodUiActivePathListGrid`** picks the grid for the selected detail tab:

| Tab | Grid | Path source |
|-----|------|-------------|
| Folder Details | `FolderDetailsGrid` | `Get-SapwoodPathActionTargetFromFolderDetailsRow` |
| Largest Files | `FilesGrid` | Row `Path` |
| Issues | `IssuesGrid` | Row `Path` |
| Top Folders | `TopFoldersGrid` | Row `Path` (`GridKind` `TopFolders`) |
| Help/About | *(none)* | Button disabled |

## Row selection

**`Get-SapwoodDataGridRowsForCopyList`**:

- If **`SelectedItems.Count` > 0**: selected rows in **grid display order** (index order in `Items`, not click order).
- Otherwise: every row in **`Items`** order.

**`Get-SapwoodCopyListPathsFromWindow`** resolves paths and returns a **`string[]`** (not a nested list — callers must not wrap a `List[string]` in `@()` alone).

## Cap and status

| Constant | Value |
|----------|--------|
| `$script:SapwoodCopyListPathCap` | `100` |
| `$script:SapwoodCopyListCapStatusMessage` | `'Copied the first {0} paths ({1} total).'` |

When the resolved path count exceeds the cap, only the first 100 paths are copied and **`Set-SapwoodUiStatusText`** shows the formatted cap message.

**`Invoke-SapwoodUiHandleCopyList`** calls **`Set-SapwoodClipboardText`** with lines joined by **`[Environment]::NewLine`**. Optional **`TestOverride.SetClipboardText`** runs after the clipboard set (same pattern as Copy Path).

## Tests

- `tests/CopyList.Tests.ps1` — STA Pester: Help/About disabled; 80 rows with no selection; 150 rows all/selected with cap and status text
- `tests/test_task22_copy_list.py` — script contract + Pester runner
