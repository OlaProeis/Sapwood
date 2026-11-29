# Slice and requeue acceptance tests (PRD §15)

Consolidated Pester coverage for phase 2 **section 4** slice semantics and worker **requeue** batches so later tasks do not regress reader rules or `FolderIndexUpdates` behavior.

Related: [compact-model-slice-lists.md](./compact-model-slice-lists.md), [enumerate-slice-starts.md](./enumerate-slice-starts.md), [slice-range-helpers.md](./slice-range-helpers.md), [worker-folder-requeue.md](./worker-folder-requeue.md), [cancel-throughput-tests.md](./cancel-throughput-tests.md).

## Primary suite

`tests/SliceRequeueAcceptance.Tests.ps1` — test names map to PRD §15 “Slices and requeue” bullets:

| Scenario | What it asserts |
|----------|-----------------|
| Interleaved section-4 fixture | Headless scan of temp tree (file / `m-dir` / file + grandchild); `Assert-SapwoodReaderRangesMatchContiguousSlices` for parent, child, and grandchild counts |
| Empty folder | Own/child counts zero; `Get-SapwoodFolderDetailsGridRows` does not walk `FileParentFolderIndices` / `FolderParentIndices` (indexed list probes) |
| Cancel mid-directory | `z-sibling-done` finishes before `a-big` (stack LIFO); an `-OnEntryProcessed` handshake (`ManualResetEventSlim` pair, trigger entry 1000) cancels during `a-big` enumerate → `CancelledPartial`, partial slices match records, sibling folder still satisfies invariants. Same mechanism as `cancel-throughput-tests.md` |
| Reader rule | Lagging UI file list vs worker `FolderOwnFileCounts` → `Get-SapwoodOwnFileRange` returns synced length only |
| Immediate children | `Get-SapwoodImmediateChildFolderIndices` on standard-tree matches byte/name sort of child-folder slice; no `Sort-Object` in helper body |
| Open folder batch | Worker batch includes child folder index while `NewFileIndexCount` &lt; total child files |
| Close batch | After small child completes, some batch’s `FolderIndexUpdates` contains child index and root `0` |

## Shared helpers

- `tests/fixtures/Common-SliceInvariantHelpers.ps1` — interleaved and cancel-mid fixtures, `Assert-SapwoodReaderRangesMatchContiguousSlices`, `Get-SapwoodScriptFunctionText`
- `tests/fixtures/Common-WorkerRequeueHelpers.ps1` — requeue batch temp tree, `Receive-SapwoodScanBatchesUntilTerminal`

`SliceRangeHelpers.Tests.ps1`, `EnumerateSliceStarts.Tests.ps1`, and `WorkerRequeue.Tests.ps1` dot-source these helpers; focused tests remain in those files.

## Pytest wrapper

`tests/test_phase2_07_slice_requeue_acceptance.py` runs the acceptance file and regresses phase 1 slice/requeue Pester files: `SliceLists`, `EnumerateSliceStarts`, `SliceRangeHelpers`, `WorkerRequeue`, `CancelThroughput`.

Local (targeted):

```powershell
Invoke-Pester -Path tests/SliceRequeueAcceptance.Tests.ps1
```

```bash
python -m pytest tests/test_phase2_07_slice_requeue_acceptance.py
```
