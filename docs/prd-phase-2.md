# Sapwood — Phase 2 PRD

Phase 2 adds operator workflow on top of the phase 1 scanner. Phase 1 (`prd.md`) stays in force: one script, read-only scans, logical-size accounting, the compact model, the worker runspace, and the Unavailable allocated-size decision. This document specifies only the additions.

The operator question phase 2 answers is: where is the space, is it still in use, and what can I hand someone so they can clean it up somewhere else.

## 1. Runtime contract that still applies

Do not relax phase 1 section 2.

- One self-contained `Sapwood.ps1`. No companion files required at runtime, no new assemblies, no `Add-Type` compilation, no P/Invoke, no external executables, no PowerShell `class` definitions. That last rule means no `ICommand` or `IComparer` implementations: keyboard shortcuts use a `PreviewKeyDown` handler, and sorts use `[Array]::Sort` with a `[Comparison[T]]` scriptblock or a sortable key array.
- The worker runspace still dot-sources this script and runs `Invoke-SapwoodScanWorkerCore`. New scan accounting must live in functions that script already defines, and must not touch WPF. Traversal talks to worker state only through hooks (`-OnFolderClosed`, `-OnEntryProcessed`, and the new `-OnFolderEnumerateStarted` in section 4).
- `Copy-SapwoodCompactModelLists` clones every property of the compact model by constructing the property type and calling `.Add` on each element. New compact-model fields must be `List[T]` of a primitive. A `Dictionary`, a scalar, or a nested object on that model breaks the copy. Side structures (extension rollup, scan-start time, identity, recent paths) live beside the model: on the worker state, the batch `Counts` hashtable, the terminal message, and `Window.Tag`.
- UI lists stay in sync through `Sync-SapwoodUiSnapshotSlot` and the hard-coded `$folderListNames` / `$fileListNames` arrays inside `Invoke-SapwoodUiDrainQueueTick`. Every new parallel list is added to `New-SapwoodCompactModel`, to `AddFolder` or `AddFile`, and to the matching name array. The folder name array grows from 9 lists to 18 in this phase; the per-slot sync cost is accepted because folder updates per batch are a few hundred at most.
- **Requeue rule (new behaviour).** Today `-OnFolderClosed` adds only the closed folder index to the worker `PendingFolders` set. Phase 2 requires three additions: the closed folder's **parent** is also added (close-time rollup wrote it); the folder whose enumerate `foreach` is running (the **open folder**) is added by `Send-SapwoodWorkerBatch` before it copies the pending set, so its live counters reach the UI every batch; and a folder is added when its enumerate phase **starts** (section 4). Without the parent rule the tree bar and the Stale column read stale parents. Without the open-folder rule the Folder Details view of a large directory stays empty until that directory closes.
- Byte math stays in explicit `[long]` locals. No pipeline (`ForEach-Object`, `Where-Object`, `Sort-Object`) on the per-entry scan path, and after this phase none on the UI rebuild path either. The two existing UI-thread `Sort-Object` calls (`Get-SapwoodFolderDetailsGridRows`, `Get-SapwoodImmediateChildFolderIndices`) are removed in section 4.
- Scans still never delete, move, or rewrite scanned content. New files are written only when the operator picks a path in a save dialog (CSV, diagnostics, snapshot) or passes the optional headless `-SnapshotPath` (section 12).

## 2. Goals

1. Open a folder's immediate children, folders and files, from an index slice, not from a walk of every record in the scan.
2. Show the folder and file facts the model already stores, and jump from a large file, a search hit, or an issue to the folder that contains it.
3. Make the summary readable in a remote-desktop window, show who the scan is running as, and give the operator a one-paste summary for a ticket.
4. Remember paths for this process only.
5. Copy a short path list to the clipboard.
6. Show how much of each folder is old, and when anything under it was last written, measured from scan start.
7. Draw a percent-of-parent bar on materialized tree nodes.
8. Roll file names up by extension for the whole scan, and on demand for one selected folder.
9. Find a folder or file by name across the scan.
10. List the folders with the most own bytes, the most own files, and the folders that are empty.
11. Sort any grid by clicking a column header, without `ICollectionView`.
12. Save a folder-totals snapshot (interactively, or from a headless run), compare two snapshots, or compare the current scan against a snapshot.
13. Export the selected subtree's folder totals for hand-off.
14. Keyboard shortcuts for the scan, cancel, find, and navigation actions.

## 3. Out of scope

These stay out. Do not implement them under this PRD.

- Allocated size, `GetCompressedFileSizeW`, and any new interop. Capability remains Unavailable. Compressed and sparse stay flags and counts.
- Duplicate finding, content hashing, and reading file bytes.
- Delete, move, permission changes, and generated cleanup scripts.
- A second traversal worker or parallel enumeration.
- A treemap. Section 9 is a bar on the existing lazy tree, not a new visualization of every file.
- A full on-disk copy of the compact model, and reopening a previous scan as a live tree. Section 12 stores folder totals and the extension summary only.
- Recent paths, window layout, or sort choices written to disk, a config file, or the user profile.
- Credentials UI, hard-link detection, and following link reparse points.
- Per-folder extension dictionaries stored for every folder. Selected-folder extension totals are computed when asked, from the file range in section 4.
- Full-path or wildcard/regex search. Find (section 6) is a substring match on names.
- Scheduled scans. The headless `-SnapshotPath` switch lets an operator's own scheduled task produce a baseline; the script does not register anything.
- `LastAccessTime`. It is commonly disabled on servers and would lie. Age and last activity use `LastWriteTimeUtc` only.

## 4. Index slices

### Why

`Get-SapwoodFolderDetailsGridRows` walks `FileParentFolderIndices` from 0 to count on every rebuild, and `Get-SapwoodImmediateChildFolderIndices` walks `FolderParentIndices` the same way and then sorts through `Sort-Object`. At the two-million-file cap the file walk is the whole scan, on the UI thread. Path resolution, tree expand, the subtree extension walk, and snapshot path building would all repeat the folder walk once per level.

### Invariant

