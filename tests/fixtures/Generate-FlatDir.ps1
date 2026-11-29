# Generates a single-directory fixture with many sibling files and expected-logical.json.
# Default 5000 files for CI; use -FileCount 200000 for manual throughput verification.
[CmdletBinding()]
param(
    [Parameter()]
    [string] $OutputDirectory = (Join-Path $PSScriptRoot 'flat-dir-scratch'),

    [Parameter()]
    [ValidateRange(1, 2000000)]
    [int] $FileCount = 5000
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'Common-FixtureHelpers.ps1')

$fixtureDir = $OutputDirectory
$treeRoot = Join-Path $fixtureDir 'tree'

if (Test-Path -LiteralPath $treeRoot) {
    Remove-Item -LiteralPath $treeRoot -Recurse -Force
}

$null = New-Item -ItemType Directory -Path $treeRoot -Force

[long] $logicalTotal = 0
for ($fileIndex = 0; $fileIndex -lt $FileCount; $fileIndex++) {
    $fileName = 'file-{0:D6}.bin' -f $fileIndex
    $fullPath = Join-Path $treeRoot $fileName
    $size = Get-SapwoodFixtureLogicalByteSize -FileIndex $fileIndex
    Write-SapwoodFixtureBytes -Path $fullPath -Size $size
    $logicalTotal += [long]$size
}

$manifest = [ordered]@{
    logicalTotal      = $logicalTotal
    fileCount         = $FileCount
    generator         = 'Generate-FlatDir.ps1'
    logicalVerificationRoot = '.'
}

$manifestPath = Join-Path $fixtureDir 'expected-logical.json'
$manifest | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $manifestPath -Encoding utf8

[pscustomobject]@{
    TreeRoot     = $treeRoot
    ManifestPath = $manifestPath
    LogicalTotal = $logicalTotal
    FileCount    = $FileCount
}
