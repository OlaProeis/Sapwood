# Preflight environment checks

Before any WPF UI or scan worker runs, `Invoke-SapwoodPreflight` validates the host and loads the minimum WPF assemblies. `Invoke-SapwoodEntryPoint` calls preflight first; dot-sourcing `Sapwood.ps1` (Pester) skips the entry point and does not run preflight automatically.

## Checks (fail-fast)

| Check | Requirement | On failure |
|-------|-------------|------------|
| PowerShell version | ≥ 7.4 | Error mentions `7.4`; `exit 1` |
| Language mode | `FullLanguage` | Error mentions `ConstrainedLanguage` when restricted; `exit 1` |
| Apartment state | `STA` | Error mentions `STA` and the launch line; `exit 1` |
| WPF assemblies | Load via `Add-Type -AssemblyName` only | Error names the assembly; `exit 1` |

WPF assembly list (script variable `$script:SapwoodPreflightWpfAssemblies`):

- `PresentationFramework`
- `PresentationCore`
- `WindowsBase`
- `System.Xaml`

No other assemblies are loaded in preflight.

## Long-path policy hint

`Get-SapwoodLongPathPolicyHint` reads `LongPathsEnabled` under `HKLM\SYSTEM\CurrentControlSet\Control\FileSystem` when possible and returns an awareness string. Sapwood does **not** change registry or kernel policy. The hint is stored in `$script:SapwoodLongPathPolicyHint` and also emitted with `Write-Information` (tags `Sapwood`, `LongPathPolicy`) for later UI or diagnostics.

## Test overrides

`Invoke-SapwoodPreflight -TestOverride @{ … }` supports Pester-only simulation:

| Key | Purpose |
|-----|---------|
| `SuppressExit` | Throw instead of `exit 1` so tests can catch failures |
| `PSVersion` | Override reported version (e.g. `7.3.0`) |
| `LanguageMode` | e.g. `ConstrainedLanguage` |
| `ApartmentState` | e.g. `[Threading.ApartmentState]::MTA` |
| `SkipWpfLoad` | Skip assembly load when testing non-WPF failures |
| `SkipStaCheck` | Allow MTA apartment state (headless CLI uses this with `SkipWpfLoad`) |

Production GUI launches must not pass `TestOverride`. Headless `-Headless` / `SAPWOOD_TEST=1` uses `SkipStaCheck` and `SkipWpfLoad` internally (see `docs/technical/headless-scan.md`).

## Tests

- `tests/Preflight.Tests.ps1` — success on PS 7.4+ STA (skipped on older hosts); forced failures for version, language mode, and apartment state.
- `tests/test_task05_preflight.py` — pytest bridge; prefers **pwsh 7.4+** with `-STA` for Pester, falls back to Windows PowerShell for simulated failure cases.
