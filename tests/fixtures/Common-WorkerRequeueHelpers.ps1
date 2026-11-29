# Shared worker requeue batch fixtures for Pester acceptance tests.

function New-SapwoodRequeueBatchFixture {
    param(
        [int] $ChildFileCount = 400
    )

    $root = Join-Path ([System.IO.Path]::GetTempPath()) ('sapwood-requeue-' + [Guid]::NewGuid().ToString('N'))
    $childDir = Join-Path $root 'big-child'
    $null = New-Item -ItemType Directory -Path $childDir -Force

    for ($i = 0; $i -lt $ChildFileCount; $i++) {
        $filePath = Join-Path $childDir ('file-{0:D4}.bin' -f $i)
        [System.IO.File]::WriteAllBytes($filePath, [byte[]]@(1))
    }

    return [pscustomobject]@{
        RootPath         = $root
        ChildFolderName  = 'big-child'
        ChildFileCount   = $ChildFileCount
    }
}

function Remove-SapwoodRequeueBatchFixture {
    param(
        [Parameter(Mandatory)]
        [string] $RootPath
    )

    if (Test-Path -LiteralPath $RootPath) {
        Remove-Item -LiteralPath $RootPath -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Receive-SapwoodScanBatchesUntilTerminal {
    param(
        [Parameter(Mandatory)]
        $Queue,

        [Parameter(Mandatory)]
        $Session,

        [int] $TimeoutMilliseconds = 60000
    )

    $batches = [System.Collections.Generic.List[object]]::new()
    $deadline = [DateTime]::UtcNow.AddMilliseconds($TimeoutMilliseconds)
    while ([DateTime]::UtcNow -lt $deadline) {
        $item = Receive-SapwoodScanResultBatch -Queue $Queue -TimeoutMilliseconds 250
        if ($null -eq $item) {
            continue
        }

        if ($item.PSObject.Properties['Kind'] -and $item.Kind -eq 'Terminal') {
            break
        }

        $null = $batches.Add($item)
    }

    Wait-SapwoodScanWorker -Session $Session -TimeoutMilliseconds 15000
    return $batches
}