`Invoke-SapwoodScanTraversal` pushes a close frame and an enumerate frame. The enumerate `foreach` runs until it finishes or breaks, and only then does the stack pop a child enumerate frame. `AddFile` and `AddFolder` both run only inside that `foreach`. Files that belong to one folder are therefore one contiguous slice of the file lists, and immediate child folders of one folder are one contiguous slice of the folder lists. Child files and grandchild folders are appended later, so neither slice is the tail of its list once children run.

Record both slices at the **start of the enumerate phase**, not when the folder closes.

- Add `FolderOwnFileStartIndices` (`List[int]`), `FolderChildFolderStartIndices` (`List[int]`), and `FolderChildFolderCounts` (`List[int]`) to the compact model. `AddFolder` appends `0` to each.
- When an enumerate frame is about to call `EnumerateFileSystemInfos`, set `FolderOwnFileStartIndices[f]` to `FileNames.Count` and `FolderChildFolderStartIndices[f]` to `FolderNames.Count`, then invoke `-OnFolderEnumerateStarted f`. The worker's hook adds `f` to `PendingFolders` and records `f` as the open folder.
- `FolderOwnFileCounts` is already incremented beside every successful `AddFile`. Do not keep a second count. `AddFolder` increments `FolderChildFolderCounts[parent]`.
- A folder that was created and never enumerated keeps starts `0` and counts `0`. Readers treat count `0` as an empty slice and must not read index `0`.
- A folder whose enumerate breaks on cancel or the memory guard keeps the starts it recorded and the counts actually added. Those records are still contiguous.
- Skipped reparse entries do not call `AddFile` or `AddFolder` and do not occupy a slice.

After traversal, for every folder index `f` with own-file count `n > 0` and start `s`:

- `s >= 0` and `s + n <= FileNames.Count`.
- Every file index in `[s, s + n)` has `FileParentFolderIndices == f`.
- No file index outside that slice has parent `f`.

The same three statements hold for the child-folder slice over `FolderParentIndices`.

A test fixture must interleave names so a directory listing contains a file, then a child directory, then another file (`a-file`, `m-dir`, `z-file`), and the child directory must itself contain a file and a grandchild directory. Both parent files belong to the parent file slice; the child's file sits outside it. The grandchild folder sits outside the parent's child-folder slice. Recording either range at close time fails this test.

### Reader rule

The UI copy of the lists lags the worker by up to one batch, and the open folder's counts change between batches. Readers therefore do **not** trust the count for the upper bound. A reader iterates from the start index while the index is below the UI list's own `Count` and the parent-index list still equals `f`. Contiguity guarantees that stops at the right place; the count is a cross-check used in headless tests, where it must equal the contiguous run length after traversal.

Provide two helpers, `Get-SapwoodOwnFileRange` and `Get-SapwoodChildFolderRange`, that return `(start, length)` under the reader rule for a given `ModelLists` and folder index. Every consumer in this PRD goes through them.

### UI

`Get-SapwoodFolderDetailsGridRows` iterates the own-file range for the selected folder and the child-folder range for its folders. It stops scanning `FileParentFolderIndices` and `FolderParentIndices`.

`Get-SapwoodImmediateChildFolderIndices` is rewritten over the child-folder range. It sorts with an `[int[]]` index array and `[Array]::Sort` using a `[Comparison[int]]`, subtree logical descending, then name ascending ordinal. The `Sort-Object` pipeline is removed from both functions.

`Get-SapwoodFolderDetailsGridSignature` uses the same slices.

Headless tests call the range helpers, the row builder, and the invariant check directly. They do not need WPF.

## 5. Grid columns and header sort

### Folder Details

The row hashtables already carry `Files`, `Subfolders`, `CompressedSparseCount`, and `Status`. `FileUtcTicks` already stores `LastWriteTimeUtc` ticks. The grids do not show them. `Initialize-SapwoodMainWindowDataGridBindings` binds columns in code; add the columns in `Get-SapwoodMainWindowXaml` and bind them there.

Folder Details columns, in order:

| Column | Folder row | File row |
|---|---|---|
| Name | Folder name | File name |
| Logical | Subtree logical, `Format-SapwoodBinarySize` | File logical |
| % of Root | Existing percent helper | Existing percent helper |
| Modified | Blank | Local time with numeric offset |
| Last activity | Section 8 subtree newest write, local time | Blank |
| Stale (>1y) | Section 8 subtree buckets 2 + 3 | Blank |
| Files | Subtree file count | Blank |
| Subfolders | Subtree folder count | Blank |
| Compressed/Sparse | Subtree compressed-or-sparse count | Blank |
| Flags | Blank | Existing `Format-SapwoodFileFlagsDisplay` |
| Status | Existing `Format-SapwoodFolderStatusDisplay` | Blank |

The Allocated column stays as phase 1 left it: collapsed, with the existing tooltip, while capability is Unavailable. Do not spend a visible column on it.

Largest Files gains a Modified column from `FileUtcTicks` on the heap snapshot's file index. Path, Logical, % of Root, and Flags stay.

Time display format is `yyyy-MM-dd HH:mm zzz`, converted from UTC ticks to local time. Ticks `0` display as blank, not as year 0001. CSV export of these views writes the same instant as ISO 8601 with offset, using the existing CSV timestamp helper, and writes an empty cell for ticks `0`.

Folder Details CSV and Largest Files CSV gain the new columns. Help/About folder-totals CSV gains the age and last-activity columns from section 8. Existing formula-prefix quoting applies to the new text cells of every **export** CSV. It does not apply to snapshot files (section 12).

### Header-click sort

`CanUserSortColumns` is not set in the current XAML, so the `DataGrid` default (`True`) is in force and a header click asks `ICollectionView` to sort hashtable rows, which phase 1 forbids. Phase 2 keeps header clicks and takes them over:

- Handle the `DataGrid.Sorting` event on every grid, set `e.Handled = $true`, and sort the grid's row list in code.
- Each column carries a sort key name in its `SortMemberPath`. Byte columns sort on the raw `[long]` (`LogicalBytes`, `OwnLogicalBytes`), time columns on ticks, counts on the `[int]`, text ordinal ignore case. The tiebreak is always Name (or Path) ascending ordinal.
- First click sorts descending for numeric and time columns, ascending for text; second click flips; set `Column.SortDirection` so the header glyph matches.
- The chosen sort for a grid persists across drain rebuilds and tab switches until a new scan starts, then returns to the default (logical descending, name ascending).
- Sorting reassigns `ItemsSource`. No `ICollectionView`, no `SortDescriptions`.

