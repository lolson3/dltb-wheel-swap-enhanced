[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$installerSource = Join-Path $PSScriptRoot 'install-wse.bat'
$installer = [IO.File]::ReadAllText($installerSource).TrimEnd()
$payloads = [ordered]@{
    WHEEL_BUILDER = 'Build-Mod.ps1'
    MOVEMENT_BUILDER = 'Build-MovementPatch.ps1'
    WHEEL_NODES = 'mod/quick-select-nodes.json'
}
foreach ($section in $payloads.Keys) {
    $source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $payloads[$section])).TrimEnd()
    $installer += "`n:WSE_$section`n$source"
}
$installer = ($installer + "`n") -replace '\r?\n', "`r`n"

$buildFolder = Join-Path $PSScriptRoot 'builds'
$null = [IO.Directory]::CreateDirectory($buildFolder)
$zipPath = Join-Path $buildFolder 'Wheel Swap Enhanced - Installer.zip'
$pending = "$zipPath.$([guid]::NewGuid().ToString('N')).tmp"
try {
    $archive = [IO.Compression.ZipFile]::Open($pending, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $entry = $archive.CreateEntry('install-wse.bat')
        $writer = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
        try { $writer.Write($installer) }
        finally { $writer.Dispose() }
        $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $archive, (Join-Path $PSScriptRoot 'README.md'), 'README.md'
        )
    }
    finally { $archive.Dispose() }
    Move-Item -LiteralPath $pending -Destination $zipPath -Force
}
finally { [IO.File]::Delete($pending) }

Write-Output "Built $zipPath"
