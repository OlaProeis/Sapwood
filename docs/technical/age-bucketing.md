# Age bucketing and provisional subtree totals

File logical bytes are classified into five subtree age buckets at ingest and kept aligned with live subtree logical bytes and file counts. Bucket lists live on the compact model ([compact-model-age-lists.md](./compact-model-age-lists.md)). The scan-start reference is the traversal local tick ([scan-age-reference.md](./scan-age-reference.md)), not a model field. Subtree **newest write** ticks for buckets 0–3 are tracked separately on `FolderSubtreeNewestUtcTicks` ([subtree-newest-utc-ticks.md](./subtree-newest-utc-ticks.md)).

## Classification

`Add-SapwoodFolderOwnFileAggregate` compares `-FileUtcTicks` to `-ScanStartedUtcTicks`:

| List | Condition |
|------|-----------|
| `FolderAgeSubtreeBytes0` | Age `< 30` days, including timestamps up to `scanStart + SapwoodAgeFutureToleranceTicks` (one day) |
| `FolderAgeSubtreeBytes1` | `30` days `<=` age `< 365` days |
| `FolderAgeSubtreeBytes2` | `365` days `<=` age `< 1095` days |
| `FolderAgeSubtreeBytes3` | Age `>= 1095` days |
| `FolderAgeSubtreeBytesUnknown` | Ticks `<= 0`, or ticks greater than `scanStart +` one day |

Edges use `SapwoodAgeBucket30DaysTicks`, `SapwoodAgeBucket365DaysTicks`, and `SapwoodAgeBucket1095DaysTicks`. There is no own-folder age list: bytes are added straight into the folder’s subtree slot with a `[long]` local.

Calls that omit both tick parameters (defaults `0`) land in Unknown and still update logical subtree totals.

## Provisional subtree convention

The same ingest adds `-LogicalBytes` to `FolderSubtreeLogicalBytes[folder]` and `1` to `FolderSubtreeFileCounts[folder]`. An open folder’s subtree figure therefore includes its own files seen so far. `FolderOwnLogicalBytes` and `FolderOwnFileCounts` are unchanged.

`Invoke-SapwoodCloseFolderRollup` does not add own logical bytes or own file counts again. The closing folder’s subtree slots already hold own files plus totals propagated from closed children. Close only adds those slots into the parent (root parent index `-1` is skipped), including all five age lists, using `[long]` locals. `FolderSubtreeFolderCounts`, compressed/sparse counts, and `FolderStatusBytes` stay on the previous rules ([subtree-rollup.md](./subtree-rollup.md)).

Finished scans match the previous final root `FolderSubtreeLogicalBytes` and `FolderSubtreeFileCounts`.

## Verification

- `tests/AgeSubtreeBytes.Tests.ps1` — bucket edges, six-hour future in bucket 0, three-day future in Unknown, open-parent own files, `[long]` age sum above 2 GiB, phase 1 fixture root totals.
- `tests/Aggregation.Tests.ps1` — open-folder subtree includes own files; final hierarchy totals unchanged.
