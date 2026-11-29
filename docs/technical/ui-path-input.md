# UI path input and pre-scan validation

Browse and Scan toolbar actions wire the main window to scan-root selection and **`Invoke-SapwoodValidateScanRoot`** (see `docs/technical/path-validation.md`). Scan state transitions and control enablement are in **`docs/technical/ui-scan-state-machine.md`**. Starting the scan worker remains task 25+.

## Registration

`New-SapwoodMainWindow` parses XAML, then calls **`Invoke-SapwoodRegisterMainWindowEventHandlers`**. Optional **`TestOverride`** on window construction is forwarded to browse/validation handlers for Pester mocks.

| Control | Handler entry | Behavior |
|---------|---------------|----------|
| `BrowseButton` | `Invoke-SapwoodUiHandleBrowseForScanRoot` | Shows folder picker; sets `RootPathTextBox.Text` when a folder is chosen |
| `ScanButton` | `Invoke-SapwoodUiHandleScanRootValidation` | Validates text box path; updates status/issues UI; does not start a worker |

## Folder picker

**`Invoke-SapwoodShowOpenFolderDialog`** uses .NET 8 **`Microsoft.Win32.OpenFolderDialog`** (`FolderName`, single selection). UNC roots are expected via manual entry in `RootPathTextBox`; the picker is for local folders only.

### Test override

```powershell
@{
    OpenFolderDialogResult = @{
        Accepted   = $true
        FolderPath = 'C:\path\to\fixture'
    }
}
```

Pass via `-TestOverride` on browse helpers or `New-SapwoodMainWindow`. `Accepted = $false` or `$null` result simulates cancel.

## Validation feedback

**`Invoke-SapwoodUiHandleScanRootValidation`** calls **`Invoke-SapwoodValidateScanRoot`** with the supplied root string (and optional **`TestOverride.ValidateScanRoot`** for validation injection).

**`Set-SapwoodUiScanRootValidationFeedback`** applies the result and drives UI scan state via **`Invoke-SapwoodUiTransitionScanState`** (`RootValidationFailed` / `ValidationSucceeded`):

| Outcome | `StatusTextBlock` | `IssuesGrid` |
|---------|-------------------|--------------|
| Valid | `Ready` (via state presentation) | Cleared (`ItemsSource = @()`) |
| Invalid (`FailedBeforeStart`) | Validation `Message` | One row when `IssueCategory` is set (Path, Category display name, Message) |

Category labels come from **`Get-SapwoodIssueCategoryDisplayName`**. Failures without an issue category show only in the status bar.

## Helpers

**`Get-SapwoodMainWindowNamedElement`** resolves required named controls via `Window.FindName` and throws if missing (parse/layout regressions).

## Tests

- **`tests/UiPathInput.Tests.ps1`** — dot-source, preflight with `SkipStaCheck`; run under **`pwsh -NoProfile -STA`**. Covers valid fixture path → Ready, missing path → status message + `FailedBeforeStart`, mocked dialog → root text.
- GUI smoke (`SAPWOOD_UI_SMOKE=1`) still closes on Loaded; handlers are registered but not exercised.
