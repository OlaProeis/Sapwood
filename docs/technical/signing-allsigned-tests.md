# AllSigned Pester integration test

Automated confirmation that a **signed copy** of `Sapwood.ps1` runs under process-scoped **`AllSigned`** execution policy without runtime self-modification invalidating the signature. Customer CA signing and enterprise AppLocker/WDAC validation remain manual (see `docs/signing.md`).

## Suite location

| Artifact | Role |
|----------|------|
| `tests/Signing.Tests.ps1` | Doc section checks (task 45) plus **AllSigned execution policy with test code-signing certificate** (task 47) |
| `tests/test_task45_signing.py` | Pytest invokes the full Pester file |

## Host requirements

The AllSigned `Describe` block runs only when:

- `$IsWindows` is true
- PowerShell **7.4+** (`$PSVersionTable.PSVersion`)
- `New-SelfSignedCertificate` is available

Otherwise the integration example is **skipped** (non-Windows CI agents).

## Test flow

1. **Certificate** — `New-SelfSignedCertificate` with `-Type CodeSigningCert`, subject prefix `CN=Sapwood-Pester-Test-`, store `Cert:\CurrentUser\My`, SHA-256, ~2 hour lifetime.
2. **Trust** — Same cert added to **CurrentUser** `TrustedPublisher` (certificate store API) and `Root` (`certutil -f -user -addstore`). certutil is started with no console window; inheriting the orchestrator console makes Windows show the root-install consent dialog.
3. **Sign copy** — `Sapwood.ps1` copied to a temp directory (repo file unchanged); `Set-AuthenticodeSignature` with SHA-256; assert `Get-AuthenticodeSignature` status **Valid**.
4. **Subprocess** — `Start-Process` on `pwsh.exe` with `-NoProfile -ExecutionPolicy AllSigned -File <signed copy> -Headless -RootPath tests/fixtures/standard-tree/tree`. Expect exit code **0** and JSON summary on stdout (headless smoke, no GUI).
5. **Cleanup** — Delete temp directory; remove certs whose subject matches `Sapwood-Pester-Test-*` from **My**, **TrustedPublisher**, and **Root**. Root entries are removed by deleting `HKCU\Software\Microsoft\SystemCertificates\Root\Certificates\<thumbprint>`. `certutil -delstore` and `X509Store.Remove` both open the root-store delete dialog on an interactive desktop.

`BeforeAll` / `AfterAll` also sweep stray test certs from prior failed runs.

## Running locally

```powershell
Invoke-Pester -Path .\tests\Signing.Tests.ps1
```

Windows with PowerShell 7.4+ required for the AllSigned example; documentation-only examples in the same file run on any host.

## Related documentation

- Operator signing and manual AllSigned smoke: `docs/signing.md` (**AllSigned** section)
- Headless entry used by the subprocess: `docs/technical/headless-scan.md`
