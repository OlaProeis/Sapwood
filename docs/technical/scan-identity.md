# Scan identity (process Windows account)

When a UI-hosted scan enters **Scanning**, the main thread records the process identity from **`[System.Security.Principal.WindowsIdentity]::GetCurrent().Name`** on **`Window.Tag.ScanIdentity`**. This is informational only: Sapwood does not elevate, impersonate, or prompt for credentials. **Headless** scans do not capture identity; JSON summaries omit **`scanIdentity`**.

## Capture and summary

| Function | Role |
|----------|------|
| **`Get-SapwoodProcessScanIdentityName`** | Safe read of **`GetCurrent().Name`** (empty on failure) |
| **`Invoke-SapwoodUiCaptureScanIdentityForScanStart`** | Sets context identity and **`SummaryScanIdentityText`** |
| **`Format-SapwoodSummaryScanIdentityText`** | `Scanning as DOMAIN\user` or em dash when empty |

Called from **`Start-SapwoodUiHostedScan`** immediately before the **`ScanStarted`** state transition. Cleared in **`Clear-SapwoodUiInMemoryScanResults`** with other scan-scoped fields.

Identity is **not** refreshed on every drain tick (static for the scan); only the summary **`TextBlock`** is updated at capture.

## Propagation

| Surface | Mechanism |
|---------|-----------|
| Summary row 2 | **`SummaryScanIdentityText`** via capture (and **`Get-SapwoodSummaryPanelModel.ScanIdentity`**) |
| Help/About | **`Get-SapwoodHelpAboutText -Window`** appends **Runtime (this session)** / **Scan identity:** when set; **`Update-SapwoodHelpAboutPresentation`** runs on window load and when the Help tab is selected (not on every scan start, to avoid repeat full-text rebuilds during scans) |
| Diagnostics | **`Get-SapwoodUiRuntimeDiagnosticsSnapshot.ScanIdentity`** → **`Scan identity:`** line in **`New-SapwoodDiagnosticsDumpText`** |
| CSV preamble | **`Add-SapwoodCsvExportScanSessionFieldsFromWindow`** (from main window or compare owner) → **`Get-SapwoodCsvExportMetadataFromSnapshot`** → **`# ScanIdentity:`**, **`# ScanStartedUtc:`**, **`# ScanFinishedUtc:`** when present |
| Copy summary ticket | **`Build-SapwoodCopySummaryText`** uses raw **`Scanned as:`** + **`ScanIdentity`**; **`Get-SapwoodCopySummaryScanIdentityLine`** is the summary-style **`Scanning as …`** helper — see **`docs/technical/copy-summary-action.md`** and age lines in **`docs/technical/age-display-ui.md`** |
| Snapshot header (planned) | **`Get-SapwoodSnapshotHeaderScanIdentityValue -Window`** (empty when no window / headless) |

## Tests

- **`tests/ScanIdentity.Tests.ps1`** — capture at **`Start-SapwoodUiHostedScan`**, Help/diagnostics/copy/snapshot helpers, CSV comment lines, headless JSON omits identity
- **`tests/test_phase2_20_scan_identity.py`** — static script contracts and Pester bridge

Related: **`docs/technical/summary-panel.md`**, **`docs/technical/help-about.md`**, **`docs/technical/diagnostics-dump.md`**, **`docs/technical/csv-export-integration.md`**.
