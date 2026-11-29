# Scan progress bar (indeterminate)

The status-bar **`ScanProgressBar`** reflects scan lifecycle only. Directory walks have no known total, so the bar is never driven by a fake percent or by **`ProvisionalRootPercent`** (that value stays on summary labels only).

## Behavior

| Scan state | `IsIndeterminate` | `Value` |
|------------|-------------------|---------|
| **Scanning**, **Cancelling** | `true` | unchanged (not set from provisional coverage) |
| All other states (Idle, Completed, terminal partial/failed, FailedBeforeStart, …) | `false` | `0` |

When leaving an indeterminate state, set **`IsIndeterminate = $false`** before resetting **`Value`** to `0`.

## Where it is updated

**`Update-SapwoodUiScanStatePresentation`** reads **`ScanProgressBar`** by name and applies the table from **`Get-SapwoodWindowUiScanContext`**. That function runs on:

- Initial window setup (**`New-SapwoodMainWindow`**)
- Every **`Invoke-SapwoodUiTransitionScanState`**
- End of **`Update-SapwoodUiDrainSummary`** (each drain tick)

No other code should assign **`ScanProgressBar.Value`** during a scan.

## Related docs

- Control placement: **`docs/technical/main-window-xaml.md`**
- Scan states and transitions: **`docs/technical/ui-scan-state-machine.md`**
- Provisional root % on the summary row: **`docs/technical/summary-panel.md`**

## Tests

- **`tests/StateMachine.Tests.ps1`** — `Describe 'Scan progress bar indeterminate behavior'`: idle, Scanning (including after drain with **`ProvisionalRootPercent`**), Cancelling, Completed.
- **`tests/test_task24_state_machine.py`** — pytest bridge for the full Pester file (STA).
