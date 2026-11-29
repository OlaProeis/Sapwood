# Static runtime compliance tests (PRD §12)

Sapwood ships as a single script with a strict runtime contract: no user-authored compilation, no external PowerShell modules, no ad-hoc network calls from script text, and no `NativeLibrary` interop stubs. Explorer launch uses `[System.Diagnostics.ProcessStartInfo]` instead of `Start-Process`.

## What is checked

`tests/Compliance.Static.Tests.ps1` reads `Sapwood.ps1` as text (no execution) and asserts:

| Rule | Mechanism |
|------|-----------|
| No source compilation | Forbidden substring `Add-Type -TypeDefinition`; every `Add-Type` line must use `-AssemblyName` only (not `-Path` / `-LiteralPath`) |
| No web or cmdlet process launch | Forbidden: `Invoke-WebRequest`, `Start-Process` |
| No external modules | Forbidden: `Import-Module` |
| No native library interop | Forbidden: `NativeLibrary` |
| Assembly allowlist | `$script:SapwoodPreflightWpfAssemblies` must list exactly `PresentationFramework`, `PresentationCore`, `WindowsBase`, `System.Xaml`; any literal assembly names in `Add-Type -AssemblyName '…'` or `[System.Reflection.Assembly]::Load('…')` must be on that list |

Host update-check and telemetry traffic are **out of scope** for this static suite (see PRD §12).

## Running tests

```powershell
Invoke-Pester -Path .\tests\Compliance.Static.Tests.ps1
```

Pytest entry point: `tests/test_task41_compliance_static.py`.

## Optional runtime compliance (manual)

For manual verification that external modules cannot load, see `tests/README.md`: clear `$env:PSModulePath` before launch and optionally set telemetry/update-check environment variables. A dedicated runtime compliance Pester file is not part of CI today.
