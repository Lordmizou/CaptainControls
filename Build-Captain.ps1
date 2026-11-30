# Build one MO2 overlay from the exact StarPhone source snapshot. Run on Windows.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$commit = 'e9bd27f24543848160e1a718e527a834a78068b3'
function Run([string]$exe, [string[]]$arguments) {
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) { throw "$exe failed ($LASTEXITCODE). See output above." }
}
foreach ($tool in @('git','xmake')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "Missing $tool. Install Git for Windows and xmake; Visual Studio 2022 Build Tools with Desktop development with C++ / Windows SDK is also required." }
}
# Use a unique build directory instead of changing any existing StarPhone checkout.
$work = Join-Path ([System.IO.Path]::GetTempPath()) ('CaptainApp-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
$src = Join-Path $work 'starfield-phone'
Run 'git' @('clone','https://github.com/Stevenzsc/starfield-phone.git',$src)
Push-Location $src
try {
    Run 'git' @('checkout','--detach',$commit)
    Run 'git' @('submodule','update','--init','--recursive')
    Run 'git' @('apply','--check',(Join-Path $root 'CaptainApp.patch'))
    Run 'git' @('apply',(Join-Path $root 'CaptainApp.patch'))
    Push-Location 'plugin'
    try {
        Run 'xmake' @('config','-y','--mode=releasedbg','--toolchain=msvc')
        Run 'xmake' @('build','-y','PhoneTest')
    } finally { Pop-Location }
    $dll = @(Get-ChildItem (Join-Path $src 'plugin/build') -Filter 'PhoneTest.dll' -Recurse -File)
    if ($dll.Count -ne 1) { throw "Expected one freshly built PhoneTest.dll, found $($dll.Count)." }
    $stage = Join-Path $work 'MO2'
    $plugins = Join-Path $stage 'SFSE/Plugins'
    $web = Join-Path $plugins 'PhoneTest/web'
    New-Item -ItemType Directory -Force $web | Out-Null
    Copy-Item $dll[0].FullName (Join-Path $plugins 'PhoneTest.dll')
    Copy-Item (Join-Path $root 'captainnav.json') (Join-Path $web 'captainnav.json')
    $archive = Join-Path $root 'CaptainControls_v0.2_MO2.zip'
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $archive -Force
    Write-Host "Built: $archive" -ForegroundColor Green
    Write-Host 'Install as a single MO2 overlay below StarPhone; leave RemoteGravJump v0.3 enabled. Disable old CaptainControls and preview.'
} finally { Pop-Location }
