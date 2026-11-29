# Creates enumeration fixtures: hidden/system entries and a denied-access subdirectory.
[CmdletBinding()]
param(
    [Parameter()]
    [string] $FixtureRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

function Restore-SapwoodEnumerationFixtureTreeAccess {
    param(
        [Parameter(Mandatory)]
        [string] $TreeRootPath
    )

    if (-not (Test-Path -LiteralPath $TreeRootPath)) {
        return
    }

    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    $icacls = Join-Path $env:SystemRoot 'System32\icacls.exe'
    if (-not (Test-Path -LiteralPath $icacls)) {
        return
    }

    & $icacls $TreeRootPath /grant "${identity}:(OI)(CI)F" /T /C /Q | Out-Null
}

$treeRoot = Join-Path $FixtureRoot 'enumeration/tree'
if (Test-Path -LiteralPath $treeRoot) {
    Restore-SapwoodEnumerationFixtureTreeAccess -TreeRootPath $treeRoot
    Remove-Item -LiteralPath $treeRoot -Recurse -Force
}

$null = New-Item -ItemType Directory -Path $treeRoot -Force
Set-Content -LiteralPath (Join-Path $treeRoot 'visible.txt') -Value 'visible' -Encoding utf8

$hiddenFile = Join-Path $treeRoot 'hidden.dat'
Set-Content -LiteralPath $hiddenFile -Value 'hidden' -Encoding utf8
$hiddenItem = Get-Item -LiteralPath $hiddenFile
$hiddenItem.Attributes = $hiddenItem.Attributes -bor [IO.FileAttributes]::Hidden

$systemDir = Join-Path $treeRoot 'systemdir'
$null = New-Item -ItemType Directory -Path $systemDir -Force
$systemItem = Get-Item -LiteralPath $systemDir
$systemItem.Attributes = $systemItem.Attributes -bor `
    [IO.FileAttributes]::System -bor `
    [IO.FileAttributes]::Hidden

$subDir = Join-Path $treeRoot 'sub'
$null = New-Item -ItemType Directory -Path $subDir -Force
Set-Content -LiteralPath (Join-Path $subDir 'nested.txt') -Value 'nested' -Encoding utf8

$deniedDir = Join-Path $treeRoot 'denied'
$null = New-Item -ItemType Directory -Path $deniedDir -Force
Set-Content -LiteralPath (Join-Path $deniedDir 'secret.txt') -Value 'secret' -Encoding utf8

$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$acl = Get-Acl -LiteralPath $deniedDir
$inheritanceFlags = [System.Security.AccessControl.InheritanceFlags]::ContainerInherit -bor `
    [System.Security.AccessControl.InheritanceFlags]::ObjectInherit
$denyRule = [System.Security.AccessControl.FileSystemAccessRule]::new(
    $identity,
    [System.Security.AccessControl.FileSystemRights]::ListDirectory -bor `
        [System.Security.AccessControl.FileSystemRights]::Read -bor `
        [System.Security.AccessControl.FileSystemRights]::ReadAttributes,
    $inheritanceFlags,
    [System.Security.AccessControl.PropagationFlags]::None,
    [System.Security.AccessControl.AccessControlType]::Deny)
$null = $acl.AddAccessRule($denyRule)
Set-Acl -LiteralPath $deniedDir -AclObject $acl

[pscustomobject]@{
    TreeRoot     = $treeRoot
    DeniedDir    = $deniedDir
    ExpectedNames = @(
        'visible.txt'
        'hidden.dat'
        'systemdir'
        'sub'
        'nested.txt'
        'denied'
    )
}
