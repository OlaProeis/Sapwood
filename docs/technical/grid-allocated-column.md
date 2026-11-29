# Grid allocated-size column presentation

When **`Get-AllocationCapability`** reports **Unavailable** (M0 gate), the UI avoids per-row “Unavailable” cells while logical-size columns stay visible. When **Available**, the Allocated column shows formatted sizes for known storage and blank cells for the unknown sentinel.

## APIs

| Function | Role |
|----------|------|
| `Update-SapwoodMainWindowAllocatedColumnPresentation` | Collapses or shows Allocated columns on **Folder Details** and **Largest Files** grids; sets summary tooltip when unavailable |
| `Get-SapwoodMainWindowDataGridAllocatedColumn` | Returns the `DataGridTextColumn` at `$script:SapwoodDataGridAllocatedColumnIndex` (default 2) |
| `Get-SapwoodAllocationColumnUnavailableToolTip` | Exposes `$script:SapwoodAllocationColumnUnavailableToolTip` for the summary strip |
| `Initialize-SapwoodMainWindowDataGridBindings` | Binds grid text columns to row properties (`Allocated`, `Logical`, etc.) at window creation |

Called from **`New-SapwoodMainWindow`** (after XAML parse) and **`Update-SapwoodUiDrainSummary`** so presentation tracks the global gate during drain.

## Unavailable path

- Both grids: Allocated column **`Visibility = Collapsed`** (no per-row placeholder text).
- **`SummaryTotalAllocatedText`**: text is the capability status (`Unavailable`); **`ToolTip`** explains the no-compilation / M0 gate (see `docs/allocation-feasibility.md`).
- Row materialization still sets **`Allocated`** to empty for files; folders keep empty allocated cells (see `docs/technical/grid-materialization.md`).

## Available path

- Allocated columns **`Visibility = Visible`**, header **`Allocated`**, summary tooltip cleared.
- File rows: **`Get-SapwoodFileAllocatedDisplayFromLists`** → formatted size or blank when storage is **`SapwoodAllocatedBytesUnknown`**.
- When drain counts include **`KnownAllocatedBytesTotal`**, summary shows formatted known total; **`(partial)`** suffix when **`IsAllocatedBytesTotalPartial`** is set.

## Tests

- `tests/GridAllocatedColumn.Tests.ps1` — STA: collapsed columns and summary tooltip when unavailable; visible columns when available; formatted vs blank row values.
- `tests/test_task29_grid_allocated_column.py` — script contract and Pester runner.
