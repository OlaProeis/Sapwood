# Path normalization and scan root validation

Pre-scan validation (PRD §8, workflow 2) runs before a worker starts. UI and headless entry points call **`Invoke-SapwoodValidateScanRoot`**; invalid roots yield **`FailedBeforeStart`** with a user-facing message surfaced in the GUI via **`Set-SapwoodUiScanRootValidationFeedback`** (see `docs/technical/ui-path-input.md`).

Implementation lives in the **constants and data contracts** section of `Sapwood.ps1` (after compact-model sentinel constants, before the scan-worker section).

## Functions

| Function | Purpose |
|----------|---------|
| `Test-SapwoodUncPath` | `$true` for `\\server\share\...` and extended `\\?\UNC\server\share\...` |
| `Test-SapwoodAbsoluteScanRootPathFormat` | `$true` for absolute local (`X:\...`) or valid UNC; rejects bare relative paths |
| `ConvertTo-SapwoodAbsoluteScanRootPath` | Trim, reject empty/`\\.\` device paths, `GetFullPath` normalization |
| `Invoke-SapwoodValidateScanRoot` | Full gate: normalize, exists, directory, reject link reparse roots |

## Success and failure results

**`Invoke-SapwoodValidateScanRoot`** returns a single object:

| Property | Valid root | Invalid root |
|----------|------------|--------------|
| `IsValid` | `$true` | `$false` |
| `NormalizedPath` | Absolute path string | Set when normalization succeeded before a later failure |
| `ScanState` | `SapwoodScanState_Idle` | `SapwoodScanState_FailedBeforeStart` |
| `Message` | Empty | Explanation for UI / issues |
| `IssueCategory` | `$null` | Optional byte (e.g. `PathUnsupported`, `ReparseSkipped`) |
| `IsUnc` | `$true` when normalized path is UNC | Same when applicable |

Typed or pasted UNC paths are accepted without a folder picker; existence is checked only for the path the user selected (no share enumeration).

## Link reparse roots

If the root has **`ReparsePoint`** and a resolvable link target, validation fails (no silent follow). Target detection order:

1. `FileSystemInfo.LinkTarget` (.NET / PowerShell 7+)
2. PowerShell **`Target`** note property (junctions on Windows PowerShell 5.1 where `LinkTarget` is empty)
3. **`ResolveLinkTarget($true)`** when available

Non-link reparse directories (null/empty target after the above) are allowed at the root; traversal policy applies during the scan.

## Unsupported paths

`\\.\` device namespaces fail normalization with **`SapwoodIssueCategory_PathUnsupported`**. Relative paths fail with a message requiring an absolute local or UNC root.

## Test overrides

`Invoke-SapwoodValidateScanRoot -TestOverride @{ … }` supports Pester-only injection:

| Key | Purpose |
|-----|---------|
| `DirectoryInfo` | Skip `Get-Item`; supply a mock directory object |
| `LinkTarget` | Override link target for reparse tests |

Production code must not pass `TestOverride`.

## Tests and fixtures

- `tests/PathValidation.Tests.ps1` — UNC detection, normalization, local fixtures, junction rejection, optional symlink, mocked UNC, optional `\\localhost\C$\` when reachable.
- `tests/fixtures/path-validation/Setup-PathValidationFixtures.ps1` — creates `valid-root`, `junction-root`, and optional `symlink-root` under `tests/fixtures/path-validation/`.
- `tests/test_task08_path_validation.py` — pytest bridge invoking the Pester file.

Live admin-share UNC checks are optional on CI; use self-hosted or local runs for `\\localhost\C$\`-style verification.
