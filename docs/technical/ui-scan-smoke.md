# UI scan-drain-complete smoke

`SAPWOOD_AUTO_SCAN` runs one GUI scan without a manual click. It is separate from `SAPWOOD_UI_SMOKE` (immediate close) and from `SAPWOOD_TEST` / `-Headless` (no window). See `docs/technical/ui-shell-boot.md`.

## Hook

`Invoke-SapwoodGuiEntryPoint` reads `SAPWOOD_AUTO_SCAN` when it is non-empty. On **Loaded**, `Invoke-SapwoodAutoScanSmokeWatch` sets `RootPathTextBox` and calls `Invoke-SapwoodUiHandleScan`.

A 200 ms `DispatcherTimer` calls `Update-SapwoodAutoScanSmokeWatch` until the scan state is terminal with results or `FailedBeforeStart`, or until 90 seconds. It then writes one stdout line and closes the window:

```text
SAPWOOD_AUTO_SCAN_RESULT ScanState=<label> LogicalBytes=<n> TreeRootCount=<n> SummaryLogical=<text>
```

`ScanState` is `Format-SapwoodScanStateExportLabel`. `LogicalBytes` is root `FolderSubtreeLogicalBytes`. `TreeRootCount` is `FolderTree.Items.Count`. `SummaryLogical` is `SummaryTotalLogicalText`.

## Message loop

PowerShell’s method binder does not see the static `[System.Windows.Application]::Run(Window)` overload. The GUI path creates an `Application` and calls the instance `Run($window)`.

## Drain before complete

`Invoke-SapwoodUiDrainQueueTick` records `WorkerSession.Handle.IsCompleted` but still dequeues. `Complete-SapwoodUiHostedScan` runs when that handle is completed and both the queue and `DrainStash` are empty, or when a `Terminal` batch is applied. Summary and folder-tree updates on that tick still run. See `docs/technical/ui-queue-drain.md`.

## Test

`tests/M2.UiSmoke.Tests.ps1` ensures `tests/fixtures/standard-tree/tree` exists, starts `pwsh -NoProfile -STA -File Sapwood.ps1` with `SAPWOOD_AUTO_SCAN` set to that tree (and without `SAPWOOD_UI_SMOKE` or `SAPWOOD_TEST`), and asserts exit code 0, `ScanState=Completed`, `LogicalBytes` greater than 0, `TreeRootCount` greater than 0, and a non-zero summary label.
