# Constants and data contracts

Shared identifiers and formatting helpers live in the **constants and data contracts** section of `Sapwood.ps1`. Worker, UI, aggregation, and export code should reference these values instead of duplicating literals.

## Scan states

Eight `[byte]` script variables (`$script:SapwoodScanState_*`) map to PRD §10 lifecycle states: Idle, Scanning, Cancelling, Completed, CompletedWithIssues, CancelledPartial, FailedPartial, FailedBeforeStart. Values are dense `0`–`7` for compact storage in models and summaries.

`Get-SapwoodScanStateValues` returns all defined state bytes (used by tests and future validation).

## Issue categories

Eight `[byte]` variables (`$script:SapwoodIssueCategory_*`) align with PRD §10 categories: AccessDenied, NotFoundDuringScan, EnumerationFailed, MetadataFailed, ReparseSkipped, AllocationUnavailable, PathUnsupported, ResourceLimit. Category count dictionaries should key on these bytes.

`Get-SapwoodIssueCategoryValues` enumerates every category id.

## File and folder record flags

Per-record flags are combinable bits in a single status byte:

| Constant | Value | Meaning |
|----------|-------|---------|
| `SapwoodFileFlag_Compressed` | `0x01` | Compressed attribute |
| `SapwoodFileFlag_Sparse` | `0x02` | Sparse file |
| `SapwoodFileFlag_NonLinkReparse` | `0x04` | Non-link reparse (dedup/cloud placeholder, etc.) |

## Allocation capability (M0 gate)

`[bool] $script:SapwoodAllocationCapability` is set from the timeboxed spike in `docs/allocation-feasibility.md`. **`$false`** means the **Unavailable** path (PRD §4). Runtime wiring (`Get-AllocationCapability`, provider scriptblock, nullable accessor, summary DTO) is documented in `docs/technical/allocation-capability.md`.

## Age bucket tick edges (phase 2)

Subtree age buckets compare file `LastWriteTimeUtc` ticks to **scan-start UTC ticks**. Day length and bucket edges are script `[long]` constants: `SapwoodTicksPerDay`, `SapwoodAgeBucket30DaysTicks`, `SapwoodAgeBucket365DaysTicks`, `SapwoodAgeBucket1095DaysTicks`, and `SapwoodAgeFutureToleranceTicks` (one day). Storage on the compact model is documented in [compact-model-age-lists.md](./compact-model-age-lists.md).

## Queue, cancellation, and UI caps

| Constant | Value | Role |
|----------|-------|------|
| `SapwoodQueueDrainIntervalMinMs` | 150 | Lower bound for DispatcherTimer drain interval |
| `SapwoodQueueDrainIntervalMaxMs` | 250 | Upper bound for drain interval |
| `SapwoodQueueDrainIntervalDefaultMs` | 200 | Default drain interval within bounds |
| `SapwoodCancellationCheckIntervalMax` | 256 | PRD max entries between cancellation checks |
| `SapwoodCancellationCheckIntervalDefault` | 256 | Default worker check cadence |
| `SapwoodTopFilesCap` | 1000 | Largest Files view capacity |
| `SapwoodIssueSampleCap` | 5000 | Default max detailed issue rows (counts stay exact) |

## Binary size formatting

`Format-SapwoodBinarySize -ByteCount <long>` returns a display string only (no UI). Uses 1024-based units: B, KiB, MiB, GiB, TiB. Values below one KiB render as `{n} B`; larger values pick the appropriate unit with sensible precision.

## Dot-sourcing for tests

The script invokes `Invoke-SapwoodEntryPoint` only when `$MyInvocation.InvocationName -ne '.'`, so Pester and other harnesses can dot-source `Sapwood.ps1` to load constants and helpers without starting the GUI stub.

## Verification

- `tests/Constants.Tests.ps1` — Pester: unique state/category bytes, flag bits, timing defaults, KiB/MiB labels.
- `tests/test_task02_constants.py` — pytest static checks plus subprocess Pester invocation (same pattern as task 1 skeleton tests).
- `tests/AllocationFeasibility.Tests.ps1` / `tests/test_task06_allocation_feasibility.py` — M0 doc headings, ship decision, and `$script:SapwoodAllocationCapability = $false`.
- `tests/AllocationCapability.Tests.ps1` — Pester: Unavailable/Available paths, nullable accessor, partial allocation summary totals.
