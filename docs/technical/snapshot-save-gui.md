# Save snapshot (Help/About)

GUI path to write a **folder-totals baseline** `.fsnap` file from the in-memory UI scan snapshot. Compare workflows and headless `-SnapshotPath` are separate; see `docs/technical/snapshot-file.md` for on-disk format and `Read-SapwoodSnapshotFile`, and `docs/technical/headless-snapshot-path.md` for the CLI switch.

## UI

| Element | Role |
|---------|------|
| `SaveSnapshotButton` | On **Help/About**, left of **Save diagnostics text…** |

Enablement matches **Export CSV** (`Test-SapwoodUiCsvExportAvailable` via **`Update-SapwoodSaveSnapshotButton`**). Idle and FailedBeforeStart disable the button.

Registered in **`Invoke-SapwoodRegisterMainWindowEventHandlers`** → **`Invoke-SapwoodUiHandleSaveSnapshot`**.

## Save flow

1. **`New-SapwoodSnapshotSaveUiCapture`** (UI thread at click) — clones **`UiModelLists`** with **`Copy-SapwoodCompactModelLists`**; copies **`UiExtensionRollupBytes`**, **`UiExtensionRollupCounts`**, and **`UiExtensionRollupTruncated`** into new dictionaries (not a live reference to worker state). Reads scan id, identity, UTC clock ticks, and root path from **`Get-SapwoodWindowUiScanContext`**. Sets **`IsPartialResults`** when the scan state indicates partial results or when state is Scanning/Cancelling.
2. **`Invoke-SapwoodSnapshotSaveFileDialog`** — `Microsoft.Win32.SaveFileDialog` (`*.fsnap`, default name from **`Get-SapwoodSuggestedSnapshotFileName`**, `OverwritePrompt = $false`).
3. If the file exists, **`Invoke-SapwoodUiPromptCsvOverwrite`** (same Yes/No MessageBox as CSV export).
4. **`Write-SapwoodSnapshotFile`** — `-Model` is the captured list dictionary; `-ExtensionRollup` uses the copied bytes/counts/truncated flag; `-Metadata` includes identity, scan clocks, **`PartialResults`**, allocation status, and **`ExtensionTruncated`**.

## Test overrides

**`Invoke-SapwoodUiHandleSaveSnapshot -TestOverride`**:

| Key | Purpose |
|-----|---------|
| `SnapshotSavePath` / `SaveFileDialogResultPath` | Skip dialog; write to this path |
| `SnapshotCapture` | Replace the UI capture hashtable (Pester fixtures) |
| `CsvOverwriteConfirmed` | Mock overwrite Yes/No (shared with CSV export) |

## Tests

- `tests/SnapshotSaveGui.Tests.ps1` — capture, partial marking, round-trip read, button enablement
- `tests/test_phase2_44_snapshot_save_gui.py` — contract grep and Pester runner

## Related docs

- On-disk snapshot format: `docs/technical/snapshot-file.md`
- Diagnostics dump (no paths): `docs/technical/diagnostics-dump.md`
- CSV export snapshot pattern: `docs/technical/csv-export-integration.md`
