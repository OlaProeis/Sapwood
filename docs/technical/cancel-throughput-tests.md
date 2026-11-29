# Cancellation throughput tests (flat directory)

Pester suite **`tests/CancelThroughput.Tests.ps1`** verifies that cooperative per-entry cancellation stops a headless scan promptly when one directory contains thousands of sibling files (PRD: cancel must not wait for directory boundaries).

## Fixture generator

**`tests/fixtures/Generate-FlatDir.ps1`** creates a scratch package:

- All files live directly under `tree/` (single directory).
- Default **`FileCount`**: **5000** (CI).
- Manual scale: **`-FileCount 200000`** on reference hardware (see task manual verification).
- Byte sizes use the same deterministic formula as other fixtures (`Common-FixtureHelpers.ps1`).
- Writes **`expected-logical.json`** with `logicalVerificationRoot: "."`.

Example:

```powershell
$info = & tests/fixtures/Generate-FlatDir.ps1 -OutputDirectory $scratch -FileCount 5000
# $info.TreeRoot, $info.ManifestPath
```

## What the test does

1. Generate 5000 files in a temp directory under `tests/fixtures/`.
2. Run a **warm-up** synchronous headless scan, then a timed full scan for the comparison file count.
3. Start the cancel test headless scan in an **MTA runspace** (same API as production headless, not the WPF worker), passing an **`-OnEntryProcessed`** callback.
4. Hand-shake the cancel deterministically: at a fixed trigger entry (mid-directory) the worker's callback sets a `ManualResetEventSlim` (`ReachedTrigger`) and waits on a second one (`CancelIssued`, 5 s cap). The test thread waits for `ReachedTrigger`, calls `CancellationTokenSource.Cancel()`, then sets `CancelIssued`.
5. Assert total wall time from async start through worker exit is **< 5s**.
6. Assert **`CancelledPartial`**, cancellation token observed, `EntriesProcessed` within one `SapwoodCancellationCheckIntervalDefault` (256) of the trigger, partial file count &lt; full count, and root/subtree/own-file logical totals stay consistent (same invariants as **`tests/TraversalIntegration.Tests.ps1`**).

The handshake replaced a timed cancel (percentage of a probe run with a 200 ms minimum lead) because the scan now finishes 5000 files in well under 200 ms, so a timer could no longer guarantee cancel landed mid-scan. `tests/SliceRequeueAcceptance.Tests.ps1` uses the same handshake for its cancel-mid-directory case.

## Running

```powershell
Invoke-Pester -Path tests/CancelThroughput.Tests.ps1 -Output Detailed
```

## Pytest driver

**`tests/test_task42_cancel_throughput.py`** runs the Pester file when PowerShell 7.4+ (`pwsh`) is available.

## Related docs

- Traversal cancellation and check interval: `docs/technical/scan-traversal.md`
- Headless API: `docs/technical/headless-scan.md`
- Fixture helpers and manifests: `docs/technical/test-fixtures.md`
