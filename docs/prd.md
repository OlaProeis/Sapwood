# Sapwood — PowerShell Edition PRD

## 1. Product definition
Working name: Sapwood PS. Name is provisional and must be easy to change.
Status: implementation-ready requirements with an explicit allocated-size feasibility gate.

Build a read-only disk-usage explorer delivered as one PowerShell script with a graphical interface. Its primary deployment is an internet-isolated Windows Server jumpbox with Desktop Experience, used through an interactive RDP session. It scans local folders and accessible network shares using the current user's permissions.

The operator can inspect folder totals, find large files, and open locations in Explorer to perform any cleanup separately. This application never deletes or modifies scanned content.

## 2. Runtime and distribution contract
- Deliver one self-contained `.ps1`; no companion assemblies, modules, images, configuration files, web resources, or executable helpers.
- Target Windows x64 with PowerShell 7.4 (LTS, .NET 8) or later already installed. 7.4 is the minimum because the design relies on .NET 6+ `FileSystemInfo.LinkTarget`, `PriorityQueue` and the .NET 8 WPF `OpenFolderDialog`. ARM64 is untested. PowerShell installation is an administrator prerequisite, not something the script downloads. Record the exact versions tested; do not promise compatibility with every 7.x release.
- Primary target is Windows Server with Desktop Experience. Discover and record the actual server versions during validation. Windows 10/11 are secondary desktop test environments.
- Require an interactive Windows desktop and STA UI thread. pwsh 7 starts STA on Windows by default; keep `-STA` explicit anyway and verify `ApartmentState` in preflight rather than trusting the command line. Document launch as `pwsh.exe -NoProfile -STA -File .\Sapwood.ps1`.
- Document that the pwsh host itself performs a daily update check and sends startup telemetry. The usage guide must set `POWERSHELL_UPDATECHECK=Off` and `POWERSHELL_TELEMETRY_OPTOUT=1` for offline deployments; the script does not change environment variables itself.
- No C#, C/C++, Rust, native compilation, `Add-Type -TypeDefinition`, user-authored IL or type generation, dynamically generated native-call stubs (including `NativeLibrary.GetExport` + `Marshal.GetDelegateForFunctionPointer`), external executable scanning helpers, or runtime downloads. PowerShell `class` is not prohibited by this rule (the engine's internal emit is not user-authored), but section 12 chooses not to use it.
- Loading pre-existing framework assemblies with `Add-Type -AssemblyName` is allowed; source compilation is not. Required assemblies: `PresentationFramework`, `PresentationCore`, `WindowsBase`, `System.Xaml`. No other assemblies are loaded.
- WPF, existing .NET APIs, PowerShell code and built-in runtime assemblies are allowed. Do not use hidden undocumented framework internals to invoke Windows APIs.
- The application requires `FullLanguage` mode. ConstrainedLanguage prohibits WPF object creation, `XamlReader`, runspace creation and PowerShell classes, so the application cannot run there. Preflight checks `$ExecutionContext.SessionState.LanguageMode`, apartment state, PowerShell version and WPF assembly loading, and exits with a clear explanation on failure. Never bypass controls, alter policy or request security exclusions automatically.
- On hosts enforcing WDAC, AppLocker or an `AllSigned` execution policy the script must be Authenticode-signed with a certificate the customer trusts. Signing is a deployment step performed by the customer; the delivery includes the signing procedure and a verification checklist (see section 14).
- Run unelevated by default. If access is restricted, explain that the operator may relaunch manually with appropriate permissions. Do not automatically elevate or impersonate users.
- No telemetry, update checks, network discovery, services, scheduled tasks, registration or install-time changes by the script. SMB access explicitly selected by the user is permitted.

## 3. Goals and exclusions
Goals: responsive GUI; understandable accounting; UNC support; useful results for at least 100,000 files; honest incomplete-result reporting; no installation.

Excluded from v1: deletion, moves, permission/ownership changes, duplicate finding, treemap, historical comparisons, scan persistence/reopening, file-type analytics, MFT/USN scanning, content inspection, alternate data stream accounting, credentials UI, hard-link detection and following link reparse points (symbolic links, junctions).

