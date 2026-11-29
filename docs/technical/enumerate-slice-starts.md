# Enumerate-start slice indices and worker hook

Phase 2 records each folder’s **own-file** and **child-folder** slice start indices at the **beginning** of that folder’s enumerate phase (before `EnumerateFileSystemInfos`), not at close time. A traversal hook lets the scan worker track the open folder for pending UI folder-index batches.

See [compact-model-slice-lists.md](./compact-model-slice-lists.md) for the parallel list fields and [scan-traversal.md](./scan-traversal.md) for the overall walk.

## Traversal (`Invoke-SapwoodScanTraversal`)

Immediately before listing directory `f`:

- `FolderOwnFileStartIndices[f] = FileNames.Count`
- `FolderChildFolderStartIndices[f] = FolderNames.Count`
- Optional **`-OnFolderEnumerateStarted`** scriptblock is invoked with folder index `f` when bound.

Folders whose enumerate never runs (cancel, memory guard, or skipped frames) keep initializer `0` on those slots; readers must treat count `0` as an empty slice.

The scan hot path does not use `Sort-Object` on listing or ingest (static check in tests).

## Worker (`Invoke-SapwoodScanWorkerCore`)

The worker passes an inline **`-OnFolderEnumerateStarted`** handler into traversal alongside **`-OnFolderClosed`** and **`-OnEntryProcessed`**:

- Adds `f` to **`PendingFolders`** (same set used for batch **`FolderIndexUpdates`**).
- Sets **`OpenFolderIndex`** on **`$script:SapwoodActiveWorkerState`** to `f`.

Parent requeue on close and re-adding the open folder inside **`Send-SapwoodWorkerBatch`** are documented in [worker-folder-requeue.md](./worker-folder-requeue.md).

## Verification

- `tests/EnumerateSliceStarts.Tests.ps1` — interleaved temp fixture (file / child dir / file): post-scan slice invariants, root enumerate-start observation (starts set while file count is still zero), no `Sort-Object` in traversal, worker batch includes root after enumerate start.
- `tests/test_phase2_02_enumerate_slice_starts.py` — pytest static checks and Pester wrapper.
