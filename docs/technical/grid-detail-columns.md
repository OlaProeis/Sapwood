# Folder Details and Largest Files detail columns

`Get-SapwoodMainWindowXaml` defines the columns. `Initialize-SapwoodMainWindowDataGridBindings` binds them with dictionary-key paths (`[Name]`, and so on) because rows are hashtables.

The **Allocated** column stays at `$script:SapwoodDataGridAllocatedColumnIndex` (2) on both grids and is still collapsed when allocation is unavailable. See `docs/technical/grid-allocated-column.md`.

## Folder Details order

Name, Logical, Allocated, % of Root, Modified, Last activity, Stale (>1y), Files, Subfolders, Compressed/Sparse, Flags, Status.

| Header | Binding key | Folder row | File row |
|--------|-------------|------------|----------|
| Modified | `Modified` | Blank | `Format-SapwoodLocalTimeFromUtcTicks` on `FileUtcTicks` |
| Last activity | `LastActivity` | `FolderSubtreeNewestUtcTicks` via `Format-SapwoodLocalTimeFromUtcTicks` | Blank |
| Stale (>1y) | `Stale` | Sum of `FolderAgeSubtreeBytes2` + `FolderAgeSubtreeBytes3` via `Format-SapwoodFolderStaleDisplay` | Blank |
| Files | `Files` | Subtree file count | Blank |
| Subfolders | `Subfolders` | Subtree folder count | Blank |
| Compressed/Sparse | `CompressedSparseCount` | Subtree compressed-or-sparse count | Blank |
| Flags | `Flags` | Blank | `Format-SapwoodFileFlagsDisplay` |
| Status | `Status` | `Format-SapwoodFolderStatusDisplay` | Blank |

Age column behavior and copy-summary helpers: `docs/technical/age-display-ui.md`.

**`Get-SapwoodFolderDetailsGridSignature`** includes per-folder stale-byte sum and newest ticks (in addition to `FileUtcTicks` on file rows).

## Largest Files

Column order: Path, Logical, Allocated, % of Root, Modified, Flags. **Modified** uses the same formatter on `FileUtcTicks` for the heap snapshot file index. Snapshot order is unchanged (no extra sort on this path).

## Local time

`Format-SapwoodLocalTimeFromUtcTicks` converts UTC ticks to local time as `yyyy-MM-dd HH:mm zzz`. Ticks `0` or less, and conversion failures, return an empty string (not year 0001).

`Get-SapwoodFolderDetailsGridSignature` and `Get-SapwoodLargestFilesGridSignature` include `FileUtcTicks` so a time-only change refreshes the grid.

## Tests

- `tests/GridMaterialization.Tests.ps1` — column headers and bindings; folder Modified blank; known ticks match the formatter and include an offset; ticks `0` blank; zero stale/newest blank on folders without age data.
- `tests/AgeDisplay.Tests.ps1` — stale sum, last activity, summary Older than 1y percent/provisional (`test_phase2_29_age_display.py`).
- `tests/LargestFilesView.Tests.ps1` — Largest Files Modified from snapshot ticks; ticks `0` blank.
