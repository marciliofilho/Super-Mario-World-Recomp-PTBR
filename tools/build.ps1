<#
.SYNOPSIS
    Pipeline do port PT-BR: ROM traduzida -> C gerado -> executavel nativo.

.DESCRIPTION
    Encapsula o fluxo oficial do snesrecomp (tools/build_game.py, dirigido por
    title.json) mantendo as decisoes deste port:

      1. usa a ROM traduzida por padrao (rom/smw-ptbr.sfc), cuja identidade
         esta declarada em rom_identity.txt;
      2. mantem build/ e cache fora do drive C: (exigencia do build_game.py);
      3. descobre o CMake do Visual Studio via vswhere;
      4. opcionalmente grava uma versao propria em VERSION durante o build e
         restaura o arquivo ao final (a arvore do git fica limpa).

.PARAMETER Rom
    ROM de entrada. Padrao: <projeto>\rom\smw-ptbr.sfc

.PARAMETER BuildDir
    Diretorio de build. Padrao: <projeto>\build

.PARAMETER Cache
    Cache compartilhado (compilador, cargo, downloads). Padrao: <projeto>\.cache

.PARAMETER Profile
    quick (padrao do engine) ou release.

.PARAMETER Jobs
    Numero de jobs paralelos. 0 = padrao do build_game.py.

.PARAMETER CMake
    Caminho do cmake.exe. Vazio = descoberta via vswhere/PATH.

.PARAMETER Version
    Se informado, grava essa versao em VERSION durante o build e restaura depois.

.PARAMETER GenerateOnly
    Apenas prepara o codigo gerado e os modulos nativos, sem compilar.

.PARAMETER Define
    Definicoes CMake extras (repetivel), passadas como --define.

.EXAMPLE
    .\tools\build.ps1 -Profile release

.EXAMPLE
    .\tools\build.ps1 -Version 0.15.17-ptbr -GenerateOnly
#>
[CmdletBinding()]
param(
    [string]$Rom,
    [string]$BuildDir,
    [string]$Cache,
    [ValidateSet('quick', 'release')][string]$Profile = 'release',
    [int]$Jobs = 0,
    [string]$CMake,
    [string]$Version,
    [switch]$GenerateOnly,
    [string[]]$Define = @()
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Proj = Split-Path -Parent $PSScriptRoot
if (-not $Rom) { $Rom = Join-Path $Proj 'rom\smw-ptbr.sfc' }
if (-not $BuildDir) { $BuildDir = Join-Path $Proj 'build' }
if (-not $Cache) { $Cache = Join-Path $Proj '.cache' }

# --- MinGW (o snesrecomp rejeita MSVC no Windows) ---------------------------
if (-not (Get-Command gcc.exe -ErrorAction SilentlyContinue)) {
    $wingetPackages = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    $candidates = @()
    if (Test-Path $wingetPackages) {
        $candidates += Get-ChildItem $wingetPackages -Directory -Filter 'BrechtSanders.WinLibs*' -ErrorAction SilentlyContinue |
            ForEach-Object { Join-Path $_.FullName 'mingw64\bin' }
    }
    $candidates += 'C:\msys64\mingw64\bin'
    foreach ($candidate in $candidates) {
        if (Test-Path (Join-Path $candidate 'gcc.exe')) {
            $env:PATH = "$candidate;$env:PATH"
            Write-Host "mingw  : $candidate" -ForegroundColor Yellow
            break
        }
    }
}
if (-not (Get-Command gcc.exe -ErrorAction SilentlyContinue)) {
    throw "MinGW GCC/G++ nao encontrado no PATH (instale o WinLibs: winget install BrechtSanders.WinLibs.POSIX.UCRT)"
}

# --- ZLIB do MinGW (exigida pelo recomp-persistence-core) -------------------
$ZlibRoot = Join-Path $Proj 'deps\zlib-mingw'
if (Test-Path (Join-Path $ZlibRoot 'include\zlib.h')) {
    $Define += "-DCMAKE_PREFIX_PATH=$($ZlibRoot.Replace('\','/'))"
    $Define += '-DZLIB_USE_STATIC_LIBS=ON'
    Write-Host "zlib   : $ZlibRoot (estatica, MinGW)"
}

if (-not (Test-Path $Rom)) {
    throw "ROM nao encontrada: $Rom`nColoque a ROM traduzida em rom\smw-ptbr.sfc ou use -Rom."
}

$BuildTool = Join-Path $Proj 'snesrecomp\tools\build_game.py'
if (-not (Test-Path $BuildTool)) { throw "build_game.py nao encontrado: $BuildTool" }

# --- Python -----------------------------------------------------------------
$Py = 'C:\Users\Usuario\AppData\Local\Programs\Python\Python312\python.exe'
if (-not (Test-Path $Py)) { $Py = (Get-Command python.exe -ErrorAction Stop).Source }

# --- CMake ------------------------------------------------------------------
function Find-CMake {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path $vswhere) {
        foreach ($install in @(& $vswhere -all -products * -property installationPath 2>$null)) {
            if (-not $install) { continue }
            $candidate = Join-Path $install 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
            if (Test-Path $candidate) { return $candidate }
        }
    }
    $onPath = Get-Command cmake.exe -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    return $null
}
if (-not $CMake) {
    $CMake = Find-CMake
    if (-not $CMake) { throw "cmake nao encontrado (instale VS 2022 Build Tools com VC.CMake.Project)" }
}

Write-Host "python : $Py"
Write-Host "cmake  : $CMake"
Write-Host "rom    : $Rom"
Write-Host "build  : $BuildDir"
Write-Host "cache  : $Cache"
Write-Host ""

New-Item -ItemType Directory -Path $BuildDir -Force | Out-Null
New-Item -ItemType Directory -Path $Cache -Force | Out-Null

$Arguments = @(
    $BuildTool,
    '--title', $Proj,
    '--rom', $Rom,
    '--build-dir', $BuildDir,
    '--cache', $Cache,
    '--profile', $Profile,
    '--cmake', $CMake
)
if ($Jobs -gt 0) { $Arguments += @('--jobs', "$Jobs") }
if ($GenerateOnly) { $Arguments += '--generate-only' }
foreach ($d in $Define) { $Arguments += "--define=$d" }

# --- versao temporaria ------------------------------------------------------
$VersionFile = Join-Path $Proj 'VERSION'
$SavedVersion = $null
$VersionTouched = $false
if ($Version) {
    if (Test-Path $VersionFile) { $SavedVersion = [System.IO.File]::ReadAllText($VersionFile) }
    [System.IO.File]::WriteAllText($VersionFile, "$Version`n")
    $VersionTouched = $true
    Write-Host "versao : $Version (VERSION temporario)" -ForegroundColor Yellow
}

try {
    & $Py @Arguments
    $code = $LASTEXITCODE
} finally {
    if ($VersionTouched) {
        if ($null -ne $SavedVersion) { [System.IO.File]::WriteAllText($VersionFile, $SavedVersion) }
        else { Remove-Item $VersionFile -Force -ErrorAction SilentlyContinue }
    }
}

if ($code -ne 0) { throw "build falhou (exit $code)" }

$exe = Get-ChildItem $BuildDir -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue |
       Where-Object { $_.Name -like 'SuperMarioWorld*' } |
       Sort-Object LastWriteTime -Descending | Select-Object -First 1
Write-Host ""
if ($exe) { Write-Host "Executavel: $($exe.FullName)" -ForegroundColor Green }
else { Write-Host "Build concluido, mas o .exe nao foi encontrado em $BuildDir." -ForegroundColor Yellow }
