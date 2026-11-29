# Headless performance benchmark for M4 validation. Keep outside Sapwood.ps1.
# CI: small fixture via -RootPath. Manual: tests/fixtures/large-tree after Generate-LargeTree.ps1.
[CmdletBinding()]
param(
    [Parameter()]
    [string] $RootPath = (Join-Path $PSScriptRoot 'fixtures/large-tree'),

    [Parameter()]
    [string] $OutputPath,

    [Parameter()]
    [ValidateRange(256, 65536)]
    [int] $WorkingSetSampleInterval = 256
)

$ErrorActionPreference = 'Stop'

# Sapwood.ps1 defines the same $RootPath param; preserve benchmark input before dot-sourcing.
$benchmarkRootPath = $RootPath

$repoRoot = Split-Path -Parent $PSScriptRoot
$fixturesRoot = Join-Path $PSScriptRoot 'fixtures'

. (Join-Path $repoRoot 'Sapwood.ps1')
. (Join-Path $fixturesRoot 'Common-FixtureHelpers.ps1')

function Get-SapwoodProcessWorkingSetBytes {
    [long][System.Diagnostics.Process]::GetCurrentProcess().WorkingSet64
}

function Get-SapwoodCompactModelSizeEstimateBytes {
    param(
        [Parameter(Mandatory)]
        $Model
    )

    [long] $bytes = 0

    foreach ($name in $Model.FolderNames) {
        if ($null -ne $name) {
            $bytes += 26L + (2L * [long]$name.Length)
        }
    }

    foreach ($name in $Model.FileNames) {
        if ($null -ne $name) {
            $bytes += 26L + (2L * [long]$name.Length)
        }
    }

    $bytes += 4L * $Model.FolderParentIndices.Count
    $bytes += 8L * $Model.FolderOwnLogicalBytes.Count
    $bytes += 8L * $Model.FolderSubtreeLogicalBytes.Count
    $bytes += 4L * $Model.FolderOwnFileCounts.Count
    $bytes += 4L * $Model.FolderSubtreeFileCounts.Count
    $bytes += 4L * $Model.FolderSubtreeFolderCounts.Count
    $bytes += 4L * $Model.FolderCompressedSparseCounts.Count
    $bytes += 1L * $Model.FolderStatusBytes.Count

    $bytes += 4L * $Model.FileParentFolderIndices.Count
    $bytes += 8L * $Model.FileLogicalBytes.Count
    $bytes += 8L * $Model.FileAllocatedBytes.Count
    $bytes += 8L * $Model.FileUtcTicks.Count
    $bytes += 1L * $Model.FileFlagsBytes.Count

    # List<T> backing-array overhead (capacity-based, element sizes above).
    [long] $listOverhead = 0L
    $listOverhead += 8L * $Model.FolderParentIndices.Capacity
    $listOverhead += 8L * $Model.FolderOwnLogicalBytes.Capacity
    $listOverhead += 8L * $Model.FolderSubtreeLogicalBytes.Capacity
    $listOverhead += 4L * $Model.FolderOwnFileCounts.Capacity
    $listOverhead += 4L * $Model.FolderSubtreeFileCounts.Capacity
    $listOverhead += 4L * $Model.FolderSubtreeFolderCounts.Capacity
    $listOverhead += 4L * $Model.FolderCompressedSparseCounts.Capacity
    $listOverhead += 1L * $Model.FolderStatusBytes.Capacity
    $listOverhead += 4L * $Model.FileParentFolderIndices.Capacity
    $listOverhead += 8L * $Model.FileLogicalBytes.Capacity
    $listOverhead += 8L * $Model.FileAllocatedBytes.Capacity
    $listOverhead += 8L * $Model.FileUtcTicks.Capacity
    $listOverhead += 1L * $Model.FileFlagsBytes.Capacity

    return $bytes + $listOverhead
}

function Get-SapwoodBenchmarkFixtureMetadata {
    param(
        [Parameter(Mandatory)]
        [string] $PackageOrTreePath
    )

    $resolved = Resolve-SapwoodHeadlessRootPath -RootPath $PackageOrTreePath
    $packageDir = $PackageOrTreePath
    if ($resolved -eq $PackageOrTreePath -or (Split-Path -Leaf $resolved) -eq 'tree') {
        $candidate = if ((Split-Path -Leaf $resolved) -eq 'tree') {
            Split-Path -Parent $resolved
        }
        else {
            $PackageOrTreePath
        }
        $manifestPath = Join-Path $candidate 'expected-logical.json'
        if (Test-Path -LiteralPath $manifestPath) {
            $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
            return @{
                ScanRoot           = $resolved
                ManifestFileCount  = [int]$manifest.fileCount
                ManifestLogicalTotal = [long]$manifest.logicalTotal
            }
        }
    }

    return @{
        ScanRoot             = $resolved
        ManifestFileCount    = $null
        ManifestLogicalTotal = $null
    }
}

$metadata = Get-SapwoodBenchmarkFixtureMetadata -PackageOrTreePath $benchmarkRootPath
$scanRoot = $metadata.ScanRoot

