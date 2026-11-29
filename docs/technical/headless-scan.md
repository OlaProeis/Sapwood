# Headless scan invocation (tests and automation)

Automated tests and CI can run a full scan without WPF or an STA host. The production default GUI path still requires STA and loads WPF in preflight.

## Activation

| Trigger | Behavior |
|---------|----------|
| `-Headless` script switch | Headless entry when the script is executed (not dot-sourced) |
| `SAPWOOD_TEST=1` | Same as `-Headless` (test hosts only; documented in script header) |

`Invoke-SapwoodEntryPoint` branches on either trigger before the GUI stub.

## Launch (no STA)

```text
pwsh.exe -NoProfile -File .\Sapwood.ps1 -Headless -RootPath <path>
```

Required: `-RootPath`. Optional limits reuse script parameters `-MaxFileRecords` and `-MaxWorkingSetMiB`. Optional **`-SnapshotPath`** writes a `.fsnap` baseline after traversal when `-Headless` is set explicitly; see `docs/technical/headless-snapshot-path.md`. Optional **`-KeywordFile`** matches a keyword list (one per line) against scanned names and adds a `keywords` block; see `docs/technical/keywords-tab.md`.

## Preflight in headless mode

`Invoke-SapwoodHeadlessEntryPoint` calls `Invoke-SapwoodPreflight` with test overrides:

- `SkipStaCheck` — MTA hosts are allowed (WPF is not used).
- `SkipWpfLoad` — no `Add-Type` for PresentationFramework assemblies.

PowerShell ≥ 7.4 and `FullLanguage` are still enforced.

## Scan execution

1. `Resolve-SapwoodHeadlessRootPath` — relative paths are resolved from the current directory; fixture packages with `expected-logical.json` and a `tree` folder scan `tree` (runs sibling `Setup-StandardTreeFixture.ps1` when `tree` is missing).
2. `Invoke-SapwoodHeadlessScan` — validates the root, then runs `Invoke-SapwoodScanTraversal` synchronously on the caller thread (same engine as in-process tests; not the MTA runspace worker).
3. A new **scan GUID** is generated at start (`[guid]::NewGuid()`), included in the summary for export/diagnostics alignment (PRD scan ID).

## CLI output

One JSON object on stdout (compressed), then process exit code:

| Field | Meaning |
|-------|---------|
| `ScanGuid` | Scan session identifier for this run |
| `ScanState` | Byte scan state (e.g. `3` = Completed) |
| `FileCount` | Root subtree file count from the compact model |
| `LogicalTotal` | Root subtree logical bytes |
| `IssueTotalCount` | Exact total from the issue store |
| `IssueCategoryCounts` | Category id → count for categories with count > 0 |
| `scanStartedUtcTicks` | Worker traversal start (`DateTime` UTC ticks); omitted when validation fails before walk |
| `scanFinishedUtcTicks` | Worker traversal finish ticks; present when traversal ran |
| `rootAge0Bytes` … `rootAge3Bytes` | Root subtree logical bytes in age buckets 0–3 (`FolderAgeSubtreeBytes0`–`3` at root index); omitted when there is no model |
| `rootAgeUnknownBytes` | Root subtree bytes in the Unknown age bucket |
| `rootNewestWriteUtcTicks` | Root `FolderSubtreeNewestUtcTicks` (max qualifying file write in subtree; `0` when none) |
| `extensionRollupIncluded` / `extensionRollupTruncated` | Present when the headless scan captured extension rollup on the worker clock |
| `extensionRollupBytes` / `extensionRollupCounts` | String-keyed maps when rollup was included |
| `snapshotPath` | Full path when `-Headless` and `-SnapshotPath` wrote a file successfully |
| `snapshotError` | When `-SnapshotPath` was requested but the write failed (e.g. missing parent directory); does not change `ScanState` |
| `keywords` | With `-KeywordFile`: keyword list, per-keyword folder/file hit counts and bytes, capped folder (`Name match` / `Hotspot`) and file lists; see `docs/technical/keywords-tab.md` |
| `keywordsError` | When `-KeywordFile` was given but could not be read; does not change `ScanState` |

Root age fields are copied from the compact model at **`SapwoodCompactRootFolderIndex`** (0) after traversal completes. Bucket edges and scan-start reference: `docs/technical/age-bucketing.md` and `docs/technical/compact-model-age-lists.md`. Newest tick rules: `docs/technical/subtree-newest-utc-ticks.md`. Extension rollup: `docs/technical/extension-rollup.md`. Optional snapshot export: `docs/technical/headless-snapshot-path.md`.

Exit **0** on success; exit **1** when `ScanState` is `FailedBeforeStart` (validation failed before traversal).

Clock semantics: `docs/technical/scan-utc-clocks.md`.

Long-path policy hint still runs via `Write-Information`; callers parsing stdout should use the JSON line (typically the only structured output when information is not redirected).

## In-script API (Pester)

Dot-sourcing `Sapwood.ps1` does not run the entry point. Tests call **`Invoke-SapwoodHeadlessScan`** directly with `-RootPath` and optional limits; it returns a result object (`Model`, `IssueStore`, `ScanState`, `EntriesProcessed`, `MemoryGuard`) instead of JSON. Optional **`-OnEntryProcessed`** is forwarded unchanged to `Invoke-SapwoodScanTraversal` (count and full path per entry); the cancel tests use it to synchronise a mid-directory cancel. The CLI never sets it.

Summary shaping for automation: **`New-SapwoodHeadlessScanResultSummary`** (hashtable with the same fields as CLI JSON).

## Tests

- Handover / acceptance: `pwsh -NoProfile -File .\Sapwood.ps1 -Headless -RootPath tests\fixtures\standard-tree` — exit 0; JSON totals match `tests/fixtures/standard-tree/expected-logical.json`.
- `tests/MemoryGuard.Tests.ps1` — uses `Invoke-SapwoodHeadlessScan` (dot-source API).
- `tests/M1.Scanner.Tests.ps1` — M1 acceptance: manifest totals, hidden/system, reparse skip, access denied (see `docs/technical/m1-scanner-tests.md`).
- `tests/TraversalIntegration.Tests.ps1` — traversal on the same fixture via setup script and `TreeRoot`.
- `tests/HeadlessAgeJson.Tests.ps1` — `New-SapwoodHeadlessScanResultSummary` root age buckets and `rootNewestWriteUtcTicks` match in-memory lists; pytest wrapper `tests/test_phase2_30_headless_age_json.py`.
- `tests/HeadlessSnapshotPath.Tests.ps1` — `-SnapshotPath` CLI snapshot write and JSON `snapshotPath` / `snapshotError`; pytest wrapper `tests/test_phase2_45_headless_snapshot_path.py`.
- `tests/KeywordsTab.Tests.ps1` (headless describe) and `tests/test_phase2_52_keywords.py` — `-KeywordFile` JSON `keywords` block and `keywordsError`.
