# Generates tests/fixtures/large-tree/tree and expected-logical.json (>=100k files by default).
# Keep this script outside Sapwood.ps1. Optional UNC fixture: see tests/fixtures/optional-unc/README.txt
[CmdletBinding()]
param(
    [Parameter()]
    [string] $OutputDirectory = (Join-Path $PSScriptRoot 'large-tree'),

    [Parameter()]
    [ValidateRange(1, 2000000)]
    [int] $FileCount = 100000,

    [Parameter()]
    [ValidateRange(1, 10000)]
    [int] $FilesPerDirectory = 500
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'Common-FixtureHelpers.ps1')

if ($FileCount -lt 100000) {
    Write-Verbose "FileCount $FileCount is below 100k; generator supports up to large-scale verification when set to 100000+."
}

$fixtureDir = $OutputDirectory
$treeRoot = Join-Path $fixtureDir 'tree'

if (Test-Path -LiteralPath $treeRoot) {
    Remove-Item -LiteralPath $treeRoot -Recurse -Force
}

$null = New-Item -ItemType Directory -Path $treeRoot -Force

$directoryCount = [int][Math]::Ceiling($FileCount / [double]$FilesPerDirectory)
$fileManifestEntries = [System.Collections.Generic.List[object]]::new()
[long] $logicalTotal = 0

for ($fileIndex = 0; $fileIndex -lt $FileCount; $fileIndex++) {
    $dirIndex = [int]($fileIndex / $FilesPerDirectory)
    $dirName = 'bucket-{0:D3}' -f $dirIndex
    $dirPath = Join-Path $treeRoot $dirName
    if (-not (Test-Path -LiteralPath $dirPath)) {
        $null = New-Item -ItemType Directory -Path $dirPath -Force
    }

    $fileName = 'file-{0:D6}.bin' -f $fileIndex
    $fullPath = Join-Path $dirPath $fileName
    $size = Get-SapwoodFixtureLogicalByteSize -FileIndex $fileIndex
    Write-SapwoodFixtureBytes -Path $fullPath -Size $size
    $logicalTotal += [long]$size

    if ($FileCount -le 10000) {
        $relativePath = ($dirName + '/' + $fileName)
        $fileManifestEntries.Add([ordered]@{
                relativePath = $relativePath
                logicalBytes = $size
            })
    }
}

$manifest = [ordered]@{
    logicalTotal     = $logicalTotal
    fileCount        = $FileCount
    filesPerDirectory = $FilesPerDirectory
    generator        = 'Generate-LargeTree.ps1'
}

if ($fileManifestEntries.Count -gt 0) {
    $manifest['files'] = @($fileManifestEntries)
}

$manifestPath = Join-Path $fixtureDir 'expected-logical.json'
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8

[pscustomobject]@{
    TreeRoot       = $treeRoot
    ManifestPath   = $manifestPath
    LogicalTotal   = $logicalTotal
    FileCount      = $FileCount
    DirectoryCount = $directoryCount
}
