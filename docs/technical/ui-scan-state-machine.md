# UI scan state machine and control enablement

PRD §10 lifecycle states drive Scan/Cancel enablement, summary scan-status labels, status-bar text, and provisional root-coverage text on the UI thread. Worker runspace start/stop is `docs/technical/ui-worker-lifecycle.md`. Queue drain is separate. The runspace itself is `docs/technical/scan-worker-runspace.md`.

## Context storage

**`Initialize-SapwoodWindowUiScanContext`** runs from **`New-SapwoodMainWindow`** and stores UI state on **`Window.Tag`**:

| Field | Role |
|-------|------|
| `ScanState` | Current `[byte]` scan state (`SapwoodScanState_*`) |
| `WorkerActive` | When `$true`, Scan stays disabled until the worker terminates (PRD §9) |
| `ProvisionalRootPercent` | Optional double for live “% of root (provisional)” during Scanning |
| `StatusDetailMessage` | Validation or worker message surfaced for `FailedBeforeStart` |

Access via **`Get-SapwoodWindowUiScanContext`**.

## Pure transitions

**`Get-NextScanState -CurrentState -Event`** accepts string events (`SapwoodScanStateEvent_*` constants). Returns `IsAccepted`, `NextState`, and `Reason` on rejection.

Legal transitions match PRD §10, including:

- Idle → FailedBeforeStart (`RootValidationFailed`, `WorkerStartFailed`)
- Idle → Scanning (`ScanStarted`)
- Scanning → Cancelling (`CancelRequested`) → CancelledPartial (`WorkerCancelled`)
- Scanning → Completed / CompletedWithIssues / FailedPartial (worker terminal events)
- Terminal states with results → Idle (`ConfirmDiscardResults`)
- FailedBeforeStart → Idle (`ValidationSucceeded`) or Scanning (`ScanStarted` after retry)

Illegal transitions leave `NextState` unchanged and set `IsAccepted = $false`.

**`Test-SapwoodScanStateIsTerminalWithResults`** identifies states that require discard confirm before a new scan.

## Presentation and enablement

**`Get-SapwoodUiScanControlEnablement`** — Scan enabled only when not Scanning/Cancelling and `WorkerActive` is `$false`; Cancel enabled only in Scanning; root path and Browse disabled during Scanning/Cancelling.

**`Get-SapwoodUiScanStatePresentation`** — Summary label (`SummaryScanStateText`), status bar default text, and provisional coverage string (`SummaryProvisionalPercentText`, e.g. `42.5% of root (provisional)` or `— (provisional)`).

**`Update-SapwoodUiScanStatePresentation`** applies presentation and enablement to named controls, including **`ScanProgressBar`** indeterminate vs reset (see **`docs/technical/scan-progress-bar.md`**).

**`Invoke-SapwoodUiTransitionScanState`** runs `Get-NextScanState`, updates context (including `WorkerActive` on start/terminal events), and refreshes the window.

## Event handlers

| Action | Behavior |
|--------|----------|
| Scan | **`Invoke-SapwoodUiHandleScan`**: discard confirm when required, then validation. On a valid root, **`Start-SapwoodUiHostedScan`** (see `docs/technical/ui-worker-lifecycle.md`). Confirm, snapshot release, and test overrides: `docs/technical/new-scan-confirm.md`. |
| Cancel | **`Invoke-SapwoodUiHandleCancelScan`** — `CancelRequested` when state is Scanning, then cancel the shared token (non-blocking). Worker disposal and **CancelledPartial** via drain tick / terminal batch — see `docs/technical/cancel-ux.md` |

Validation feedback still populates **`IssuesGrid`** for `FailedBeforeStart`; status bar uses `StatusDetailMessage` when in that state.

## XAML summary fields

Summary bar includes **`SummaryScanStateText`** and **`SummaryProvisionalPercentText`** (see `docs/technical/main-window-xaml.md`).

## Tests

- **`tests/StateMachine.Tests.ps1`** — `Get-NextScanState` sequences (Idle→Scanning→Cancelling→CancelledPartial), illegal transitions, enablement/presentation helpers, UI transition smoke on `New-SapwoodMainWindow` (STA), and scan progress bar indeterminate/reset cases.
- **`tests/test_task24_state_machine.py`** — static presence checks and Pester runner.

Run Pester under **`pwsh -NoProfile -STA`** when invoking UI tests directly.
