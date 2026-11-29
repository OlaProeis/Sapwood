# Sapwood tests

## Static compliance

`Compliance.Static.Tests.ps1` scans production script text in `Sapwood.ps1` for patterns forbidden by the runtime contract (no `Add-Type` source compilation, external modules, ad-hoc network calls, or `NativeLibrary` interop). It also asserts that only the preflight WPF assembly names are declared and used as literals.

Run:

```powershell
Invoke-Pester -Path .\tests\Compliance.Static.Tests.ps1
```

## Optional runtime compliance (not in CI)

A separate runtime check can confirm the script does not load external modules when module paths are empty. Host update-check and telemetry traffic are out of scope for that check (see PRD §12).

Example host setup before launching Sapwood under test:

```powershell
$env:PSModulePath = ''
$env:POWERSHELL_UPDATECHECK = 'Off'
$env:POWERSHELL_TELEMETRY_OPTOUT = '1'
pwsh.exe -NoProfile -STA -File .\Sapwood.ps1
```

Clearing `PSModulePath` ensures `Import-Module` cannot resolve modules from the user or system module directories during manual runtime verification.
