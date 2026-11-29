# M1 scanner acceptance tests (headless)

Pester suite **`tests/M1.Scanner.Tests.ps1`** is the automated M1 proof that the headless scan path reports correct logical totals and respects enumeration/reparse policy. It dot-sources `Sapwood.ps1` and calls **`Invoke-SapwoodHeadlessScan`** (not the WPF worker or CSV export).

## What it covers

| Area | Fixture / setup | Assertions |
|------|-----------------|------------|
| Manifest totals | `standard-tree`, `hidden-system`, `reparse-cases` (task 19 packages) | Root `[long]` `FolderSubtreeLogicalBytes[0]`, file count, and **`New-SapwoodHeadlessScanResultSummary`** match `expected-logical.json`; **`Resolve-SapwoodHeadlessRootPath`** resolves package dir → `tree/` |
| Hidden / system | `hidden-system` | Hidden file and system directory contents appear in the model and totals |
| Link skip | `reparse-cases` | Junction not traversed; junction target files absent; **`ReparseSkipped`** issues; state **`CompletedWithIssues`** |
| Access denied | `enumeration/Setup-EnumerationFixtures.ps1` | Denied subdirectory yields issues (not empty success); `secret.txt` not counted; accessible siblings included |
| Scale smoke | `Generate-LargeTree.ps1` scratch (2500 files) | Headless totals match generated manifest (**`-Tag Slow`**) |

Shared manifest verification uses **`Test-SapwoodExpectedLogicalManifest`** from `tests/fixtures/Common-FixtureHelpers.ps1` where applicable.

## Running

```powershell
Invoke-Pester -Path tests/M1.Scanner.Tests.ps1 -Output Detailed
```

Skip the generator-backed case during iteration:

```powershell
Invoke-Pester -Path tests/M1.Scanner.Tests.ps1 -ExcludeTag Slow
```

## Pytest driver

**`tests/test_task20_m1_scanner.py`** runs the Pester file when PowerShell 7.4+ (`pwsh`) is available (same pattern as other Pester-backed tasks).

## Related docs

- Headless API and CLI: `docs/technical/headless-scan.md`
- Fixture layout and manifests: `docs/technical/test-fixtures.md`