## 4. Allocated-size feasibility gate
Logical size is mandatory. Allocated size is desired but must never be fabricated.

Before implementing the full UI, run a feasibility spike timeboxed to one day on the approved PowerShell runtime. Determine whether a documented, already-present managed API can provide actual per-file allocated size without compiling code or generating interop stubs. Shell display strings, arbitrary undocumented reflection, CIM/WMI (`CIM_DataFile` exposes logical size only), external executables such as `fsutil`, delegate-based native calls and cluster-rounded logical-size estimates are not acceptable substitutes. An approved pre-existing API is allowed only after its semantics and server availability are demonstrated.

Expected outcome: no such managed API is known to exist (`GetCompressedFileSizeW` and `FILE_STANDARD_INFO` require interop). Plan on the `Unavailable` path below and treat a positive spike result as a bonus.

If this cannot be achieved under the runtime contract:
1. Ship logical-size analysis fully working.
2. Keep the allocated-size concept but, when the capability is globally absent, collapse the column to a single header indicator with an explanatory tooltip rather than rendering `Unavailable` in every cell.
3. Include capability status in scan summary, Help and CSV output.
4. Do not silently relax the no-compilation rule.
5. Record advanced allocation accounting as blocked by the constraint, not implemented.
6. Surface the `Compressed` and `SparseFile` attributes per file, and a per-folder count of such files, so the operator knows where logical size is likely to overstate disk usage. This is an attribute flag, not an allocated-size estimate.

Acceptance of this edition explicitly permits unavailable allocated size under this gate.

If an allocation provider is proven, use nullable 64-bit byte values with coverage counts and partial totals. Never substitute logical size for unknown allocated size. Both logical and allocated values describe enumerated file entries, not authoritative physical storage consumed by the server.

## 5. User workflows
1. Launch script and see environment/capability status: PowerShell version, language mode, apartment state, WPF availability, allocated-size capability, long-path policy.
2. Select a local folder using the WPF `OpenFolderDialog` or enter an absolute local/UNC path. UNC paths are expected to be typed or pasted; the picker is not required to browse network shares.
3. Start scan. Browse partial totals while scanning.
4. Select a folder to see its immediate files and children; navigate to large files across the full scan.
5. Open selected folder in Explorer or reveal a selected file.
6. Cancel safely; inspect clearly marked partial results.
7. Export results to a user-selected CSV destination.
8. Start a new scan only after the previous worker has stopped. Pressing Scan while results are loaded shows a confirmation that the previous in-memory results will be discarded; there is no separate Clear button. Results are released before the new worker starts.
9. Open Help/About to read accounting policy, limitations and capability status.

## 6. GUI specification
WPF interface, system fonts, keyboard access, accessible labels and DPI-aware layout suitable for RDP.

Top: root path input, Browse, Scan, Cancel.
Summary: state, root, logical bytes, allocated bytes/capability, files, descendant folders, errors, skipped entries, elapsed time and current directory.
Main split: expandable folder tree on the left; folder details and immediate-file grid on the right.
Additional views: Largest Files, Issues and Help/About. Help/About shows accounting policy, measurement limitations (section 8), capability status and tested versions.
Bottom: progress activity indicator, Open in Explorer, Copy Path and Export CSV.

Folder columns: Name, Logical Size, Allocated Size (see section 4), % of Root, Files, Subfolders, Compressed/Sparse count, Status. File columns: Name, Logical Size, Allocated Size, Modified Time, Flags (Compressed, Sparse, NonLinkReparse), Status. Issues columns: Timestamp, Category, Operation, Path, Message. Show full path in a detail panel or tooltip.

Times display in local time with offset in the UI; the worker stores `LastWriteTimeUtc` ticks.

Totals include descendants. Folder count excludes the folder itself. Default sort is logical size descending; stable ties use name/path. Percentages use current observed root logical total and are labelled provisional during scanning; a zero root total displays 0%.

Use binary units (KiB/MiB/GiB/TiB) with exact bytes available. Largest Files shows the top 1,000 observed file entries by logical size; no completeness claim until scan completion. Do not create a visual object for every discovered file. Virtualize visible rows and materialize tree children lazily.

