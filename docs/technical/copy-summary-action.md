# Copy summary action

Status-bar **Copy summary** copies a plain-text **ticket block** to the clipboard: one labeled fact per line, no CSV quoting. Only the **Root** line may contain a filesystem path; issue sample paths and grid paths are omitted.

## UI

| Control | Name | Enablement |
|---------|------|------------|
| Status bar | `CopySummaryButton` | Same as **Export CSV** — **`Test-SapwoodUiCopySummaryAvailable`** delegates to **`Test-SapwoodUiCsvExportAvailable`** (requires **`UiModelLists`** and a non-Idle / non-FailedBeforeStart scan state). Unlike **Copy list**, Help/About does **not** disable Copy summary. |

Registered in **`Invoke-SapwoodRegisterMainWindowEventHandlers`**. **`Update-SapwoodCopySummaryButton`** runs on window init and with **`Update-SapwoodUiScanStatePresentation`**.

**`Invoke-SapwoodUiHandleCopySummary`** builds text via **`Build-SapwoodCopySummaryText`**, then **`Set-SapwoodClipboardText`**. Optional **`TestOverride.SetClipboardText`** runs after the clipboard set (same pattern as Copy list / Copy Path).

## Ticket builder

**`Build-SapwoodCopySummaryText -Window`** reads **`Get-SapwoodWindowUiScanContext`**, root logical/file counts from **`UiModelLists`**, issue totals from **`UiIssueCategoryCounts`** / **`UiIssueTotalCount`**, worker clocks from **`ScanStartedUtcTicks`** / **`ScanFinishedUtcTicks`**, and allocation from **`Get-AllocationCapability`**.

| Line prefix | Source |
|-------------|--------|
| `Sapwood summary` | Fixed title |
| `Root:` | **`ActiveScanRootPath`**, else reconstructed root from compact model |
| `State:` | **`Format-SapwoodScanStateExportLabel`** plus **`(partial: yes\|no)`** from **`Test-SapwoodScanStateIndicatesPartialResults`** |
| `Scanned as:` | Raw **`ScanIdentity`** (not the summary “Scanning as …” formatter) |
| `Started:` / `Finished:` | **`Format-SapwoodCopySummaryTimestampFromUtcTicks`** (`yyyy-MM-dd HH:mm:ss zzz`); finished suffix **`(duration, rate files/s)`** when finish ticks exist; **`— (provisional)`** when scanning without finish |
| `Logical total:` | **`Format-SapwoodSummaryTotalLogicalText`** plus **`(N0 bytes)`** |
| `Folders / files:` | Folder count = **`FolderNames.Count - 1`**, files = root **`FolderSubtreeFileCounts[0]`** |
| `Older than 1y:` / `Last activity:` | **`Get-SapwoodCopySummaryOlderThanOneYearLine`**, **`Get-SapwoodCopySummaryLastActivityLine`** |
| `Issues:` | **`Get-SapwoodCopySummaryIssuesLine`** — breakdown **`Total (Category count, …)`** without colons between category and count |
| `Allocated size:` | **`Unavailable on this edition`** when capability unavailable; known root own-file total when Available |

Provisional scan states append **` (provisional)`** on applicable totals/rates/timestamps per the same helpers used in the summary strip.

## Helpers

| Function | Role |
|----------|------|
| **`Format-SapwoodCopySummaryElapsedDurationText`** | Human duration for finished suffix (`7m 29s`) |
| **`Format-SapwoodCopySummaryFilesPerSecondRateText`** | Rate with **`N0`** formatting and provisional suffix while scanning |
| **`Get-SapwoodCopySummaryIssueBreakdownText`** | Issue total + category counts for ticket **`Issues:`** line |

**`Get-SapwoodCopySummaryScanIdentityLine`** remains the summary-style **`Scanning as …`** helper for other surfaces; the full ticket uses **`Scanned as:`** with the raw identity string.

## Tests

- **`tests/CopySummary.Tests.ps1`** — required labels, issue breakdown format, no UNC/drive paths except **`Root:`**, button enablement, clipboard handler
- **`tests/test_task23_copy_summary.py`** — script contract + Pester runner

Related: **`docs/technical/copy-list-action.md`**, **`docs/technical/csv-export-integration.md`**, **`docs/technical/age-display-ui.md`**, **`docs/technical/scan-identity.md`**, **`docs/technical/summary-panel.md`**.
