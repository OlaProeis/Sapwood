# UI queue drain (DispatcherTimer)

The STA UI applies worker batch deltas on a WPF `DispatcherTimer`. The bounded queue itself is `docs/technical/scan-result-queue.md`. Worker start/stop is `docs/technical/ui-worker-lifecycle.md`. The same tick refreshes folder-tree headers (`docs/technical/folder-tree.md`) and Folder Details grid rows (`docs/technical/grid-materialization.md`).

## Timer

`Start-SapwoodUiHostedScan` calls `Start-SapwoodUiQueueDrainTimer`. The interval is clamped to `$script:SapwoodQueueDrainIntervalMinMs`–`MaxMs` (150–250). The default is `$script:SapwoodQueueDrainIntervalDefaultMs` (200).

The tick delegate captures `${function:Invoke-SapwoodUiDrainQueueTick}` so the handler can see script functions. `Stop-SapwoodUiQueueDrainTimer` runs from `Complete-SapwoodUiHostedScan` and `Close-SapwoodUiHostedScan`. The worker scriptblock does not reference `DispatcherTimer`.

## Per-tick budget

`Invoke-SapwoodUiDrainQueueTick` dequeues with `Receive-SapwoodScanResultBatch -TimeoutMilliseconds 0` until either budget is reached:

| Constant | Default | Role |
|----------|---------|------|
| `SapwoodQueueDrainMaxEntriesPerTick` | 32768 | Sum of batch `EntryCount` |
| `SapwoodQueueDrainMaxPayloadBytesPerTick` | 1048576 | Sum of batch `PayloadBytes` |

The entry budget is sized for the range-copy snapshot below (about 1 µs per file record): 32768 entries is roughly 50 ms of UI-thread work per tick on reference hardware and lets the drain keep pace with a worker producing ~40,000 entries/s. The earlier value of 8192 dated from per-index slot syncing and throttled the drain (most ticks stopped on budget while the worker was already finished).

The first batch of a tick is always applied, so one oversized batch cannot stall the queue. A later batch that would pass either limit is stored on `Window.Tag.DrainStash` and applied on the next tick. `-MaxEntriesPerTick` and `-MaxPayloadBytesPerTick` override the defaults (tests use this).

A batch with `Kind = Terminal` does not consume budget. If `WorkerSession` is set, the tick calls `Complete-SapwoodUiHostedScan`. Otherwise it transitions with `Get-SapwoodUiEventForWorkerTerminal`.

When `WorkerSession.Handle.IsCompleted` but the terminal batch has not been dequeued yet, the tick keeps draining. `Complete-SapwoodUiHostedScan` runs only after that tick’s queue and `DrainStash` are empty, so a finished worker does not drop unread batches or skip the summary and folder-tree update.

## UI snapshot

`UiModelLists` stays on the UI thread. `WorkerModelLists` is the dictionary the worker publishes into. The tick copies only the folder indices in `FolderIndexUpdates` and the file range `NewFileIndexStart`/`NewFileIndexCount` across the parallel compact-model lists. It does not clone the whole model.

The UI/worker list pairs for `$folderListNames` and `$fileListNames` are resolved once per tick (after the first batch is taken, so the worker has published its lists). Folder updates grow the destination list to the index and overwrite the slot. The new-file range is copied with `AddRange(GetRange(...))` when the UI list ends exactly at `NewFileIndexStart` (the normal case); otherwise it falls back to per-index slot sync. The copy end is clamped to the worker list's current `Count`, so a UI list may lag the worker — readers use `Get-SapwoodOwnFileRange`'s synced-length rule (`docs/technical/slice-range-helpers.md`). `Sync-SapwoodUiSnapshotSlot` / `Sync-SapwoodUiListIndex` remain for other callers.

`Get-SapwoodUiOwnedList` returns those lists with the unary comma (`return ,$list`). Without that, PowerShell unrolls `List[T]`: an empty list becomes `$null` and a one-element list becomes the element.

Issue samples append to `Window.Tag.UiIssueSamples`. Summary strip fields are refreshed in `Update-SapwoodUiDrainSummary` (full control map, provisional/partial logical labels, scan state, and test helper — see `docs/technical/summary-panel.md`). The latest `Counts` hashtable drives logical size, file count, descendant folder count (`FolderCount - 1`), and issue totals (`SummaryIssuesText` via `Update-SapwoodUiIssueSummaryFromCounts` — see `docs/technical/issues-view.md`). Unavailable allocation shows `Get-AllocationCapability` status in `SummaryTotalAllocatedText`. `ProgressPath` sets `SummaryCurrentDirectoryText`. The first batch `Counts['ScanStartedUtcTicks']` seeds window context; elapsed and files/s use worker start/finish ticks on `SummaryElapsedText` and `SummaryFilesPerSecondText` (see `docs/technical/scan-utc-clocks.md` and `docs/technical/summary-panel.md`).

## Grids

`IssuesGrid`, `FilesGrid` (heap snapshot indices), and `FolderDetailsGrid` (child folders + immediate files for `SelectedFolderIndex`, default 0) receive a new `ItemsSource` only when that view's signature changed (`Set-SapwoodGridItemsSourceIfChanged`). Issues uses `Get-SapwoodIssuesGridSignature` / `Get-SapwoodIssuesGridRowsFromSamples` (`Update-SapwoodIssuesGrid`). Folder Details uses `Get-SapwoodFolderDetailsGridSignature` / `Get-SapwoodFolderDetailsGridRows`. Unchanged views keep the same source reference.

## Cancellation

If `CancellationSource` is signalled and the scan state is Scanning, the tick transitions `CancelRequested`. While the state is Cancelling, the tick refreshes presentation so `StatusTextBlock` is `Cancelling — waiting for filesystem operation`.

## Tests

`tests/DrainTimer.Tests.ps1` (STA): 100 small batches stop at the entry budget and continue on the next tick; byte budget holds the next batch; issue `ItemsSource` is not replaced when no new issues arrive; cancellation sets the Cancelling status text; timer interval is inside 150–250 ms. `tests/test_task26_drain_timer.py` runs that Pester file.