Applies to Folder Details, Largest Files, Issues, Top Folders, Extensions, Find, and both Compare grids.

## 6. Navigation and find

### Show in tree

Add a status-bar button, **Show in tree**, next to **Open in Explorer**. Enable it when the current selection resolves to a folder index:

- Folder Details folder row, Top Folders row: that `FolderIndex`.
- Folder Details file row, Largest Files row, Find file row: `FileParentFolderIndices` of that file.
- Issues row: resolve the issue path (below). Disable the button when resolution fails.

`Select-SapwoodFolderInTree` walks parent indices from the target up to root, then expands from the root down with the existing expand helper so lazy nodes exist, selects the target `TreeViewItem`, and sets `SelectedFolderIndex`. That selection already refreshes Folder Details. Scroll the item into view.

If the file list for that folder contains the file, select that grid row after the details grid rebinds. If it does not (truncated issue sample, skipped reparse, file past the memory guard), select the folder and say so in the status text.

### Tree child cap

Expanding a node materializes at most `SapwoodTreeMaxChildrenPerNode = 2000` child items, the top 2,000 by subtree logical bytes in the existing order. When a folder has more, the last item is a placeholder reading `… N more folders — use Find or Folder Details`, and the placeholder is not expandable. Folder Details is not capped; it is virtualized rows, not visuals per node.

When Show in tree targets a child that the cap left out, materialize that one child in front of the placeholder and select it. Do not materialize the rest.

### Tree item tag

`TreeViewItem.Tag` currently holds the folder index as `[int]`, or the placeholder string. Section 9 needs element references on the item as well. Introduce `Get-SapwoodTreeItemFolderIndex` and `Set-SapwoodTreeItemContext` in the **first** step that touches tree items (section 14 step 2), and route every existing `.Tag` read through the getter. Step 5 then changes the stored shape without touching navigation code.

### Path resolution

`Resolve-SapwoodPathToFolderIndex` matches an absolute path against the scan root, then walks one segment at a time from folder index 0 using the child-folder range, ordinal ignore case. A final segment that is not a folder is looked up inside that folder's own-file range by name.

- Match on a folder: return that folder index and file index `-1`.
- Match on a file: return the parent folder index and the file index.
- Root equality: folder 0.
- No match: failure. The status text says the path is not in the scanned results.

Access-denied directories **are** in the model: `AddFolder` runs when the parent lists the entry, before the child's enumerate frame fails and sets its status byte. Resolution succeeds for them and Show in tree lands on the folder with its status visible. Only entries that were never added fail: reparse entries that were skipped, children of an access-denied directory, and files past the memory guard.

Do not build a full path for every folder to answer one click.

### Double-click and Enter

On Folder Details, double-click or Enter on a folder row calls the same select-in-tree path. Double-click or Enter on a file row calls the existing Explorer reveal. On Largest Files and Find, double-click or Enter on a file row reveals the file in Explorer and does not change the tree; Show in tree is the way back to the folder. On Top Folders and on a Find folder row, double-click or Enter selects in tree. On Issues, double-click or Enter runs Show in tree when resolution succeeds.

### Find

Add a **Find** text box and button in the toolbar row, and a **Find** tab for results.

- Match is `[string]::IndexOf(name, term, OrdinalIgnoreCase) >= 0` on `FolderNames` and `FileNames` only. Full paths are not searched. Minimum term length is 2 characters; shorter terms set the status text and do not run.
- Runs on Enter or the button, over the UI snapshot at that moment. It does not re-run on the drain tick. While the scan is Scanning or Cancelling the tab header reads `Find (provisional)` and the result banner says the results are from a running scan.
- Results cap at `SapwoodFindMaxResults = 1000`. The banner says `Showing first 1,000 matches; narrow the term.` when the cap trips. Folders and files are both searched; the search stops at the cap.
- Columns: Name, Kind (`Folder` / `File`), Path, Logical, Modified (file) or Last activity (folder). Path is built per result row with `Get-FolderPath` / `Get-FilePath`, so at most 1,000 path walks per search.
- Default sort is logical bytes descending, then name. Header sort applies.
- Show in tree, Open in Explorer, Copy Path, and Copy list work on Find rows.
- `Ctrl+F` focuses the Find box (section 7).

Find CSV is a new export scope, `CurrentView:Find`, with the term and the cap state in the metadata preamble.

## 7. Summary, progress, identity, recent paths, copy actions, shortcuts

### Summary layout

Replace the summary `WrapPanel` with a two-row grid that fits the 960px minimum window without a wall of wrapped labels.

- First row: logical total in a larger weight, scan state, elapsed, files per second.
- Second row: folder count, file count, an **Issues** button, `Older than 1 year` (section 8), scan identity, current directory, root path.

The Issues button shows the same count text the summary shows today and selects the Issues tab. Current directory and root keep trimming and a tooltip with the full string.

Allocated size stays a short capability label (`Unavailable` on this edition), not a second hero number.

Drop the **Root coverage** label. Provisional percents remain on grid rows and on the Largest Files tab header while the state is Scanning or Cancelling.

### Progress

`ScanProgressBar` is never updated. A directory walk has no known total, so do not invent a percent.

- While state is Scanning or Cancelling, `IsIndeterminate` is true.
- In every other state, `IsIndeterminate` is false and `Value` is 0.

### Clocks and rate

The worker scan-start tick (section 8) is the single clock for elapsed time, rate, and age. The UI's current lazy `ScanStartedUtc`, set on the first drain, is removed.

The worker puts `ScanFinishedUtcTicks` (`[DateTime]::UtcNow.Ticks` after traversal returns) on the terminal message. The UI stores it on the window context; elapsed time and the rate freeze at that instant. Headless JSON, diagnostics, and the snapshot header carry it.

**Files/s** is `fileCount / elapsedSeconds` once elapsed time is at least one second. Before that, the field shows `—`. It counts files retained, not directory entries that were skipped, and the label says `files/s`, not entries, so it is not confused with the phase 1 throughput target.

### Identity

