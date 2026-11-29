# M4 performance benchmark

Headless throughput and memory measurement for release validation. Production code is unchanged; artifacts live outside `Sapwood.ps1`.

## Artifacts

| Path | Role |
|------|------|
| `tests/Invoke-PerformanceBenchmark.ps1` | Runs synchronous headless traversal, samples working set, emits JSON metrics |
| `docs/validation-report-template.md` | Human-filled M4 report (targets, sign-off, manual checks) |
| `tests/test_task46_performance_benchmark.py` | CI: small `standard-tree` fixture, JSON field contract, `entriesPerSecond > 0` |

## Running the benchmark

```powershell
# 100k scale (generate tree once; slow):
pwsh -NoProfile -File tests/fixtures/Generate-LargeTree.ps1

pwsh -NoProfile -File tests/Invoke-PerformanceBenchmark.ps1 `
  -RootPath tests/fixtures/large-tree `
  -OutputPath .\benchmark-100k.json
```

`-RootPath` accepts a fixture package (with `expected-logical.json` + `tree/`) or a directory tree. Default package path is `tests/fixtures/large-tree`.

## JSON output

Key fields:

- **`durationSeconds`** — wall time for `Invoke-SapwoodScanTraversal`
- **`peakWorkingSetBytes`** — max `Process.WorkingSet64` (sampled every `-WorkingSetSampleInterval` entries, default 256, plus before/after)
- **`entriesPerSecond`** — `entriesProcessed / durationSeconds`
- **`modelSizeEstimateBytes`** — heuristic over compact-model list counts/capacities and UTF-16 string lengths (not a precise GC heap measure)
- **`queueHighWaterMark`** — always `0` for this script (`HeadlessSync`; no UI worker queue). UI scans record high-water separately in the validation report.
- **`maxFileRecordsDefault`** / **`maxWorkingSetMiBDefault`** — script parameter defaults (2_000_000 and 1536) for the validation template

- **`manifestFileCount`** / **`manifestLogicalTotal`** — from the fixture package manifest when `-RootPath` is a package; `null` for a plain directory

Exit codes: `0` success, `1` failed-before-start, `2` zero throughput, `3` the scan recorded no files or `fileCount` differs from `manifestFileCount` (a run that produced only issues is not a benchmark).

## Implementation notes

- Dot-sources `Sapwood.ps1`; save the benchmark `-RootPath` in `$benchmarkRootPath` **before** dot-sourcing, because the script’s own `$RootPath` parameter would otherwise overwrite the benchmark path.
- Uses root validation then **`Invoke-SapwoodScanTraversal`** with **`OnEntryProcessed`** for working-set sampling (not the `-Headless` CLI summary).
- The sampler scriptblock reads its interval and peak from a hashtable (`$samplerState`) by reference. Do not use `.GetNewClosure()` over `$script:` variables assigned later: the closure captures `$null`, every entry then fails inside the traversal's per-entry `try`, and the run reports 0 files as `MetadataFailed` issues. Exit code 3 exists to catch that class of failure.

## Reference results

100k `large-tree` fixture, local SSD, PowerShell 7.6, Windows 10: about **43,000 entries/s**, 2.3 s wall, ~200 MiB peak working set. GUI end-to-end (startup + scan + drain + close) on the same tree is under 7 s; the first scan in a fresh process is slower by roughly 1–2 s of JIT warm-up.

## PRD targets (reference hardware)

Document measured results in `docs/validation-report-template.md`:

- Peak working set under **512 MiB** for ~100k local files
- At least **20,000 entries per second** (not a universal guarantee)

## Related docs

- Headless traversal API: `docs/technical/headless-scan.md`
- Large-tree fixture: `docs/technical/test-fixtures.md`
- Memory guard defaults: `docs/technical/memory-guard.md`
