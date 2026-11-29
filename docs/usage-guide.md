# Sapwood usage guide

Operator documentation for deploying and running Sapwood on Windows jump boxes and desktops. This guide covers launch, offline host settings, permissions, network paths, cancellation behaviour, and the read-only policy. It does not include validation metrics or performance reports (those belong in separate delivery artifacts).

Sapwood is delivered as a single script, `Sapwood.ps1`, with no companion modules, configuration files, or installers.

## Prerequisites

- **Windows x64** with an interactive desktop session (typical: RDP to a Windows Server jump box with Desktop Experience).
- **PowerShell 7.4 (LTS, .NET 8) or later** installed by administrators before first use. The script does not download or install PowerShell.
- **FullLanguage** session; ConstrainedLanguage blocks WPF and scan workers. Preflight exits with an explanation if the host is unsuitable.
- **STA** apartment state for the GUI host. Preflight verifies apartment state; do not rely on the shell default alone.

ARM64 hosts are untested. Record the exact PowerShell and OS versions used in your environment; the product does not guarantee every future 7.x release.

## Launch

From the directory containing `Sapwood.ps1`:

```powershell
pwsh.exe -NoProfile -STA -File .\Sapwood.ps1
```

- **`-NoProfile`** avoids profile scripts that might alter language mode or load modules.
- **`-STA`** keeps the WPF UI on a single-threaded apartment thread (required even though pwsh on Windows often defaults to STA).
- **`-File`** runs the script; do not dot-source it for normal operator use.

If preflight reports MTA or an older PowerShell version, fix the launch host or install PowerShell 7.4+ before retrying.

## Offline and isolated deployments

The **pwsh** host (not Sapwood) performs a daily update check and sends startup telemetry when enabled. For internet-isolated jump boxes, set **`POWERSHELL_UPDATECHECK=Off`** and **`POWERSHELL_TELEMETRY_OPTOUT=1`** on the host or session before starting pwsh. Sapwood does **not** modify environment variables itself.

| Variable | Recommended value | Purpose |
|----------|-------------------|---------|
| `POWERSHELL_UPDATECHECK` | `Off` | Disables pwsh update notifications (see Microsoft *about_update_notifications*). |
| `POWERSHELL_TELEMETRY_OPTOUT` | `1` | Opts out of pwsh startup telemetry (see Microsoft *about_telemetry*). |

Example (current session only):

```powershell
$env:POWERSHELL_UPDATECHECK = 'Off'
$env:POWERSHELL_TELEMETRY_OPTOUT = '1'
pwsh.exe -NoProfile -STA -File .\Sapwood.ps1
```

For persistent jump-box configuration, set the same variables through your standard mechanism (system environment, login script, or scheduled-task wrapper). Acceptance testing treats host update-check and telemetry traffic separately from script behaviour when these variables are set as documented.

Sapwood itself does not perform telemetry, update checks, network discovery, service installation, or registry changes. The only network use initiated by the tool is **filesystem access to paths the operator selects** (for example SMB/UNC roots).

## Permissions and elevation

Run **unelevated by default**. Sapwood does not auto-elevate, impersonate other users, or change execution policy.

Scans use the **current user’s** ACLs on local disks and shares. If folders are inaccessible, results show **AccessDenied** (and related) issues rather than silent empty directories. Operators who need broader access must **manually** relaunch pwsh (or the whole session) with appropriate credentials or elevation outside Sapwood.

## Selecting scan roots (local and UNC)

- Use **Browse** for local folders via the WPF folder picker.
- Type or paste **absolute local paths** or **UNC paths** (`\\server\share\...`) in the root path field. UNC paths are expected to be entered manually; the picker is not required to browse network shares.
- **Mapped drives** are supported when they resolve under the current security context.
- Sapwood does **not** store passwords, prompt for credentials, enumerate unrelated shares, or probe connectivity to hosts you did not specify.

See `docs/technical/path-validation.md` for root validation rules (including link reparse points at the scan root).

## Cancellation

Cancellation is **cooperative**:

- **Cancel** sets a shared cancellation token checked frequently during enumeration (including large single directories).
- The UI should acknowledge cancel promptly and may show **Cancelling — waiting for filesystem operation** while a synchronous call (often SMB) finishes.
- Do **not** expect an instant stop if the provider blocks in the kernel; there is no enforceable operator-configurable timeout for blocked calls.
- Partial totals and issues remain available and are labelled as partial in the UI and exports.

If the window is closed during a blocked operation, shutdown waits cooperatively; terminating the pwsh process may be required when a provider never returns. See `docs/technical/cancel-ux.md` and `docs/technical/ui-worker-lifecycle.md` for implementation detail.

## Read-only policy

Sapwood is a **read-only disk usage explorer**:

- It **enumerates metadata** (names, sizes, attributes, timestamps) and aggregates totals.
- It **never deletes, moves, renames, or modifies** scanned content.
- **Open in Explorer** and **Copy Path** launch explicit user actions; cleanup happens outside Sapwood.
- **CSV export** and optional **diagnostics dump** write only to destinations the operator chooses through save dialogs.

Accounting limitations (reparse points, hard links, snapshots, allocated vs logical size) appear in **Help/About** and related technical docs—not duplicated here.

## Code signing and execution policy

Hosts under **WDAC**, **AppLocker**, or **`AllSigned` execution policy** require an **Authenticode signature** on `Sapwood.ps1` with a certificate your organization trusts. Signing is a **customer deployment step**, not something the script performs at runtime.

For signing steps, thumbprint publication, post-sign verification, and AllSigned smoke tests, see **`docs/signing.md`**.

## Related documentation

| Topic | Location |
|-------|----------|
| Preflight checks | `docs/technical/preflight.md` |
| Headless/testing entry | `docs/technical/headless-scan.md` |
| Allocation capability (M0 gate) | `docs/allocation-feasibility.md`, `docs/technical/allocation-capability.md` |
| Product requirements | `docs/prd.md`, `docs/prd-phase-2.md` |

## Tests

- `tests/UsageGuide.Tests.ps1` — asserts this file exists and documents required launch and offline environment variables.
