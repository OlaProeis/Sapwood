# Subtree rollup aggregation

During directory traversal, per-folder **own** totals are updated as files are seen; when a directory **closes**, finalized subtree metrics propagate to the parent so tree and summary views can use precomputed totals without rescanning on expand. Implementation is in the **aggregation** section of `Sapwood.ps1`; indexed stores are in [compact-model.md](./compact-model.md).

## Own metrics during enumeration

**`Add-SapwoodFolderOwnFileAggregate`** — `-Model`, `-FolderIndex`, `-LogicalBytes`, `-Flags`, optional `-ScanStartedUtcTicks` and `-FileUtcTicks`:

- Increments `FolderOwnLogicalBytes` and `FolderOwnFileCounts` for the folder.
- Increments `FolderSubtreeLogicalBytes` and `FolderSubtreeFileCounts` for the same folder so an open directory already includes its own files.
- Classifies logical bytes into one `FolderAgeSubtreeBytes*` list; see [age-bucketing.md](./age-bucketing.md). Updates `FolderSubtreeNewestUtcTicks` with max file ticks for buckets 0–3; see [subtree-newest-utc-ticks.md](./subtree-newest-utc-ticks.md).
- Increments `FolderCompressedSparseCounts` when `-Flags` includes `SapwoodFileFlag_Compressed` or `SapwoodFileFlag_Sparse`.
- Traversal passes scan-start and file UTC ticks; see [scan-age-reference.md](./scan-age-reference.md).

Byte sums use explicit `[long]` locals and assign back through `List[long]` index writes (no `+=` on list elements).

## Close and roll up

**`Invoke-SapwoodCloseFolderRollup`** — `-Model`, `-FolderIndex` (call when leaving a directory on the traversal stack):

1. **Leave** the closing folder’s `FolderSubtreeLogicalBytes` and `FolderSubtreeFileCounts` as already stored: own files were added at ingest, and closed children were added when those children closed.
2. **Propagate** to the parent folder (skip when the folder is root — parent index `-1`):
   - Add the closing folder’s subtree logical bytes, file counts, and five age-bucket lists to the parent’s matching subtree fields. The parent’s own files are already in those slots.
   - Set the parent’s `FolderSubtreeNewestUtcTicks` to `max(parent, child)`.
   - Add `1 + FolderSubtreeFolderCounts[child]` to the parent’s `FolderSubtreeFolderCounts` (child folder plus its descendants; subtree folder count never includes self).
   - Add the child’s `FolderCompressedSparseCounts` to the parent’s (counts already include the child’s own files).

**`FolderStatusBytes` are not merged** on rollup; own vs descendant incompleteness stays on each folder row for later scan/UI use.

## Typing

PRD §8: logical-byte rollup arithmetic uses `[long]` accumulator variables end-to-end so values above 32-bit range do not promote to `Double`.

## Verification

- `tests/Aggregation.Tests.ps1` — Pester: synthetic hierarchy, close order, folder-count semantics, status-byte isolation, `[long]` declaration and >32-bit rollup.
