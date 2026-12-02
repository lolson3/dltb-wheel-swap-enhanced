[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$GameDll,

    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath $GameDll).ProviderPath
$original = [IO.File]::ReadAllBytes($source)
$hashAlgorithm = [Security.Cryptography.SHA256]::Create()
try {
    $actualHash = [BitConverter]::ToString($hashAlgorithm.ComputeHash($original)).Replace('-', '')
}
finally { $hashAlgorithm.Dispose() }

$supportedHash = '4F421509F28881C4DD8A744C06D5CCAB28017422224809814EEAEF127DD075A1'
$patchedHash = '99338CD2D4EF018BBA7E54617FE9D2760BC7D8DC9C7687B06E01D4CC35728E1A'
if ($actualHash -ne $supportedHash -and $actualHash -ne $patchedHash) {
    throw "Unsupported game DLL (SHA-256 $actualHash). Build from the supported stock DLL."
}

# Skip the wheel controller's broad input suppression on open and its matching release on close.
# The separate native selection-button handling and the rest of the wheel lifecycle stay intact.
if ($actualHash -eq $supportedHash) {
    $callSites = @(
        @{ Offset = 0x01B14149; Expected = 'E8-52-D7-25-FF' }
        @{ Offset = 0x01A71FE9; Expected = 'E8-B2-F8-2F-FF' }
    )
    foreach ($call in $callSites) {
        $offset = $call.Offset
        if ([BitConverter]::ToString($original, $offset, 5) -ne $call.Expected) {
            throw ('Unexpected wheel controller instructions at file offset 0x{0:X}.' -f $offset)
        }
        for ($index = $offset; $index -lt $offset + 5; $index++) {
            $original[$index] = 0x90
        }
    }
}

if (-not $OutputDirectory) { $OutputDirectory = Join-Path (Split-Path -Parent $PSScriptRoot) 'builds/native' }
$outputFolder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$null = [IO.Directory]::CreateDirectory($outputFolder)
$outputPath = Join-Path $outputFolder 'gamedll_ph_x64_rwdi.dll'
if ($source -eq $outputPath) { throw 'Use the original game DLL as the input.' }
$pending = "$outputPath.$([guid]::NewGuid().ToString('N')).tmp"
try {
    [IO.File]::WriteAllBytes($pending, $original)
    Move-Item -LiteralPath $pending -Destination $outputPath -Force
}
finally { [IO.File]::Delete($pending) }

Write-Output "Built $outputPath"