When a scan starts, on the UI thread, read `[System.Security.Principal.WindowsIdentity]::GetCurrent().Name` into the window scan context. Show it in the summary as `Scanning as DOMAIN\user`. Copy it into Help/About runtime lines, the diagnostics dump, CSV metadata (`# ScanIdentity:`), the copy-summary text, and the snapshot header.

This is the process identity. The script still does not elevate, impersonate, or prompt for credentials. AccessDenied rows stay as they are; the identity sits next to the issue count so the operator can see which account to relaunch under.

### Recent paths

Keep `RootPathTextBox` as a `TextBox`. Tests and the browse/scan handlers already use that name and type. Add a **Recent** dropdown beside Browse.

- Store at most 10 paths on the window context.
- Insert a path when a scan actually enters Scanning, not when validation fails.
- Most recent first. Dedupe with ordinal ignore case.
- Choosing an item writes `RootPathTextBox.Text` and does not start a scan.
- The list dies with the process. Do not write it to disk.

### Copy list

Add **Copy list** beside **Copy Path**. Build plain text, one full path per line, no CSV quoting, and pass it to `Set-SapwoodClipboardText`.

- When the active grid has a selection, copy those rows (folders and files). Issue rows copy the issue path.
- When nothing is selected, copy the rows currently in the active grid, in grid order.
- Cap at 100 paths either way. If there are more, copy the first 100 and set the status text to the cap.
- Help/About has no row paths. The button is disabled there.

**Copy Path** stays single-selection and unchanged.

### Copy summary

Add **Copy summary** beside Copy list. It is enabled whenever a scan has results (same states as CSV export). It copies plain text, one fact per line, for pasting into a ticket:

```
Sapwood summary
Root:            \\server\share\projects
State:           CompletedWithIssues (partial: no)
Scanned as:      DOMAIN\user
Started:         2026-10-21 18:02:11 +02:00
Finished:        2026-10-21 18:09:40 +02:00  (7m 29s, 41,200 files/s)
Logical total:   1.82 TiB (2,001,234,567,890 bytes)
Folders / files: 84,120 / 1,912,440
Older than 1y:   1.21 TiB (66%)
Last activity:   2026-10-19 07:14 +02:00
Issues:          14 (AccessDenied 12, ReparseSkipped 2)
Allocated size:  Unavailable on this edition
```

Values that are provisional carry ` (provisional)`. No paths beyond the root are included.

### Keyboard shortcuts

Handle `PreviewKeyDown` on the main window. No `KeyBinding`/`ICommand`; a `RoutedCommand` would need `CommandBinding` wiring per control and still gains nothing over one handler. Each shortcut runs the same handler the button runs and respects the button's enabled state.

| Key | Action |
|---|---|
| `F5` | Scan (when the Scan button is enabled) |
| `Esc` | Cancel (when the Cancel button is enabled); otherwise no-op |
| `Ctrl+F` | Focus the Find box and select its text |
| `Ctrl+E` | Open in Explorer for the current selection |
| `Ctrl+T` | Show in tree for the current selection |
| `Ctrl+Shift+C` | Copy Path (plain `Ctrl+C` stays the `DataGrid` default cell copy) |

Shortcuts do nothing while a modal dialog or the Compare window owns focus. Help/About lists them.

## 8. Age and last activity

Age answers whether a large folder is live data or abandoned. It uses `FileUtcTicks`, which the scan already stores. It does not touch file contents.

### Clock

At the start of `Invoke-SapwoodScanTraversal`, before the root enumerate frame runs, read `[DateTime]::UtcNow.Ticks` into a local `[long]`. Pass that value into the own-file aggregate. Put it on every batch `Counts` as `ScanStartedUtcTicks`. The UI stores the first value it sees on the window context and uses it for elapsed time, files/s, and age labels.

Do not place this tick on the compact model. The list copier would try to clone it.

Headless and UI totals use the worker tick so they match.

"Older than 1 year" means 365 days of ticks before that instant, not a calendar anniversary.

### Buckets

| Index | UI name | Condition |
|---|---|---|
| 0 | `< 30d` | `age < 30 days`, including ticks up to `scanStart + 1 day` |
| 1 | `30d–1y` | `30 days <= age < 365 days` |
| 2 | `1y–3y` | `365 days <= age < 1095 days` |
| 3 | `> 3y` | `age >= 1095 days` |
| 4 | `Unknown` | ticks `0`, or ticks greater than `scanStart + 1 day` |

Day length is `864000000000` ticks. Bucket edges and the one-day future tolerance (`SapwoodAgeFutureToleranceTicks`) are constants next to the other script constants. The tolerance exists because files are written during a scan and file servers run a little ahead; those are new files, not unknowns. A timestamp more than a day in the future is a broken clock and is reported as Unknown.

### Storage and rollup

Five `List[long]` properties on the compact model, subtree only:

- `FolderAgeSubtreeBytes0` through `FolderAgeSubtreeBytes3`, and `FolderAgeSubtreeBytesUnknown`

Own-folder age buckets are stored nowhere: no view in this PRD displays them, and they would only be rollup intermediates. `Add-SapwoodFolderOwnFileAggregate` adds the file's logical bytes straight into the folder's own subtree slot for the chosen bucket. `Invoke-SapwoodCloseFolderRollup` adds the closed folder's five subtree values into the parent's five slots. Same `[long]` locals as the existing rollup. Status bytes stay isolated.

**Provisional convention change (touches phase 1 rollup).** Today the subtree logical slot excludes a folder's own files until the folder closes. Age would then disagree with logical bytes on every open folder (an open folder's age buckets could sum to more than its provisional subtree logical). Rather than carry two conventions, phase 2 aligns logical bytes and file counts with age: `Add-SapwoodFolderOwnFileAggregate` also adds the file's bytes to `FolderSubtreeLogicalBytes[f]` and `1` to `FolderSubtreeFileCounts[f]`, and `Invoke-SapwoodCloseFolderRollup` stops adding own values at close (the slot already holds them) and only propagates into the parent. Final totals are unchanged, so every phase 1 total test still passes unmodified. Provisional totals get better: an open directory's subtree figure grows live, and the open-folder requeue in section 1 carries it to the UI. `FolderOwnLogicalBytes` and `FolderOwnFileCounts` stay; the Top Folders view (section 11) and headless JSON read them.

