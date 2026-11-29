# Diagnostics text dump (Help/About)

Operator-requested plain-text diagnostics saved through an explicit button. Nothing is written automatically to shared locations (no telemetry). Path-level scan output remains **Export CSV** only.

## UI

| Element | Role |
|---------|------|
| `SaveDiagnosticsDumpButton` | On **Help/About**, below `HelpAboutTextBlock`; opens save dialog |

Registered in **`Invoke-SapwoodRegisterMainWindowEventHandlers`** → **`Invoke-SapwoodUiHandleSaveDiagnosticsDump`**.

## Save flow

1. **`Invoke-SapwoodDiagnosticsSaveFileDialog`** — `Microsoft.Win32.SaveFileDialog` (`*.txt`, default `SapwoodDiagnostics.txt`, `OverwritePrompt = $false`).
2. If the file exists, MessageBox Yes/No (same pattern as CSV overwrite).
3. **`Write-SapwoodDiagnosticsDumpToPath`** — UTF-8 **without** BOM via **`New-SapwoodDiagnosticsDumpText`**.

## Dump contents

Sections are plain lines (CRLF from `[Environment]::NewLine`):

| Section | Source |
|---------|--------|
| Header | Local timestamp |
| Environment / preflight | **`Get-SapwoodEnvironmentPreflightDiagnosticsLines`** — PS version, language mode, STA, WPF assembly probe, preflight met flag, long-path hint, release-tested constants |
| Allocation capability | **`Get-AllocationCapability`** status and `IsAvailable` |
| UI scan runtime | Scan state label (**`Format-SapwoodScanStateExportLabel`**), worker active, scan ID when set, **scan identity** when **`Window.Tag.ScanIdentity`** is set, UI issue sample/total counts — **no paths** |
| Scan results snapshot | **`Get-SapwoodDiagnosticsScanResultsLines`** — worker **Scan started/finished (UTC)**, **files/s**, **extension rollup truncated**, root **last activity**, **Root subtree age bucket totals** (five labels), **tree child cap** hit count via **`Get-SapwoodTreeChildCapHitFolderCount`**, **Find** / **Top Folders** cap flags — **no path reconstruction** |
| Scan result queue | **`Get-SapwoodScanResultQueueDiagnosticsLines`** — bounded capacity, collection count, reserved entry/byte totals, limits (or “not active”) |
| Memory | **`Get-SapwoodMemoryDiagnosticsLines`** — process working set/private bytes, script `MaxWorkingSetMiB` / `MaxFileRecords`, active worker guard when present |

Explicit note in the dump: scanned paths are omitted; use Export CSV for path-level output. Root path textbox, progress paths, and issue sample paths are never included.

Runtime snapshot for UI fields: **`Get-SapwoodUiRuntimeDiagnosticsSnapshot`** (optional **`RuntimeOverride`** for tests without a window).

## Test overrides

**`Invoke-SapwoodUiHandleSaveDiagnosticsDump -TestOverride`**:

| Key | Purpose |
|-----|---------|
| `DiagnosticsDumpPath` / `SaveFileDialogResultPath` | Skip dialog; write to this path |
| `DiagnosticsOverwriteConfirmed` | Mock overwrite Yes/No |

**`Write-SapwoodDiagnosticsDumpToPath`** / **`Get-SapwoodDiagnosticsScanResultsLines`** accept **`RuntimeOverride`** keys aligned with **`Get-SapwoodUiRuntimeDiagnosticsSnapshot`**, plus **`UiModelLists`**, **`UiExtensionRollupTruncated`**, **`FindHasRun`**, **`FindIsCapped`**, **`TopFoldersScope`**, **`TopFoldersOpenFolderIndex`**, and **`TopFoldersIsCapped`** for tests without a full scan.

## Related docs

- Help/About policy text: `docs/technical/help-about.md`
- Preflight fields mirrored in dump: `docs/technical/preflight.md`
- Queue stats semantics: `docs/technical/scan-result-queue.md`
- Memory guard limits: `docs/technical/memory-guard.md`
- Path export: `docs/technical/csv-export-integration.md`

## Tests

- **`tests/DiagnosticsDump.Tests.ps1`** — temp file dump; scan identity and root age bucket lines; PS version and capability lines; enumeration fixture paths absent when idle.
- **`tests/test_task39_diagnostics_dump.py`** — script contract + Pester runner.
- **`tests/test_phase2_50_help_diagnostics.py`** — diagnostics helpers present; **`New-SapwoodDiagnosticsDumpText`** / **`Get-SapwoodDiagnosticsScanResultsLines`** must not call **`Get-FolderPath`** or **`Get-FilePath`**; Pester runner.
