# Main window keyboard shortcuts

PRD §7 keyboard shortcuts use a single **`PreviewKeyDown`** handler on the main window. There are no **`KeyBinding`** or **`ICommand`** implementations.

## Wiring

| Piece | Role |
|-------|------|
| `Invoke-SapwoodRegisterMainWindowEventHandlers` | Registers `$Window.Add_PreviewKeyDown($previewKeyDownHandler)` after path-action buttons |
| `Invoke-SapwoodUiHandleMainWindowPreviewKeyDown` | Maps keys to the same handlers as toolbar buttons; returns `$true` when the shortcut was handled (sets `KeyEventArgs.Handled`) |
| `Initialize-SapwoodUiMainWindowShortcutHandlerRefs` | One-time script-scoped cache of Scan/Cancel/Copy Path/Explorer/Show-in-tree handler function refs |
| `Test-SapwoodUiMainWindowKeyboardShortcutFocusAllowed` | Skips shortcuts when keyboard focus is on another top-level window (modal dialog, future Compare window) |
| `Invoke-SapwoodUiTryFocusFindTextBox` | `Window.FindName('FindTextBox')`; `Keyboard.Focus` + `SelectAll`; no-op when the control is missing (Find tab ships later) |

The handler accepts either **`-KeyEventArgs`** (live UI) or **`-Key` / `-KeyboardModifiers`** (Pester). Live events read modifiers from **`KeyEventArgs.KeyboardDevice.Modifiers`** (`None` when the device is missing). `KeyEventArgs` has no `KeyboardModifiers` property; assigning that missing value to the `[ModifierKeys]` parameter throws and exits `Dispatcher.PushFrame`, which is what crashed typing in Find.

## Shortcuts

| Key | Action | Enablement |
|-----|--------|------------|
| F5 | `Invoke-SapwoodUiHandleScan` | `ScanButton.IsEnabled` |
| Esc | `Invoke-SapwoodUiHandleCancelScan` | `CancelButton.IsEnabled` |
| Ctrl+F | Focus Find box | `FindTextBox` present and focusable |
| Ctrl+E | `Invoke-SapwoodUiHandleOpenInExplorer` | `OpenInExplorerButton.IsEnabled` |
| Ctrl+T | `Invoke-SapwoodUiHandleShowInTree` | `ShowInTreeButton.IsEnabled` |
| Ctrl+Shift+C | `Invoke-SapwoodUiHandleCopyPath` | `CopyPathButton.IsEnabled` |

Plain **Ctrl+C** is intentionally not overridden so DataGrid cell copy stays the default.

Compare window shortcuts are out of scope for this handler.

## Help/About

The keyboard list is part of **`$script:SapwoodHelpAboutTextResource`** (see `docs/technical/help-about.md`).

## Related docs

- Scan/Cancel behavior: `docs/technical/ui-scan-state-machine.md`, `docs/technical/cancel-ux.md`
- Path actions: `docs/technical/path-action-toolbar.md`, `docs/technical/show-in-tree.md`
- Grid Enter navigation (separate handlers): `docs/technical/grid-navigation.md`

## Tests

- `tests/KeyboardShortcuts.Tests.ps1` — STA: F5 starts hosted scan stub, Esc cancels while Scanning / no-op Idle, Ctrl+F on registered `FindTextBox`
- `tests/test_phase2_24_keyboard_shortcuts.py` — handler presence, Help resource grep, Pester runner
