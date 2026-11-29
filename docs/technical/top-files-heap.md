# Top files min-heap (incremental largest-files set)

The worker maintains the **top N** file entries by logical size without sorting the full file model. Cap defaults to `$script:SapwoodTopFilesCap` (**1000**). Implementation lives in the **scan-worker** section of `Sapwood.ps1`. WPF Largest Files tab binding is a separate task.

## Data structure

| Property | Type | Role |
|----------|------|------|
| `Capacity` | `int` | Maximum retained indices (default 1000) |
| `Queue` | `PriorityQueue[int, long]` | Min-heap on encoded priority; element is compact-model **file index** |
| `AdmissionLogicalBytes` | `long` | Smallest logical size among retained entries when full; `[long]::MinValue` when not full |
| `AdmissionWorstFileIndex` | `int` | File index at heap root when full; `-1` when not full |

Priority encodes “worst among kept” for the min-heap: smallest logical size, then highest file index on ties (`(logicalBytes << 31) - fileIndex` via `[bigint]` with clamp to `[long]`).

## Admission

`Add-SapwoodTopFilesCandidate` takes `-Heap`, `-Model`, and `-FileIndex` (must exist in the compact model).

1. While `Queue.Count < Capacity`, enqueue the index.
2. When full, compare the candidate to the heap root using model logical bytes and index tie-break (lower index wins retention on equal size).
3. If the candidate wins, dequeue the root and enqueue the new index.
4. Refresh `AdmissionLogicalBytes` / `AdmissionWorstFileIndex` after each change.

Single-pass ingest is **O(log N)** per file with **N = Capacity**; no full sort of all file records.

## Snapshot for UI

`Get-SapwoodTopFilesSnapshot` reads `Queue.UnorderedItems` (the heap is not drained or rebuilt) and returns file indices sorted for display:

1. Logical bytes descending  
2. File name ascending (ordinal ignore case)  
3. File index ascending  

The sort is pure .NET, not `Sort-Object`: `[Array]::Sort` on a negated-size key array with the index array as items, then for each run of equal sizes a second `[Array]::Sort` over `ValueTuple[string,int]` keys (`Name.ToLowerInvariant()`, index) copied back into the run. About 2 ms per 1000 entries. Sort applies only to at most `Capacity` indices, not the entire file list.

## Batch pre-filter

`Send-SapwoodWorkerBatch` offers each new file index to the heap, but skips `Add-SapwoodTopFilesCandidate` when the heap is full and the file's logical bytes are at or below `AdmissionLogicalBytes`. Such a file could never be admitted (equal size loses to the lower existing index), so the skip does not change the retained set; it only removes a function call per file.

## APIs

| Function | Purpose |
|----------|---------|
| `New-SapwoodTopFilesHeap` | Empty heap; optional `-Capacity` |
| `Add-SapwoodTopFilesCandidate` | Consider one file index after `AddFile` |
| `Get-SapwoodTopFilesSnapshot` | Sorted index array for a drain tick / batch |
| `Get-SapwoodTopFilesHeapCount` | Current heap size |

Traversal integration (`Send-SapwoodWorkerBatch` offers each new file index, see above) and queue batching of snapshots live in the worker, not the heap module.

## Tests

`tests/TopFilesHeap.Tests.ps1` — retention at cap, index tie admission, snapshot ordering, n=5000 ingest smoke. Wired from `tests/test_task14_top_files_heap.py`.
