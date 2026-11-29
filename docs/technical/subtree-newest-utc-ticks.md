# Subtree newest write time (UTC ticks)

Each folder stores the **newest** `LastWriteTimeUtc` among files in its subtree that count toward age buckets **0–3**. Unknown-age files (ticks `0`, or beyond `scanStart + SapwoodAgeFutureToleranceTicks`) do **not** participate. Empty subtrees and Unknown-only subtrees keep **`0`** (UI shows blank).

Classification rules match [age-bucketing.md](./age-bucketing.md). The scan-start reference is not stored on the model ([scan-age-reference.md](./scan-age-reference.md)).

## Compact model

| Property | Type | Role |
|----------|------|------|
| `FolderSubtreeNewestUtcTicks` | `List[long]` | Max file UTC ticks in subtree for buckets 0–3 only; init `0` on root and each `AddFolder` |

`Copy-SapwoodCompactModelLists` clones the list via the `New-SapwoodCompactModel` template. **`Invoke-SapwoodUiDrainQueueTick`** includes `FolderSubtreeNewestUtcTicks` in **`$folderListNames`** (19 folder lists total with the five age byte lists).

## Ingest

**`Add-SapwoodFolderOwnFileAggregate`** sets the folder slot to `max(current, FileUtcTicks)` only when the file lands in `FolderAgeSubtreeBytes0`–`3`. Implementation uses a **`$fileCountsForSubtreeNewest`** flag set alongside bucket selection—do not infer participation by comparing list object references with `-ne`.

## Close rollup

**`Invoke-SapwoodCloseFolderRollup`** merges into the parent with **`max(child, parent)`** on `FolderSubtreeNewestUtcTicks` (same pattern as byte sums, but max not sum). Root parent index `-1` skips propagation.

## UI and headless (later tasks)

Folder Details **Last activity** and headless **`rootNewestWriteUtcTicks`** read this list at folder index; tree tooltip copy is out of scope here.

## Verification

- `tests/SubtreeNewestUtcTicks.Tests.ps1` — init/copy, max over buckets 0–3, Unknown-only stays `0`, parent/child max rollup.
- `tests/test_phase2_28_subtree_newest_utc_ticks.py` — pytest wrapper.