Row update mechanism: PowerShell classes cannot declare events and therefore cannot implement `INotifyPropertyChanged`; PSObject binding works through `PSObjectTypeDescriptionProvider` but is slow and does not notify. Do not rely on WPF change notification from row models. Instead:
- Tree: create `TreeViewItem` nodes lazily on expansion and update their header text/values directly from the UI drain tick.
- Grids (immediate files, Largest Files, Issues): sort in code against the compact model, materialize lightweight row objects for the current view only, and reassign `ItemsSource` when the drain tick changes the view. Do not use `ICollectionView` sorting over large PSObject collections; it is reflection-bound and takes seconds at 100,000 rows.
- Summary fields are plain controls updated on the drain tick.

## 7. Scan engine and concurrency
- UI thread owns all WPF controls.
- A dedicated runspace owns traversal and aggregation. Use explicit runspace lifecycle management, not background jobs dependent on remoting serialization.
- Start with one traversal worker. Parallel enumeration is out of scope until measurements justify it.
- Use iterative directory traversal (explicit stack) and streaming `DirectoryInfo.EnumerateFileSystemInfos` per directory. Avoid recursion depth failures and repeated subtree rescans.
- Enumeration options are mandatory and must be set explicitly: `RecurseSubdirectories = $false`, `IgnoreInaccessible = $false`, `AttributesToSkip = [IO.FileAttributes]::None`, `ReturnSpecialDirectories = $false`. The `EnumerationOptions` defaults (`IgnoreInaccessible = $true`, `AttributesToSkip = Hidden | System`) would silently report an access-denied directory as empty and omit hidden/system files, violating section 8.
- Read `Name`, `Length`, `Attributes` and `LastWriteTimeUtc` directly from the enumerated `FileSystemInfo`; these are populated from the directory entry and cost no extra calls. Do not use `Get-ChildItem`, `Get-Item`, `Test-Path` or per-file `FileInfo` construction inside the traversal. Call `LinkTarget` only when the `ReparsePoint` attribute is present; it opens the entry.
- Handle errors at each directory and metadata operation. Account for iterator failures that occur after some entries were already yielded.
- Enumerate each directory once; aggregate its file sizes and propagate subtree totals through its parent hierarchy. Do not repeat enumeration when expanding the UI.
- Maintain a compact indexed folder model and compact file records as parallel typed collections indexed by record number. Folder model: `List[string]` name, `List[int]` parent index, `List[long]` own logical bytes, `List[long]` subtree logical bytes, `List[int]` own file count, `List[int]` subtree file count, `List[int]` subtree folder count, `List[int]` compressed/sparse count, `List[byte]` status. File model: `List[string]` name, `List[int]` parent folder index, `List[long]` logical bytes, `List[long]` UTC ticks, `List[byte]` flags. Full paths are reconstructed by walking parent indices, not stored per record. No PowerShell custom object per progress event or per record. The benchmark in section 13 measures this representation.
- The CPU bottleneck is PowerShell per-item overhead, not I/O. Use the `foreach` statement, not the pipeline; avoid `ForEach-Object`, `Where-Object`, `Measure-Object`, `+=` on arrays and script-level function calls per entry. Throughput target: at least 20,000 entries per second on local SSD on reference hardware.
- Use a thread-safe bounded result queue (`BlockingCollection[T]` with bounded capacity). Worker emits batches; a WPF `DispatcherTimer` drains them approximately every 150–250 ms with a per-tick work budget. Bound queued payload bytes/entries as well as batch count.
- Queue backpressure must observe cancellation (`TryAdd` with timeout and token). Do not share mutable non-thread-safe collections across runspaces.
- Check the cancellation token per enumerated entry (or every N ≤ 256 entries), not per directory, so that a single directory containing hundreds of thousands of files still cancels within budget.
- Maintain top-1,000 files incrementally with a min-heap (`System.Collections.Generic.PriorityQueue[object,long]`) and an admission threshold rather than repeatedly sorting all files.
- Retain enough file metadata for immediate-file browsing without rescanning. Memory guard: a hard cap on retained file records plus a `Process.WorkingSet64` sample per drained batch. Both limits are script parameters with defaults: `-MaxFileRecords 2000000` and `-MaxWorkingSetMiB 1536`. Exceeding either stops the scan as `FailedPartial` with a `ResourceLimit` issue; never silently discard data or exhaust memory. Validation (section 13) may revise the defaults; the revised values are recorded in the validation report.
- Directory expansion, sorting and cancellation must remain usable during enumeration.