Five lists at 100,000 folders are about 4 MiB. Do not pack buckets into one list: the drain syncs one index per list, and a packed stride would skip or tear.

### Last activity

Add `FolderSubtreeNewestUtcTicks` (`List[long]`, initial `0`). The own-file aggregate sets it to `max(current, fileTicks)` for ticks that landed in buckets 0–3; Unknown ticks do not participate. Close rollup propagates `max` into the parent. A folder whose subtree has only Unknown ticks or no files keeps `0`, displayed blank.

This is the single clearest "is anyone still writing here" signal and costs one list.

### Display

- Summary second row: `Older than 1 year` is root subtree buckets 2 plus 3, formatted with `Format-SapwoodBinarySize`, followed by the percent of root. While scanning, suffix ` (provisional)`.
- Folder Details gains **Stale (>1y)** and **Last activity** columns (section 5).
- The tree item tooltip (section 9) shows all five subtree buckets and last activity for that folder.
- Help/About states the bucket edges, the future tolerance, the scan-start reference, and that the figures are logical bytes.

Headless JSON gains the scan-start tick, the scan-finish tick, the five root subtree bucket totals, and the root newest tick.

## 9. Tree percent bar

`Get-SapwoodFolderTreeHeaderText` returns a string, and the drain assigns it to `TreeViewItem.Header`. Replace that assignment with a small visual, built only for nodes the tree has already materialized. Do not create a visual per file.

Header layout, fixed and updated in place:

- A text block with the folder name.
- A text block with the subtree logical size.
- A track 72 device-independent pixels wide. The fill width is `track * bytes / denominator`, clamped to the track.

Denominator is the parent folder's subtree logical bytes. For the root, the denominator is the root. When the child's subtree is greater than the parent's (parent still open and lagging a batch), use the child's subtree as the denominator so the fill stays inside the track. While Scanning or Cancelling, the tooltip starts with `Provisional`.

Store the text blocks and the fill element in the item context from section 6 (`Set-SapwoodTreeItemContext`), beside the folder index. Each drain tick updates text and width on those references for folder indices in the batch's update set only. Rebuilding the header visual every tick flickers and drops expand state.

Tooltip text is the full folder path, the subtree logical size, percent of parent, last activity, and the five age buckets from section 8.

Child order stays subtree logical descending, then name, under the cap from section 6.

## 10. Extensions

Extension rollup answers whether a tree is logs, backups, or database files. The key is the file name only.

### Key

`Get-SapwoodFileExtensionKey`:

- Take the substring after the last `.` when that dot is not the first character.
- Invariant-culture lower case.
- No dot, a trailing dot, or a dot only in the first character (`.bashrc`): key `(none)`.
- Key longer than 32 characters, or a key containing a control character: count it as `(other)`.
- At most 512 distinct keys besides `(other)`. The 513th new key and every new key after that increment `(other)` and set a truncated flag. Existing keys still update.

Logical bytes and file counts for a key use `[long]` byte totals and `[int]` counts. Unknown allocation is not part of this table.

### Where it lives

The rollup is two dictionaries on the worker state (`Dictionary[string,long]` bytes, `Dictionary[string,int]` counts) plus the truncated flag. Update them inside the file-add path, next to the own-file aggregate, not in a second pass.

Do not put the dictionaries on the compact model.

### Publishing cadence

`Send-SapwoodWorkerBatch` runs every 256 processed entries, which is about 80 batches per second at the phase 1 throughput target. Do not copy the dictionaries on every batch. Publish them on the same cadence as the heap snapshot (`Update-SapwoodHeapSnapshotThrottle` already decides when `IncludeHeapSnapshot` is true) and always on the final forced batch. When published, the copy is `[Dictionary[string,long]]::new($source)` and `[Dictionary[string,int]]::new($source)`, one .NET call each, never a PowerShell `foreach` over entries.

The batch `Counts` carries `ExtensionRollupBytes`, `ExtensionRollupCounts`, `ExtensionRollupTruncated`, and `ExtensionRollupIncluded`. The UI replaces its last copy only when `ExtensionRollupIncluded` is true. Headless JSON includes the maps and the flag.

### Extensions tab

Add an **Extensions** tab.

- Default scope is the whole scan: one row per key, sorted by logical bytes descending, then key ascending. Columns: Extension, Logical, Files, % of Root. `% of Root` uses the same provisional labeling as Largest Files while the scan is running.
- When the truncated flag is set, a banner says further extensions are grouped into `(other)`.
- A scope control switches to **This folder**. That view sums the selected folder's own-file range only (names and logical bytes). It runs when the tab is selected and the selected folder changes, not on every drain tick.
- If the selected folder's own-file count is above 100,000, do not aggregate automatically. Show a **Summarize this folder** button.
- A third scope, **This folder and subfolders**, walks descendant folders through the child-folder range and sums each folder's own-file range. Budget is 200,000 files, checked against the folder's subtree file count before the walk starts. Above the budget, the automatic pass does not run; the button is shown, and activating it still refuses with a status line that tells the operator to pick a smaller folder or use the whole-scan rollup. The whole-scan rollup is the worker dictionary, which is the root's full total. The UI must say which scope produced the rows.
- Subtree walk uses the child-folder range and the own-file range. It does not call `Get-FilePath` per file and does not scan `FolderParentIndices`.
- Header sort applies.

Extensions CSV is a new export scope, `CurrentView:Extensions`, with the scope name in the metadata preamble and raw byte values in the rows.

## 11. Top Folders

Byte totals hide the other cleanup target: a folder holding a million tiny files. Add a **Top Folders** tab with three scopes, computed from folder lists already in the model.

| Scope | Set | Order |
|---|---|---|
| **Largest own size** | All folders | `FolderOwnLogicalBytes` descending, name |
| **Most own files** | All folders | `FolderOwnFileCounts` descending, name |
| **Empty** | Folders with own files `0`, subtree files `0`, subtree folders `0`, status OK | Path ascending ordinal |

Own means files directly inside the folder, not descendants. That is what points at the directory an operator would actually act on.

