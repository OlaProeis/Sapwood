# Stack-based directory enumeration

The scan worker walks the filesystem **iteratively** (explicit stack, no recursion) using **`DirectoryInfo.EnumerateFileSystemInfos`** with **mandatory explicit `EnumerationOptions`**. Default .NET options would skip hidden/system entries and treat inaccessible directories as empty (PRD §8).

Implementation lives in the **scan-worker scriptblock** section of `Sapwood.ps1`.

## Function

**`Enumerate-DirectoryStack`** accepts a scan root path and an optional directory-level error hook:

| Parameter | Purpose |
|-----------|---------|
| `Root` | Absolute or normalized directory path to scan (contents only; the root directory itself is not yielded) |
| `ErrorHandler` | Optional `scriptblock` invoked as `{ param($Path, $ErrorRecord) ... }` when opening a directory for enumeration fails |

## Enumeration options

Each directory is listed with a single non-recursive call:

```powershell
[System.IO.EnumerationOptions]@{
    RecurseSubdirectories    = $false
    IgnoreInaccessible       = $false
    AttributesToSkip         = [System.IO.FileAttributes]::None
    ReturnSpecialDirectories = $false
}
```

Child directories discovered in a listing are pushed onto a **`Stack[DirectoryInfo]`** and processed depth-first. Entries come from the enumerator only—no `Get-ChildItem`, `Get-Item`, or `Test-Path` per file.

## Yielded records

For each entry, the function reads **`Name`**, **`Length`** (files only; directories use `0`), **`Attributes`**, and **`LastWriteTimeUtc`** from the enumerated `FileSystemInfo`, then outputs:

| Property | Meaning |
|----------|---------|
| `Name` | Entry leaf name |
| `Length` | Logical size for files |
| `Attributes` | Raw `FileAttributes` |
| `LastWriteTimeUtc` | UTC timestamp from the directory entry |
| `Entry` | The underlying `FileSystemInfo` for downstream policy (e.g. `Process-ReparseMetadata`) |

Listing uses **`foreach`**, not the pipeline.

## Inaccessible directories

When **`IgnoreInaccessible`** is `$false`, a denied or unreadable directory throws during enumeration. The worker:

1. Invokes **`ErrorHandler`** when provided (path + error record).
2. **`continue`s** without yielding children from that directory—**not** an empty successful listing.

Child directories are recognized with `Test-SapwoodFileSystemEntryContainer` (the `Directory` attribute, then `PSIsContainer`). Raw `EnumerateFileSystemInfos` entries do not have `PSIsContainer` inside this function. This enumerator only surfaces open failures through `ErrorHandler`. Issue categories for those failures are assigned by `Invoke-SapwoodScanTraversal` (`docs/technical/scan-traversal.md`).

## Requirements

**PowerShell 7.4+** is required (`System.IO.EnumerationOptions` is not available on Windows PowerShell 5.1). Pester tests gate on the same version as preflight.

## Tests and fixtures

- **`tests/Enumeration.Tests.ps1`** — fixture tree with hidden/system files; ACL-denied subfolder asserts handler invocation and that `secret.txt` never appears.
- **`tests/fixtures/enumeration/Setup-EnumerationFixtures.ps1`** — builds the tree; **`Restore-SapwoodEnumerationFixtureTreeAccess`** resets ACLs via `icacls` before teardown so denied folders can be removed.
- Root **`pytest.ini`** sets **`norecursedirs = fixtures`** so pytest collection never walks fixture trees (including denied ACL paths).
