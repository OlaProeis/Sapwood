# Compact indexed folder and file stores

The scan worker and UI layers share a **compact indexed model**: parallel .NET `List[T]` collections keyed by record index, with no full path strings and no per-record PowerShell objects on the hot path. Implementation lives in the **aggregation** section of `Sapwood.ps1`; root/index constants are in **constants and data contracts**.

## Lifecycle

At scan start, call **`New-SapwoodCompactModel -RootFolderName <name>`**. That allocates empty file lists and creates the **root folder at index 0** (`$script:SapwoodCompactRootFolderIndex`). The root’s parent index is **`$script:SapwoodCompactRootParentIndex`** (`-1`). Full paths are reconstructed later by walking parent indices and segment names, not stored on each record.

## Folder parallel lists

| Property | Type | Role |
|----------|------|------|
| `FolderNames` | `List[string]` | Final path segment only |
| `FolderParentIndices` | `List[int]` | Parent folder index, or `-1` for root |
| `FolderOwnLogicalBytes` | `List[long]` | Logical bytes of files directly in this folder |
| `FolderSubtreeLogicalBytes` | `List[long]` | Own + descendant logical bytes (filled during aggregation) |
| `FolderOwnFileCounts` | `List[int]` | Files directly in this folder |
| `FolderOwnFileStartIndices` | `List[int]` | Start index in file lists for direct files (see [compact-model-slice-lists.md](./compact-model-slice-lists.md)) |
| `FolderChildFolderStartIndices` | `List[int]` | Start index in folder lists for direct child folders |
| `FolderChildFolderCounts` | `List[int]` | Count of direct child folders (`AddFolder` increments parent) |
| `FolderSubtreeFileCounts` | `List[int]` | Own + descendant file counts |
| `FolderSubtreeFolderCounts` | `List[int]` | Descendant folder count |
| `FolderCompressedSparseCounts` | `List[int]` | Count of compressed/sparse files in subtree |
| `FolderStatusBytes` | `List[byte]` | Per-folder status flags (future scan/UI use) |
| `FolderAgeSubtreeBytes0` … `FolderAgeSubtreeBytes3`, `FolderAgeSubtreeBytesUnknown` | `List[long]` | Subtree logical bytes per age bucket (rollup in later phase 2 tasks; see [compact-model-age-lists.md](./compact-model-age-lists.md)) |

## File parallel lists

| Property | Type | Role |
|----------|------|------|
| `FileNames` | `List[string]` | File name only |
| `FileParentFolderIndices` | `List[int]` | Containing folder index |
| `FileLogicalBytes` | `List[long]` | Logical size |
| `FileAllocatedBytes` | `List[long]` | On-disk allocation when known; see sentinel below |
| `FileUtcTicks` | `List[long]` | `LastWriteTimeUtc` ticks |
| `FileFlagsBytes` | `List[byte]` | Combinable file flags (`SapwoodFileFlag_*`) |

## APIs

| Function | Purpose |
|----------|---------|
| `New-SapwoodCompactModel` | Create stores and root folder at index 0 |
| `AddFolder` | Append folder; `-ParentIndex` must be valid; returns new index |
| `AddFile` | Append file; `-ParentFolderIndex` must be valid; returns new index |
| `GetFolderCount` | Folder record count |
| `GetFileCount` | File record count |
| `Test-SapwoodFolderIndex` | `$true` if folder index is in range |
| `Test-SapwoodFileIndex` | `$true` if file index is in range |
| `Get-FolderPath` | Reconstruct full folder path from parent indices (see [path-reconstruction.md](./path-reconstruction.md)) |
| `Get-FilePath` | Reconstruct full file path from parent folder index and file name |

`AddFolder` and `AddFile` throw if the parent folder index is out of range. New folder rows are initialized with zero counts/bytes and status byte `0`.

For production scans, **`RootFolderName` is the full normalized scan root path**; non-root `FolderNames` entries are final segments only.

## Allocated bytes sentinel

Optional per-file allocated size uses a parallel `List[long]`, not `Nullable[long]`. PowerShell unwraps nullable elements when indexing generic lists, which breaks “unknown vs known” checks. Unknown allocation is stored as **`$script:SapwoodAllocatedBytesUnknown`** (`[long]::MinValue`). `AddFile` defaults `-AllocatedBytes` to that sentinel when the provider does not supply a value.

## Aggregation and typing

PRD §8 requires explicit `[long]` accumulators in aggregation code so sums do not promote to `Int32` or `Double`. The compact lists store `[long]` for byte fields; callers should seed sums with `[long]0L` when rolling up totals.

Close-time propagation from own and descendant fields into parent subtree columns is documented in [subtree-rollup.md](./subtree-rollup.md) (`Add-SapwoodFolderOwnFileAggregate`, `Invoke-SapwoodCloseFolderRollup`).

## Verification

- `tests/CompactModel.Tests.ps1` — Pester: root at 0, folder chain parent links, allocated sentinel, `[long]` sum helper above 32-bit range.
- `tests/SliceLists.Tests.ps1` — Pester: slice list lengths, `FolderChildFolderCounts`, copy helper, headless scan invariants ([compact-model-slice-lists.md](./compact-model-slice-lists.md)).
- `tests/Aggregation.Tests.ps1` — Pester: subtree rollup totals, folder-count semantics, `[long]` accumulators.
