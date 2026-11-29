# Creates reparse-policy fixtures: junction directory, optional symlink file, normal file marker.
[CmdletBinding()]
param(
    [Parameter()]
    [string] $FixtureRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

$validRoot = Join-Path $FixtureRoot 'path-validation/valid-root'
$pathValidationSetup = Join-Path $FixtureRoot 'path-validation/Setup-PathValidationFixtures.ps1'
if (-not (Test-Path -LiteralPath $validRoot)) {
    & $pathValidationSetup -FixtureRoot $FixtureRoot | Out-Null
}

$junctionRoot = Join-Path $FixtureRoot 'path-validation/junction-root'
if (-not (Test-Path -LiteralPath $junctionRoot)) {
    & $pathValidationSetup -FixtureRoot $FixtureRoot | Out-Null
}

$normalFile = Join-Path $validRoot 'marker.txt'
$symlinkFile = Join-Path $FixtureRoot 'reparse-policy/symlink-file.txt'
$symlinkDir = Split-Path -Parent $symlinkFile

if (-not (Test-Path -LiteralPath $symlinkDir)) {
    $null = New-Item -ItemType Directory -Path $symlinkDir -Force
}

if (Test-Path -LiteralPath $symlinkFile) {
    Remove-Item -LiteralPath $symlinkFile -Force -ErrorAction SilentlyContinue
}

$script:SapwoodReparsePolicySymlinkFileCreated = $false
try {
    $null = New-Item -ItemType SymbolicLink -Path $symlinkFile -Target $normalFile -ErrorAction Stop
    $script:SapwoodReparsePolicySymlinkFileCreated = $true
}
catch {
    Write-Verbose "File symlink fixture not created: $($_.Exception.Message)"
}

[pscustomobject]@{
    ValidRoot            = $validRoot
    NormalFile           = $normalFile
    JunctionRoot         = $junctionRoot
    SymlinkFile          = $symlinkFile
    SymlinkFileCreated   = $script:SapwoodReparsePolicySymlinkFileCreated
}
