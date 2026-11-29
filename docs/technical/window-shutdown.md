# Window close and shutdown

Closing the main window must not block the UI thread indefinitely when a scan worker is still running, including when a filesystem call is stuck.

## Closing handler

`Window.Closing` calls **`Invoke-SapwoodWindowClosing`** (shutdown section). The handler is captured with `${function:Invoke-SapwoodWindowClosing}` in **`Invoke-SapwoodRegisterMainWindowEventHandlers`** and receives the same **`TestOverride`** hashtable as the other window handlers.

When scan state is **Scanning** or **Cancelling**, **`Invoke-SapwoodUiPromptCloseWhileScanning`** shows a Yes/No message box (“A scan is still running. Cancel it and close Sapwood?”).

| Answer | Effect |
|--------|--------|
| No | Sets `CancelEventArgs.Cancel` and returns. Worker, timer, and collections stay as they are. |
| Yes | Continues into cancel, wait, and dispose. |

Idle and terminal states do not prompt.

**`TestOverride['CloseWhileScanningConfirmed']`** (`$true` / `$false`) skips the message box and sets **`CloseWhileScanningPromptRequested`**. When that key is absent and the Pester module is loaded, the prompt confirms so tests cannot hang on a message box.

## Worker stop

Confirmed close calls **`Close-SapwoodUiHostedScan`** with **`SapwoodUiWorkerCloseWaitMilliseconds`** (5000):

1. Stop the drain timer.
2. If state is Scanning, transition **`CancelRequested`** and cancel the shared token.
3. Wait up to 5 seconds on the worker handle.
4. If the handle is still running and **`BeginStopIssued`** is false, call **`PowerShell.BeginStop()`** once, then wait the same budget again.
5. **`Complete-SapwoodUiHostedScan`** runs only when the handle finished. A still-running runspace is not disposed on the UI thread.

The Cancel button does not use `BeginStop`. See `docs/technical/cancel-ux.md` and `docs/technical/ui-worker-lifecycle.md`.

## Collections

After the worker stop attempt, **`Invoke-SapwoodDisposeUiShutdownResources`** stops the drain timer again, clears compact-model lists, issue samples, and folder-tree collections, completes the result queue if it is still open, and nulls those references. **`Window.Tag.ShutdownResourcesDisposed`** is set to `$true`.

## Blocked SMB

Help/About (`SapwoodHelpAboutTextResource`, “Closing the window”) states that a filesystem call blocked on SMB or another network redirector may not return until the call finishes or the redirector times out, so shutdown can still be delayed after cancel and `BeginStop`.

## Tests

`tests/Shutdown.Tests.ps1` (STA): Help text includes the SMB / BeginStop caveat; a short `WorkerPipelineScript` worker is closed through the window handler, dispose is recorded, and the close returns within 10 seconds.

`tests/WorkerLifecycle.Tests.ps1` still covers the 5-second wait and a single `BeginStop` when the worker ignores the token.
