$repoRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $repoRoot 'Sapwood.ps1'

$script:SapwoodAllowedAssemblyNames = @(
    'PresentationFramework'
    'PresentationCore'
    'WindowsBase'
    'System.Xaml'
)

$script:SapwoodForbiddenPatternCases = @(
    @{ Label = 'Add-Type -TypeDefinition'; Pattern = '(?i)Add-Type\s+-TypeDefinition\b' }
    @{ Label = 'Invoke-WebRequest'; Pattern = '(?i)\bInvoke-WebRequest\b' }
    @{ Label = 'Start-Process'; Pattern = '(?i)\bStart-Process\b' }
    @{ Label = 'Import-Module'; Pattern = '(?i)\bImport-Module\b' }
    @{ Label = 'NativeLibrary'; Pattern = '(?i)\bNativeLibrary\b' }
)

function Get-SapwoodPreflightAssemblyNamesFromScriptText {
    param(
        [Parameter(Mandatory)]
        [string] $Text
    )

    if ($Text -notmatch '(?ms)\$script:SapwoodPreflightWpfAssemblies\s*=\s*@\(\s*(?<body>.*?)\s*\)') {
        throw 'Could not locate $script:SapwoodPreflightWpfAssemblies in Sapwood.ps1'
    }

    $body = $Matches['body']
    return @(
        [regex]::Matches($body, "(?m)^\s*'(?<n>[^']+)'") |
            ForEach-Object { $_.Groups['n'].Value }
    )
}

function Get-SapwoodLiteralAssemblyNamesFromScriptText {
    param(
        [Parameter(Mandatory)]
        [string] $Text
    )

    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

    foreach ($match in [regex]::Matches($Text, '(?i)Add-Type\s+-AssemblyName\s+[''""](?<n>[^''""]+)[''""]')) {
        [void]$names.Add($match.Groups['n'].Value)
    }

    foreach ($match in [regex]::Matches($Text, '\[System\.Reflection\.Assembly\]::Load\(\s*[''""](?<n>[^''""]+)[''""]')) {
        [void]$names.Add($match.Groups['n'].Value)
    }

    return @($names)
}

Describe 'Sapwood.ps1 static runtime contract' {
    BeforeAll {
        $script:ProductionScriptText = Get-Content -LiteralPath $scriptPath -Raw -Encoding utf8
    }

    Context 'Forbidden compilation, modules, network, and native interop patterns' {
        foreach ($case in $script:SapwoodForbiddenPatternCases) {
            It "does not contain $($case.Label)" {
                $script:ProductionScriptText | Should Not Match $case.Pattern
            }
        }
    }

    Context 'Add-Type usage' {
        It 'loads assemblies only through Add-Type -AssemblyName (no source or path loads)' {
            $matches = [regex]::Matches(
                $script:ProductionScriptText,
                '(?im)Add-Type\s+(?<args>[^\r\n#]+)'
            )

            $matches.Count | Should BeGreaterThan 0

            foreach ($match in $matches) {
                $argumentText = $match.Groups['args'].Value.Trim()
                $argumentText | Should Match '(?i)-AssemblyName\b'
                $argumentText | Should Not Match '(?i)-TypeDefinition\b'
                $argumentText | Should Not Match '(?i)-Path\b'
                $argumentText | Should Not Match '(?i)-LiteralPath\b'
            }
        }
    }

    Context 'Allowed WPF assembly names' {
        It 'declares only approved assemblies in SapwoodPreflightWpfAssemblies' {
            $declared = Get-SapwoodPreflightAssemblyNamesFromScriptText -Text $script:ProductionScriptText
            $declared | Should BeExactly $script:SapwoodAllowedAssemblyNames
        }

        It 'uses only approved assembly name literals in Add-Type and Assembly::Load calls' {
            $literals = Get-SapwoodLiteralAssemblyNamesFromScriptText -Text $script:ProductionScriptText
            foreach ($name in $literals) {
                $script:SapwoodAllowedAssemblyNames | Should Contain $name
            }
        }
    }
}
