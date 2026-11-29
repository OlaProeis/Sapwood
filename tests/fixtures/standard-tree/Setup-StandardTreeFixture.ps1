# Builds tests/fixtures/standard-tree/tree and expected-logical.json (exact byte lengths).
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$fixtureDir = $PSScriptRoot
$treeRoot = Join-Path $fixtureDir 'tree'

if (Test-Path -LiteralPath $treeRoot) {
    Remove-Item -LiteralPath $treeRoot -Recurse -Force
}

$null = New-Item -ItemType Directory -Path $treeRoot -Force

function Write-SapwoodFixtureBytes {
    param(
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [int] $Size
    )

    $bytes = [byte[]]::new($Size)
    for ($i = 0; $i -lt $Size; $i++) {
        $bytes[$i] = [byte](($i * 17 + 3) % 251)
    }

    [System.IO.File]::WriteAllBytes($Path, $bytes)
}

$files = @(
    @{ RelativePath = 'a.txt'; LogicalBytes = 100 }
    @{ RelativePath = 'hidden.txt'; LogicalBytes = 40 }
    @{ RelativePath = 'sub\b.txt'; LogicalBytes = 250 }
    @{ RelativePath = 'sub\nested\c.txt'; LogicalBytes = 7 }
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

$hiddenPath = Join-Path $treeRoot 'hidden.txt'
$hiddenItem = Get-Item -LiteralPath $hiddenPath
$hiddenItem.Attributes = $hiddenItem.Attributes -bor [System.IO.FileAttributes]::Hidden

$manifestFiles = foreach ($file in $files) {
    [ordered]@{
        relativePath = ($file.RelativePath -replace '\\', '/')
        logicalBytes = $file.LogicalBytes
    }
}

$manifest = [ordered]@{
    logicalTotal = $logicalTotal
    fileCount    = @($files).Count
    files        = @($manifestFiles)
}

$manifestPath = Join-Path $fixtureDir 'expected-logical.json'
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8

[pscustomobject]@{
    TreeRoot     = $treeRoot
    ManifestPath = $manifestPath
    LogicalTotal = $logicalTotal
    FileCount    = @($files).Count
}
