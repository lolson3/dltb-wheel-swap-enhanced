[CmdletBinding()]
param(
    [string]$GamePath,

    [string]$SourcePak,

    [string]$OutputDirectory,

    [switch]$IncludeMovement,

    [ValidateSet('Legacy', 'Tap', 'Instant')]
    [string]$WheelMode = 'Legacy',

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
    $nodes = [IO.File]::ReadAllText($patchPath) | ConvertFrom-Json
    $slowdownValue = $Slowdown.ToString('0.000000', [Globalization.CultureInfo]::InvariantCulture)
    ($nodes | Where-Object id -EQ 317).'Value on True'.value = $slowdownValue
    if ($WheelMode -eq 'Tap') {
        ($nodes | Where-Object id -EQ 314).Duration.value = '0.100000'
    } elseif ($WheelMode -eq 'Instant') {
        # Press opens through the existing eligibility checks. Release uses the same close path.
        ($nodes | Where-Object id -EQ 313).True = 324
        ($nodes | Where-Object id -EQ 310).False = 318
        ($nodes | Where-Object id -EQ 328).False = 230
        $nodes = $nodes | Where-Object { $_.id -notin 311, 314, 323, 329 }
    }
    $nodeJson = ConvertTo-Json -InputObject @($nodes) -Compress -Depth 10
    $graphStart = '"type":"CActionGraphSymbolData","uuid":"{84fe2625-00d1-40a0-b378-39580092b978}","hash":"","nodes":['
    $Original = Replace-WheelText $Original $graphStart ($graphStart + $nodeJson.Trim('[', ']') + ',')

    # Route visibility through the camera lock and input through the tap/hold handler.
    $visibility = '"type":"CActionOnFieldChanged","id":23,"Next":'
    $Original = Replace-WheelText $Original ($visibility + '24,') ($visibility + '319,')
    $input = '"type":"CActionOnInput","id":40,"Next":'
    $Original = Replace-WheelText $Original ($input + '230,') ($input + '309,')

    # Changes to wheel availability can close a wheel but must not bypass the hold timer.
    $allowOpen = '"type":"CActionOnFieldChanged","id":27,"Next":'
    $Original = Replace-WheelText $Original ($allowOpen + '230,') ($allowOpen + '327,')
    $hudGroup = '"type":"CActionBranch","id":145,"Condition":{"src_node":301,"src_prop":"Value","value":"1"},"False":'
    $Original = Replace-WheelText $Original ($hudGroup + '230,') ($hudGroup + '327,')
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

function Read-PakEntryText {
    param($Archive, [string]$Name, [Text.Encoding]$Encoding, [bool]$DetectBom)

    $entry = $Archive.GetEntry($Name)
    if ($null -eq $entry) { throw "$Name is missing from $SourcePak" }
    $reader = [IO.StreamReader]::new($entry.Open(), $Encoding, $DetectBom)
    try { $reader.ReadToEnd() }
    finally { $reader.Dispose() }
}

function Edit-TapBindings {
    param([string]$Text, [string]$Actions, [bool]$Keyboard)

    $pattern = '(?m)^(?<prefix>[ \t]*AddAction\(' + $Actions +
        '[ \t]*,[^\r\n]+?TapTime\()0\.21(?<suffix>\)[^\r\n]*(?:\r?\n|\z))'
    if ([regex]::Matches($Text, $pattern).Count -ne 3) {
        throw 'The stock quick-cycle bindings have changed. Review the input scripts for this game version.'
    }
    if ($WheelMode -eq 'Tap') {
        return [regex]::Replace($Text, $pattern, '${prefix}0.10${suffix}')
    }

    $Text = [regex]::Replace($Text, $pattern, '')
    if ($Keyboard) {
        # Keep the GUI wheel actions in their rebindable groups after removing the cycle actions.
        $layout = '(?m)^[ \t]*Action\(' + $Actions + '\);[ \t]*(?:\r?\n|\z)'
        if ([regex]::Matches($Text, $layout).Count -ne 3) { throw 'The stock keyboard wheel groups have changed.' }
        return [regex]::Replace($Text, $layout, '')
    }
    [regex]::Replace($Text, '(?m)^([ \t]*Action\()_ACTION_CONSUMABLE_NEXT(?=,)', '${1}_ACTION_GUI_WHEEL_UP')
}

$entryName = 'gui/hud_pc/quick_select_wheel_pc.gui'
$encoding = [Text.UTF8Encoding]::new($false)
$payload = [ordered]@{}
$sourceArchive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $SourcePak).ProviderPath)
try {
    $wheel = Apply-WheelPatch (Read-PakEntryText $sourceArchive $entryName $encoding $true)
    $null = $wheel | ConvertFrom-Json
    $payload[$entryName] = $encoding.GetBytes($wheel)

    if ($WheelMode -ne 'Legacy') {
        # Use a byte-preserving encoding for the input scripts and edit only the wheel bindings.
        $scriptEncoding = [Text.Encoding]::GetEncoding(28591)
        $keyboard = 'scripts/inputs/inputs_keyboard.scr'
        $controller = 'scripts/inputs/inputs_pad.scr'
        $keyboardText = Read-PakEntryText $sourceArchive $keyboard $scriptEncoding $false
        $controllerText = Read-PakEntryText $sourceArchive $controller $scriptEncoding $false
        $keyboardActions = '_ACTION_(?:WEAPON_NEXT|EQUIPEMENT_NEXT_ADDITIONAL|CONSUMABLE_NEXT)'
        $controllerActions = '_ACTION_(?:WEAPON_NEXT|EQUIPEMENT_NEXT|CONSUMABLE_NEXT)'
        $payload[$keyboard] = $scriptEncoding.GetBytes((Edit-TapBindings $keyboardText $keyboardActions $true))
        $payload[$controller] = $scriptEncoding.GetBytes((Edit-TapBindings $controllerText $controllerActions $false))
    }
}
finally { $sourceArchive.Dispose() }

if ($IncludeMovement) {
    $gameDll = Join-Path $gameRoot 'ph_ft/work/bin/x64/gamedll_ph_x64_rwdi.dll'
    & (Join-Path $PSScriptRoot 'Build-MovementPatch.ps1') -GameDll $gameDll -OutputDirectory (Join-Path $buildFolder 'native')
}
$null = [IO.Directory]::CreateDirectory($buildFolder)
$pakPath = Join-Path $buildFolder 'data2.pak'
$pendingPak = "$pakPath.$([guid]::NewGuid().ToString('N')).tmp"
try {
    $archive = [IO.Compression.ZipFile]::Open($pendingPak, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in $payload.Keys) {
            $entry = $archive.CreateEntry($name, [IO.Compression.CompressionLevel]::Optimal)
            $stream = $entry.Open()
            try { $stream.Write($payload[$name], 0, $payload[$name].Length) }
            finally { $stream.Dispose() }
        }
    }
    finally { $archive.Dispose() }
    Move-Item -LiteralPath $pendingPak -Destination $pakPath -Force
}
finally { [IO.File]::Delete($pendingPak) }

Write-Output "Built $pakPath"