- Cap at `SapwoodTopFoldersMaxRows = 1000`. Selection is an `[int[]]` index array over the UI folder lists sorted in process (or a `PriorityQueue[int,long]` of size 1,000 for the two ranked scopes). No pipeline.
- Columns: Path, Own logical, Own files, Subtree logical, Subfolders, Last activity, Status. Path is built per shown row only.
- The view is computed when the tab is selected, when the scope changes, and when a terminal state arrives. While Scanning or Cancelling it is not recomputed per drain tick; a **Refresh** button on the tab recomputes on demand, and the tab header reads `Top Folders (provisional)`.
- Empty is meaningful only for closed folders. While scanning, the Empty scope says so in its banner and excludes the open folder and its ancestors (they have not closed; their subtree counts are not final). The Empty count shown in the tab banner is the number of rows that qualified, capped or not, so the operator sees `4,812 empty folders (showing 1,000)`.
- Show in tree, Open in Explorer, Copy Path, Copy list, and header sort work on these rows.

Top Folders CSV is a new export scope, `CurrentView:TopFolders`, with the scope name and the cap state in the metadata preamble.

## 12. Snapshots, compare, and export scopes

A snapshot is a folder-totals file the operator saves on purpose, or that a headless run writes to a path the operator passed. It is the input to a later compare. It is not a way to reopen the tree, the file lists, or the issue sample.

### Format

A snapshot is a machine-read data file, not a spreadsheet export. The rules differ from CSV export in three ways, and the writer and parser are separate functions from the export writer:

- **No formula prefix.** The export helper prefixes `'` to cells beginning with `=`, `+`, `-`, `@`, tab, or CR. Applying it here turns a folder named `-old` into `'-old`, and Compare → Use current scan then reports it as Removed plus Added. The snapshot writer quotes with RFC 4180 only: a cell is wrapped in double quotes when it contains a comma, a double quote, CR, or LF, and embedded double quotes are doubled.
- **Own parser.** The script has no CSV reader, and `Import-Csv` cannot handle the comment preamble or two tables in one file. Add `Read-SapwoodSnapshotFile`, an RFC 4180 reader: handles quoted commas, doubled quotes, and CR/LF inside quotes; rejects an unterminated quote with a line number.
- **Extension `.fsnap`.** The dialog filter is `Sapwood snapshot (*.fsnap)`. The content is still CSV-structured text an operator can open in a text editor, but it does not invite Excel to open a two-table file as if it were an export.

Header, one `# ` comment per line, `key: value`:

| Field | Value |
|---|---|
| `SapwoodSnapshot` | `1` |
| `ScanId` | Existing scan GUID |
| `RootPath` | Scan root |
| `ScanState` | State name |
| `PartialResults` | `true` or `false` |
| `ScanStartedUtc` | Worker scan-start tick, ISO 8601 |
| `ScanFinishedUtc` | Worker finish tick, ISO 8601; empty while the scan is still running |
| `SavedUtc` | UTC now at save, ISO 8601 |
| `ScanIdentity` | Section 7 identity, or empty when produced headless |
| `AllocationCapability` | `Unavailable` or `Available` |
| `AgeReferenceUtc` | Same instant as `ScanStartedUtc` |
| `AgeBucketDays` | `30,365,1095` |
| `AgeFutureToleranceDays` | `1` |
| `ExtensionTruncated` | `true` or `false` |

Then a `# Folders` line and folder rows:

`RelativePath, SubtreeLogicalBytes, SubtreeFileCount, SubtreeFolderCount, OwnLogicalBytes, OwnFileCount, Age0Bytes, Age1Bytes, Age2Bytes, Age3Bytes, AgeUnknownBytes, NewestWriteUtcTicks, Status`

Relative path `.` is the root. Status is the status byte's display name.

Then a `# Extensions` line and rows: `Extension, LogicalBytes, FileCount`, one per key including `(none)` and `(other)`.

Build paths in one forward pass before writing: `path[0]` is `.`, and `path[i]` is `path[parent]` joined to `FolderNames[i]` with `\`. Folder indices are assigned in traversal order, so a parent index is always lower than its children, and one pass suffices. Do not walk to the root once per folder.

### Save (GUI)

Add **Save snapshot…** on Help/About, next to the diagnostics button. Enable it in the same states as CSV export (a model is loaded, state is not Idle or FailedBeforeStart).

Write through `SaveFileDialog`, UTF-8 with BOM, CRLF, overwrite confirmation. Suggested file name is `Sapwood_<rootLeaf>_<yyyyMMdd-HHmm>.fsnap`, where `rootLeaf` is the drive letter for a drive root (`C:\` → `C`), `server-share` for a UNC share root, otherwise the last path segment, with characters from `[IO.Path]::GetInvalidFileNameChars()` replaced by `_`.

Saving walks the UI snapshot (`UiModelLists` and the latest extension copy) so a save during Scanning is a consistent drain snapshot, marked partial with an empty `ScanFinishedUtc`. The save runs on the UI thread. The status line says it is writing. Do not take a new snapshot from the worker directly.

The save function, `Write-SapwoodSnapshotFile`, accepts a model (or model lists), an extension rollup, and a metadata hashtable, so a Pester test can write a file without WPF.

### Save (headless)

Add an **optional** switch, `-SnapshotPath <file>`, honoured only with `-Headless`. After traversal the headless runner calls `Write-SapwoodSnapshotFile` with the final model, the final extension rollup, and the headless metadata (empty identity, headless state). Headless has no dialog, so the file is overwritten without a prompt; the parent directory must already exist, and a failure to write is reported in the JSON summary as `snapshotError` and does not change the scan state. The JSON summary gains `snapshotPath` when a file was written.

This is what makes Compare useful in practice: an operator can wire the existing launch command into their own scheduled task and get a weekly baseline. The script registers nothing and no switch is required.

### Compare

Add **Compare snapshots…** on Help/About. It opens a second window from a XAML string in this script, using the same loaded assemblies. The main scan stays as it is.

The window offers:

- **Baseline** file, via open dialog.
- **Current** source: either another file, or **Use current scan**. Use current scan builds the same folder and extension tables from the UI snapshot in memory, without a round trip through disk. It is enabled only in a terminal state with results (Completed, CompletedWithIssues, CancelledPartial, FailedPartial). While Scanning or Cancelling it is disabled with a tooltip that says to wait or save a snapshot; a moving current side would make every result stale as it is rendered.

Parser rejects a missing `SapwoodSnapshot` version, a version other than `1`, or a folder row with the wrong column count. The window shows the parser message and does not show a half-built grid.

When the two root paths differ, ask before continuing. Continuing compares by relative path. Cancelling leaves the window open with no result grid.

Match key is the relative path, ordinal ignore case. Delta is current minus baseline.

Result columns: Relative path, Baseline bytes, Current bytes, Delta bytes, Baseline files, Current files, Delta files, Change. Change is `Added`, `Removed`, `Grew`, `Shrank`, or `Unchanged`.

The grid defaults to hiding `Unchanged`. A checkbox shows them. A summary line above the grid shows both roots, both partial flags, both scan-start times, folder counts, and the total logical delta of the two roots. Default sort is absolute delta bytes descending, then relative path. Header sort applies.

Compare does not load file records. Two snapshots of 100,000 folders are the memory bound to design for.

**Export compare CSV** writes the visible filter (unchanged included or not, and the metadata says which) with the same CSV rules as the rest of the app, formula prefix included, because that file is an export.

Extension tables are shown as a second grid in the compare window: key, baseline bytes, current bytes, delta bytes. Keys present on only one side use `0` on the other. This grid is not folded into the folder grid.

### Export selected subtree

Add **Export subtree…** beside **Export CSV** in the status bar. It is enabled when a folder is selected in the tree or in Folder Details and results are loaded.

The scope is `SelectedSubtree`: one row per folder for the selected folder and every descendant, found through the child-folder range, in traversal order. Columns match the Help/About folder-totals CSV plus the age, last-activity, and own columns from the snapshot folder table, with full paths built in one forward pass over the subtree. The metadata preamble names the selected folder's full path and the subtree's folder count. This file goes through the normal export writer, formula prefix included.

This is the hand-off artifact: the operator selects the folder somebody else owns and sends them the totals for it, not the whole scan.

### Export scope list

After this phase the Export CSV scopes are: `CurrentView:FolderDetails`, `CurrentView:LargestFiles`, `CurrentView:Issues`, `CurrentView:Extensions`, `CurrentView:TopFolders`, `CurrentView:Find`, `FolderTotals` (Help/About), `SelectedSubtree`, and `Compare`. Every export carries `# ScanIdentity:`, `# ScanStartedUtc:`, and `# ScanFinishedUtc:` in the preamble in addition to the phase 1 fields.

