[CmdletBinding()]
param(
    [string]$SourcePak,

    [ValidateRange(0.0, 0.99)]
    [double]$Slowdown
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-UniqueMatch {
    param([string]$Text, [string]$Pattern)

    $foundMatches = [regex]::Matches($Text, $Pattern)
    if ($foundMatches.Count -ne 1) {
        throw "Expected one wheel graph match for $Pattern, found $($foundMatches.Count)."
    }
    $foundMatches[0]
}

function Copy-WheelPatch {
    param([string]$Original, [string]$Patched)

    $graph = ($Original | ConvertFrom-Json).components.data |
        Where-Object uuid -EQ '{84fe2625-00d1-40a0-b378-39580092b978}'
    if ($null -eq $graph -or ($graph.nodes.id | Measure-Object -Maximum).Maximum -ne 308) {
        throw 'The archived quick-select graph has changed. Review the patch against this game version.'
    }

    # Copy the added nodes and changed connections from the checked-in wheel.
    $graphStart = [regex]::Escape('"type":"CActionGraphSymbolData","uuid":"{84fe2625-00d1-40a0-b378-39580092b978}","hash":"","nodes":[')
    $firstOriginalNode = [regex]::Escape('{"type":"CChangeHudGroupState","id":43,')
    $addedNodes = '(?s)' + $graphStart + '.*?(?=' + $firstOriginalNode + ')'
    $visibilityConnection = [regex]::Escape('"type":"CActionOnFieldChanged","id":23,"Next":') + '\d+'
    $inputConnection = [regex]::Escape('"type":"CActionOnInput","id":40,"Next":') + '\d+'
    $slowdownConnection = [regex]::Escape('"type":"CActionMultiplyFloat","id":221,"Value1":{"src_node":9,"src_prop":"Value","value":"0.000000"},"Value2":') + '\{[^{}]+\}'

    foreach ($connection in $addedNodes, $visibilityConnection, $inputConnection, $slowdownConnection) {
        $archivedMatch = Get-UniqueMatch $Original $connection
        $patchedMatch = Get-UniqueMatch $Patched $connection
        $Original = $Original.Remove($archivedMatch.Index, $archivedMatch.Length).Insert($archivedMatch.Index, $patchedMatch.Value)
    }

    # Remove the two components so the shared wheel cannot register either Player input blocker.
    foreach ($blockerId in 'ab3401a9-8cfd-4ef5-abfe-81c942c67ce7', 'b6efa35b-a969-42cb-bdd5-5fe8f02e7566') {
        $blocker = ',{"class":"gui::CInputTargetBlockerComponent","uuid":"{' + $blockerId + '}","InputTargetType":"Player"}'
        $null = Get-UniqueMatch $Original ([regex]::Escape($blocker))
        $Original = $Original.Replace($blocker, '')
    }
    $Original
}

$entryName = 'gui/hud_pc/quick_select_wheel_pc.gui'
$modFile = Join-Path $PSScriptRoot "mod/$entryName"
$wheel = [IO.File]::ReadAllText($modFile)

if ($SourcePak) {
    $sourceArchive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $SourcePak).ProviderPath)
    try {
        $entry = $sourceArchive.GetEntry($entryName)
        if ($null -eq $entry) { throw "$entryName is missing from $SourcePak" }
        $reader = [IO.StreamReader]::new($entry.Open())
        try { $originalWheel = $reader.ReadToEnd() }
        finally { $reader.Dispose() }
    }
    finally { $sourceArchive.Dispose() }
    $wheel = Copy-WheelPatch $originalWheel $wheel
}

$slowdownValue = Get-UniqueMatch $wheel '"type":"CActionSelectUsingBool","id":317,[^\r\n]+?"Value on True":\{"value":"(?<value>\d+\.\d+)"\}'
$value = $slowdownValue.Groups['value']
if ($PSBoundParameters.ContainsKey('Slowdown')) {
    $override = $Slowdown.ToString('0.000000', [Globalization.CultureInfo]::InvariantCulture)
    $wheel = $wheel.Remove($value.Index, $value.Length).Insert($value.Index, $override)
}

# Validate the payload without rewriting the game's JSON.
$null = $wheel | ConvertFrom-Json
$buildFolder = Join-Path $PSScriptRoot 'builds'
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
