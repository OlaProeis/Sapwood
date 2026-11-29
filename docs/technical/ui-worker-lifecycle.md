# UI-hosted scan worker lifecycle

The UI thread starts and disposes the MTA scan worker from task 17 (`Start-SapwoodScanWorker`). Queue drain onto the Dispatcher is separate. The runspace contract itself is in `docs/technical/scan-worker-runspace.md`.

## Start

**`Invoke-SapwoodUiHandleScan`** (Scan button) validates the root, then calls **`Start-SapwoodUiHostedScan`**.

On start the host:

1. Refuses the call when `Window.Tag.WorkerSession` is already set (`Started = $false`, `Blocked = $true`). Scan stays disabled while `WorkerActive` is set.
2. Allocates a new scan id (`[guid]::NewGuid().ToString()` on `Window.Tag.ScanId`).
3. Copies compact-model lists with **`Copy-SapwoodCompactModelLists`**. UI lists stay on `UiModelLists`. The worker receives a separate dictionary (`WorkerModelLists` / `Start-SapwoodScanWorker -ModelLists`) so the live UI lists are not shared across runspaces. The worker still builds its own model and publishes list references into that dictionary.
4. Creates a shared `CancellationTokenSource` and a result queue, then starts the MTA `SapwoodScanWorker` runspace.
5. Transitions `ScanStarted`. If the runspace cannot be created, the host transitions `WorkerStartFailed` (`FailedBeforeStart`) and does not keep a session.

`Start-SapwoodScanWorker -WorkerPipelineScript` replaces the production dot-source pipeline. Tests pass a hold or ignore-cancel script through `TestOverride.WorkerPipelineScript`. Production Scan does not set it.

## Cancel

**`Invoke-SapwoodUiHandleCancelScan`** transitions `CancelRequested` (Cancelling, status text `Cancelling — waiting for filesystem operation`), cancels the shared token, and returns without blocking the UI thread. It does **not** call `PowerShell.BeginStop()`. **`Invoke-SapwoodUiDrainQueueTick`** calls **`Complete-SapwoodUiHostedScan`** when the worker handle completes (or when a terminal batch arrives). **`Complete-SapwoodUiHostedScan`** `EndInvoke`s, disposes the PowerShell instance and runspace, disposes the token source, sets **`WorkerModelLists`** to `$null` (worker list copy released after the UI snapshot is synced), and applies the terminal UI event (hold scripts with no output map Cancelling to `WorkerCancelled` / `CancelledPartial`). Detail: `docs/technical/cancel-ux.md`.

## Window close

**`Window.Closing`** calls **`Invoke-SapwoodWindowClosing`**, which prompts while Scanning or Cancelling, then **`Close-SapwoodUiHostedScan`** (5-second wait, one **`BeginStop`**), then **`Invoke-SapwoodDisposeUiShutdownResources`**. Detail: `docs/technical/window-shutdown.md`.

WPF event delegates do not see script-scoped functions. **`Invoke-SapwoodRegisterMainWindowEventHandlers`** captures `${function:...}` for browse, scan, cancel, and close and invokes those references from the handlers.

## Tests

`tests/WorkerLifecycle.Tests.ps1` (STA): two hosted starts, second blocked until the first session is disposed, zero `SapwoodScanWorker` runspaces after close; window close against a script that ignores the token sets `BeginStopIssued` and leaves no worker runspace.
