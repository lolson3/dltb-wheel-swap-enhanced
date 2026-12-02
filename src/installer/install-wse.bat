@echo off
setlocal DisableDelayedExpansion
if not exist "%~dp0ph_ft\work\bin\x64\DyingLightGame_TheBeast_x64_rwdi.exe" (
    echo Game directory could not be found. Move install-wse.bat to the Dying Light The Beast folder. 1>&2
    exit /b 1
)
set "WHEEL_SWAP_INSTALLER=%~f0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$source = [IO.File]::ReadAllText($env:WHEEL_SWAP_INSTALLER); $parts = [regex]::Split($source, '(?m)^:WSE_(?:INSTALLER|WHEEL_BUILDER|MOVEMENT_BUILDER|WHEEL_NODES)\r?$', 5); & ([scriptblock]::Create($parts[1]))"
set "result=%ERRORLEVEL%"
echo.
pause
exit /b %result%

:WSE_INSTALLER
$ErrorActionPreference = 'Stop'
$gameRoot = [IO.Path]::GetDirectoryName($env:WHEEL_SWAP_INSTALLER)

Write-Host 'Dying Light: The Beast Wheel Swap Enhanced'
Write-Host '1. Install'
Write-Host '2. Uninstall'
do {
    $selection = (Read-Host 'Choose 1 or 2').Trim()
} until ($selection -in '1', '2')
$Uninstall = $selection -eq '2'

$sourceFolder = Join-Path $gameRoot 'ph_ft/source'
$dllName = 'gamedll_ph_x64_rwdi.dll'
$gameDll = Join-Path $gameRoot "ph_ft/work/bin/x64/$dllName"
if (-not (Test-Path -LiteralPath (Join-Path $sourceFolder 'data0.pak') -PathType Leaf)) {
    throw 'Choose the Dying Light The Beast folder that contains ph_ft.'
}
if (Get-Process -Name 'DyingLightGame_TheBeast*' -ErrorAction SilentlyContinue) {
    throw 'Close Dying Light: The Beast first.'
}

$stateFolder = Join-Path $gameRoot 'ph_ft/wheel-swap-enhanced'
$manifestPath = Join-Path $stateFolder 'install.json'
$backupPath = Join-Path $stateFolder "$dllName.original"
$stagedPak = Join-Path $stateFolder 'wheel.pak.tmp'
$stagedDll = Join-Path $stateFolder 'movement.dll.tmp'

if ($Uninstall) {
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw 'No installer-managed copy was found in this game folder.'
    }
    $state = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
    if ($state.PakName -notmatch '^data[2-7]\.pak$' -or
        @($state.PakHash, $state.StockDllHash, $state.PatchedDllHash).Where({ $_ -notmatch '^[A-Fa-f0-9]{64}$' }).Count) {
        throw 'Invalid installation record. The game files have been left in place.'
    }
    $pakPath = Join-Path $sourceFolder $state.PakName
    $pakExists = Test-Path -LiteralPath $pakPath -PathType Leaf
    if ($pakExists -and (Get-FileHash -LiteralPath $pakPath).Hash -ne $state.PakHash) {
        throw "$($state.PakName) has changed since installation. Move that PAK aside before continuing."
    }

    $dllExists = Test-Path -LiteralPath $gameDll -PathType Leaf
    $dllHash = if ($dllExists) { (Get-FileHash -LiteralPath $gameDll).Hash }
    if (-not $dllExists -or $dllHash -eq $state.PatchedDllHash) {
        if (-not (Test-Path -LiteralPath $backupPath -PathType Leaf) -or
            (Get-FileHash -LiteralPath $backupPath).Hash -ne $state.StockDllHash) {
            throw 'The stock DLL backup is missing or changed. Use Steam to verify the game files before uninstalling.'
        }
        if ($dllExists) { [IO.File]::Replace($backupPath, $gameDll, [NullString]::Value) }
        else { [IO.File]::Move($backupPath, $gameDll) }
    } elseif ($dllHash -ne $state.StockDllHash) {
        Write-Host 'The installed DLL has changed. The uninstaller is keeping that version.'
    }

    if ($pakExists) { [IO.File]::Delete($pakPath) }
    [IO.File]::Delete($backupPath)
    [IO.File]::Delete($stagedPak)
    [IO.File]::Delete($stagedDll)
    [IO.File]::Delete($manifestPath)
    [IO.Directory]::Delete($stateFolder)
    Write-Host 'Wheel Swap Enhanced was uninstalled.'
    return
}

if (Test-Path -LiteralPath $stateFolder) {
    throw 'An installation record already exists. Choose option 2 before reinstalling.'
}
$pakName = 2..7 | ForEach-Object { "data$_.pak" } |
    Where-Object { -not (Test-Path -LiteralPath (Join-Path $sourceFolder $_)) } |
    Select-Object -First 1
