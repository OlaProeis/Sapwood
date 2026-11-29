# Worker folder-index requeue (phase 2)

Scan worker batches carry **`FolderIndexUpdates`** so the UI can refresh folder rollup fields without walking the whole compact model. Phase 2 extends which folder indices are added to **`PendingFolders`** before each **`Send-SapwoodWorkerBatch`** copy.

See [enumerate-slice-starts.md](./enumerate-slice-starts.md) for enumerate-start slice recording and [scan-worker-runspace.md](./scan-worker-runspace.md) for the MTA worker and queue.

## State (`$script:SapwoodActiveWorkerState`)

| Field | Role |
|-------|------|
| `PendingFolders` | `HashSet[int]` of folder indices to include in the next batch’s `FolderIndexUpdates` |
| `OpenFolderIndex` | Folder index whose enumerate `foreach` is running (`-1` when none) |

## Requeue rules

1. **Enumerate start** (`-OnFolderEnumerateStarted`): add `f` to `PendingFolders`; set `OpenFolderIndex = f`. (Wired in the same handler as slice start recording.)
2. **Each batch** (`Send-SapwoodWorkerBatch`): before copying `PendingFolders`, if `OpenFolderIndex` is a valid folder index (`Test-SapwoodFolderIndex`), add it again so live own-file and subtree counters for the open directory reach the UI every ~256 entries.
3. **Folder close** (`-OnFolderClosed`): add the closed folder index (rollup just finalized); add its **parent** when the parent index is valid (rollup propagated to parent); set `OpenFolderIndex` to that parent, or `-1` when the closed folder was root (parent is the compact-model root sentinel).

Root’s parent is not requeued (`SapwoodCompactRootParentIndex`).

## Why

Without parent requeue, tree bars and stale indicators read outdated parent totals after a child closes. Without open-folder requeue, Folder Details for a large directory stays empty until that directory’s enumerate phase finishes.

## Verification

- `tests/WorkerRequeue.Tests.ps1` — open child folder appears in `FolderIndexUpdates` mid-enumeration; a batch includes closed child and parent `0` together after the child closes.
- `tests/test_phase2_03_worker_requeue.py` — static checks on worker core / batch plumbing, Pester wrapper, and re-run of `tests/CancelThroughput.Tests.ps1` (partial slice invariants unchanged).
