# Sapwood Authenticode signing

Customer deployment steps for hosts that enforce **WDAC**, **AppLocker**, or **`AllSigned` execution policy**. Sapwood is delivered as a single file, `Sapwood.ps1`. **Signing is performed by your organization** before or after copying the script to jump boxes; the script does **not** sign itself or modify its own file at runtime.

**Out of scope for this document:** obtaining, purchasing, or enrolling code-signing certificates. Work with your PKI or security team for issuance and trust distribution.

## Certificate requirements

Use a **code-signing certificate** your organization already trusts on target hosts:

| Requirement | Detail |
|-------------|--------|
| Key usage | **Code Signing** extended key usage (EKU). |
| Trust | The signing chain must be trusted in **Local Machine** or **Current User** stores (or via enterprise trust policy) on every host where operators run Sapwood. |
| Algorithm | Sign with **SHA-256** (`SHA256` hash algorithm). Avoid legacy SHA-1 for new signatures unless policy explicitly requires it. |
| Private key access | The signing operator needs access to the private key (hardware token, HSM, or approved software store). |
| Target file | Sign the **exact** `Sapwood.ps1` bytes you deploy; any edit after signing invalidates the signature. |

Record the certificate **subject** and **thumbprint** in your change-management or software-inventory system when you publish a signed build.

## Sign

Sign `Sapwood.ps1` on a controlled build or jump box using **PowerShell 7+** and a code-signing certificate you can access from the certificate store.

Replace `YOUR_THUMBPRINT_HERE` with your organization’s code-signing certificate thumbprint (no spaces).

```powershell
$scriptPath = Join-Path $PSScriptRoot 'Sapwood.ps1'   # or full path to deployed copy
$thumbprint = 'YOUR_THUMBPRINT_HERE'

$cert = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert |
    Where-Object { $_.Thumbprint -eq $thumbprint }

if (-not $cert) {
    $cert = Get-ChildItem -Path Cert:\LocalMachine\My -CodeSigningCert |
        Where-Object { $_.Thumbprint -eq $thumbprint }
}

if (-not $cert) {
    throw "Code-signing certificate with thumbprint $thumbprint was not found in CurrentUser\My or LocalMachine\My."
}

Set-AuthenticodeSignature `
    -FilePath $scriptPath `
    -Certificate $cert `
    -HashAlgorithm SHA256 `
    -IncludeChain All
```

**Checklist before you publish the signed file:**

- [ ] You signed the same `Sapwood.ps1` revision you intend to deploy (compare file hash if your process requires it).
- [ ] No post-sign edits (whitespace, line endings, or content changes) were made after `Set-AuthenticodeSignature`.
- [ ] The signature block at the end of the `.ps1` file is present (Authenticode embeds signature data in the script file).

## Publish the thumbprint

Operators and policy teams need a **stable identifier** for allow rules:

1. After signing, read the thumbprint from the certificate used in the **Sign** step (`$cert.Thumbprint`) or from verification output below.
2. **Publish** the thumbprint (and subject, validity dates, and internal build ID) wherever your organization documents approved software—for example CMDB, internal wiki, or change ticket.
3. Configure **AppLocker** script rules, **WDAC** signer rules, or **AllSigned** trust so that only intended publisher/thumbprint combinations are allowed, per your security baseline.
4. When you rotate certificates, publish **both** old and new thumbprints during the overlap window and update policies before retiring the old key.

Sapwood does not phone home or download trust anchors; host trust is entirely under your control.

## Verify

After signing (and again after copying the file to a target host), confirm the Authenticode signature:

```powershell
$scriptPath = 'C:\Deploy\Sapwood\Sapwood.ps1'   # path on the host under test

$sig = Get-AuthenticodeSignature -FilePath $scriptPath
$sig | Format-List Status, StatusMessage, SignerCertificate, TimeStamperCertificate

if ($sig.Status -ne 'Valid') {
    throw "Authenticode status is $($sig.Status): $($sig.StatusMessage)"
}
```

**Verification checklist:**

| Check | Expected |
|-------|----------|
| `Status` | **`Valid`** on a correctly trusted host |
| Signer thumbprint | Matches the thumbprint you **published** for this build |
| File path | You verified the **same path** operators will execute (copies on UNC or local disk) |
| Tamper test (optional) | Change one character in the file; `Status` should **not** remain `Valid` |

If `Status` is `UnknownError`, `HashMismatch`, or `NotSigned`, do not deploy until signing and trust are corrected.

Common causes of **`NotSigned`**: unsigned file deployed, or signature stripped by an editor that rewrites the file without preserving the signature block.

## AllSigned

Validate that signed `Sapwood.ps1` runs when PowerShell **execution policy** requires all scripts to be signed. This is a **smoke test** on a representative jump box; it does not replace enterprise AppLocker/WDAC validation.

1. Deploy the **signed** `Sapwood.ps1` to a test path (local disk or approved UNC).
2. Confirm verification (**Verify** section) reports **`Valid`** on that host.
3. Run Sapwood under **`AllSigned`** for the **current process** (does not change machine policy permanently):

```powershell
$scriptPath = 'C:\Deploy\Sapwood\Sapwood.ps1'

pwsh.exe -NoProfile -ExecutionPolicy AllSigned -STA -File $scriptPath
```

4. Expect preflight to succeed (PowerShell 7.4+, FullLanguage, STA, WPF assemblies load) and the GUI to open—or, for automated pipelines, use your organization’s approved headless entry if documented separately.
5. If execution fails with an **unsigned script** or **cannot be loaded** error, re-check signature status, execution policy scope, and whether a **different copy** of the script (unsigned) is being launched.

For **machine-wide** policy, administrators set execution policy through Group Policy or `Set-ExecutionPolicy` according to your standards; Sapwood does not alter execution policy.

## Runtime behaviour and signature integrity

Sapwood is a **static** `.ps1` delivered in the repository or release artifact:

- The script **does not** write to its own path, re-sign itself, or download replacements at runtime.
- Allowed runtime loads are limited to **framework assemblies** via `Add-Type -AssemblyName` (see product preflight documentation)—not user-compiled code or companion binaries.
- **Any modification** to `Sapwood.ps1` after signing—including configuration edits pasted into the file—**breaks** the Authenticode signature and will fail under **AllSigned** / strict policy until re-signed.

Keep the signed file **read-only** on operator jump boxes where your process allows, and distribute updates only through your signed, version-controlled release path.

## Related documentation

| Topic | Location |
|-------|----------|
| Launch command and offline pwsh variables | `docs/usage-guide.md` |
| Preflight requirements | `docs/technical/preflight.md` |
