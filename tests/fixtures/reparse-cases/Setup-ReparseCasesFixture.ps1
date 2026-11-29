# Builds reparse-case fixtures: junction under tree (not traversed); counted files beside it.
[CmdletBinding()]
param(
    [Parameter()]
    [string] $FixtureRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\Common-FixtureHelpers.ps1')

$pathValidationSetup = Join-Path $FixtureRoot 'path-validation/Setup-PathValidationFixtures.ps1'
if (-not (Test-Path -LiteralPath $pathValidationSetup)) {
    throw "Missing path-validation setup: $pathValidationSetup"
}

& $pathValidationSetup -FixtureRoot $FixtureRoot | Out-Null
$validRoot = Join-Path $FixtureRoot 'path-validation/valid-root'

$fixtureDir = $PSScriptRoot
$treeRoot = Join-Path $fixtureDir 'tree'

if (Test-Path -LiteralPath $treeRoot) {
    Remove-Item -LiteralPath $treeRoot -Recurse -Force
}

$null = New-Item -ItemType Directory -Path $treeRoot -Force

$files = @(
    @{ RelativePath = 'counted\alpha.bin'; LogicalBytes = 80 }
    @{ RelativePath = 'counted\beta.bin'; LogicalBytes = 120 }
    @{ RelativePath = 'counted\gamma.bin'; LogicalBytes = 5 }
)

[long] $logicalTotal = 0
foreach ($file in $files) {
    $fullPath = Join-Path $treeRoot $file.RelativePath
    $parent = Split-Path -Parent $fullPath
    if (-not (Test-Path -LiteralPath $parent)) {
        $null = New-Item -ItemType Directory -Path $parent -Force
    }

    Write-SapwoodFixtureBytes -Path $fullPath -Size $file.LogicalBytes
    $logicalTotal += [long]$file.LogicalBytes
}

$junctionPath = Join-Path $treeRoot 'link-junction'
if (Test-Path -LiteralPath $junctionPath) {
    Remove-Item -LiteralPath $junctionPath -Force -Recurse -ErrorAction SilentlyContinue
}

$null = New-Item -ItemType Junction -Path $junctionPath -Target $validRoot

$manifestFiles = foreach ($file in $files) {
    [ordered]@{
        relativePath = ($file.RelativePath -replace '\\', '/')
        logicalBytes = $file.LogicalBytes
    }
}

$manifest = [ordered]@{
    logicalTotal              = $logicalTotal
    fileCount                 = @($files).Count
    files                     = @($manifestFiles)
    logicalVerificationRoot   = 'counted'
    notes                     = @(
        'Only files under tree/counted are included; junction target files are out of scope for this manifest.'
    )
}

$manifestPath = Join-Path $fixtureDir 'expected-logical.json'
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8

[pscustomobject]@{
    TreeRoot      = $treeRoot
    ManifestPath  = $manifestPath
    LogicalTotal  = $logicalTotal
    FileCount     = @($files).Count
    JunctionPath  = $junctionPath
    JunctionTarget = $validRoot
}
