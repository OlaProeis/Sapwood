# Headless `-SnapshotPath` (optional snapshot export)

After a headless scan completes, operators can write a **folder-totals baseline** `.fsnap` file in the same run as the JSON summary. This path is for automation and scheduled tasks the operator configures themselves; the script does not register any scheduled job.

On-disk format and the GUI save flow are documented in `docs/technical/snapshot-file.md` and `docs/technical/snapshot-save-gui.md`.

## Activation

| Condition | Behavior |
|-----------|----------|
| `-Headless` **and** `-SnapshotPath <file>` | After traversal, attempt to write the snapshot |
| `-SnapshotPath` without `-Headless` | Ignored (GUI entry point does not use the switch) |
| `SAPWOOD_TEST=1` without `-Headless` | Headless entry runs, but **`-SnapshotPath` is not honoured** (switch requires explicit `-Headless`) |
| No `-SnapshotPath` | Normal JSON-only headless run |

## Launch example

```text
pwsh.exe -NoProfile -File .\Sapwood.ps1 -Headless -RootPath D:\data -SnapshotPath D:\baselines\data.fsnap
```

`-RootPath` is still required. Optional `-MaxFileRecords` and `-MaxWorkingSetMiB` apply as for any headless run.

## Write behavior

`Invoke-SapwoodHeadlessEntryPoint` builds the JSON summary from `New-SapwoodHeadlessScanResultSummary`, then calls **`Write-SapwoodHeadlessSnapshotIfRequested`** when `-Headless` and a non-whitespace `-SnapshotPath` are present.

The helper:

1. Requires a post-traversal **compact model** on the scan result; otherwise it sets `snapshotError` and does not write.
2. Resolves the destination with `[IO.Path]::GetFullPath`.
3. Requires the **parent directory to exist** (the file may be created or overwritten silently; no prompt).
4. Calls **`Write-SapwoodSnapshotFile`** with the final model, extension rollup from the headless scan result, and metadata: scan GUID, resolved root path, scan state, UTC clock ticks, empty **`ScanIdentity`**, allocation capability status, and extension truncation flag.

A write failure or missing parent directory adds **`snapshotError`** to the JSON summary. **`ScanState` and exit code are unchanged** by snapshot failures (snapshot errors do not flip a completed scan to failed).

On success the summary includes **`snapshotPath`** (full path written).

## JSON fields (when `-SnapshotPath` is used)

| Field | When present |
|-------|----------------|
| `snapshotPath` | File written successfully |
| `snapshotError` | Parent missing, no model, path resolution failure, or `Write-SapwoodSnapshotFile` threw |

When `-SnapshotPath` is omitted, neither field appears.

Other headless JSON fields (GUID, totals, clocks, age buckets, extension rollup maps) are unchanged; see `docs/technical/headless-scan.md`.

## Tests

- `tests/HeadlessSnapshotPath.Tests.ps1` — CLI subprocess: root folder totals in the `.fsnap` match `LogicalTotal` / `FileCount` in JSON; missing parent → `snapshotError` and unchanged `ScanState`; switch optional; silent overwrite.
- `tests/test_phase2_45_headless_snapshot_path.py` — pytest wrapper for the Pester suite.
