# Sapwood M4 validation report (template)

Copy this file for each release or server validation cycle. Fill measured values from `tests/Invoke-PerformanceBenchmark.ps1` on reference hardware (100k `large-tree` fixture) and from manual checks listed in the PRD acceptance section.

## Environment

| Field | Value |
|-------|--------|
| Report date (UTC) | |
| Sapwood script version / git ref | |
| Host name (optional) | |
| Operating system | |
| PowerShell version | |
| Scan root path | |
| Fixture | `large-tree` (100k files) or describe variant |
| Launch mode | Headless benchmark / RDP UI smoke / both |

## Measured performance (100k local dataset)

Initial **targets** (reference hardware, not universal guarantees):

- Peak working set: **under 512 MiB**
- Throughput: **at least 20,000 entries per second** (filesystem entries processed during scan)
- Queue high-water: document observed max queued entries during **UI worker** scans (headless synchronous traversal reports `0`)

| Metric | Measured | Pass (Y/N) | Notes |
|--------|----------|------------|-------|
| Wall duration (s) | | | From benchmark JSON `durationSeconds` |
| Peak working set (MiB) | | | From benchmark JSON `peakWorkingSetBytes` |
| Entries per second | | | From benchmark JSON `entriesPerSecond` |
| Compact model size estimate (MiB) | | | From benchmark JSON `modelSizeEstimateBytes` |
| Queue high-water (entries) | | | UI scan only; headless benchmark `queueHighWaterMark` is `0` |
| File records retained | | | From benchmark JSON `fileCount` |
| Folder records | | | From benchmark JSON `folderCount` |

## Script defaults recorded

| Parameter | Default at validation | Revised for this release? |
|-----------|----------------------|---------------------------|
| `-MaxFileRecords` | 2,000,000 | |
| `-MaxWorkingSetMiB` | 1536 | |

## Logical correctness spot-check

| Check | Result | Notes |
|-------|--------|-------|
| 100k fixture logical total vs `expected-logical.json` | | |
| Hidden/system files counted | | |
| UNC / DFS behaviour (if tested) | | |

## Manual verification (not automated in CI)

- [ ] Full 100k+ benchmark on reference hardware
- [ ] Approved jump box / server offline launch (`POWERSHELL_UPDATECHECK=Off`, telemetry opt-out documented)
- [ ] RDP launch smoke without network dependency
- [ ] Optional 1M stretch benchmark (non-release guarantee)

## Sign-off

| Role | Name | Date |
|------|------|------|
| Validator | | |
| Reviewer | | |

## Reproduce benchmark

```powershell
# Generate 100k tree once (manual; slow):
pwsh -NoProfile -File tests/fixtures/Generate-LargeTree.ps1

# Run benchmark (JSON to stdout or file):
pwsh -NoProfile -File tests/Invoke-PerformanceBenchmark.ps1 `
  -RootPath tests/fixtures/large-tree `
  -OutputPath .\benchmark-100k.json
```

CI uses a small fixture via `tests/test_task46_performance_benchmark.py` (same script, shorter run).
