# Path resolution to folder/file indices

Maps an **absolute path** into compact-model indices for **Show in tree**, issue navigation, and similar features. Implementation lives in the **aggregation** section of `Sapwood.ps1`, beside slice range helpers. It does **not** call `Get-FolderPath` / `Get-FilePath` or build full-path maps.

## API

**`Resolve-SapwoodPathToFolderIndex`** takes `-ModelLists` (UI snapshot or worker model) and `-AbsolutePath`.

Returns a result object:

| Field | Success | Failure |
|-------|---------|---------|
| `Success` | `$true` | `$false` |
| `FolderIndex` | Matched folder index | `-1` |
| `FileIndex` | File index, or **`-1`** for a folder match | `-1` |

### Algorithm

1. Read scan root from `FolderNames[0]`; normalize root and input with `[System.IO.Path]::GetFullPath`.
2. Compare to root (ordinal ignore case, trailing `\` trimmed). Root equality → folder `0`, `FileIndex` `-1`.
3. Split remaining path into segments under the root (`Split-SapwoodRelativePathSegmentsUnderScanRoot`). Paths outside the scan root → failure.
4. Walk intermediate segments from folder index `0` using **`Get-SapwoodChildFolderRange`**; match segment names ordinal ignore case.
5. On the **final** segment: try child folder in range first (folder match); else search **`Get-SapwoodOwnFileRange`** by file name (parent folder index + file index).

Access-denied folders that were **`AddFolder`**’d resolve like any other folder. Entries never ingested (skipped reparse, children under denied enumeration, memory-guard drops) do not resolve.

### Empty-array return

`Split-SapwoodRelativePathSegmentsUnderScanRoot` returns `,@()` for root-only paths. Bare `return @()` would unroll to `$null` in PowerShell; the comma operator preserves an empty array for callers.

## Related helpers

- `Test-SapwoodResolvedPathsEqual` — root equality with trimmed trailing separators.
- `New-SapwoodPathResolutionFailure` — shared failure shape.

See [slice-range-helpers.md](./slice-range-helpers.md) for the reader rule and [path-reconstruction.md](./path-reconstruction.md) for display-time full paths.

## Verification

- `tests/PathResolution.Tests.ps1` — headless `standard-tree` (root, nested file), out-of-tree failure, enumeration fixture (denied folder succeeds, `secret.txt` inside denied fails).
- `tests/test_phase2_11_path_resolution.py` — static checks (slice helpers only, no path reconstruction), Pester wrapper.
