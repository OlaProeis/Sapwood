# Allocated-size feasibility spike (M0 gate)

This document records the timeboxed feasibility outcome for **per-file allocated (on-disk) size** on the approved Sapwood runtime: **PowerShell 7.4+**, **FullLanguage**, **STA**, **no compilation**, and **no generated interop stubs** (see [PRD §4 — Allocated-size feasibility gate](prd.md#4-allocated-size-feasibility-gate)).

**Logical size** (`FileSystemInfo.Length`) remains mandatory and is already available via managed APIs. **Allocated size** means bytes charged on the volume for the file (cluster or compression-aware allocation), not logical length and not a rounded estimate derived from logical size alone.

## Spike scope and method

- **Timebox:** one working day on Windows 10/11 and Server-class targets reachable from the dev environment (local NTFS, UNC where available).
- **Question:** Is there a **documented, already-present managed API** in the preflight-loaded assemblies that returns **actual per-file allocated size** without `Add-Type` C# compilation, P/Invoke, delegate marshaling to kernel32/ntdll, or external tools?
- **Evidence bar for approval:** public documentation of semantics **and** demonstration that the API returns allocation (not logical size) on representative files, including where logical size differs from disk usage (sparse, compressed, small files with cluster rounding).

## Approved APIs

No API met the approval bar under the no-compilation contract.

| Candidate | Role | Result |
|-----------|------|--------|
| *(none)* | Per-file allocated bytes | **Not approved** — no managed surface exposes allocation without interop or external processes. |

If a future spike approves an API, this section must name the type/member, document exact semantics (sparse vs compressed vs dedup), note server/OS availability, and set `$script:SapwoodAllocationCapability = $true` in `Sapwood.ps1` with evidence links.

## Evaluated managed surfaces (not approved)

These were considered because they are commonly suggested for “size on disk” in PowerShell; each fails the §4 gate for **allocated** size.

### `FileSystemInfo` / `FileInfo` — `Length` only

- **API:** `System.IO.FileInfo.Length`, `FileSystemInfo` enumeration via `Get-ChildItem`.
- **Semantics:** Uncompressed logical stream length in bytes.
- **Verdict:** **Logical only.** Does not report NTFS allocation, compression store size, or sparse valid data vs allocated ranges. Required for Sapwood but **not** an allocation provider.

### CIM / WMI — `CIM_DataFile`

- **API:** `Get-CimInstance -ClassName CIM_DataFile` (or legacy WMI `Win32_DataFile`), `FileSize` property.
- **Semantics:** Documented as logical file size; same class of data as `Length`, obtained through WMI/CIM rather than direct I/O.
- **Verdict:** **Rejected for allocation** — PRD §4 explicitly excludes relying on CIM for allocated size; property does not represent on-disk allocation.

### Compression and sparse **attributes**

- **API:** `[System.IO.FileAttributes]::Compressed`, `SparseFile` via `FileInfo.Attributes` / `-Attributes` from `Get-ChildItem`.
- **Semantics:** Boolean flags that logical size may overstate physical usage; per-folder counts of flagged files are still in scope (PRD §4 item 6).
- **Verdict:** **Not allocation** — flags do not yield byte counts; inferring allocation from logical size and cluster size would violate “must never be fabricated” and “cluster-rounded logical-size estimates are not acceptable substitutes.”

## Rejected approaches

The following were **explicitly out of scope** for v1 under PRD §4 and the no-compilation rule:

| Approach | Why rejected |
|----------|----------------|
| **`GetCompressedFileSizeW` (kernel32)** | Requires P/Invoke or compiled interop; not an already-present managed API. |
| **`FILE_STANDARD_INFO` / `GetFileInformationByHandleEx`** | Native NTFS structures; requires handles and interop stubs. |
| **`Add-Type` C# / compiled helpers** | Violates no-compilation contract. |
| **`fsutil`, `dir /-c`, other executables** | External processes; not a managed API; brittle on servers and automation hosts. |
| **Undocumented reflection** on BCL internals | Not documented; not acceptable per §4. |
| **Cluster rounding** (`ceil(logical / cluster) * cluster`) | Estimate, not measured allocation; explicitly disallowed. |
| **Shell display strings** (e.g. parsing Explorer columns) | Not a programmatic API; not stable for scanning. |

Advanced allocation accounting (dedup, CSV/REF counts, full sparse extent sums, ADS) remains **blocked by this constraint**, not implemented in this edition.

## Ship decision

**Decision:** **Unavailable** — ship the PRD §4 **Unavailable** path: full logical-size analysis, global allocation capability status in summary/Help/CSV, collapsed Allocated column in UI (task 7+), no per-file fabricated values, `FileAllocatedBytes` left at `$script:SapwoodAllocatedBytesUnknown` unless a future approved provider is documented above.

Runtime constant (set from this document): `$script:SapwoodAllocationCapability = $false` (`$false` = **Unavailable**).

## References

- [PRD §4 — Allocated-size feasibility gate](prd.md#4-allocated-size-feasibility-gate)
- `docs/technical/compact-model.md` — allocated-bytes sentinel when provider does not supply values
