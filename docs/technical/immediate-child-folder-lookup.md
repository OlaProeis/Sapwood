# Immediate child folder lookup

`Get-SapwoodImmediateChildFolderIndices` returns sorted folder indices for **direct children** of a parent folder index. Primary consumer: **`Expand-SapwoodFolderTreeItem`** (lazy tree expansion). Path resolution and other phase-2 callers use the same helper rather than walking all of `FolderParentIndices`.

## Algorithm

1. **`Get-SapwoodChildFolderRange`** on `ParentIndex` yields `(start, length)` under the [slice reader rule](./slice-range-helpers.md).
2. Build an `[int[]]` of indices `start .. start + length - 1`.
3. Sort in place with **`[System.Array]::Sort`** and a **`[System.Comparison[int]]`** scriptblock (no `Sort-Object`, no `IComparer` types).
4. Comparison reads **`FolderSubtreeLogicalBytes`** and **`FolderNames`** from `ModelLists`:
   - Subtree logical bytes **descending**
   - Folder name **ordinal ascending** when sizes tie
5. Return a **`List[int]`** in that order (same contract as before the phase-2 rewrite).

Invalid or out-of-range `ParentIndex`, or `length` 0, returns an empty list without throwing.

## Hand-built models

Pester snapshots that do not run full traversal must set **`FolderChildFolderStartIndices`** (and rely on **`FolderChildFolderCounts`** from `AddFolder`) the same way as scanned trees—see [grid-materialization.md](./grid-materialization.md). Example: `tests/FolderTree.Tests.ps1` sets root and mid-folder child starts so the child slice matches enumerate-time layout.

## Related UI

Folder Details grid still builds its own row list and sorts merged folder/file rows separately (`Get-SapwoodFolderDetailsGridRows`); child folder **indices** for the tree are not shared with the grid sort path.

## Tests

- `tests/FolderTree.Tests.ps1` — expand order and headers (STA).
- `tests/test_task27_folder_tree.py` — runs the Pester suite.
- Static contract for this function (no `Sort-Object` in body) is enforced by the phase-2 pytest module for task 6 when present in the repo.
