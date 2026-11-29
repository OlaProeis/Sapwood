# MTA scan worker runspace

Traversal runs in one dedicated runspace. The STA host does not call scan functions across runspaces. WPF timer drain is separate.

## Host

`Start-SapwoodScanWorker` (scan-worker section of `Sapwood.ps1`) creates the runspace with `InitialSessionState.CreateDefault2()`, `Name = SapwoodScanWorker`, `ApartmentState = MTA`, and `ThreadOptions = UseNewThread` before `Open()`.

The pipeline is two statements:

1. `param([string] $Path) . $Path` dot-sources `Sapwood.ps1` in the worker runspace so functions exist there.
2. `$script:SapwoodScanWorkerScript` is passed as text to `AddScript` (not a parent-session scriptblock) with arguments only: root path, cancellation token, result queue, model-list dictionary, allocation-capability flag, `MaxFileRecords`, `MaxWorkingSetMiB`.

`Wait-SapwoodScanWorker` waits, `EndInvoke`s, disposes the PowerShell instance, and closes and disposes the runspace.

## Worker

`Invoke-SapwoodScanWorkerCore` runs only after that dot-source. It sets `$script:SapwoodAllocationCapability` from the argument, validates the root, and on failure enqueues a terminal batch with `FailedBeforeStart`.

On success it creates the compact model, issue store, top-files heap, heap-snapshot throttle, and memory guard in the worker runspace. List references are published into the caller-supplied dictionary (`ModelLists`) for use after the worker finishes. The walk is `Invoke-SapwoodScanTraversal` with `OnEntryProcessed` (processed count and full path) and `OnFolderClosed` (folder index after rollup).

Batches use `New-SapwoodScanBatch` and `Add-SapwoodScanResultBatch` with an infinite `TryAdd` timeout and a linked cancellation token. New file indices update the heap, skipping files that cannot be admitted once it is full (`docs/technical/top-files-heap.md`). Heap snapshots follow `Update-SapwoodHeapSnapshotThrottle`; the final data batch forces a snapshot. `Test-SapwoodMemoryGuardAfterBatch` runs when a batch is flushed and again after traversal. A rejected enqueue (token not already cancelled) becomes `FailedPartial`.

`New-SapwoodScanWorkerTerminal` is the last queued object: `Kind = Terminal`, `ScanState`, `Message`, `EntryCount = 0`, `PayloadBytes = 0`. `Receive-SapwoodScanResultBatch` returns it like any other queue item. The same object is the worker pipeline output.

No WPF types are referenced from the worker script text or `Invoke-SapwoodScanWorkerCore`.

## Tests

`tests/WorkerRunspace.Tests.ps1` scans `tests/fixtures/standard-tree`, drains until `Kind` is `Terminal`, expects `Completed`, disposes the runspace, and repeats three times with zero `SapwoodScanWorker` runspaces left.
