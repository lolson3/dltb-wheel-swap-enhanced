[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$projectRoot = Split-Path -Parent $PSScriptRoot
$installerSource = Join-Path $projectRoot 'src/installer/install-wse.bat'
$installer = [IO.File]::ReadAllText($installerSource).TrimEnd()
$payloads = [ordered]@{
    WHEEL_BUILDER = 'scripts/Build-Mod.ps1'
    MOVEMENT_BUILDER = 'scripts/Build-MovementPatch.ps1'
    WHEEL_NODES = 'src/wheel/quick-select-nodes.json'
}
foreach ($section in $payloads.Keys) {
    $source = [IO.File]::ReadAllText((Join-Path $projectRoot $payloads[$section])).TrimEnd()
    $installer += "`n:WSE_$section`n$source"
}
$installer = ($installer + "`n") -replace '\r?\n', "`r`n"

$releaseReadme = [IO.File]::ReadAllText((Join-Path $projectRoot 'docs/Legacy-Install.md')).TrimEnd() + "`n"

$buildFolder = Join-Path $projectRoot 'builds'
$null = [IO.Directory]::CreateDirectory($buildFolder)
$zipPath = Join-Path $buildFolder 'Wheel Swap Enhanced - Installer.zip'
$pending = "$zipPath.$([guid]::NewGuid().ToString('N')).tmp"
try {
    $archive = [IO.Compression.ZipFile]::Open($pending, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $contents = [ordered]@{
            'install-wse.bat' = $installer
            'README.md' = $releaseReadme
        }
        foreach ($name in $contents.Keys) {
            $entry = $archive.CreateEntry($name)
            $writer = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
            try { $writer.Write($contents[$name]) }
            finally { $writer.Dispose() }
        }
    }
    finally { $archive.Dispose() }
    Move-Item -LiteralPath $pending -Destination $zipPath -Force
}
finally { [IO.File]::Delete($pending) }

Write-Output "Built $zipPath"
