# New-scan confirmation and in-memory result discard

PRD workflow 8: there is no Clear button. When a terminal scan state still holds loaded results, pressing **Scan** again must confirm before those results are dropped and a new worker may start. Persistence of results across sessions is out of scope.

## When confirmation is required

**`Test-SapwoodUiScanStateRequiresDiscardConfirm`** delegates to **`Test-SapwoodScanStateIsTerminalWithResults`**: Completed, CompletedWithIssues, CancelledPartial, and FailedPartial.

Idle, Scanning, Cancelling, and FailedBeforeStart do not prompt.

## Scan click flow

**`Invoke-SapwoodUiHandleScan`** → **`Invoke-SapwoodUiHandleScanRootValidation`**:

1. If discard confirm is required, set **`TestOverride['DiscardConfirmPromptRequested'] = $true`** (for tests), then **`Invoke-SapwoodUiPromptDiscardScanResults`** (WPF **Yes/No** MessageBox, or test override).
2. **No** → return `$null`; scan state and in-memory snapshots are unchanged.
3. **Yes** → **`Invoke-SapwoodUiTransitionScanState`** with **`ConfirmDiscardResults`** (terminal → Idle), then normal **`Invoke-SapwoodValidateScanRoot`** and feedback.

**`Invoke-SapwoodUiHandleScan`** only calls **`Start-SapwoodUiHostedScan`** when validation returns a valid root.

## Releasing snapshots on confirm

**`Invoke-SapwoodUiTransitionScanState`** on **`ConfirmDiscardResults`** calls **`Clear-SapwoodUiInMemoryScanResults`**, which nulls model/snapshot references and resets visible UI:

| Context / UI | Cleared |
|--------------|---------|
| `UiModelLists`, `WorkerModelLists`, `LastHeapSnapshot`, `ScanId`, grid signature keys | `$null` |
| Issue samples, counts, truncation flags | Empty / zero |
| Folder tree dictionaries and **FolderTree** items | Cleared |
| **FilesGrid**, **IssuesGrid**, **FolderDetailsGrid** | Empty `ItemsSource` |
| Summary strip (logical, counts, elapsed, current directory, issues) | Default placeholders |

Terminal → **Idle** happens only after this discard step. A new scan then rebuilds lists via **`Start-SapwoodUiHostedScan`** (see `docs/technical/ui-worker-lifecycle.md`).

## Test overrides

| Key | Purpose |
|-----|---------|
| `DiscardScanResultsConfirmed` | `$true` / `$false` bypasses MessageBox in **`Invoke-SapwoodUiPromptDiscardScanResults`**. |
| `DiscardConfirmPromptRequested` | Set to `$true` on the same **`TestOverride`** hashtable when the confirm path runs (including mocked answers). |
| `ValidateScanRoot` | Nested override for **`Invoke-SapwoodValidateScanRoot`** (e.g. mock **`DirectoryInfo`**) after discard. |

## Related docs

- State transitions and enablement: `docs/technical/ui-scan-state-machine.md`
- Path validation after discard: `docs/technical/ui-path-input.md`

## Tests

- **`tests/NewScanConfirm.Tests.ps1`** — Cancel retains data and sets confirm flag; OK clears snapshot references and moves to Idle.
- **`tests/test_task33_new_scan_confirm.py`** — Contract checks and Pester runner.

Run Pester under **`pwsh -NoProfile -STA`**.