## 8. Accounting and traversal rules
Logical bytes are the sum of lengths of observed file entries. All counters are explicitly typed `[long]`. PowerShell does not wrap on overflow; untyped accumulators start as `Int32` and silently promote to `Double`, losing precision. Never allow implicit numeric promotion in aggregation code; tests assert the accumulator type.

Count hard-linked paths separately in v1. Hard links cannot be detected without interop, so no hard-link issue category or count is promised. Do not claim unique-file accounting. Folder totals can therefore count shared content more than once. Do not describe aggregate file allocation as unique physical disk consumption.

Reparse-point policy distinguishes links from other reparse points, because Windows Server Data Deduplication, Cloud Files (OneDrive) placeholders and similar providers mark ordinary files as reparse points; skipping all reparse points would report a dedup-enabled volume as nearly empty.
- Entry has `ReparsePoint` attribute and `FileSystemInfo.LinkTarget` is non-null (symbolic link or junction): do not traverse or count; record path and reason as `ReparseSkipped`.
- Entry has `ReparsePoint` attribute and `LinkTarget` is null (dedup, cloud placeholder, other provider): count its logical `Length` normally, traverse it if it is a directory, and set the `NonLinkReparse` flag on the record. Aggregate the count per folder; do not emit one issue per such file.
- If `LinkTarget` itself throws, record `MetadataFailed` and skip the entry.
If the selected root is a link reparse point, reject it with an explanation; do not silently follow it. No follow-links switch in v1. Verify behaviour against a DFS namespace root during validation and document the result.

Do not read file contents or request placeholder hydration. Collect metadata only. Do not promise metadata enumeration can never cause provider-specific activity.

No snapshots: results reflect a changing filesystem. Files that disappear or change during scanning generate issues where detectable; results are not transactionally consistent. Do not count an inaccessible directory as an empty successful directory. Distinguish own errors from descendant incompleteness.

Filesystem metadata, alternate streams, deduplication, shared blocks, snapshots and storage backend overhead are outside measured totals. Show these limitations in Help and exports.

## 9. Network behaviour and cancellation
Accept UNC paths and mapped drives, using the current security context and existing Windows authentication. No password storage, credential prompts, share enumeration or connectivity probes to unrelated hosts.

Cancellation is cooperative: Cancel signals a shared `CancellationTokenSource` checked per entry (section 7). `PowerShell.BeginStop()` is not used for normal cancellation; it is called only on window close after the worker has failed to exit within 5 seconds of the token being signalled, as a second cooperative signal. A blocked synchronous SMB call may delay worker termination; do not promise an immediate scan stop or a configurable timeout that is not actually enforceable. UI must acknowledge cancellation promptly, show `Cancelling — waiting for filesystem operation`, and remain responsive. Do not force-abort the worker thread or runspace unsafely.

Disable new scans until the worker terminates. If the user closes during a blocked call, explain the pending operation and provide normal close/wait behaviour; document that host termination may be necessary for a permanently blocked provider. No indefinite GUI-thread wait on worker disposal.

## 10. States and errors
States: Idle, Scanning, Cancelling, Completed, CompletedWithIssues, CancelledPartial, FailedPartial, FailedBeforeStart.

Transitions:
- Idle → FailedBeforeStart: root path invalid, not found, inaccessible, a link reparse point, or worker runspace could not be created. No results exist.
- Idle → Scanning: root enumeration handle opened successfully.
- Scanning → Completed: traversal finished with zero issues.
- Scanning → CompletedWithIssues: traversal finished with one or more issues of any category.
- Scanning → Cancelling → CancelledPartial: user cancel or window close; results are partial.
- Scanning → FailedPartial: memory guard tripped (`ResourceLimit`), unhandled worker exception, or queue failure; results up to that point are retained and labelled partial.
- Any terminal state → Idle: user confirms discarding results when starting a new scan.

