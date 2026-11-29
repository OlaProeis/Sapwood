# Scan result queue (bounded batches)

The MTA scan worker and the STA UI exchange **batch deltas**, not live model objects. Implementation is in the **queues/cancellation** section of `Sapwood.ps1`. Dispatcher timers and the worker runspace are not part of this queue.

## Batch DTO

`New-SapwoodScanBatch` returns a `pscustomobject` and copies inputs so the producer can keep mutating its own lists.

| Property | Role |
|----------|------|
| `FolderIndexUpdates` | `List[int]` of folder indices whose rollup changed |
| `NewFileIndexStart` / `NewFileIndexCount` | Inclusive start and count of newly appended file indices |
| `IssueSamples` | `List[hashtable]` copies (`Category`, `Operation`, `Path`, `Message`, `TimestampUtcTicks`) |
| `ProgressPath` | Current path string for the progress line |
| `Counts` | Hashtable copy of running totals |
| `HeapSnapshot` | `int[]` of top-file indices, or `$null` when this batch skips the snapshot |
| `EntryCount` | Entries this batch represents (folder updates, new files, issues, progress path, heap indices) |
| `PayloadBytes` | Approximate queued payload size used for the byte bound |

`-IncludeHeapSnapshot $false` forces `HeapSnapshot` to `$null` even if `-HeapSnapshot` was passed.

`New-SapwoodHeapSnapshotThrottle` / `Update-SapwoodHeapSnapshotThrottle` count batches. The update returns `$true` every `IntervalBatches` (default `$script:SapwoodHeapSnapshotBatchInterval`, 4). Callers pass that boolean as `-IncludeHeapSnapshot`.

## Queue bounds

`New-SapwoodScanResultQueue` holds a `BlockingCollection[object]` plus accounting fields (`QueuedEntryCount`, `QueuedPayloadBytes`, `SyncRoot`, `SpaceAvailable`).

| Parameter | Default constant | Bound |
|-----------|------------------|--------|
| `-BoundedCapacity` | `SapwoodScanQueueBoundedCapacity` (32) | Batches waiting in the collection |
| `-MaxQueuedEntries` | `SapwoodScanQueueMaxQueuedEntries` (65536) | Sum of batch `EntryCount` |
| `-MaxQueuedPayloadBytes` | `SapwoodScanQueueMaxQueuedPayloadBytes` (8388608) | Sum of batch `PayloadBytes` |

A batch larger than either max by itself is rejected (`$false`) and is not queued.

## Backpressure and cancellation

`Add-SapwoodScanResultBatch` reserves entry and byte budget under `SyncRoot`, then calls `BlockingCollection.TryAdd` with a timeout and a `CancellationToken`. Default timeout is `$script:SapwoodScanQueueTryAddTimeoutMs` (5000). `-TimeoutMilliseconds -1` waits without a deadline (`Timeout.Infinite`).

While the collection or the entry/byte budgets are full, the producer waits on `SpaceAvailable` and rechecks the token. `Receive-SapwoodScanResultBatch` uses `TryTake`, then releases the reserved budget and signals `SpaceAvailable`.

Pass a real token. An omitted `[CancellationToken]` parameter is `$null` in PowerShell, and `TryAdd`/`TryTake` will not bind the three-argument overload for `$null`. The add/receive functions substitute `[CancellationToken]::None` when the parameter was not supplied. Cancellation during a blocked add returns `$false` (no throw) so the producer can exit.

Do not share the compact model, issue store, or heap across runspaces. Pass the queue object and cancellation source into the worker; the worker dotsources `Sapwood.ps1` or otherwise defines these functions in its own runspace before calling them.
