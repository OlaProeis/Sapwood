# M0 environment assumptions (approval record)

This document closes **M0** (PRD §14) by recording the approved runtime and validation assumptions for Sapwood — PowerShell Edition. It is an explicit sign-off artifact for operators and delivery reviewers, not operator runbook detail (see `docs/usage-guide.md` for launch and host guidance).

## Allocation gate outcome

Per-file **allocated (on-disk) size** is **Unavailable** for v1 under the no-compilation contract. The timeboxed spike, API evaluation, and ship decision are recorded in [`docs/allocation-feasibility.md`](allocation-feasibility.md).

- Runtime constant: `$script:SapwoodAllocationCapability = $false` (see `Sapwood.ps1` and `docs/technical/allocation-capability.md`).
- Logical size, compression/sparse **flags**, and honest capability status in UI, Help, and CSV remain in scope; fabricated or cluster-rounded allocated values are out of scope.

## Minimum PowerShell and language mode

| Assumption | Approved value |
|------------|----------------|
| PowerShell | **7.4 (LTS, .NET 8) or later** — preflight rejects older hosts |
| Language mode | **FullLanguage** — ConstrainedLanguage is unsupported |
| GUI apartment | **STA** for WPF (see `docs/technical/preflight.md`) |

Administrators install and pin PowerShell; the script does not download or upgrade the host.

## Signing posture

- Sapwood ships as a **single** `Sapwood.ps1` file suitable for **Authenticode** signing before deployment.
- **Customer-owned** code-signing certificates and enterprise trust distribution are assumed; the product does not obtain or embed certificates.
- Procedure, verification, thumbprint publication, and AllSigned smoke expectations: [`docs/signing.md`](signing.md).
- The script **does not sign or rewrite itself at runtime**; any post-sign edit invalidates the signature under strict execution policy.

## Desktop Experience and interactive hosts

- **Primary operator target:** Windows **x64** with an **interactive desktop session** — typically RDP to a Windows Server jump box where **Desktop Experience** (or equivalent GUI stack) is installed so WPF and Explorer integration behave as documented.
- Server Core–only or headless-only hosts without a supported WPF surface are **out of scope** for the GUI edition unless a separately documented headless entry is approved for that environment (`docs/technical/headless-scan.md` describes constraints; GUI remains the default delivery).

## Data Deduplication, DFS, and reparse semantics

Validation and product behaviour assume **realistic enterprise storage**, not “plain NTFS only”:

| Volume / namespace characteristic | Assumption |
|-----------------------------------|------------|
| **Windows Server Data Deduplication** enabled | Non-link reparse files are **counted** with logical size and flagged `NonLinkReparse`; volumes are not treated as empty because dedup marks files as reparse points (see PRD §5 and `docs/technical/reparse-policy.md`). |
| **DFS** namespace roots | Behaviour is validated and **documented** when a DFS root is available; v1 has no follow-links switch. Link reparse at the **scan root** is rejected. |
| **Cloud Files / other non-link reparse providers** | Same non-link reparse policy as dedup where applicable on desktop secondary environments. |

Spike and automated tests use local NTFS fixtures; dedup- and DFS-specific behaviour relies on recorded manual validation when those features are present on reachable hosts.

## Test and validation environments

| Tier | Role | Typical OS |
|------|------|--------------|
| **Primary** | Authoritative integration, server-class behaviour, signing/AllSigned checks, long-path and UNC scenarios where available | Windows Server (version recorded at validation time) with Desktop Experience on jump boxes used for delivery |
| **Secondary** | Developer and CI-friendly regression; WPF smoke; enumeration and accounting contracts | Windows 10 and Windows 11 x64 desktops or VMs |

Exact build numbers and PowerShell patch levels used for a given validation run should be captured in the validation report artifact (PRD §13), not duplicated here.

## ARM64 and untested platforms

- **Windows ARM64** hosts are **untested** for this edition. x64 Windows is the supported architecture assumption.
- Future ARM64 support would require explicit re-validation of WPF, preflight, and scan performance on target silicon.

## Related documents

- [`docs/allocation-feasibility.md`](allocation-feasibility.md) — M0 allocated-size gate (Unavailable)
- [`docs/usage-guide.md`](usage-guide.md) — operator prerequisites and launch
- [`docs/signing.md`](signing.md) — Authenticode signing and verification
- [`docs/technical/preflight.md`](technical/preflight.md) — host checks enforced at entry

## M0 closure checklist

- [x] Allocation feasibility outcome recorded (**Unavailable**)
- [x] Minimum PowerShell **7.4+**, FullLanguage, STA documented
- [x] Signing posture and no runtime self-modification referenced
- [x] Desktop Experience / interactive server jump box assumption stated
- [x] Dedup and DFS presence assumptions aligned with reparse policy
- [x] Primary (server) vs secondary (Win10/11) test tiers named
- [x] ARM64 untested disclaimer recorded
