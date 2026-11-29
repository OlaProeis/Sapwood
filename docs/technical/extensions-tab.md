# Extensions tab

The Extensions tab (`ExtensionsTabItem`, `ExtensionsGrid`) shows one row per extension key: Extension, Logical, Files, and % of Root. Default order is logical bytes descending, then the key. `% of Root` uses the root subtree logical total and the same `(provisional)` suffix as Largest Files while Scanning or Cancelling. The tab header reads `Extensions (provisional)` in those states.

Rows come from `Get-SapwoodExtensionScopeView`. The scope combo (`ExtensionsScopeComboBox`) sets `Window.Tag.ExtensionsScope`.

| Scope tag | Label | Source |
|-----------|--------|--------|
| `WholeScan` | Whole scan | UI copies `UiExtensionRollupBytes` / `UiExtensionRollupCounts` (worker dictionaries). No file walk. |
| `ThisFolder` | This folder | `Get-SapwoodOwnFileRange` on the selected folder: file name and logical bytes only. |
| `Subtree` | This folder and subfolders | Stack of child-folder ranges (`Get-SapwoodChildFolderRange`), then each folder's own-file range. |

Folder scopes reuse `Add-SapwoodExtensionRollupFile`, so the 512-key cap and `(other)` rules match the worker. The scope banner (`ExtensionsScopeBannerText`) always names the scope that produced the rows. `ExtensionsTruncationBannerText` appears when the rollup is truncated or `(other)` is present: further extensions are grouped into `(other)`.

**Export CSV:** With the Extensions tab selected, export scope is `CurrentView:Extensions`; the file preamble includes `# ExtensionsScope:` plus standard scan metadata. Row layout and writer behavior are documented in **`docs/technical/csv-export-integration.md`**.

## Limits

Constants: `SapwoodExtensionOwnFileAutoLimit` (100000) and `SapwoodExtensionSubtreeFileBudget` (200000).

- **This folder:** if `FolderOwnFileCounts` for the selection is above 100,000, the grid stays empty and **Summarize this folder** is shown. The click sets `ExtensionsManualSummarizeScope` and `ExtensionsManualSummarizeFolderIndex`, then aggregates that own-file range.
- **Subtree:** if `FolderSubtreeFileCounts` is above 200,000, the automatic walk does not run and the same button is shown. Clicking it still refuses. Status text is `SapwoodExtensionSubtreeRefusalStatus` (pick a smaller folder or use the whole-scan rollup). The check uses the subtree file count before any walk.

The subtree walk does not call `Get-FilePath` and does not scan `FolderParentIndices` itself. It only uses the range helpers.

## Refresh and sort

Folder scopes recompute when the tab is selected, the scope changes, or the selected folder changes (`Update-SapwoodUiPathActionFromFolderTreeSelection`, `Select-SapwoodFolderInTree`). They do not recompute on every drain tick. Whole scan refreshes when a batch includes the rollup and the tab is on Whole scan (`Update-SapwoodUiExtensionRollupFromCounts`).

`ExtensionsGrid` is registered with `Register-SapwoodDataGridSortingHandler`. Tie-break is `Extension`. `Reset-SapwoodDataGridSortState` includes this grid. Copy list is disabled on this tab (rows are keys, not paths).

## Tests

`tests/ExtensionsTab.Tests.ps1` and `tests/test_phase2_36_extensions_tab.py`: This folder equals the own-file sum, whole scan matches the worker dictionaries, and a subtree over the budget shows the button then refuses.
