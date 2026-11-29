# Explorer launch helper (PRD §11)

Open in Explorer and reveal-in-folder actions launch `explorer.exe` through **`System.Diagnostics.ProcessStartInfo.ArgumentList`** only (no concatenated argument strings, `Start-Process`, `cmd`, or `Invoke-Expression`). Implementation lives in the **export** section of `Sapwood.ps1`. The status-bar buttons call **`Start-ExplorerReveal`** from the event-handlers section — see [path-action-toolbar.md](./path-action-toolbar.md). Callers pass a reconstructed full path and whether the target is a file.

## Constants

| Symbol | Role |
|--------|------|
| `$script:SapwoodExplorerMaxPathLength` | `260` — classic `MAX_PATH` limit for `explorer.exe` |
| `$script:SapwoodExplorerRevealFallbackNotice` | User-visible text when reveal falls back to the containing folder |
| `$script:SapwoodExplorerPathTooLongMessage` | Error text when the launch path is too long; directs the user to **Copy Path** |

## ProcessStartInfo builder

**`New-SapwoodExplorerProcessStartInfo -Path -IsFile`** returns a configured `ProcessStartInfo`:

- `FileName = explorer.exe`
- `UseShellExecute = $false` (required when using `ArgumentList`)
- **File:** two arguments — `/select,` then the full file path
- **Folder:** one argument — the folder path

Tests assert `ArgumentList` contents directly via this helper.

## Start-ExplorerReveal

**`Start-ExplorerReveal -Path -IsFile [-TestOverride]`** resolves the launch target, enforces length limits, optionally starts the process, and returns a result object:

| Property | Meaning |
|----------|---------|
| `Success` | `$false` for empty path, unrecoverable fallback, or MAX_PATH; `$true` when a launch plan was built (process may still be skipped in tests) |
| `ProcessStarted` | `$true` only when `Process.Start` ran |
| `UserNotice` | Set when parent-folder fallback was used |
| `ErrorMessage` | Empty-path, fallback failure, or path-too-long message |
| `ProcessStartInfo` | Built PSI on success; `$null` on hard errors before build |
| `UsedParentFallback` | `$true` when reveal degraded to opening a parent folder |

### Path edge cases

- **File + comma, double quote, or trailing whitespace:** open the **parent directory** as a folder (no `/select,`), set `UserNotice` to the fallback constant.
- **Folder with trailing whitespace:** open the parent directory when `GetDirectoryName` yields one; same notice.
- **Launch path length ≥ 260:** return failure with `SapwoodExplorerPathTooLongMessage`; do not start Explorer.

MAX_PATH is checked on the **resolved launch path** (after fallback), not on extended-length paths Explorer cannot use anyway.

### Test overrides

| Key | Purpose |
|-----|---------|
| `SkipProcessStart` | Build PSI and return without calling `Process.Start` |
| `ProcessStartCallback` | Script block invoked with the `ProcessStartInfo` before optional start (for mocks) |

## Related paths

Full paths for Explorer come from **`Get-FolderPath`** / **`Get-FilePath`** in the aggregation section — see [path-reconstruction.md](./path-reconstruction.md).

## Verification

- `tests/ExplorerLauncher.Tests.ps1` — Pester: builder `ArgumentList`, simple file reveal, comma-path parent fallback, long-path error without start.
- `tests/test_task35_explorer_launcher.py` — pytest contract checks and Pester bridge.
