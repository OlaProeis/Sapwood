# Folder tree header percent bar

Materialized folder `TreeViewItem` nodes use an in-place WPF header instead of a plain string. Visuals are created once when the item is first built (`New-SapwoodFolderTreeItem` → **`Initialize-SapwoodFolderTreeItemHeader`**). Grandchild nodes stay unmaterialized until their parent is expanded (same lazy rules as [folder-tree.md](./folder-tree.md)).

## Layout

Horizontal **`StackPanel`** on `TreeViewItem.Header`:

- **Name** — `TextBlock` (`Elements.NameText`)
- **Size** — `TextBlock` with `Format-SapwoodBinarySize` of `FolderSubtreeLogicalBytes` (`Elements.SizeText`)
- **Track** — `Border` 72 device-independent pixels wide (`$script:SapwoodFolderTreePercentBarTrackWidth`), light gray background (`Elements.TrackBorder`)
- **Fill** — child `Border`, left-aligned, accent fill (`Elements.FillBorder`); width updated from model bytes

Element references live in **`Set-SapwoodTreeItemContext`** under `Tag.Elements` beside `FolderIndex`. Overflow cap placeholders and the “… N more folders” row still use string headers only.

## Fill width

**`Get-SapwoodFolderTreePercentBarFillWidth`** computes fill width on the track:

- Denominator is the parent folder’s `FolderSubtreeLogicalBytes` (for the root, parent bytes are the root’s own subtree).
- When the child subtree exceeds the parent (parent batch lag), **`Get-SapwoodFolderTreePercentBarDenominator`** uses the child subtree as the denominator so the ratio stays ≤ 1 and the fill stays inside the track.
- Result is clamped to the track width.

**`Invoke-SapwoodApplyFolderTreeHeaderContent`** sets name, size text, and fill width on existing `Elements` (first materialization and drain-batch refresh).

## Drain tick in-place updates

**`Invoke-SapwoodUiDrainQueueTick`** accumulates folder indices from each batch’s **`FolderIndexUpdates`** into a **`HashSet[int]`** and passes that set to **`Update-SapwoodFolderTreeHeaders`** as **`-UpdatedFolderIndices`**.

**`Update-SapwoodMaterializedFolderTreeItems`** runs only for indices in that set that already exist in **`FolderTreeItems`** with **`Tag.Elements`**. It mutates the same WPF references (no header rebuild): **`Invoke-SapwoodApplyFolderTreeHeaderContent`**, then assigns **`TreeViewItem.ToolTip`** from **`Build-SapwoodFolderTreeItemTooltipText`**. Indices not in the batch update set are untouched for the tick.

**`Update-SapwoodFolderTreeHeaders`** still ensures the root item exists when `FolderNames` is non-empty. Items without `Elements` get **`Initialize-SapwoodFolderTreeItemHeader`** (with **`-Window`** for scan state). Items that already have `Elements` are skipped in the init loop; live refresh is only via **`-UpdatedFolderIndices`**.

## Tooltip

**`Build-SapwoodFolderTreeItemTooltipText`** uses **`Get-FolderPath`**, subtree logical size, **`Format-SapwoodFolderTreeParentPercentDisplay`** (parent subtree denominator, same rules as the bar), **`Get-SapwoodFolderLastActivityDisplayFromLists`**, and five age lines from **`$script:SapwoodFolderTreeAgeBucketLabels`** / **`FolderAgeSubtreeBytes0`–`Unknown`**. While Scanning or Cancelling, the first line is **`Provisional`**.

**`Get-SapwoodFolderTreeHeaderText`** remains for string formatting but is not used for materialized folder nodes.

## Tests

- **`tests/TreeHeaderVisual.Tests.ps1`** — fill width unit cases (25/100 → 18px on a 72px track; child > parent → full 72px) and expand-one-level-only materialization.
- **`tests/test_task32_tree_header_visual.py`** — contract checks and Pester runner.
- **`tests/TreeHeaderDrainBatch.Tests.ps1`** — mock drain: unchanged fill element reference off the update set; width/text update on batch indices; tooltip includes bucket labels and Provisional while scanning.
- **`tests/test_task33_tree_header_drain_batch.py`** — contract checks and Pester runner.
- **`tests/FolderTree.Tests.ps1`** — lazy expand and cap scenarios assert `Tag.Elements` name/size text.
