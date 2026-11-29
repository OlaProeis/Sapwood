# Cancel UX and Cancelling summary state

PRD §9 cooperative cancellation: the UI acknowledges cancel promptly; the worker stops when its token is observed (including after a blocked filesystem call). Normal cancel does **not** use `PowerShell.BeginStop()` (window close is `docs/technical/ui-worker-lifecycle.md`).

State transitions for Cancelling and CancelledPartial are in `docs/technical/ui-scan-state-machine.md`. Worker start and runspace disposal are in `docs/technical/ui-worker-lifecycle.md`. Terminal batches and queue drain are in `docs/technical/ui-queue-drain.md`.

## Cancel button (`Invoke-SapwoodUiHandleCancelScan`)

When `ScanState` is **Scanning**:

1. **`Invoke-SapwoodUiTransitionScanState`** with `CancelRequested` → **Cancelling**.
2. **`CancellationSource.Cancel()`** on the shared token passed into `Start-SapwoodScanWorker`.

The handler returns immediately on the UI thread. It does **not** wait on the worker handle or call **`Complete-SapwoodUiHostedScan`**.

## Cancelling presentation

**`Get-SapwoodUiScanStatePresentation`** for **Cancelling**:

- Summary: `Cancelling (partial results retained)` on **`SummaryScanStateText`**
- Status bar: `Cancelling — waiting for filesystem operation` on **`StatusTextBlock`**
- Provisional root coverage: `— (provisional)` (totals stay provisional via **`Test-SapwoodUiTotalsAreProvisional`**)

**`Get-SapwoodUiScanControlEnablement`**: Scan and Cancel disabled; root path and Browse disabled until the worker ends (`WorkerActive` remains `$true` until **`WorkerCancelled`**).

The **DispatcherTimer** from **`Start-SapwoodUiQueueDrainTimer`** keeps running during Cancelling so the UI can still drain batches and poll worker completion.

## Worker completion after cancel

**`Invoke-SapwoodUiDrainQueueTick`** (each timer tick):

- If **`WorkerSession.Handle.IsCompleted`** and the result queue plus **`DrainStash`** are empty, calls **`Complete-SapwoodUiHostedScan`**, which `EndInvoke`s, disposes runspace/PowerShell/CTS, stops the drain timer, and transitions **`WorkerCancelled`** → **CancelledPartial** when the UI was still in Cancelling (including mock workers with no terminal queue output). Queued batches are drained first.
- Otherwise continues draining progress batches while state stays **Cancelling**.

Production workers still send a terminal batch; completion may be driven by either the terminal batch or handle completion, whichever the tick observes first.

## Tests

- **`tests/CancelUx.Tests.ps1`** — blocking mock worker after token cancel; **`Invoke-SapwoodUiHandleCancelScan`**; assert **Cancelling** and status text before worker exit; one **`Invoke-SapwoodUiDrainQueueTick`** while worker still running.
- **`tests/test_task32_cancel_ux.py`** — contract checks (no `WaitOne` / `BeginStop` in cancel handler; `Handle.IsCompleted` in drain tick) and Pester runner.

Run Pester under **`pwsh -NoProfile -STA`**.
