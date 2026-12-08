[CmdletBinding()]
param(
    [string]$GamePath,
    [string]$SourcePak,
    [ValidateRange(0.0, 0.99)]
    [double]$Slowdown = 0.70
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$buildFolder = Join-Path $projectRoot 'builds'
$objects = Join-Path $buildFolder 'obj/asi'
$null = [IO.Directory]::CreateDirectory($objects)

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (!(Test-Path -LiteralPath $vswhere)) { throw 'Install Visual Studio 2022 with Desktop development with C++.' }
$vs = & $vswhere -latest -version '[17.0,18.0)' -products '*' `
    -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$vs) { throw 'Visual Studio 2022 with the MSVC x64 toolset was not found.' }

$pluginSource = Join-Path $projectRoot 'src/asi/WheelSwapEnhanced.cpp'
$compiledPlugin = Join-Path $objects 'WheelSwapEnhanced.asi'
$objectPath = Join-Path $objects 'WheelSwapEnhanced.obj'
$libraryPath = Join-Path $objects 'WheelSwapEnhanced.lib'
$compilerEnv = @{}
$savedEnv = @{}
try {
    $env:WSE_VCVARS64 = Join-Path $vs 'VC/Auxiliary/Build/vcvars64.bat'
    $settings = & $env:ComSpec /d /c 'call "%WSE_VCVARS64%" >nul && (set PATH & set INCLUDE & set LIB)'
    if ($LASTEXITCODE -ne 0) { throw 'Could not initialize the MSVC x64 environment.' }
    foreach ($line in $settings) {
        if ($line -match '^(Path|INCLUDE|LIB|LIBPATH)=(.*)$') {
            $compilerEnv[$Matches[1]] = $Matches[2]
        }
    }
    foreach ($name in $compilerEnv.Keys) {
        $savedEnv[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $compilerEnv[$name], 'Process')
    }
    & cl.exe /nologo /std:c++17 /W4 /WX /O2 /MT /LD "/Fo$objectPath" $pluginSource `
        /link /MACHINE:X64 "/OUT:$compiledPlugin" "/IMPLIB:$libraryPath" bcrypt.lib
    if ($LASTEXITCODE -ne 0) { throw 'Could not compile WheelSwapEnhanced.asi.' }
}
finally {
    foreach ($name in $savedEnv.Keys) {
        [Environment]::SetEnvironmentVariable($name, $savedEnv[$name], 'Process')
    }
    Remove-Item Env:WSE_VCVARS64 -ErrorAction SilentlyContinue
}

$pakOptions = @{ Slowdown = $Slowdown }
if ($GamePath) { $pakOptions.GamePath = $GamePath }
if ($SourcePak) { $pakOptions.SourcePak = $SourcePak }

$readme = [IO.File]::ReadAllText((Join-Path $projectRoot 'README.md'))
$development = $readme.IndexOf("`n## Development", [StringComparison]::Ordinal)
if ($development -lt 0) { throw 'Could not find the Development heading in README.md.' }
$playerReadme = $readme.Substring(0, $development).TrimEnd() + "`n"

$stage = Join-Path $buildFolder 'asi'
$bin = Join-Path $stage 'ph_ft/work/bin/x64'
$null = [IO.Directory]::CreateDirectory($bin)
Copy-Item -LiteralPath $compiledPlugin -Destination (Join-Path $bin 'WheelSwapEnhanced.asi') -Force
[IO.File]::WriteAllText((Join-Path $stage 'README.md'), $playerReadme, [Text.UTF8Encoding]::new($false))

& (Join-Path $PSScriptRoot 'Build-Mod.ps1') -OutputDirectory (Join-Path $stage 'ph_ft/source') -WheelMode Tap @pakOptions

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipPath = Join-Path $buildFolder 'Wheel Swap Enhanced - ASI.zip'
$pending = "$zipPath.$([guid]::NewGuid().ToString('N')).tmp"
try {
    $archive = [IO.Compression.ZipFile]::Open($pending, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in 'README.md', 'ph_ft/work/bin/x64/WheelSwapEnhanced.asi', 'ph_ft/source/data2.pak') {
            $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, (Join-Path $stage $name), $name)
        }
    }
    finally { $archive.Dispose() }
    Move-Item -LiteralPath $pending -Destination $zipPath -Force
}
finally { [IO.File]::Delete($pending) }
Write-Output "Built $zipPath"
