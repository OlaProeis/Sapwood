# Compact model age subtree byte lists (phase 2)

Phase 2 stores **subtree logical bytes per age bucket** as five parallel `List[long]` columns on the compact model—one slot per folder index. Classification and parent propagation are in [age-bucketing.md](./age-bucketing.md).

Implementation is in the **aggregation** section of `Sapwood.ps1` (constants in **constants and data contracts**). UI drain sync is in **`Invoke-SapwoodUiDrainQueueTick`**.

## Age reference constants

Age is measured from **scan-start UTC ticks** (see [scan-utc-clocks.md](./scan-utc-clocks.md)). Script constants (day = `864000000000` ticks):

| Constant | Role |
|----------|------|
| `SapwoodTicksPerDay` | One calendar day in `DateTime` ticks |
| `SapwoodAgeBucket30DaysTicks` | `< 30d` vs `30d–1y` edge |
| `SapwoodAgeBucket365DaysTicks` | `30d–1y` vs `1y–3y` edge |
| `SapwoodAgeBucket1095DaysTicks` | `1y–3y` vs `> 3y` edge |
| `SapwoodAgeFutureToleranceTicks` | One day; timestamps up to `scanStart + tolerance` stay in bucket 0; beyond that → Unknown |

PRD phase 2 §8 defines bucket names and UI labels. Own-folder age columns are **not** stored; only subtree totals.

## Parallel lists

| Property | Type | Role |
|----------|------|------|
| `FolderAgeSubtreeBytes0` | `List[long]` | Subtree logical bytes, bucket 0 (`< 30d`, including near-future within tolerance) |
| `FolderAgeSubtreeBytes1` | `List[long]` | Subtree bytes, bucket 1 (`30d–1y`) |
| `FolderAgeSubtreeBytes2` | `List[long]` | Subtree bytes, bucket 2 (`1y–3y`) |
| `FolderAgeSubtreeBytes3` | `List[long]` | Subtree bytes, bucket 3 (`> 3y`) |
| `FolderAgeSubtreeBytesUnknown` | `List[long]` | Subtree bytes, Unknown (ticks `0` or beyond future tolerance) |

Each list has **one element per folder**, same length as `FolderNames`. Values start at `[long]0` for root and every **`AddFolder`** row.

Lists are **not packed** into a single column: drain sync copies one index per list; packing would break slot-wise UI updates.

## Copy and UI drain

- **`Copy-SapwoodCompactModelLists`** clones every property on the template from **`New-SapwoodCompactModel`** (including all five age lists).
- **`Invoke-SapwoodUiDrainQueueTick`** **`$folderListNames`** includes **19** folder list names (13 pre–age lists, these five age byte lists, plus **`FolderSubtreeNewestUtcTicks`**) so **`Sync-SapwoodUiSnapshotSlot`** updates age and last-activity columns with other folder fields on each batch. Newest ticks: [subtree-newest-utc-ticks.md](./subtree-newest-utc-ticks.md).

## Verification

- `tests/AgeSubtreeBytes.Tests.ps1` — Pester: tick constants, list lengths on init/`AddFolder`, independent copy clones, headless `standard-tree` length vs folder count.
- `tests/test_phase2_25_age_subtree_bytes.py` — pytest wrapper for the Pester file.
- `tests/ScanAgeReference.Tests.ps1` / `tests/test_phase2_26_scan_age_reference.py` — worker batch and UI age reference wiring (see [scan-age-reference.md](./scan-age-reference.md)).

See also [compact-model.md](./compact-model.md) for the full folder/file store layout and [repeat-scan-memory-tests.md](./repeat-scan-memory-tests.md) for the UI repeat-scan working-set budget (18 folder list columns).