## 13. Help, diagnostics, and headless summary

Help/About gains short paragraphs for: the own-file view versus subtree totals, age bucket edges, the future tolerance and the scan-start clock, last activity, extension keys and the `(other)` cap, the tree bar as percent of parent and the child cap, Top Folders own-versus-subtree, Find's name-only match and cap, snapshot meaning and the `.fsnap` format, the headless `-SnapshotPath` switch, the identity line, and the keyboard shortcuts. Keep the phase 1 accounting, reparse, partial-result, and shutdown text.

The diagnostics dump gains scan identity, worker scan-start and scan-finish times, files/s, extension truncation, root age-bucket totals, root last activity, tree child cap hits, and the Find/Top Folders cap state. It still must not list scanned paths.

Headless JSON gains: `scanStartedUtcTicks`, `scanFinishedUtcTicks`, five root age subtree totals, `rootNewestWriteUtcTicks`, extension byte map, extension count map, `extensionTruncated`, and `snapshotPath` / `snapshotError` when `-SnapshotPath` was given. Existing fields stay.

## 14. Implementation order

Build in this order. Later items assume the slices and the new lists are already in the drain name arrays.

1. **Slices, requeue, and Folder Details rebuild.** Own-file and child-folder start/count lists; `-OnFolderEnumerateStarted`; parent and open-folder requeue in the worker; range helpers with the reader rule; invariant test with the interleaved fixture; row builder and child lookup use the slices; both `Sort-Object` calls leave the UI path.
2. **Columns, Modified, tree item context accessors, Show in tree, tree child cap, double-click, Enter, issue path resolution.**
3. **Summary layout, indeterminate progress, worker clocks and files/s, identity, Recent dropdown, Copy list, Copy summary, keyboard shortcuts.**
4. **Age lists with the aligned provisional convention, last activity, summary figure, Stale and Last activity columns, headless totals.**
5. **Tree header bar and tooltip.** The bar needs subtree bytes; the tooltip needs age totals and last activity.
6. **Header-click sort** across the existing grids. Later tabs are born with it.
7. **Extension rollup, publishing cadence, tab, budgets, CSV scope.**
8. **Find box and tab, Top Folders tab, their CSV scopes.**
9. **Snapshot writer and parser, headless `-SnapshotPath`, compare window, Export subtree.** The writer needs age lists, last activity, and the extension copy, so it is last.

Each step keeps the phase 1 headless fixture tests passing: logical totals, hidden and system files, reparse skip, access denied, and cancel. Step 4 changes provisional subtree values but not final ones; any phase 1 test that asserted a mid-scan subtree value excluding own files is updated in that step and the change is called out in the task. New tests are added beside the existing ones, not instead of them.

## 15. Acceptance tests

Pester for behavior, with the existing pytest wrappers invoking that Pester. UI tests that need WPF stay STA, following the current UI test projects. Headless tests cover accounting so a UI failure is not the only proof.

Slices and requeue:

- Interleaved fixture from section 4 satisfies both slice invariants for the parent, the child, and the grandchild.
- An empty folder has own-count 0 and child-count 0, and the row builder reads neither list for it.
- Cancel mid-directory: the partial slices match the records added, and records of already-finished folders still satisfy the invariants.
- Reader rule: with a UI list copy that lags the worker (file list shorter than `start + count`), the range helper returns only the synced run and does not index past `Count`.
- Folder Details for a selected child does not iterate indices outside that child's slices. A counter wrapped around the range helpers is enough; do not require a two-million-file UI run.
- A batch emitted while a directory is open includes that directory's index in `FolderIndexUpdates`; a batch emitted after a close includes the closed index and its parent.
- `Get-SapwoodImmediateChildFolderIndices` returns the same order as before for the existing fixtures and contains no `Sort-Object` (static scan).

Grids, sort, and navigation:

