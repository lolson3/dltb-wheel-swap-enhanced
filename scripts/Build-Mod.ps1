[CmdletBinding()]
param(
    [string]$GamePath,

    [string]$SourcePak,

    [string]$OutputDirectory,

    [switch]$IncludeMovement,

    [ValidateRange(0.0, 0.99)]
    [double]$Slowdown = 0.70
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $projectRoot 'builds' }
$buildFolder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
if ($GamePath -and $SourcePak) { throw 'Specify either -GamePath or -SourcePak.' }
if ($IncludeMovement -and -not $GamePath) { throw '-IncludeMovement requires -GamePath.' }
if ($GamePath) {
    $gameRoot = (Resolve-Path -LiteralPath $GamePath).ProviderPath
    $SourcePak = Join-Path $gameRoot 'ph_ft/source/data0.pak'
} elseif (-not $SourcePak) {
    $SourcePak = Join-Path $projectRoot 'vanilla/data0.pak'
    if (-not (Test-Path -LiteralPath $SourcePak -PathType Leaf)) {
        throw 'Specify -GamePath with the game installation folder, or -SourcePak with a stock data0.pak.'
    }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Replace-WheelText {
    param([string]$Text, [string]$Old, [string]$New)

    $index = $Text.IndexOf($Old, [StringComparison]::Ordinal)
    if ($index -lt 0 -or $Text.IndexOf($Old, $index + $Old.Length, [StringComparison]::Ordinal) -ge 0) {
        throw "The quick-select asset is incompatible. Expected one instance of $Old"
    }
    $Text.Remove($index, $Old.Length).Insert($index, $New)
}

function Apply-WheelPatch {
    param([string]$Original)

    $graph = ($Original | ConvertFrom-Json).components.data |
        Where-Object uuid -EQ '{84fe2625-00d1-40a0-b378-39580092b978}'
    if ($null -eq $graph -or ($graph.nodes.id | Measure-Object -Maximum).Maximum -ne 308) {
        throw 'The archived quick-select graph has changed. Review the patch against this game version.'
    }

    $patchPath = Join-Path $projectRoot 'src/wheel/quick-select-nodes.json'
    $nodeJson = [IO.File]::ReadAllText($patchPath).Trim() -replace '\r?\n[ \t]*', ''
    $slowdownValue = $Slowdown.ToString('0.000000', [Globalization.CultureInfo]::InvariantCulture)
    $nodeJson = Replace-WheelText $nodeJson '"Value on True":{"value":"0.700000"}' `
        ('"Value on True":{"value":"' + $slowdownValue + '"}')
    $graphStart = '"type":"CActionGraphSymbolData","uuid":"{84fe2625-00d1-40a0-b378-39580092b978}","hash":"","nodes":['
    $Original = Replace-WheelText $Original $graphStart ($graphStart + $nodeJson.Trim('[', ']') + ',')

    # Route visibility through the camera lock, and input through the release handler.
    $visibility = '"type":"CActionOnFieldChanged","id":23,"Next":'
    $Original = Replace-WheelText $Original ($visibility + '24,') ($visibility + '319,')
    $input = '"type":"CActionOnInput","id":40,"Next":'
    $Original = Replace-WheelText $Original ($input + '230,') ($input + '309,')
    $multiplier = '"type":"CActionMultiplyFloat","id":221,"Value1":{"src_node":9,"src_prop":"Value","value":"0.000000"},"Value2":'
    $Original = Replace-WheelText $Original ($multiplier + '{"value":"0.950000"}') `
        ($multiplier + '{"src_node":317,"src_prop":"Result","value":"0.950000"}')

    # Remove the two components so the shared wheel cannot register either Player input blocker.
    foreach ($blockerId in 'ab3401a9-8cfd-4ef5-abfe-81c942c67ce7', 'b6efa35b-a969-42cb-bdd5-5fe8f02e7566') {
        $blocker = ',{"class":"gui::CInputTargetBlockerComponent","uuid":"{' + $blockerId + '}","InputTargetType":"Player"}'
        $Original = Replace-WheelText $Original $blocker ''
    }
    $Original
}

$entryName = 'gui/hud_pc/quick_select_wheel_pc.gui'
$sourceArchive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $SourcePak).ProviderPath)
try {
    $entry = $sourceArchive.GetEntry($entryName)
    if ($null -eq $entry) { throw "$entryName is missing from $SourcePak" }
    $reader = [IO.StreamReader]::new($entry.Open())
    try { $originalWheel = $reader.ReadToEnd() }
    finally { $reader.Dispose() }
}
finally { $sourceArchive.Dispose() }
$wheel = Apply-WheelPatch $originalWheel

# Validate the payload without rewriting the game's JSON.
$null = $wheel | ConvertFrom-Json
if ($IncludeMovement) {
    $gameDll = Join-Path $gameRoot 'ph_ft/work/bin/x64/gamedll_ph_x64_rwdi.dll'
    & (Join-Path $PSScriptRoot 'Build-MovementPatch.ps1') -GameDll $gameDll -OutputDirectory (Join-Path $buildFolder 'native')
}
$null = [IO.Directory]::CreateDirectory($buildFolder)
$pakPath = Join-Path $buildFolder 'data2.pak'
$pendingPak = "$pakPath.$([guid]::NewGuid().ToString('N')).tmp"
$encoding = [Text.UTF8Encoding]::new($false)

try {
    $archive = [IO.Compression.ZipFile]::Open($pendingPak, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $entry = $archive.CreateEntry($entryName, [IO.Compression.CompressionLevel]::Optimal)
        $writer = [IO.StreamWriter]::new($entry.Open(), $encoding)
        try { $writer.Write($wheel) }
        finally { $writer.Dispose() }
    }
    finally { $archive.Dispose() }
    Move-Item -LiteralPath $pendingPak -Destination $pakPath -Force
}
finally { [IO.File]::Delete($pendingPak) }

Write-Output "Built $pakPath"
