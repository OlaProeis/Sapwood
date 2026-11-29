# Allocation capability provider (PRD §4 runtime)

The M0 gate in `docs/allocation-feasibility.md` sets `[bool] $script:SapwoodAllocationCapability`. Task 7 wires that flag into scan/runtime helpers in the **aggregation** section of `Sapwood.ps1`: global status for UI, summary, Help, and CSV; nullable per-file values when **Available**; no fabricated allocated sizes.

## Global status

**`Get-AllocationCapability`** returns a small object:

| Property | Meaning |
|----------|---------|
| `Status` | `$script:SapwoodAllocationCapabilityStatus_Unavailable` or `_Available` |
| `IsAvailable` | `$true` only when the gate flag is `$true` |

When **Unavailable** (current ship default), the product does not expose per-cell `"Unavailable"` strings in the model—the UI collapses the Allocated grid column and shows the capability line on the summary strip (see `docs/technical/grid-allocated-column.md`).

## Per-file provider

**`$script:SapwoodPerFileAllocationProvider`** is a scriptblock invoked only when capability is **Available**. Default implementation always returns `$null` (unknown). A future approved managed API replaces this block and sets `$script:SapwoodAllocationCapability = $true` per the feasibility doc.

Parameters: `-LogicalBytes` (mandatory), `-FileName`, `-FullPath`.

**`Resolve-SapwoodProviderAllocatedBytesForStorage`** calls the provider and maps `$null` to **`$script:SapwoodAllocatedBytesUnknown`** (`[long]::MinValue`). Negative provider values throw.

**`AddFileWithResolvedAllocation`** is the worker-facing add path: resolves allocation, then calls **`AddFile`**. Low-level **`AddFile`** still accepts `-AllocatedBytes` directly (tests and internal use).

## Nullable UI accessor

**`Get-SapwoodFileAllocatedBytes -Model -FileIndex`** returns:

- `$null` when capability is **Unavailable** (even if storage holds a numeric sentinel override from tests).
- `$null` when storage is the unknown sentinel.
- `[long]` when capability is **Available** and the stored value is known.

**`Test-SapwoodStoredAllocatedBytesKnown -RawValue`** distinguishes sentinel vs known on the parallel `FileAllocatedBytes` list (see `docs/technical/compact-model.md`).

Logical size is never substituted for unknown allocated size.

## Issues

**`Add-SapwoodAllocationUnavailableIssueForFile`** records `AllocationUnavailable` only when capability is **Available** and `-ProviderReportedFailure` is set. When capability is globally **Unavailable**, it no-ops so the issue store is not flooded per file (PRD §10).

## Folder and scan summary totals

**`Get-SapwoodFolderOwnAllocatedTotals -Model -FolderIndex`** sums **direct** child files only: `KnownAllocatedBytesTotal`, `KnownAllocatedFileCount`, `TotalFileCount`, and `IsAllocatedTotalPartial` when **Available** and coverage is incomplete.

**`New-SapwoodScanSummaryDto`** creates allocation fields (zeroed). **`Update-SapwoodScanSummaryAllocation -Summary -Model`** fills:

- Capability status flags
- Scan-wide `KnownAllocatedFileCount`, `KnownAllocatedBytesTotal`, `TotalFileCount`, `IsAllocatedBytesTotalPartial`
- `RootFolderKnownAllocatedBytes` (all known files in the model)
- `RootFolderOwnKnownAllocatedBytes` and `RootFolderOwnAllocatedCoverage` (files directly under root index 0)

Partial totals sum **known** allocated bytes only; unknown files contribute to coverage counts but not to byte sums.

## Verification

- `tests/AllocationCapability.Tests.ps1` — Pester: Unavailable accessor null, no per-file allocation issues, summary fields; Available stub provider, null vs logical separation, partial totals and folder coverage.