Every issue has timestamp, path, operation, category and concise message. Categories include AccessDenied, NotFoundDuringScan, EnumerationFailed, MetadataFailed, ReparseSkipped, AllocationUnavailable, PathUnsupported and ResourceLimit. Store a bounded sample of detailed issues plus exact category counts; show truncation explicitly. Do not emit an allocation-unavailable issue for every file when the capability is globally absent, and do not emit per-file issues for `NonLinkReparse`, `Compressed` or `SparseFile` flags; these are record flags with aggregate counts.

All partial results are labelled in UI and exports. No 0-byte substitution for unreadable metadata.

## 11. Explorer, exports and privacy
Open in Explorer and Copy Path are explicit user actions. Launch `explorer.exe` through `System.Diagnostics.ProcessStartInfo` with `ArgumentList` (the collection property, quoted by the runtime), never a concatenated argument string, `Start-Process -ArgumentList`, `cmd`, or `Invoke-Expression`. Explorer's `/select,` parsing is non-standard: test paths containing commas, quotes and trailing spaces, and fall back to opening the parent folder with a visible notice when reveal fails. Explorer cannot open paths longer than `MAX_PATH`; detect this and show a message with Copy Path offered instead of silently doing nothing.

CSV export is the only planned application write besides optional explicitly requested diagnostic output (a plain-text diagnostics dump behind an explicit Help/About button, saved through the same save dialog). Use a save dialog, confirm overwrite, UTF-8 with BOM (Excel misdetects BOM-less UTF-8 and mangles Unicode names), CRLF line endings, and correct escaping of commas, quotes and newlines. Timestamps are ISO 8601 with UTC offset. Export current selected view or folder totals with explicit scope labels. Include root, scan ID (GUID generated at scan start), timestamps, scan state, paths, raw byte values, allocation availability/coverage, flag counts, counts, partial flags and accounting policy. Protect spreadsheet text cells against formula execution: any cell whose first character is `=`, `+`, `-`, `@`, tab or carriage return is prefixed with a single quote in the export only; never alter original paths used internally. Partial export must use a consistent UI-owned snapshot.

Paths and sizes stay local unless the user exports to a network destination. Do not log scanned names automatically to shared locations.

## 12. Project structure within the single script
Organize named sections: requirements/preflight; constants and data contracts; scan-worker scriptblock; aggregation; queues/cancellation; WPF XAML; UI construction; event handlers; export; shutdown; entry point.

Keep scanning logic callable without a GUI for testing. Avoid PowerShell class/runspace affinity surprises; do not rely on implicit cross-runspace class method binding. No PowerShell `class` definitions anywhere in the script; all state uses plain .NET types (generic `List[T]`, `Dictionary[TKey,TValue]`, `PriorityQueue`, `BlockingCollection[T]`, `CancellationTokenSource`, hashtables for UI-side view rows). This removes the runspace-affinity risk entirely. The worker scriptblock receives everything it needs as arguments and must not reference functions or variables defined in the main runspace. No GUI references inside worker code. Create the worker runspace with `ApartmentState = MTA` and `ThreadOptions = UseNewThread`.

