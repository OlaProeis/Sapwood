# Test fixtures and expected-logical manifests

Reproducible filesystem trees and JSON manifests live under `tests/fixtures/`. Generators and setup scripts stay **outside** `Sapwood.ps1`.

## Package layout

Each fixture package is a directory with:

| Artifact | Role |
|----------|------|
| `tree/` | Scan root content (created or refreshed by setup) |
| `expected-logical.json` | Expected logical byte total, file count, and optional per-file entries |
| `Setup-*.ps1` | Idempotent rebuild of `tree/` and manifest |

| Package | Setup script | Notes |
|---------|--------------|--------|
| `standard-tree/` | `Setup-StandardTreeFixture.ps1` | Small nested tree; one hidden file |
| `hidden-system/` | `Setup-HiddenSystemFixture.ps1` | Hidden file; system/hidden directory and system file |
| `reparse-cases/` | `Setup-ReparseCasesFixture.ps1` | Junction under `tree/`; manifest counts `tree/counted` only |
| `large-tree/` | `Generate-LargeTree.ps1` (see below) | Precomputed 100k totals committed; tree generated on demand |

Other fixture trees (`enumeration/`, `path-validation/`, `reparse-policy/`) predate this layout and serve narrower unit tests.

## Manifest schema

`expected-logical.json` fields:

- **`logicalTotal`** — `[long]` sum of logical file lengths the scanner should report for that fixture.
- **`fileCount`** — Number of files included in the total.
- **`files`** — Optional array of `{ relativePath, logicalBytes }` (forward slashes). When present, the sum of `logicalBytes` must equal `logicalTotal`.
- **`logicalVerificationRoot`** — Optional path relative to `tree/` used when walking the disk for verification (e.g. `counted` for reparse cases so junction targets are not counted).
- **`generator`** / **`filesPerDirectory`** — Metadata for large-tree generation.

Headless scans resolve fixture packages via `Resolve-SapwoodHeadlessRootPath` when `expected-logical.json` and `tree/` exist (see `docs/technical/headless-scan.md`).

## Shared helpers

`tests/fixtures/Common-FixtureHelpers.ps1`:

- **`Write-SapwoodFixtureBytes`** — Deterministic byte patterns for exact lengths.
- **`Get-SapwoodFixtureLogicalByteSize`** — Size for global file index `i`: `((i * 17 + 3) % 251) + 1`.
- **`Get-SapwoodLogicalTotalFromTree`** — .NET `Directory.EnumerateFiles` with recursion; does not skip hidden/system.
- **`Test-SapwoodExpectedLogicalManifest`** — Asserts manifest internal sums and (optionally) on-disk totals match `logicalTotal`.

## Large tree generator

`tests/fixtures/Generate-LargeTree.ps1`:

- Default **`FileCount`**: 100000 (minimum scale for manual validation).
- Default output: `tests/fixtures/large-tree/`. The generated `tree/` directory is gitignored; `expected-logical.json` is the committed manifest.
- Files land in `tree/bucket-NNN/file-NNNNNN.bin` (`FilesPerDirectory` default 500).
- Per-file manifest entries are written only when `FileCount` ≤ 10000; at 100k scale the committed `large-tree/expected-logical.json` carries precomputed **`logicalTotal`** (12 599 823 for the default layout).

CI runs the generator at a smaller count in a scratch directory; full 100k+ generation is manual verification on reference hardware.

## Flat directory generator

`tests/fixtures/Generate-FlatDir.ps1`:

- Default **`FileCount`**: 5000 (CI cancellation throughput test).
- Generated packages (`flat-dir-scratch/`, `flat-dir-5000/`, `flat-dir-throughput-*`) are gitignored. Repeat-scan and extension-rollup tests call `Resolve-SapwoodFlatDir5000Package`, which reuses an existing 5000-file tree or runs this generator.
- All files in one directory under `tree/` (no subfolders).
- Manual scale: **200000** files for reference-hardware cancel budget checks.
- See **`docs/technical/cancel-throughput-tests.md`**.

## Optional UNC fixture

`tests/fixtures/optional-unc/README.txt` describes lab-only UNC roots (e.g. administrative share). No UNC tree is shipped; skip unreachable UNC checks with Pester `-Pending` in CI.

## Tests

- **`tests/FixtureManifest.Tests.ps1`** — Setup scripts for standard/hidden/reparse; generator smoke; precomputed 100k formula check.
- **`tests/test_task19_fixtures.py`** — Pytest driver for layout and Pester suite.
- **`tests/M1.Scanner.Tests.ps1`** — Headless scan acceptance against manifests and enumeration policy (see `docs/technical/m1-scanner-tests.md`).
- **`tests/CancelThroughput.Tests.ps1`** — Flat 5000-file directory; headless cancel in flight within wall budget (see `docs/technical/cancel-throughput-tests.md`).

`pytest.ini` sets `norecursedirs = fixtures` so collection never walks fixture trees (including denied ACL paths).
