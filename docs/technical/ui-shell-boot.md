# WPF shell boot (UI construction)

After preflight succeeds, the interactive path builds the main window from embedded XAML and runs the WPF message loop on the **STA** host thread. Scan workers and UI drain timers are wired in later milestones.

## Entry flow

| Step | Function | Notes |
|------|----------|--------|
| 1 | `Invoke-SapwoodEntryPoint` | Skips GUI when `-Headless` or `SAPWOOD_TEST=1` (see `docs/technical/headless-scan.md`) |
| 2 | `Invoke-SapwoodPreflight` | PS 7.4+, FullLanguage, **STA**, WPF assemblies (see `docs/technical/preflight.md`) |
| 3 | `Invoke-SapwoodGuiEntryPoint` | Parses XAML, runs `[System.Windows.Application]::Run($window)` |

Launch for the GUI path (also in the script header comment):

```text
pwsh.exe -NoProfile -STA -File .\Sapwood.ps1
```

## UI construction APIs

| Symbol | Role |
|--------|------|
| `New-SapwoodMainWindow` | `XamlReader::Parse` on `Get-SapwoodMainWindowXaml`; registers toolbar event handlers; returns `[System.Windows.Window]` |
| `Invoke-SapwoodGuiEntryPoint` | Assigns `$window`, optional smoke close or auto-scan on **Loaded**, then an `Application` instance `Run` (PowerShell does not bind static `Application.Run(Window)`) |

XAML layout and named controls are documented in `docs/technical/main-window-xaml.md`. Browse/Scan path input and pre-scan validation are documented in `docs/technical/ui-path-input.md`.

## Automated UI smoke

Set `SAPWOOD_UI_SMOKE=1` before starting the script (GUI path only). On the window **Loaded** event the shell closes immediately so pytest can assert exit code 0 within a short timeout without manual interaction.

```text
$env:SAPWOOD_UI_SMOKE = '1'
pwsh.exe -NoProfile -STA -File .\Sapwood.ps1
```

## Tests

- `tests/test_task22_ui_smoke.py` — static checks for `Application.Run` wiring and process smoke with `SAPWOOD_UI_SMOKE=1`.
- `tests/WpfXaml.Tests.ps1` — XAML parse and `FindName` in an isolated STA runspace (layout only).