if (-not $pakName) { throw 'All PAK slots from data2.pak through data7.pak are in use.' }
if ($parts.Count -ne 5) { throw 'Use install-wse.bat from the installer ZIP.' }

$stockHash = (Get-FileHash -LiteralPath $gameDll).Hash
$pakPath = Join-Path $sourceFolder $pakName
$workFolder = Join-Path ([IO.Path]::GetTempPath()) ('wheel-swap-' + [guid]::NewGuid().ToString('N'))
$null = [IO.Directory]::CreateDirectory($workFolder)
$builtPak = Join-Path $workFolder 'data2.pak'
$builtDll = Join-Path $workFolder "native/$dllName"
$scriptFolder = Join-Path $workFolder 'scripts'
$wheelBuilder = Join-Path $scriptFolder 'Build-Mod.ps1'
$movementBuilder = Join-Path $scriptFolder 'Build-MovementPatch.ps1'
$sourceFolderInBuild = Join-Path $workFolder 'src'
$patchFolder = Join-Path $sourceFolderInBuild 'wheel'
$wheelNodes = Join-Path $patchFolder 'quick-select-nodes.json'
$stateCreated = $false
$dllInstalled = $false
$pakInstalled = $false

try {
    $null = [IO.Directory]::CreateDirectory($scriptFolder)
    $null = [IO.Directory]::CreateDirectory($patchFolder)
    [IO.File]::WriteAllText($wheelBuilder, $parts[2])
    [IO.File]::WriteAllText($movementBuilder, $parts[3])
    [IO.File]::WriteAllText($wheelNodes, $parts[4])
    & $wheelBuilder -GamePath $gameRoot -IncludeMovement -OutputDirectory $workFolder
    $patchedHash = (Get-FileHash -LiteralPath $builtDll).Hash
    if ($stockHash -eq $patchedHash) {
        throw 'A manually patched DLL is already installed. Restore the stock DLL and remove the old wheel PAK before installing.'
    }

    $null = New-Item -Path $stateFolder -ItemType Directory
    $stateCreated = $true
    $state = @{ PakName = $pakName; PakHash = (Get-FileHash -LiteralPath $builtPak).Hash
                StockDllHash = $stockHash; PatchedDllHash = $patchedHash }
    [IO.File]::WriteAllText($manifestPath, ($state | ConvertTo-Json))

    # Stage on the game volume so the PAK move and DLL replacement each happen atomically.
    [IO.File]::Copy($builtPak, $stagedPak)
    [IO.File]::Copy($builtDll, $stagedDll)
    [IO.File]::Move($stagedPak, $pakPath)
    $pakInstalled = $true
    if ((Get-FileHash -LiteralPath $gameDll).Hash -ne $stockHash) {
        throw 'The game DLL changed during installation. Retry after Steam finishes updating.'
    }
    [IO.File]::Replace($stagedDll, $gameDll, $backupPath)
    $dllInstalled = $true
}
catch {
    if ($stateCreated) {
        # Keep the record and backup if rollback itself fails so the uninstall option can recover.
        if ($dllInstalled) { [IO.File]::Replace($backupPath, $gameDll, [NullString]::Value) }
        if ([IO.File]::Exists($backupPath)) { throw }
        if ($pakInstalled) { [IO.File]::Delete($pakPath) }
        [IO.File]::Delete($stagedPak)
        [IO.File]::Delete($stagedDll)
        [IO.File]::Delete($manifestPath)
        [IO.Directory]::Delete($stateFolder)
    }
    throw
}
finally {
    [IO.File]::Delete($builtPak)
    [IO.File]::Delete($builtDll)
    [IO.File]::Delete($wheelBuilder)
    [IO.File]::Delete($movementBuilder)
    [IO.File]::Delete($wheelNodes)
    if ([IO.Directory]::Exists($scriptFolder)) { [IO.Directory]::Delete($scriptFolder) }
    if ([IO.Directory]::Exists($patchFolder)) { [IO.Directory]::Delete($patchFolder) }
    if ([IO.Directory]::Exists($sourceFolderInBuild)) { [IO.Directory]::Delete($sourceFolderInBuild) }
    $nativeFolder = Join-Path $workFolder 'native'
    if ([IO.Directory]::Exists($nativeFolder)) { [IO.Directory]::Delete($nativeFolder) }
    [IO.Directory]::Delete($workFolder)
}

Write-Host "Installed Wheel Swap Enhanced as $pakName."
Write-Host 'The original DLL was backed up. Choose option 2 to restore it.'
