# Snapshot file

`Write-SapwoodSnapshotFile` and `Read-SapwoodSnapshotFile` live in the **export** section of `Sapwood.ps1`. They are separate from `Write-CsvFile` and do not use `Import-Csv`. A `.fsnap` file is a folder-totals baseline for a later compare, not a spreadsheet export and not a way to reopen the tree or issue sample.

Help/About GUI save (`SaveSnapshotButton`, **`Invoke-SapwoodUiHandleSaveSnapshot`**) is documented in `docs/technical/snapshot-save-gui.md`.

## Inputs

The function takes:

- **`-Path`** — destination file (parent directory must exist; the file is overwritten).
- **`-Model`** — compact model or UI model-list dictionary. Lists are read with `Get-SapwoodUiOwnedList` (`FolderNames`, `FolderParentIndices`, subtree/own/age/newest/status lists).
- **`-ExtensionRollup`** — hashtable or object with `Bytes` / `Counts` / `Truncated`, or the worker names `ExtensionRollupBytes`, `ExtensionRollupCounts`, `ExtensionRollupTruncated`. Dictionary lookup uses `ContainsKey`.
- **`-Metadata`** — hashtable so Pester can write a file without WPF. Keys include `ScanId`, `RootPath`, `ScanState` (byte or label), `PartialResults` or `IsPartialResults`, `ScanStartedUtcTicks`, `ScanFinishedUtcTicks`, `SavedUtcTicks`, `ScanIdentity`, `AllocationCapability` or `AllocationCapabilityStatus`, and `ExtensionTruncated`.

When `RootPath` is omitted, the root folder name (index 0) is used. When allocation status is omitted, `Get-AllocationCapability` supplies it. `PartialResults` defaults from scan state: Scanning, Cancelling, CancelledPartial, and FailedPartial are partial.

## Encoding

UTF-8 with BOM (`EF BB BF`) and CRLF only, via `[System.Text.UTF8Encoding]::new($true)`.

## Header

One `# Key: value` line per field, in this order:

`SapwoodSnapshot` (`1`), `ScanId`, `RootPath`, `ScanState`, `PartialResults` (`true`/`false`), `ScanStartedUtc`, `ScanFinishedUtc` (empty when ticks are missing or not positive), `SavedUtc` (UTC now, or `SavedUtcTicks`), `ScanIdentity`, `AllocationCapability`, `AgeReferenceUtc` (same text as `ScanStartedUtc`), `AgeBucketDays` (`30,365,1095`), `AgeFutureToleranceDays` (`1`), `ExtensionTruncated`.

Timestamps use `Format-SapwoodCsvTimestampFromUtcTicks` (ISO 8601 with local offset).

## Folder table

A `# Folders` line, then one row per folder in index order. There is no column-header row.

Columns: `RelativePath`, `SubtreeLogicalBytes`, `SubtreeFileCount`, `SubtreeFolderCount`, `OwnLogicalBytes`, `OwnFileCount`, `Age0Bytes`, `Age1Bytes`, `Age2Bytes`, `Age3Bytes`, `AgeUnknownBytes`, `NewestWriteUtcTicks`, `Status`.

Integers use invariant culture. Status is `Format-SapwoodFolderStatusDisplay` (empty when the status byte is 0, otherwise `0xNN`).

**Relative paths** are built in one forward pass (`Get-SapwoodSnapshotRelativePaths`). Index 0 is `.`. For each later index, the path is the parent path joined with `FolderNames[i]` using `\`. A parent path of `.` yields the folder name alone (`child`, then `child\leaf`), not `.\child`. Parent indices are lower than children because folders are stored in traversal order.

## Extension table

A `# Extensions` line, then one row per key: `Extension`, `LogicalBytes`, `FileCount`. Keys from both dictionaries are unioned and sorted with ordinal comparison. Missing counts or bytes are `0`. Keys include `(none)` and `(other)` when present.

## Quoting

`Format-SapwoodSnapshotCell` uses RFC 4180 only. A cell is wrapped in double quotes when it contains a comma, a double quote, CR, or LF. Embedded quotes are doubled. There is **no** formula prefix. A folder named `-old` stays `-old`; `a,b"c` is written as `"a,b""c"`. Export CSV still prefixes `'` through `Format-CsvCell`.

## Suggested file name

`Get-SapwoodSuggestedSnapshotFileName -RootPath -Timestamp` returns `Sapwood_<leaf>_<yyyyMMdd-HHmm>.fsnap`.

- Drive root (`D:\`) → drive letter (`Sapwood_D_…`).
- UNC path → `server-share` from the first two components (`\\srv\share\proj` → `Sapwood_srv-share_…`), not the last segment.
- Otherwise the last path segment.
- Characters from `[IO.Path]::GetInvalidFileNameChars()` become `_`.
- `Timestamp` defaults to local `DateTime.Now`.

## Reader

`Read-SapwoodSnapshotFile -Path` returns one object. Header fields are top-level properties. `PartialResults` and `ExtensionTruncated` are booleans (`true`/`false` in the file). `Folders` and `Extensions` are arrays of row objects.

Folder row properties: `RelativePath`, `SubtreeLogicalBytes`, `SubtreeFileCount`, `SubtreeFolderCount`, `OwnLogicalBytes`, `OwnFileCount`, `Age0Bytes`, `Age1Bytes`, `Age2Bytes`, `Age3Bytes`, `AgeUnknownBytes`, `NewestWriteUtcTicks`, `Status`. Numeric cells are invariant `[long]`. Status stays the display text (`''` or `0xNN`).

Extension row properties: `Extension`, `LogicalBytes`, `FileCount`.

The preamble is line-oriented (`# Key: value`) until the exact line `# Folders`, because header values such as `AgeBucketDays` contain commas and are not CSV. From `# Folders` onward, records are RFC 4180: quoted commas, doubled quotes, and CR/LF inside quotes. A single-cell record `# Extensions` switches tables. Blank lines are skipped.

The function throws and does not return a partial object when:

- `SapwoodSnapshot` is missing (`Snapshot is missing SapwoodSnapshot version.`)
- the version is not `1` (`Unsupported SapwoodSnapshot version '<n>'. Expected version 1.`)
- the Folders or Extensions marker is missing
- a folder row is not 13 columns (`Folder row on line <n> has <count> columns; expected 13.`)
- an extension row is not 3 columns
- a quote is never closed (`Unterminated quote on line <n>.`, the line of the opening quote)

## Tests

`tests/SnapshotFile.Tests.ps1`, `tests/test_phase2_42_snapshot_file.py`, `tests/test_phase2_43_snapshot_reader.py`, and GUI save `tests/SnapshotSaveGui.Tests.ps1` / `tests/test_phase2_44_snapshot_save_gui.py`.
