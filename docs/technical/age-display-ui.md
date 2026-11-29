# Age and last activity in the UI

Phase 2 surfaces subtree age data from the compact model in the summary strip, Folder Details grid, copy-summary line helpers, and partial Help/About text. Bucket math and rollup live in `docs/technical/age-bucketing.md` and `docs/technical/subtree-newest-utc-ticks.md`.

## Stale (>1y) bytes

**Stale** is the sum of subtree logical bytes in age buckets **2** (`1y–3y`) and **3** (`>3y`):

| Function | Role |
|----------|------|
| `Get-SapwoodFolderStaleSubtreeBytesFromLists` | Reads `FolderAgeSubtreeBytes2` + `FolderAgeSubtreeBytes3` for one folder index |
| `Get-SapwoodRootOlderThanOneYearBytesFromLists` | Same for root index 0 |
| `Format-SapwoodFolderStaleDisplay` | `Format-SapwoodBinarySize` when sum &gt; 0; empty string when zero |

## Summary “Older than 1y”

**`SummaryOlderThanOneYearText`** is updated from **`Update-SapwoodUiDrainSummary`** when **`Window.Tag.UiModelLists`** is present:

- Value: root stale bytes formatted as size plus **% of root** (`Format-SapwoodRootPercentDisplay`).
- Suffix **`(provisional)`** while Scanning/Cancelling; **`(partial)`** on terminal partial states (same helpers as logical hero).

**`Format-SapwoodSummaryOlderThanOneYearText`** implements the display string given stale bytes, root logical bytes, and scan state.

Reset UI (`Clear-SapwoodUiInMemoryScanResults`) sets the control to **`—`** until the next drain with model lists.

## Folder Details columns

**`Get-SapwoodFolderDetailsGridRows`** (see `docs/technical/grid-materialization.md`):

| Column | Folder row | File row |
|--------|------------|----------|
| **Last activity** | `Format-SapwoodLocalTimeFromUtcTicks` on `FolderSubtreeNewestUtcTicks[index]` | Blank |
| **Stale (>1y)** | `Format-SapwoodFolderStaleDisplay` on buckets 2+3 | Blank |

**`Get-SapwoodFolderDetailsGridSignature`** includes stale-byte sum and newest ticks per child folder so age-only drain updates refresh the grid.

## Copy summary (age lines)

The full ticket builder is **`Build-SapwoodCopySummaryText`** — see **`docs/technical/copy-summary-action.md`**. It calls these age helpers:

| Function | Output |
|----------|--------|
| `Get-SapwoodCopySummaryOlderThanOneYearLine` | `Older than 1y:` + summary formatter (or `—` without model lists) |
| `Get-SapwoodCopySummaryLastActivityLine` | `Last activity:` + root **`Get-SapwoodFolderLastActivityDisplayFromLists`** (or `—` when ticks are 0 / no lists) |

Identity in the ticket uses raw **`Scanned as:`** text; **`Get-SapwoodCopySummaryScanIdentityLine`** is the summary-style helper — see **`docs/technical/scan-identity.md`**.

## Help/About

**`Get-SapwoodHelpAboutAgePolicyText`** returns static bucket-edge and scan-start reference prose. **`Get-SapwoodHelpAboutText`** appends it after the long-path note. Full operator-facing age copy may expand in a later task.

## Tests

- `tests/AgeDisplay.Tests.ps1` — stale sum, last activity formatting, summary percent/provisional, drain binding, copy-summary lines.
- `tests/test_phase2_29_age_display.py` — script contract and Pester runner.
- `tests/GridMaterialization.Tests.ps1` — column bindings; zero stale/newest still blank on folders without age data.
