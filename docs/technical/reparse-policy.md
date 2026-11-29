# Reparse-point and metadata handling (per entry)

During traversal (PRD §8), each enumerated `FileSystemInfo` passes through **`Process-ReparseMetadata`** before records are created or child directories are pushed on the stack. Root validation uses extra link-target fallbacks; **scan-time policy calls `LinkTarget` only when `ReparsePoint` is set** on the entry.

Implementation lives in the **scan-worker scriptblock** section of `Sapwood.ps1`.

## Function

**`Process-ReparseMetadata`** accepts the enumerated entry plus optional issue emission and test hooks:

| Parameter | Purpose |
|-----------|---------|
| `Entry` | `FileSystemInfo` or test double with `Attributes`, `PSIsContainer`, `Length`, and optional `LinkTarget` |
| `IssueStore` | When set, `Add-SapwoodIssue` records `ReparseSkipped` or `MetadataFailed` |
| `EntryPath` | Issue path (defaults to `Entry.FullName` when empty) |
| `Operation` | Issue operation label (default `ProcessEntry`) |
| `TestOverride` | Pester-only; see below |

## Result object

| Property | Meaning |
|----------|---------|
| `SkipEntry` | `$true` — do not count bytes or traverse (link reparse or metadata failure) |
| `ShouldTraverse` | `$true` — push directory onto the enumeration stack |
| `LogicalLength` | Bytes to add to folder own totals (files and non-link reparse entries) |
| `RecordFlags` | Combinable `SapwoodFileFlag_*` bits for the file/folder record |

For non-reparse **files**, `Compressed` and `Sparse` are taken from `Attributes` before any reparse logic. **`NonLinkReparse`** is set only on the null–link-target reparse path. Per-file issues are **not** emitted for flag bits (see `issue-store.md`).

## Policy branches

1. **No `ReparsePoint`** — files: set flags, set `LogicalLength`; directories: `ShouldTraverse` only.
2. **`ReparsePoint` + non-empty `LinkTarget`** — `SkipEntry`, optional **`ReparseSkipped`** issue (entry not counted or traversed).
3. **`ReparsePoint` + null/empty `LinkTarget`** — count `Length`, set **`NonLinkReparse`**, traverse if directory (dedup/cloud-style reparse).
4. **`LinkTarget` throws** — `SkipEntry`, optional **`MetadataFailed`** issue.

Link resolution order: `TestOverride['LinkTarget']` (including `'Throw'`), then `FileSystemInfo.LinkTarget`, then mock **`LinkTarget()`** script methods for Pester doubles.

## Test overrides

| Key | Purpose |
|-----|---------|
| `LinkTarget` | Force target string, `$null` (non-link reparse), or `'Throw'` to simulate I/O failure |

Production traversal must not pass `TestOverride`.

## Tests and fixtures

- `tests/ReparsePolicy.Tests.ps1` — mocks, junction directory, normal file, optional file symlink, metadata-failure cases.
- `tests/fixtures/reparse-policy/Setup-ReparsePolicyFixtures.ps1` — reuses path-validation junction; optional `symlink-file.txt`.
- `tests/test_task11_reparse_policy.py` — pytest bridge invoking the Pester file.

Manual verification on real deduplication volumes and Cloud Files placeholders is documented in the task manual verification list (not run in CI).
