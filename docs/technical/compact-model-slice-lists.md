# Compact model slice lists (phase 2)

Traversal order guarantees that each folder’s **own files** and **immediate child folders** occupy contiguous index ranges in the global file and folder lists. Phase 2 adds parallel `List[int]` stores so UI and grid code can resolve those ranges without rescanning the tree.

Implementation is in the **aggregation** section of `Sapwood.ps1`; UI drain sync is in **`Invoke-SapwoodUiDrainQueueTick`**.

## Parallel lists

| Property | Type | Role |
|----------|------|------|
| `FolderOwnFileStartIndices` | `List[int]` | Start index in file lists for this folder’s direct files |
| `FolderChildFolderStartIndices` | `List[int]` | Start index in folder lists for this folder’s direct child folders |
| `FolderChildFolderCounts` | `List[int]` | Number of direct child folders (maintained in `AddFolder`) |

Each list has **one element per folder**, same length as `FolderNames`.

## Initialization and maintenance

- **`New-SapwoodCompactModel`** and **`AddFolder`** append `0` to all three lists for every new folder row (including root at index 0).
- **`AddFolder`** increments **`FolderChildFolderCounts[$ParentIndex]`** when a child folder is appended. This mirrors how **`FolderOwnFileCounts`** tracks direct files (updated on the file ingest path, not in `AddFolder`).
- **Enumerate-start indices** are written at the start of each folder’s enumerate phase in **`Invoke-SapwoodScanTraversal`** (see [enumerate-slice-starts.md](./enumerate-slice-starts.md)). Until that phase runs, values stay the `0` from **`AddFolder`** / root init.

Skipped reparse entries never call `AddFolder` or `AddFile`, so they do not affect slice occupancy.

## Copy and UI drain

- **`Copy-SapwoodCompactModelLists`** clones every property on the template from **`New-SapwoodCompactModel`**; new lists are included automatically (each element copied with `.Add`).
- **`Invoke-SapwoodUiDrainQueueTick`** includes slice list property names in **`$folderListNames`** (18 folder lists total, including five age subtree byte lists; see [compact-model-age-lists.md](./compact-model-age-lists.md)) so **`Sync-SapwoodUiSnapshotSlot`** copies worker list slots into the UI snapshot on each folder index update batch.

Only **`List[T]`** of primitives belong on the compact model object used by the copy helper; side structures stay on worker/UI context.

## Range readers

**`Get-SapwoodOwnFileRange`** and **`Get-SapwoodChildFolderRange`** return `(start, length)` under the **reader rule** (length bounded by list `Count` and parent-index contiguity, not by count fields). Detail: [slice-range-helpers.md](./slice-range-helpers.md).

## Verification

- `tests/SliceLists.Tests.ps1` — Pester: list lengths vs folder count, parent child counts vs brute-force parent walk, copy helper, tiny headless `standard-tree` scan.
- `tests/test_phase2_01_slice_lists.py` — pytest wrapper for SliceLists, M1 headless fixtures (excluding `Slow`), and cancel throughput.

See also [compact-model.md](./compact-model.md) for the full folder/file store layout.