## 13. Acceptance tests
- Launch offline on an approved server from RDP using PowerShell 7.4+ with no installs or compilation. Preflight rejects ConstrainedLanguage, MTA and pre-7.4 hosts with a readable message.
- Prove no embedded source compilation, external module loading (`$env:PSModulePath` cleared) or network requests from the script other than selected filesystem destinations. Host update-check and telemetry traffic is excluded from this test and covered by the documented environment variables.
- Scan controlled local and UNC fixtures with at least 100,000 files and nested folders; totals equal independently prepared expected logical lengths. Fixtures include hidden and system files, which must be counted.
- Test 1 million entries as a stretch benchmark, not a release guarantee.
- Test empty files, empty folders, Unicode, spaces, deep paths and long paths under supported OS policy; unsupported paths produce visible `PathUnsupported` issues. Reveal in Explorer of a long path shows the documented message.
- Test denied folders (must appear as `AccessDenied`, never as empty successful directories), disappearing entries, disconnected shares, directory symlink loops, junctions and hard-linked files.
- Hard-link fixtures count each path as documented. Link reparse entries are not traversed. Non-link reparse fixtures (a Data Deduplication-enabled volume on Windows Server and, on desktop, Cloud Files placeholders) are counted with correct logical lengths and flagged `NonLinkReparse`. Record observed behaviour on a DFS namespace root.
- A single directory containing at least 200,000 files cancels within the stated budget.
- UI responds to Cancel within 500 ms under normal local I/O; worker stops within 2 seconds when no OS call is blocked. Delayed SMB calls show the documented cancelling state.
- Logical correctness and partial status survive cancellation.
- Test repeated scans and closure without leaked active workers or monotonically growing memory.
- Record wall time, peak working set, model size, queue high-water mark, entries per second and input latency on reference hardware. Initial targets: under 512 MiB working set and at least 20,000 entries per second for a representative 100,000-file local dataset; treat as measured targets, not universal path-independent guarantees.
- Memory guard fixture: a synthetic dataset exceeding the record cap ends in `FailedPartial` with a `ResourceLimit` issue and retained partial results.
- Allocation capability gate passes honestly: verified supported API with reference fixtures, or clear unavailable status everywhere. Compressed and sparse fixture files carry the corresponding flags.
- Validate CSV exact bytes, UTF-8 BOM, Unicode, ISO 8601 timestamps, malicious spreadsheet prefixes (`=`, `+`, `-`, `@`, tab, CR), partial exports and overwrite confirmation.
- Explorer actions: paths with commas, quotes and trailing spaces reveal correctly or produce the documented fallback.
- Signed-script test: the script runs under an `AllSigned` policy after signing with a test certificate, confirming no runtime self-modification breaks the signature.

## 14. Delivery milestones
M0: approve environment assumptions (minimum PowerShell version, language mode, signing posture, presence of Data Deduplication or DFS on target volumes) and the allocation feasibility outcome.
M1: non-GUI streaming scanner, tests, accounting contract, reparse policy, enumeration options and UNC support.
M2: WPF interface, worker queues, progress, cancellation and the row update mechanism from section 6.
M3: Explorer actions, largest files, CSV, issue reporting and Help/About.
M4: offline server validation, performance report, security review, signing procedure and usage documentation.

Deliver the single script, Markdown usage guide (including launch command, host environment variables and signing/verification procedure), validation report and test fixtures/scripts kept outside the production script. No optional compiled helper may be quietly introduced.

## 15. Technical references
- Microsoft, Add-Type: distinguishes loading existing assemblies from compiling source. https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/add-type
- Microsoft, PowerShell 7 differences and WPF support. https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell
- Microsoft, PowerShell language modes (ConstrainedLanguage restrictions). https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_language_modes
- Microsoft, pwsh update notifications (`POWERSHELL_UPDATECHECK`). https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_update_notifications
- Microsoft, pwsh telemetry (`POWERSHELL_TELEMETRY_OPTOUT`). https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_telemetry
- Microsoft, filesystem enumeration. https://learn.microsoft.com/en-us/dotnet/standard/io/how-to-enumerate-directories-and-files
- Microsoft, `EnumerationOptions` defaults (`IgnoreInaccessible`, `AttributesToSkip`). https://learn.microsoft.com/en-us/dotnet/api/system.io.enumerationoptions
- Microsoft, `FileSystemInfo.LinkTarget`. https://learn.microsoft.com/en-us/dotnet/api/system.io.filesysteminfo.linktarget
- Microsoft, `PriorityQueue<TElement,TPriority>`. https://learn.microsoft.com/en-us/dotnet/api/system.collections.generic.priorityqueue-2
- Microsoft, `ProcessStartInfo.ArgumentList`. https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.processstartinfo.argumentlist
- Microsoft, WPF `OpenFolderDialog` (.NET 8). https://learn.microsoft.com/en-us/dotnet/api/microsoft.win32.openfolderdialog
- Microsoft, Data Deduplication reparse points. https://learn.microsoft.com/en-us/windows-server/storage/data-deduplication/understand
- Microsoft, WPF and PowerShell STA requirements. https://devblogs.microsoft.com/powershell/wpf-powershell-part-1-hello-world-welcome-to-the-week-of-wpf/
- Microsoft, parallel execution and its overhead. https://learn.microsoft.com/en-us/powershell/scripting/dev-cross-plat/performance/parallel-execution
