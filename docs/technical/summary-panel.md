# Scan summary panel (drain tick bindings)

The top summary strip gives operator situational awareness during a scan. It uses a **two-row `Grid`** (readable at the main window **960px** minimum width) instead of a wrapping panel. Most fields are plain `TextBlock` controls updated from **`Update-SapwoodUiDrainSummary`**, which **`Invoke-SapwoodUiDrainQueueTick`** calls after applying batch deltas. Scan state text and hidden provisional-percent data come from **`Update-SapwoodUiScanStatePresentation`** at the end of each drain summary refresh. See also `docs/technical/ui-queue-drain.md` and `docs/technical/ui-scan-state-machine.md`.

## Layout

| Row | Content |
|-----|---------|
| **1** | **Logical hero** (`SummaryTotalLogicalText`, larger font), scan state (`SummaryScanStateText`), elapsed (`SummaryElapsedText`), **files/s** (`SummaryFilesPerSecondText`, worker clock rate — see below) |
| **2** | Folder and file counts, **Allocated** capability line (`SummaryTotalAllocatedText`), **Issues** button (`SummaryIssuesButton` / `SummaryIssuesText`), **Older than 1y** (`SummaryOlderThanOneYearText`), **Identity** (`SummaryScanIdentityText`), **Current** directory, **Root** path |

The **Root coverage** label is not shown in the UI. **`SummaryProvisionalPercentText`** remains in XAML with **`Visibility="Collapsed"`** so provisional percent strings still update for tests and **`Get-SapwoodSummaryPanelModel.RootCoverage`**.

**`SummaryIssuesButton`** calls **`Invoke-SapwoodUiSelectIssuesTab`**, which selects the Issues tab and refreshes the issues grid. Issue count text on the button matches the former summary strip (`Get-SapwoodIssueCategoryCountsSummaryText` via **`Update-SapwoodUiIssueSummaryFromCounts`**).

**`SummaryScanRootText`** and **`SummaryCurrentDirectoryText`** use **`TextTrimming="CharacterEllipsis"`** and set **`ToolTip`** to the full path when updated.

## Controls

| Name | Label in UI | Source |
|------|-------------|--------|
| `SummaryTotalLogicalText` | (hero, no separate label) | Latest batch `Counts.RootSubtreeLogicalBytes` via `Format-SapwoodSummaryTotalLogicalText` |
| `SummaryScanStateText` | (inline on row 1) | `Get-SapwoodUiScanStatePresentation` |
| `SummaryElapsedText` | Elapsed | `ScanStartedUtcTicks` → `hh:mm:ss`; end instant is `ScanFinishedUtcTicks` when set, else `UtcNow` |
| `SummaryFilesPerSecondText` | files/s | `Format-SapwoodSummaryFilesPerSecondText` from retained `FileCount` and elapsed span |
| `SummaryFolderCountText` | Folders | `Counts.FolderCount - 1` (descendant folders) |
| `SummaryFileCountText` | Files | `Counts.FileCount` |
| `SummaryTotalAllocatedText` | Allocated | `Get-AllocationCapability` or batch `KnownAllocatedBytesTotal` / partial suffix |
| `SummaryIssuesText` | (on Issues button) | `Update-SapwoodUiIssueSummaryFromCounts` |
| `SummaryOlderThanOneYearText` | Older than 1y | Root buckets 2+3 via `Format-SapwoodSummaryOlderThanOneYearText` when `UiModelLists` present; `—` on reset. See `docs/technical/age-display-ui.md`. |
| `SummaryScanIdentityText` | Identity | `Scanning as DOMAIN\user` from **`Window.Tag.ScanIdentity`** at scan start (see `docs/technical/scan-identity.md`) |
| `SummaryCurrentDirectoryText` | Current | Latest batch `ProgressPath` |
| `SummaryScanRootText` | Root | `Window.Tag.ActiveScanRootPath` (set in `Start-SapwoodUiHostedScan`) |
| `SummaryProvisionalPercentText` | (hidden) | `ProvisionalRootPercent` on context while scanning |

## Logical total labels

**`Format-SapwoodSummaryTotalLogicalText`** formats root subtree logical bytes and appends:

- **`(provisional)`** while state is Scanning or Cancelling (`Test-SapwoodUiTotalsAreProvisional`).
- **`(partial)`** for terminal partial states CancelledPartial and FailedPartial (`Test-SapwoodScanStateIsTerminalPartialSummary`).

If the state becomes terminal partial without new `Counts` on that tick, existing logical text is upgraded from `(provisional)` to `(partial)`.

## Elapsed and files/s (worker clock)

Timing uses the same worker ticks as `docs/technical/scan-utc-clocks.md`. The UI stores **`ScanStartedUtcTicks`** from the first batch `Counts` that carries it (not from the Scan click). **`ScanFinishedUtcTicks`** comes from the terminal batch; when present, both elapsed and rate use that instant as the end time so values **freeze** after completion even on later drain ticks.

**`Update-SapwoodUiDrainSummary`** computes a `[timespan]` from start/end ticks, formats **`SummaryElapsedText`** as `hh:mm:ss`, and sets **`SummaryFilesPerSecondText`** via **`Format-SapwoodSummaryFilesPerSecondText`**:

- **Rate** = retained **`FileCount`** (from the latest batch `Counts`, or the displayed file count text when counts are absent) divided by **`Elapsed.TotalSeconds`**, rounded to the nearest integer and shown with thousands grouping (`{0:N0}`).
- Shows **`—`** until elapsed time is at least **one second** (not a zero rate).
- Appends **`(provisional)`** while Scanning or Cancelling, matching logical totals (`Test-SapwoodUiTotalsAreProvisional`).

The XAML label is **`files/s:`** (files retained, not directory entries skipped).

## Provisional root percent (hidden control)

While scanning or cancelling, an optional **`ProvisionalRootPercent`** key on the batch `Counts` hashtable updates `Window.Tag.ProvisionalRootPercent`. **`Update-SapwoodUiScanStatePresentation`** still writes `{value:F1}% of root (provisional)` or `— (provisional)` to the collapsed **`SummaryProvisionalPercentText`** for tests and future UI that may surface it elsewhere.

## Tests

| Artifact | Role |
|----------|------|
| `Get-SapwoodSummaryPanelModel` | STA-friendly snapshot of summary `TextBlock` texts (including `FilesPerSecond`, `ScanIdentity`, and hidden `RootCoverage`) |
| `tests/SummaryPanel.Tests.ps1` | Fake batch sequences: logical totals, state, root, coverage, current directory, partial terminal, issue/skipped summary |
| `tests/FilesPerSecondRate.Tests.ps1` | Em dash before 1s elapsed; frozen elapsed/rate after terminal; provisional rate while scanning |
| `tests/test_phase2_19_files_per_second.py` | Static drain/format checks and pytest bridge to Pester |
| `tests/test_task49_summary_panel.py` | Static contract checks and pytest bridge to Pester |
| `tests/ScanIdentity.Tests.ps1` | Process identity capture, summary label, export/diagnostics wiring |
| `tests/test_phase2_20_scan_identity.py` | Static capture contracts and pytest bridge to Pester |