if (-not (Test-Path -LiteralPath $scanRoot -PathType Container)) {
    Write-Error (
        "Scan root not found: $scanRoot. For 100k runs, generate tests/fixtures/large-tree with Generate-LargeTree.ps1."
    )
}

$validation = Invoke-SapwoodValidateScanRoot -RootPath $scanRoot
if (-not $validation.IsValid) {
    Write-Error ("Scan root validation failed: {0}" -f $validation.Message)
}

[long] $peakWorkingSetBytes = Get-SapwoodProcessWorkingSetBytes
# Sampler state lives in a hashtable captured by reference. Do not use GetNewClosure() here:
# a closure's $script: scope is its own module, so values assigned afterwards read as $null
# and the sampler throws on every entry (each throw used to surface as a MetadataFailed issue).
$samplerState = @{
    Interval = $WorkingSetSampleInterval
    Peak     = $peakWorkingSetBytes
}
$workingSetSampler = {
    param([int] $EntriesProcessed, [string] $EntryPath)

    if (($EntriesProcessed % $samplerState['Interval']) -ne 0) {
        return
    }

    [long] $ws = [long][System.Diagnostics.Process]::GetCurrentProcess().WorkingSet64
    if ($ws -gt $samplerState['Peak']) {
        $samplerState['Peak'] = $ws
    }
}

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
$scanResult = Invoke-SapwoodScanTraversal -RootPath $validation.NormalizedPath `
    -MaxFileRecords $MaxFileRecords -MaxWorkingSetMiB $MaxWorkingSetMiB `
    -OnEntryProcessed $workingSetSampler
$stopwatch.Stop()

[long] $afterWs = Get-SapwoodProcessWorkingSetBytes
if ($afterWs -gt $samplerState['Peak']) {
    $samplerState['Peak'] = $afterWs
}

[double] $durationSeconds = $stopwatch.Elapsed.TotalSeconds
[int] $entriesProcessed = [int]$scanResult.EntriesProcessed
[double] $entriesPerSecond = 0.0
if ($durationSeconds -gt 0 -and $entriesProcessed -gt 0) {
    $entriesPerSecond = [double]$entriesProcessed / $durationSeconds
}

[int] $fileCount = 0
[int] $folderCount = 0
[long] $modelSizeEstimateBytes = 0
[long] $logicalTotal = 0
if ($null -ne $scanResult.Model) {
    $fileCount = GetFileCount -Model $scanResult.Model
    $folderCount = GetFolderCount -Model $scanResult.Model
    $modelSizeEstimateBytes = Get-SapwoodCompactModelSizeEstimateBytes -Model $scanResult.Model
    $logicalTotal = [long]$scanResult.Model.FolderSubtreeLogicalBytes[$script:SapwoodCompactRootFolderIndex]
}

$report = [ordered]@{
    benchmarkUtc              = [DateTime]::UtcNow.ToString('o')
    scanMode                  = 'HeadlessSync'
    scanRoot                  = $validation.NormalizedPath
    durationSeconds           = $durationSeconds
    peakWorkingSetBytes       = [long]$samplerState['Peak']
    entriesProcessed          = $entriesProcessed
    entriesPerSecond          = $entriesPerSecond
    modelSizeEstimateBytes    = $modelSizeEstimateBytes
    fileCount                 = $fileCount
    folderCount               = $folderCount
    logicalTotal              = $logicalTotal
    scanState                 = [byte]$scanResult.ScanState
    queueHighWaterMark        = 0
    queueHighWaterMarkNote    = 'Synchronous headless traversal does not use the UI worker result queue.'
    maxFileRecordsDefault     = [long]2000000
    maxWorkingSetMiBDefault   = [int]1536
    manifestFileCount         = $metadata.ManifestFileCount
    manifestLogicalTotal      = $metadata.ManifestLogicalTotal
    powerShellVersion         = $PSVersionTable.PSVersion.ToString()
    operatingSystem           = [System.Environment]::OSVersion.VersionString
}

$json = $report | ConvertTo-Json -Depth 5 -Compress

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    Write-Output $json
}
else {
    $directory = Split-Path -Parent $OutputPath
    if (-not [string]::IsNullOrEmpty($directory) -and -not (Test-Path -LiteralPath $directory)) {
        $null = New-Item -ItemType Directory -Path $directory -Force
    }

    Set-Content -LiteralPath $OutputPath -Value $json -Encoding UTF8 -NoNewline
    Write-Output $json
}

if ($entriesPerSecond -le 0) {
    exit 2
}

if ([byte]$scanResult.ScanState -eq $script:SapwoodScanState_FailedBeforeStart) {
    exit 1
}

# A benchmark that did not record the fixture is not a benchmark: fail loudly instead of
# reporting a throughput figure for a scan that produced issues and no file records.
if ($null -ne $metadata.ManifestFileCount -and $fileCount -ne [int]$metadata.ManifestFileCount) {
    Write-Error ("Benchmark recorded {0} files but the fixture manifest expects {1}." -f $fileCount, $metadata.ManifestFileCount)
    exit 3
}

if ($fileCount -le 0) {
    Write-Error 'Benchmark scan recorded no file records.'
    exit 3
}

exit 0
