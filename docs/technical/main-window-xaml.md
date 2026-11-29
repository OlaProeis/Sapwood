# Main window WPF XAML layout

The GUI shell layout lives in the **WPF XAML** section of `Sapwood.ps1` as an embedded document before UI construction and event handlers. Task 21 delivers structure only: no event handlers, no `INotifyPropertyChanged` bindings.

## Access

| Symbol | Role |
|--------|------|
| `$script:SapwoodMainWindowXaml` | Full XAML string (single-quoted here-string) |
| `Get-SapwoodMainWindowXaml` | Returns the same string for tests and later `XamlReader` load |

Production load happens in `New-SapwoodMainWindow` after preflight (see `docs/technical/ui-shell-boot.md` and `docs/technical/preflight.md`).

## Layout (PRD §6)

- **Toolbar:** `RootPathTextBox`, `BrowseButton`, `ScanButton`, `CancelButton` — `AutomationProperties.Name` on inputs and actions.
- **Summary row:** `SummaryTotalLogicalText`, `SummaryTotalAllocatedText`, `SummaryFolderCountText`, `SummaryFileCountText`, `SummaryScanStateText`, `SummaryScanRootText`, `SummaryProvisionalPercentText`, `SummaryElapsedText`, `SummaryCurrentDirectoryText`, `SummaryIssuesText`. Drain wiring is `docs/technical/summary-panel.md` and `docs/technical/ui-queue-drain.md`.
- **Main pane:** `FolderTree` (left), `GridSplitter`, `TabControl` with:
  - **Folder Details** — `FolderDetailsGrid` (Name, Logical, Allocated, % of Root, Flags)
  - **Largest Files** — `FilesGrid` (Path, Logical, Allocated, % of Root, Flags)
  - **Issues** — truncation banner, `IssuesGrid` (Timestamp, Category, Operation, Path, Message), `IssuesPathDetailText` (see `docs/technical/issues-view.md`)
  - **Help/About** — `HelpAboutTextBlock` in a `ScrollViewer` (content from `Get-SapwoodHelpAboutText`; see `docs/technical/help-about.md`)
- **Status bar:** `ScanProgressBar`, `StatusTextBlock`, `OpenInExplorerButton`, `CopyPathButton`, `ExportCsvButton`.

## DPI and fonts

The root `Window` sets `UseLayoutRounding`, `SnapsToDevicePixels`, and ClearType-friendly `TextOptions`. Font is **Segoe UI** at 12pt (explicit family/size). `{x:Static SystemFonts.*}` markup is avoided because `[System.Windows.Markup.XamlReader]::Parse` fails when setting `FontFamily` from those keys in a parse-only context (no application resource scope).

## Tests

- `tests/WpfXaml.Tests.ps1` — dot-sources the script, parses XAML in a dedicated **STA runspace**, asserts `RootPathTextBox`, `ScanButton`, `FolderTree`, and `FilesGrid` via `Window.FindName`.
- `tests/test_task21_wpf_xaml.py` — static checks on the embedded document plus pytest bridge invoking Pester with **pwsh -STA**.
