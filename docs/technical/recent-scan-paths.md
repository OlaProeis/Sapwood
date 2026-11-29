# Recent scan root paths (in-process MRU)

The toolbar **Recent** dropdown (`RecentPathsComboBox`) remembers scan roots for the current process only. It sits beside **Browse**; **`RootPathTextBox`** stays a plain `TextBox`. Path input and validation are in **`docs/technical/ui-path-input.md`**; scan state and **`Window.Tag`** context are in **`docs/technical/ui-scan-state-machine.md`**.

## Storage

| Field | Location | Notes |
|-------|----------|--------|
| `RecentScanRootPaths` | `Window.Tag` (UI scan context) | `List[string]`, initialized in **`Initialize-SapwoodWindowUiScanContext`** |
| Cap | `$script:SapwoodRecentScanRootPathCap` | Default **10** |

No registry, profile file, or temp-path persistence. The list is discarded when the process exits.

## Insert policy

A path is added only when the UI scan state machine **accepts** **`ScanStarted`** (successful transition into **Scanning**). **`Invoke-SapwoodUiTransitionScanState`** calls **`Add-SapwoodRecentScanRootPath`** with **`ActiveScanRootPath`** (set in **`Start-SapwoodUiHostedScan`** before the transition).

Validation failures, **`FailedBeforeStart`**, and rejected **`ScanStarted`** transitions (for example from a terminal state without discard) do **not** add entries.

**`Add-SapwoodRecentScanRootPath`** dedupes with **`StringComparer.OrdinalIgnoreCase`**, removes any prior match, inserts at index 0 (newest first), then trims to the cap. It refreshes the combo via **`Update-SapwoodRecentPathsComboBox`**.

## UI behavior

| Control | Handler | Behavior |
|---------|---------|----------|
| `RecentPathsComboBox` | `Invoke-SapwoodUiHandleRecentScanRootSelection` on **SelectionChanged** | Sets **`RootPathTextBox.Text`** to the selected string; does **not** start a scan |

Enablement follows **`Get-SapwoodUiScanControlEnablement.RecentPathsComboBoxEnabled`** (same as Browse: disabled while **Scanning** / **Cancelling**). The combo is also disabled when the list is empty.

**`Update-SapwoodRecentPathsComboBox`** assigns **`ItemsSource = $list.ToArray()`** (not a nested single-element array), clears selection, and applies enablement.

## Tests

- **`tests/RecentPaths.Tests.ps1`** — STA Pester: two hosted scans after discard-to-idle yield two MRU entries (newest first); selection fills the text box without a worker; validation failure does not add; dedupe; shallow temp/profile file snapshot shows no Sapwood recent-list files.
- **`tests/test_phase2_21_recent_paths.py`** — static XAML/hook checks and Pester runner.

For a second scan in tests, close the worker and transition terminal → **Idle** with **`ConfirmDiscardResults`** so **`ScanStarted`** from **Idle** is accepted (see **`docs/technical/new-scan-confirm.md`**).
