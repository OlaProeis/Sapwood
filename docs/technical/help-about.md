# Help/About tab

The **Help/About** tab (PRD §6) shows static accounting policy, scan limitations (PRD §8 summary), release-tested host placeholders, and **runtime** allocation capability plus long-path policy text. Optional **Save diagnostics text…** export is documented in `docs/technical/diagnostics-dump.md`.

## XAML

| Element | Role |
|---------|------|
| `HelpAboutTextBlock` | Policy text `TextBlock` in Help/About `StackPanel`; `AutomationProperties.Name` = “Help and about” |
| `SaveDiagnosticsDumpButton` | Opens diagnostics save dialog (see `docs/technical/diagnostics-dump.md`) |

Text is not embedded in XAML; it is assigned at window construction.

## Static resource and release constants

| Symbol | Role |
|--------|------|
| `$script:SapwoodHelpAboutTextResource` | Here-string template with `{0}` allocation status, `{1}` tested PowerShell, `{2}` tested OS |
| `$script:SapwoodTestedPowerShellVersion` | Release placeholder (update at ship) |
| `$script:SapwoodTestedOperatingSystem` | Release placeholder (update at ship) |

The template includes logical vs **allocated** policy, no-deletion statement, **Reparse** / hard-link / snapshot disclaimers, and a **Keyboard shortcuts** section (main-window PreviewKeyDown map). Wording is chosen so tests can grep required phrases (`logical`, `allocated`, `Reparse`, `does not delete`).

## Runtime composition

| Function | Role |
|----------|------|
| `Get-SapwoodHelpAboutTextResource` | Returns the static template |
| `Get-SapwoodHelpAboutText` | `String.Format` on the template with **`Get-AllocationCapability`**.Status and release constants; optional **`-Window`** adds **Runtime (this session)** / **Scan identity:** when **`Window.Tag.ScanIdentity`** is set; appends long-path hint, **`Get-SapwoodHelpAboutPhase2UiText`**, and **`Get-SapwoodHelpAboutAgePolicyText`** |
| `Get-SapwoodHelpAboutPhase2UiText` | Static phase 2 operator copy: own vs subtree, tree bar and 2000-child cap, extensions `(other)`, Find rules, `.fsnap` / Compare / **`-SnapshotPath`**, scan identity line |
| `Get-SapwoodHelpAboutAgePolicyText` | Static age/last-activity policy block (bucket edges, scan-start clock, last activity) appended by **`Get-SapwoodHelpAboutText`** |
| `Update-SapwoodHelpAboutPresentation` | Sets **`HelpAboutTextBlock.Text`** from **`Get-SapwoodHelpAboutText -Window`** |

Called from **`New-SapwoodMainWindow`** after allocated-column presentation and before event handler registration. Refreshed again when the user selects the Help/About tab (see `docs/technical/scan-identity.md`).

## Related docs

- Main window shortcuts (listed in the template): `docs/technical/main-window-keyboard-shortcuts.md`
- Allocation gate and summary status: `docs/technical/allocation-capability.md`, `docs/technical/grid-allocated-column.md`
- Long-path hint source: `docs/technical/preflight.md`
- Reparse detail: `docs/technical/reparse-policy.md`

## Tests

- `tests/HelpAbout.Tests.ps1` — required phrases in resource; composed text matches **`Get-AllocationCapability`**; phase 2 topics (Top Folders, Find, `-SnapshotPath`); window **`HelpAboutTextBlock`** matches **`Get-SapwoodHelpAboutText -Window`**
- `tests/ScanIdentity.Tests.ps1` — runtime identity block in composed Help text after capture
- `tests/test_task34_help_about.py` — script contract and Pester runner
- `tests/test_phase2_50_help_diagnostics.py` — **`Get-SapwoodHelpAboutPhase2UiText`** contract and Help Pester runner
