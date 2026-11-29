# Scan traversal loop

`Invoke-SapwoodScanTraversal` (scan-worker section of `Sapwood.ps1`) is the worker hot path. It lists each directory once, applies reparse policy, writes the compact model, rolls subtree totals up on the way out, and records per-directory and per-entry failures. Runspace hosting, result queues, and the top-1000 heap are separate.

## Call

| Parameter | Role |
|-----------|------|
| `RootPath` | Absolute or normalizable scan root. Stored as folder index 0 via `New-SapwoodCompactModel` when `Model` is omitted |
| `Model` | Optional existing compact model |
| `IssueStore` | Optional issue store; created when omitted |
| `CancellationToken` | Cooperative cancel. Omitted token is `CancellationToken.None` |
| `CancellationCheckInterval` | Entries between token checks. Default `SapwoodCancellationCheckIntervalDefault` (256). Valid range 1–256 (`SapwoodCancellationCheckIntervalMax`) |
| `MaxFileRecords` / `MaxWorkingSetMiB` | Memory guard limits (script param defaults). See `docs/technical/memory-guard.md` |
| `MemoryGuard` | Optional guard state from `New-SapwoodMemoryGuardState`; created automatically when omitted |
| `OnEntryProcessed` | Optional `scriptblock` invoked with the count of entries considered so far (including reparse skips) and the entry full path |
| `OnFolderEnumerateStarted` | Optional `scriptblock` invoked with folder index `f` immediately before `EnumerateFileSystemInfos` for that frame, after slice start indices are recorded |
| `OnFolderClosed` | Optional `scriptblock` invoked with folder index after `Invoke-SapwoodCloseFolderRollup` on a close frame |

Return object: `Model`, `IssueStore`, `ScanState`, `EntriesProcessed`, `MemoryGuard`.

## Walk

An explicit stack holds two kinds of frames. A directory is pushed as **enumerate** above **close**. Listing finishes before any child is entered. Child directories that `Process-ReparseMetadata` marks `ShouldTraverse` are `AddFolder`'d (segment name only) and pushed. Files call `AddFile` (logical length, flag byte, `LastWriteTimeUtc` ticks, allocated-bytes sentinel) and `Add-SapwoodFolderOwnFileAggregate`. Close frames call `Invoke-SapwoodCloseFolderRollup`.

Enumeration options match `Enumerate-DirectoryStack`: no hidden/system skip, `IgnoreInaccessible = $false`, no recursion flag, no special directories. One `EnumerateFileSystemInfos` per directory.

## Hot path

Filesystem enumeration is about 1% of scan time; the rest is PowerShell per-call overhead (roughly 6–7 µs per function call, 3 µs per `[pscustomobject]`). The per-entry body is therefore written to avoid calls on the common path:

- All 24 compact-model lists, the attribute masks, age-bucket tick edges, the future-tolerance limit, the memory-guard limits, and the extension-rollup dictionaries from `ScanClock` are read into locals once, after `$scanStartedUtcTicks` is set and before the frame loop.
- `Process-ReparseMetadata` is called only when the `ReparsePoint` attribute is set (the only time `LinkTarget` is read). When it returns a policy object, the entry takes the **canonical path**: `AddFolder`, `Test-SapwoodMemoryGuardFileRecordLimit`, `AddFile`, `Add-SapwoodFolderOwnFileAggregate -ScanStartedUtcTicks -FileUtcTicks`, `Add-SapwoodExtensionRollupFile`.
- A plain directory or plain file (no policy) performs the **same list writes inline**: the `AddFolder`/`AddFile` appends, the parent `FolderChildFolderCounts` increment, own/subtree bytes and counts, age-bucket selection, `FolderSubtreeNewestUtcTicks`, compressed/sparse count, and the extension-key rollup. The file cap is still enforced before every record: the inline path compares `FileNames.Count` to `MaxFileRecords` and calls `Test-SapwoodMemoryGuardFileRecordLimit` only when the cap is reached.
- The `try` covers only the metadata reads (`Name`, `Attributes`, reparse policy, `Length`, `LastWriteTimeUtc.Ticks`); a failure there is recorded as `MetadataFailed` / `AccessDenied` and the entry is skipped.
- The working-set sample counter is a local, written back to `MemoryGuard.EntriesSinceWorkingSetCheck` when the loop exits.

The inline writes must stay field-for-field identical to `AddFolder`, `AddFile`, `Add-SapwoodFolderOwnFileAggregate`, and `Add-SapwoodExtensionRollupFile`; those functions remain the specification and are what the policy path and the unit tests exercise. Changing a compact-model list means changing both.

Reference throughput on the 100k `large-tree` fixture (local SSD, PowerShell 7.6): about 43,000 entries/s via `tests/Invoke-PerformanceBenchmark.ps1`; 80–90k entries/s for the traversal alone in a warm process, roughly half that in a cold process (JIT warm-up, not filesystem).

## Directory vs file

`Test-SapwoodFileSystemEntryContainer` is true when the `Directory` attribute is set, otherwise when `PSIsContainer` is set. `FileSystemInfo` values from `EnumerateFileSystemInfos` do not carry `PSIsContainer` inside the function, so the attribute is what the hot path uses. The same helper decides whether `Enumerate-DirectoryStack` pushes a child.

## Errors

Opening a directory throws on the enumerator (`foreach` over the lazy listing, not the call that creates it). `Get-SapwoodEnumerationFailureCategory` maps `UnauthorizedAccessException`, `SecurityException`, and HRESULT `0x80070005` to `AccessDenied`; anything else is `EnumerationFailed`. The directory is not recorded as an empty success. A failure while reading one entry stays `AccessDenied` when that is the category; other entry failures are stored as `MetadataFailed`. Reparse skips and link-target failures still come from `Process-ReparseMetadata`.

## Cancellation and final state

The token is read at each directory boundary and every `CancellationCheckInterval` entries before that entry is recorded. After cancel or memory guard trip, remaining enumerate frames are skipped and close frames still roll up, so root subtree logical bytes and file counts match the files actually stored. `ScanState` is `FailedPartial` when the memory guard tripped, otherwise `CancelledPartial` when the token is set, otherwise `CompletedWithIssues` when the issue store is non-empty, otherwise `Completed`.

## Tests

`tests/TraversalIntegration.Tests.ps1` scans `tests/fixtures/standard-tree/tree` and compares root subtree logical bytes to `tests/fixtures/standard-tree/expected-logical.json`. A second case cancels after one entry (`CancellationCheckInterval` 1) and checks `CancelledPartial` plus consistent prefix totals. Setup is `tests/fixtures/standard-tree/Setup-StandardTreeFixture.ps1`.
