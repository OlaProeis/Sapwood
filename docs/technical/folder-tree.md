# Folder tree lazy expansion

The left-pane `FolderTree` creates `TreeViewItem` nodes only for folders the user has opened. Header text is written on the UI drain tick. There is no `INotifyPropertyChanged` on folder models. The right-pane file grid is separate (`docs/technical/ui-queue-drain.md`).

## Snapshot

`Set-SapwoodFolderTreeSnapshot` copies a compact model into `Window.Tag.UiModelLists` and resets the tree to the root folder (index 0). `Update-SapwoodFolderTreeHeaders`, called at the end of `Invoke-SapwoodUiDrainQueueTick`, creates that root item the first time `FolderNames` is non-empty.

## Tree item context

Real folder nodes do not expose the folder index via a bare `[int]` on `TreeViewItem.Tag`. **`Set-SapwoodTreeItemContext`** stores a hashtable on `Tag`: required `FolderIndex`, optional **`Elements`** (`NameText`, `SizeText`, `TrackBorder`, `FillBorder`) for the percent-bar header. Placeholder rows still set `Tag` to the string `$script:SapwoodFolderTreePlaceholderTag`.

**`Get-SapwoodTreeItemFolderIndex`** is the only supported read path for folder indices on tree items. It returns `[int]` from the context hashtable (or legacy int `Tag` if present) and `$null` for placeholders, null items, or missing context. Expand, tree selection, and path-action code use the getter; do not read `TreeViewItem.Tag` elsewhere in production code.

## Expand

Each node that has child folders starts with one placeholder item tagged `$script:SapwoodFolderTreePlaceholderTag`. `Expand-SapwoodFolderTreeItem` runs from the item `Expanded` handler (bubbled events are ignored). It resolves the folder index with `Get-SapwoodTreeItemFolderIndex`, records it in `Window.Tag.FolderTreeMaterialized`, clears the placeholder, and adds `TreeViewItem` nodes for immediate children only.

Child indices come from **`Get-SapwoodImmediateChildFolderIndices`** (child-folder slice + `[Array]::Sort`; detail: [immediate-child-folder-lookup.md](./immediate-child-folder-lookup.md)). Order is subtree logical bytes descending, then folder name ordinal ascending. Real nodes are stored in `Window.Tag.FolderTreeItems` (`Dictionary[int, TreeViewItem]`). Placeholder items are not stored there.

Expand reads the model at that moment. A scan keeps publishing subtree sizes and new child folders after the node was built, so **`Update-SapwoodFolderTreeStructureForBatch`** runs from **`Update-SapwoodFolderTreeHeaders`** on later drain ticks:

- A collapsed node that now has child folders gets the expander placeholder. The arrow shows without another click.
- An expanded node reorders the children already on screen when their subtree sizes change. Siblings synced after the expand are inserted while the node is still under the 2,000 cap. Shown children are not dropped when a later sibling is larger than the cap allows, and a Show in tree insertion stays. The overflow row stays last. Its omitted count is `total - 2000`.

## Child cap

`$script:SapwoodTreeMaxChildrenPerNode` is **2000**. Expand materializes only that many children, in the order above. When the folder has more, the last item is a non-expandable placeholder (same `$script:SapwoodFolderTreePlaceholderTag`, no child items, not in `FolderTreeItems`) whose header is `… N more folders — use Find or Folder Details`. Folder Details is not capped.

**`Add-SapwoodFolderTreeCappedOutChild`** inserts one omitted child immediately before that placeholder. **`Select-SapwoodFolderInTree`** calls it when the target is a direct child of an expanded parent but was left out by the cap, then selects that item. Further omitted siblings stay unmaterialized. See [show-in-tree.md](./show-in-tree.md).

## Headers

Materialized nodes use **`Initialize-SapwoodFolderTreeItemHeader`** (WPF name, size, 72px percent-of-parent bar). Detail: [tree-header-percent-bar.md](./tree-header-percent-bar.md). **`Update-SapwoodFolderTreeHeaders`** on the drain tick creates the root when needed and initializes any item missing `Elements`; it does not replace existing header visuals with strings. A folder's children stay unmaterialized until that folder is expanded. After that, later ticks insert newly synced siblings and refresh order, as described above.

## Tests

`tests/FolderTree.Tests.ps1` (STA) loads a 3-level snapshot, expands the root, asserts folder indices via `Get-SapwoodTreeItemFolderIndex`, and checks that only direct children exist and that headers show formatted subtree bytes. The same file checks a 2,500-child folder: 2,000 items plus the overflow placeholder, an uncapped Folder Details row count, and Show in tree to child 2300 inserting exactly one extra item and selecting it. It also checks live refresh: size order and expander placeholders catch up after the node was built, a sibling synced later is inserted, and a capped-out Show in tree child stays put when sizes change. `tests/test_task27_folder_tree.py` runs that Pester file.
