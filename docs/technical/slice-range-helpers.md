# Slice range helpers (reader rule)

Canonical readers for a folder’s **own-file** and **child-folder** slices on `ModelLists`. Grid, tree, and path-resolution code in later phases should iterate only through these helpers so UI snapshots that lag the worker never index past synced list lengths.

Implementation is in the **aggregation** section of `Sapwood.ps1`, next to path reconstruction. See [compact-model-slice-lists.md](./compact-model-slice-lists.md) for start indices and counts, and [enumerate-slice-starts.md](./enumerate-slice-starts.md) for when starts are recorded.

## APIs

| Function | Returns | Lists read |
|----------|---------|------------|
| `Get-SapwoodOwnFileRange` | `@($start, $length)` | `FolderOwnFileStartIndices`, `FileParentFolderIndices` |
| `Get-SapwoodChildFolderRange` | `@($start, $length)` | `FolderChildFolderStartIndices`, `FolderParentIndices` |

Both take **`-ModelLists`** (UI snapshot or worker model) and **`-FolderIndex`**. Invalid folder index throws.

## Reader rule

1. Read **`start`** from the folder’s start-index list (default `0` if the slot is missing).
2. Set **`length`** by scanning forward from **`start`** while the corresponding parent-index list still equals **`FolderIndex`**, stopping at **`List.Count`** (not at `FolderOwnFileCounts` / `FolderChildFolderCounts`).

When the UI drain has copied fewer file or folder rows than the worker, counts may still reflect the worker total; length therefore reflects only the **contiguous synced run** from `start`, avoiding out-of-range access.

Headless scans and Pester invariants may still cross-check `FolderOwnFileCounts` / `FolderChildFolderCounts` and start indices against brute-force parent walks; production UI iteration must not use counts as loop upper bounds.

## Example

```powershell
$range = Get-SapwoodOwnFileRange -ModelLists $ctx.UiModelLists -FolderIndex $folderIndex
$start, $length = $range[0], $range[1]
for ($i = $start; $i -lt ($start + $length); $i++) {
    $name = $ctx.UiModelLists.FileNames[$i]
    # ...
}
```

Empty folder (`length` 0): do not read index `0` of the file or folder lists.

## Consumers

- **Folder Details grid** — `Get-SapwoodFolderDetailsGridRows` and `Get-SapwoodFolderDetailsGridSignature` (see [grid-materialization.md](./grid-materialization.md)).
- **Path resolution** — `Resolve-SapwoodPathToFolderIndex` walks child-folder and own-file ranges only (see [path-resolution.md](./path-resolution.md)).

## Verification

- `tests/SliceRangeHelpers.Tests.ps1` — lagging UI lists (trimmed copy vs worker counts), headless `standard-tree` contiguity for every folder.
- `tests/test_phase2_04_slice_range_helpers.py` — static definition checks (range helpers must not reference `FolderOwnFileCounts` in the own-file function body), Pester wrapper, M1 fixtures (no `Slow`), and cancel throughput re-run.
- `tests/FolderDetailsSliceRanges.Tests.ps1` and `tests/test_phase2_05_folder_details_slice_ranges.py` — grid row/signature slice iteration and no full parent-index walks on empty-child selection.