- Folder Details shows Files, Subfolders, Compressed/Sparse, Status, Modified, Last activity, and Stale. A folder Modified cell is empty. A file with ticks `0` is empty. A known UTC tick renders in local time with an offset.
- Largest Files shows Modified for the same tick.
- Clicking the Logical header on Folder Details reorders rows ascending on `LogicalBytes` (second click) with `e.Handled` set and no `SortDescriptions` on the view; a subsequent drain rebuild keeps that order; a new scan resets it.
- Show in tree on a large-file row expands ancestors and selects the parent folder.
- Show in tree on an issue path for an access-denied directory selects that folder.
- An issue path that was never added leaves the tree selection unchanged and sets a status message.
- A folder with 2,500 children materializes 2,000 items plus one placeholder; Show in tree on child 2,300 materializes exactly one more item and selects it.
- Double-click a folder row selects it. Double-click a file row invokes the Explorer launcher with the existing argument list (test override, no real Explorer required).

Find:

- `Report` matches `report.log` and `REPORTS` but not `repor`; a one-character term does not run.
- A fixture with 1,200 matching names returns 1,000 rows and the cap banner.
- A Find folder row's Show in tree selects that folder; a Find file row's Show in tree selects its parent.

Summary, clocks, and clipboard:

- During Scanning the progress bar is indeterminate. After Completed it is not, and its value is 0.
- Files/s uses the worker start tick and the retained file count, and the displayed elapsed and rate do not change after the terminal state arrives.
- `ScanFinishedUtcTicks` on the terminal message is at or after the last file's processing and is present in headless JSON.
- Summary identity equals `WindowsIdentity.GetCurrent().Name` captured at scan start.
- Two successful scans in one window produce a Recent list of two paths, newest first, without a file written to disk.
- Copy list with no selection writes every row when the grid has fewer than 100 rows, and 100 with a status message when it has more.
- Copy list with 150 selected rows writes 100 lines and a status message.
- Copy summary text contains the root, state, identity, both times, totals, older-than-1y, last activity, and issue counts, and contains no path other than the root.
- `F5` with Scan enabled starts a scan; `Esc` while Scanning cancels; `Ctrl+F` moves keyboard focus to the Find box; `Esc` in Idle does nothing.

Age and last activity:

- Fixtures with last-write times on each side of 30, 365, and 1095 days land in buckets 0–3. Ticks `0` land in Unknown and do not move the other buckets.
- A file written 6 hours after scan start lands in bucket 0; a file 3 days after scan start lands in Unknown.
- A parent folder's subtree bucket equals its own files plus a child's files after close, and, while the parent is open, already includes its own files seen so far (aligned convention).
- Final `FolderSubtreeLogicalBytes` and `FolderSubtreeFileCounts` on every phase 1 fixture are unchanged by the convention change.
- A `[long]` sum above 2 GiB in one bucket stays a `[long]` (the phase 1 promotion test, applied to an age list).
- `FolderSubtreeNewestUtcTicks` on a parent equals the max over its subtree, ignores Unknown ticks, and is `0` for a folder with only Unknown files.
- Headless JSON root buckets and root newest tick equal the in-memory subtree lists.

Tree bar:

- A materialized node with parent subtree 100 and child subtree 25 has fill width 18 when the track is 72.
- A child whose subtree exceeds the parent fills the track and does not exceed it.
- Expanding one node does not create visuals for grandchildren.
- A drain tick whose update set does not include a node leaves that node's header elements untouched (reference equality).

Extensions:

- `report.log` and `REPORT.LOG` share `log`. `.gitignore` and `README` share `(none)`.
- The 513th distinct key increments `(other)` and sets the truncated flag. Bytes for the first 512 keys stay exact.
- Over a 5,000-file fixture, the number of batches with `ExtensionRollupIncluded = true` is at most the number of heap-snapshot batches plus one, and the final batch includes it.
- This-folder scope equals the sum of the own-file range and ignores a child folder's files.
- Subtree scope over the budget does not run the aggregation until the operator asks, and then refuses with a status message.
- Extensions CSV has the scope preamble, raw bytes, and a quoted formula-like extension if a key is ever built that starts with `=` (a unit test of the CSV writer with a forced key is enough).

Top Folders:

- Largest own size ranks a folder with 10 own files of 1 MiB above a folder whose only bytes are in a child.
- Most own files ranks a folder with 50,000 zero-byte files first.
- Empty lists a closed leaf with no entries and does not list an access-denied folder or, while scanning, the open folder.
- A fixture with 1,500 empty folders shows 1,000 rows and a banner count of 1,500.

Snapshots and compare:

- A saved file round-trips through `Read-SapwoodSnapshotFile`: root path, partial flag, folder relative paths, subtree and own bytes, five age totals, newest ticks, status, extension rows.
- A folder named `-old` and a folder named `a,b"c` round-trip byte-for-byte (no formula prefix, RFC 4180 quoting) and compare as `Unchanged` against the current scan.
- The parser rejects an unterminated quote with a line number, a missing version, version `2`, and a folder row with 12 columns.
- Compare of two fixtures reports Added, Removed, Grew, and Shrank. Unchanged rows are absent until the checkbox is on.
- Different root paths do not produce a grid until the relative-path confirm returns yes (test override).
- Current-scan compare matches a snapshot just saved from that scan, with delta 0, without reading the file lists back.
- Use current scan is disabled while a test scan is held in Scanning and enabled after it completes.
- Headless `-Headless -SnapshotPath` writes a parseable file whose folder totals equal the JSON summary; a missing parent directory yields `snapshotError` in JSON and the scan state is unchanged; the switch is absent from the required-parameter set.
- Suggested snapshot file name for root `\\srv\share\proj` begins `Sapwood_srv-share_` and for `D:\` begins `Sapwood_D_`.
- Export subtree for a selected child contains exactly that child and its descendants, with full paths, and not its siblings.

Phase 1 regression, still required on the same fixtures as today:

- Logical totals, including hidden and system files.
- Link reparse points skipped. Non-link reparse counted and flagged.
- Access denied is an issue, not an empty folder.
- Cancel leaves `CancelledPartial` and keeps rows already retained.
- No new assembly loads and no compilation, under the existing static compliance scan.
