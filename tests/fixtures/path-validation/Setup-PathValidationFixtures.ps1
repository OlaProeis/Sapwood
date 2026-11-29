# Creates local path-validation fixtures (valid directory, junction, optional directory symlink).
# Run from repo root or any location; paths are resolved relative to this script.

[CmdletBinding()]
param(
    [Parameter()]
    [string] $FixtureRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

$validRoot = Join-Path $FixtureRoot 'path-validation/valid-root'
$junctionRoot = Join-Path $FixtureRoot 'path-validation/junction-root'
$symlinkRoot = Join-Path $FixtureRoot 'path-validation/symlink-root'

if (-not (Test-Path -LiteralPath $validRoot)) {
    $null = New-Item -ItemType Directory -Path $validRoot -Force
    Set-Content -LiteralPath (Join-Path $validRoot 'marker.txt') -Value 'path-validation-fixture' -Encoding utf8
}

if (Test-Path -LiteralPath $junctionRoot) {
    Remove-Item -LiteralPath $junctionRoot -Force -Recurse -ErrorAction SilentlyContinue
}

$null = New-Item -ItemType Junction -Path $junctionRoot -Target $validRoot

$script:SapwoodPathValidationSymlinkCreated = $false
if (Test-Path -LiteralPath $symlinkRoot) {
    Remove-Item -LiteralPath $symlinkRoot -Force -Recurse -ErrorAction SilentlyContinue
}

try {
    $null = New-Item -ItemType SymbolicLink -Path $symlinkRoot -Target $validRoot -ErrorAction Stop
    $script:SapwoodPathValidationSymlinkCreated = $true
}
catch {
    Write-Verbose "Directory symlink fixture not created (elevation or Developer Mode may be required): $($_.Exception.Message)"
}

[pscustomobject]@{
    ValidRoot       = $validRoot
    JunctionRoot    = $junctionRoot
    SymlinkRoot     = $symlinkRoot
    SymlinkCreated  = $script:SapwoodPathValidationSymlinkCreated
}
