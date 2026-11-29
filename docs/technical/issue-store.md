# Issue store (category counts and bounded sample)

Scan and export layers report incomplete results honestly: **exact per-category totals** plus a **bounded detailed sample** for the Issues grid and CSV. Implementation lives in the **aggregation** section of `Sapwood.ps1`; category byte ids are defined in **constants and data contracts**.

## Cap and truncation

`$script:SapwoodIssueSampleCap` defaults to **5000** detailed rows. `New-SapwoodIssueStore` accepts `-MaxSampleSize` (minimum 1) for tests or future tuning.

Every call to `Add-SapwoodIssue` increments `CategoryCounts` regardless of the sample cap. Parallel sample lists only grow while `SampleTimestampUtcTicks.Count -lt MaxSampleSize`. When the sum of category counts exceeds `MaxSampleSize`, `IsTruncated` is set to `$true` and stays true for the life of the store. UI and export should show a truncation banner when `IsTruncated` is set.

## Store shape

| Property | Type | Role |
|----------|------|------|
| `MaxSampleSize` | `int` | Sample list cap (default from script constant) |
| `IsTruncated` | `bool` | `$true` once total issues exceed `MaxSampleSize` |
| `CategoryCounts` | `Dictionary[byte, int]` | Exact counts keyed by `SapwoodIssueCategory_*` |
| `SampleTimestampUtcTicks` | `List[long]` | UTC `DateTime` ticks per retained row |
| `SampleCategoryBytes` | `List[byte]` | Category id aligned with sample index |
| `SampleOperations` | `List[string]` | Operation name (e.g. list, metadata) |
| `SamplePaths` | `List[string]` | Full path for the issue |
| `SampleMessages` | `List[string]` | Concise message text |

Sample lists share the same index: row `i` uses the same index across all five sample lists.

## APIs

| Function | Purpose |
|----------|---------|
| `New-SapwoodIssueStore` | Empty store; pre-seeds every category from `Get-SapwoodIssueCategoryValues` to zero |
| `Add-SapwoodIssue` | Increment category count; append to sample lists if under cap; update `IsTruncated` |
| `Get-SapwoodIssueSampleCount` | Count of detailed sample rows |
| `Get-SapwoodIssueTotalCount` | Sum of all `CategoryCounts` values |

`Add-SapwoodIssue` parameters: `-Store`, `-Category` (`[byte]`), `-Operation`, `-Path`, `-Message`, optional `-TimestampUtcTicks` (defaults to `[DateTime]::UtcNow.Ticks`). Unknown category bytes still increment via dictionary insert; predefined categories are initialized at store creation.

## Emission policy (callers, not the store)

The store does not filter issues. Scan workers and aggregation must follow PRD §10:

- Do **not** emit per-file issues for `NonLinkReparse`, `Compressed`, or `SparseFile` flags (use record flags and folder aggregates instead).
- Do **not** emit one `AllocationUnavailable` issue per file when allocation is globally unavailable; document that capability once (separate from this bounded list).

Worker wiring and the Issues grid are out of scope for the store itself.

## Verification

- `tests/IssueStore.Tests.ps1` — Pester: category increments, sample bounded at cap with exact totals, `IsTruncated`, parallel sample fields.
