# Full-path reconstruction from compact indices

Display, export, Explorer actions, and issue paths are built by walking the compact model’s parent-index chain instead of storing a full path on every folder or file record. Implementation lives in the **aggregation** section of `Sapwood.ps1`; the indexed stores are described in [compact-model.md](./compact-model.md).

## Root vs child names

At scan start, **`New-SapwoodCompactModel -RootFolderName`** must receive the **normalized absolute scan root path** (local drive or UNC). That string is stored as `FolderNames[0]` only. Every folder added with **`AddFolder`** stores a **final segment name**; files store a **file name** via **`AddFile`**.

Reconstruction never walks above index `0`; the root’s parent index remains `$script:SapwoodCompactRootParentIndex` (`-1`).

## APIs

| Function | Purpose |
|----------|---------|
| `Get-FolderPath` | `-Model`, `-Index` (folder index). Returns the full folder path. Index `0` returns the scan root path unchanged. |
| `Get-FilePath` | `-Model`, `-FileIndex`. Returns the containing folder path plus the file name. |
| `Join-SapwoodReconstructedPathSegment` | Internal join of parent path and segment with drive-letter, drive-root, UNC, and trailing-backslash rules. |

Invalid folder or file indices throw. Broken parent chains (out-of-range index, parent `-1` on a non-root folder, or a cycle) throw during folder walks.

## Separator rules

Join logic is Windows-specific:

- **Drive letter without slash** (`C:`) → `C:\segment`.
- **Drive root** (`D:\`) and **UNC** roots keep a single backslash before the next segment; redundant trailing backslashes on non-root parents are trimmed before join.
- **Extended UNC** (`\\?\UNC\server\share\...`) is treated like other UNC paths for joining.

These helpers do **not** cache paths. Optional caching for a selected UI row belongs on the UI thread only, not in the scan worker.

## Verification

- `tests/PathReconstruction.Tests.ps1` — Pester: local and UNC trees, extended UNC root, Unicode segments, invalid indices.
- `tests/test_task09_path_reconstruction.py` — pytest bridge invoking the Pester file.
