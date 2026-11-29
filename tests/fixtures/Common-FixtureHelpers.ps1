# Shared helpers for tests/fixtures setup and manifest verification.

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

function Get-SapwoodFixtureLogicalByteSize {
    param(
        [Parameter(Mandatory)]
        [int] $FileIndex
    )

    return ((($FileIndex * 17) + 3) % 251) + 1
}

function Get-SapwoodFixtureLogicalTotalForCount {
    param(
        [Parameter(Mandatory)]
        [int] $FileCount
    )

    [long] $total = 0
    for ($i = 0; $i -lt $FileCount; $i++) {
        $total += [long](Get-SapwoodFixtureLogicalByteSize -FileIndex $i)
    }

    return $total
}

function Get-SapwoodEnumerationOptionsAllEntries {
    $options = [System.IO.EnumerationOptions]::new()
    $options.RecurseSubdirectories = $true
    $options.AttributesToSkip = [System.IO.FileAttributes]::None
    $options.IgnoreInaccessible = $false
    return $options
}

function Get-SapwoodLogicalTotalFromTree {
    param(
        [Parameter(Mandatory)]
        [string] $TreeRoot
    )

    if (-not (Test-Path -LiteralPath $TreeRoot -PathType Container)) {
        throw "Tree root not found: $TreeRoot"
    }

    $options = Get-SapwoodEnumerationOptionsAllEntries
    [long] $total = 0
    foreach ($path in [System.IO.Directory]::EnumerateFiles($TreeRoot, '*', $options)) {
        $info = [System.IO.FileInfo]::new($path)
        $total += [long]$info.Length
    }

    return $total
}

function Test-SapwoodExpectedLogicalManifest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $ManifestPath,

        [Parameter()]
        [string] $TreeRoot
    )

    if (-not (Test-Path -LiteralPath $ManifestPath)) {
        throw "Manifest not found: $ManifestPath"
    }

    $manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

    if ($null -eq $manifest.logicalTotal) {
        throw "Manifest missing logicalTotal: $ManifestPath"
    }

    [long] $expectedTotal = [long]$manifest.logicalTotal

    if ($null -ne $manifest.files -and @($manifest.files).Count -gt 0) {
        [long] $sumFromManifestFiles = 0
        foreach ($entry in $manifest.files) {
            $sumFromManifestFiles += [long]$entry.logicalBytes
        }

        if ($sumFromManifestFiles -ne $expectedTotal) {
            throw (
                "Manifest file logicalBytes sum ($sumFromManifestFiles) " +
                "does not equal logicalTotal ($expectedTotal) in $ManifestPath"
            )
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($TreeRoot)) {
        $diskRoot = $TreeRoot
        if ($null -ne $manifest.logicalVerificationRoot -and -not [string]::IsNullOrWhiteSpace([string]$manifest.logicalVerificationRoot)) {
            $diskRoot = Join-Path $TreeRoot ([string]$manifest.logicalVerificationRoot)
        }

        [long] $sumFromDisk = Get-SapwoodLogicalTotalFromTree -TreeRoot $diskRoot
        if ($sumFromDisk -ne $expectedTotal) {
            throw (
                "Tree logical total from .NET ($sumFromDisk) " +
                "does not equal logicalTotal ($expectedTotal) for $TreeRoot"
            )
        }

        if ($null -ne $manifest.fileCount) {
            $options = Get-SapwoodEnumerationOptionsAllEntries
            $onDiskCount = @(
                [System.IO.Directory]::EnumerateFiles($diskRoot, '*', $options)
            ).Count
            [int] $expectedCount = [int]$manifest.fileCount
            if ($onDiskCount -ne $expectedCount) {
                throw (
                    "Tree file count ($onDiskCount) does not equal manifest fileCount ($expectedCount)"
                )
            }
        }
    }

    return [pscustomobject]@{
        ManifestPath  = $ManifestPath
        LogicalTotal  = $expectedTotal
        FileCount     = if ($null -ne $manifest.fileCount) { [int]$manifest.fileCount } else { $null }
    }
}

function Resolve-SapwoodFlatDir5000Package {
    param(
        [Parameter(Mandatory)]
        [string] $FixturesRoot
    )

    $candidates = @(
        (Join-Path $FixturesRoot 'flat-dir-5000')
        (Join-Path $FixturesRoot 'flat-dir-throughput-8b41828ac159483e81c1e2544835b191')
    )

    foreach ($packagePath in $candidates) {
        $treeRoot = Join-Path $packagePath 'tree'
        if (Test-Path -LiteralPath $treeRoot -PathType Container) {
            return $packagePath
        }
    }

    $packagePath = $candidates[0]
    $generator = Join-Path $FixturesRoot 'Generate-FlatDir.ps1'
    & $generator -OutputDirectory $packagePath -FileCount 5000 | Out-Null
    return $packagePath
}
