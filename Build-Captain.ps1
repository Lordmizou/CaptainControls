# Build a fresh Captain Controls overlay from the pinned StarPhone source snapshot.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$captainVersion = '0.5.28.2'
$buildScriptRevision = '0.5.28.2-liga-remote-individual-logistics-bridge1.1-loaderfix'
$commit = 'e9bd27f24543848160e1a718e527a834a78068b3'
$patchPath = Join-Path $root 'CaptainApp.patch'
$menuPath = Join-Path $root 'captainnav.json'
$expectedCaption = 'LOCAL SHIP NETWORK // CAPTAIN CONTROLS ' + $captainVersion
$expectedDiagnostic = 'captain ' + $captainVersion + ': default landing page opened (flight controls and quests)'

function Run([string]$exe, [string[]]$arguments) {
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) { throw "$exe failed ($LASTEXITCODE). See output above." }
}

# Reject an incomplete update before doing the expensive native build.
$patchText = [System.IO.File]::ReadAllText($patchPath)
$menu = [System.IO.File]::ReadAllText($menuPath) | ConvertFrom-Json
if (($menu.id -ne 'captainnav') -or (@($menu.pages.home.blocks.note) -notcontains $expectedCaption)) {
    throw "captainnav.json is not the Captain Controls $captainVersion menu. Update the root menu file together with CaptainApp.patch."
}
if (-not $patchText.Contains($expectedDiagnostic)) {
    throw "CaptainApp.patch is not the Captain Controls $captainVersion patch. Update the repository root file."
}

foreach ($tool in @('git', 'xmake', 'python')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "Missing $tool. Install Git for Windows and xmake, plus Visual Studio C++ Build Tools and a Windows SDK."
    }
}

$sourceCommit = $env:GITHUB_SHA
if (-not $sourceCommit) { $sourceCommit = 'local-build' }
$patchHash = (Get-FileHash -LiteralPath $patchPath -Algorithm SHA256).Hash.ToLowerInvariant()
$menuHash = (Get-FileHash -LiteralPath $menuPath -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "Building Captain Controls $captainVersion from repository commit $sourceCommit"
Write-Host "Build helper: $buildScriptRevision"
Write-Host "CaptainApp.patch SHA-256: $patchHash"
Write-Host "captainnav.json SHA-256: $menuHash"

$work = Join-Path ([System.IO.Path]::GetTempPath()) ('CaptainApp-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
# Windows checkout can turn the patch transport into CRLF. Git's binary-patch
# parser then reports a misleading filename-header error. Keep repository files
# intact and apply a BOM-free UTF-8/LF copy. Encoded asset bytes stay unchanged.
$applyPatchPath = Join-Path $work 'CaptainApp.apply.patch'
[System.IO.File]::WriteAllText($applyPatchPath, $patchText.Replace("`r`n", "`n"), [System.Text.UTF8Encoding]::new($false))
$appliedPatchHash = (Get-FileHash -LiteralPath $applyPatchPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($appliedPatchHash -ne '5ebcb97ba2b182a138ba8b847a7b4268cf4059d7c7d8a05a0cddf15366f3b0a7') {
    throw 'This bridge build is pinned to the original 0.5.28.2 patch. Keep your current files and rebase the bridge for newer updates.'
}
$menuNormalized = [System.IO.File]::ReadAllText($menuPath).Replace("`r`n", "`n")
$menuHasher = [System.Security.Cryptography.SHA256]::Create()
try { $normalizedMenuHash = [BitConverter]::ToString($menuHasher.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($menuNormalized))).Replace('-', '').ToLowerInvariant() } finally { $menuHasher.Dispose() }
if ($normalizedMenuHash -ne '91a986be97474a4e1f60a1e93b4363f92b5d844a6db448d9ec4c3ac67352c063') {
    throw 'Captain menu differs from the verified 0.5.28.2 source. No build attempted.'
}
Write-Host "Applying UTF-8/LF patch SHA-256: $appliedPatchHash"
# Self-contained ABI 1.1 bridge with separate Win32 DLL loader (no SDK types in main.cpp).
# GitHub only needs this one root-level script; no repository subfolders required.
$bridgePayload = @'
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
cHBQSwUGAAAAAAYABgCyAQAAIB8AAAAA
'@
$bridgeZip = Join-Path $work 'CaptainLogisticsBridge.zip'
$bridgeDir = Join-Path $work 'LogisticsBridge'
[System.IO.File]::WriteAllBytes($bridgeZip, [Convert]::FromBase64String($bridgePayload))
if ((Get-FileHash -LiteralPath $bridgeZip -Algorithm SHA256).Hash.ToLowerInvariant() -ne '84b6c0edcec918f644bf83648cfec849f5f73b3ceda81d4ce467cdeb7c79c15c') {
    throw 'Embedded Logistics bridge archive failed integrity verification.'
}
Expand-Archive -LiteralPath $bridgeZip -DestinationPath $bridgeDir -Force
foreach ($bridgeFile in @('apply_bridge.py', 'src/logistics_abi.h', 'src/captain_logistics_bridge.inc', 'src/captain_logistics_page.inc', 'src/captain_logistics_loader.h', 'src/captain_logistics_loader.cpp')) {
    if (-not (Test-Path -LiteralPath (Join-Path $bridgeDir $bridgeFile) -PathType Leaf)) {
        throw "Missing embedded Logistics bridge file: $bridgeFile"
    }
}
Write-Host 'Embedded Logistics bridge ABI 1.1 extracted and verified.'
$src = Join-Path $work 'starfield-phone'
Run 'git' @('clone', 'https://github.com/Stevenzsc/starfield-phone.git', $src)
Push-Location $src
try {
    Run 'git' @('checkout', '--detach', $commit)
    Run 'git' @('submodule', 'update', '--init', '--recursive')
    Run 'git' @('apply', '--check', $applyPatchPath)
    Run 'git' @('apply', $applyPatchPath)
    # Optional UI/host bridge only; freight DLL is built in a separate repository.
    Run 'python' @((Join-Path $bridgeDir 'apply_bridge.py'), $src)
    # A development checkpoint may contain the finished model before the exact
    # vanilla wall snap record has been collected. Never package that state.
    $monitorManifestPath = Join-Path $src 'defaults/addons/Monitors/CAPTAIN_ADDON.json'
    $monitorManifest = [System.IO.File]::ReadAllText($monitorManifestPath) | ConvertFrom-Json
    if ($monitorManifest.wall_attachment_status -ne 'configured') {
        throw 'Wall console attachment is not configured. This is a development checkpoint, not a release. Use the completed source update.'
    }
    # These are generated internal material objects. Their final word carries
    # a native resource-kind tag and must not be randomized as an opaque GUID.
    $monitorMaterialPath = Join-Path $src 'defaults/addons/Monitors/Materials/CaptainControls/CaptainMonitorScreen.mat'
    $monitorMaterial = [System.IO.File]::ReadAllText($monitorMaterialPath) | ConvertFrom-Json
    $monitorIds = @($monitorMaterial.Objects | Where-Object { $_.ID } | ForEach-Object { $_.ID })
    if (($monitorIds.Count -ne 5) -or (@($monitorIds | Select-Object -Unique).Count -ne 5)) {
        throw 'Monitor material must contain five distinct internal object IDs.'
    }
    foreach ($monitorId in $monitorIds) {
        if ($monitorId -notmatch '^res:[0-9A-F]{8}:[0-9A-F]{8}:A[0-7][0-9A-F]{6}$') {
            throw "Monitor material has an invalid generated-resource tag: $monitorId"
        }
    }
    Push-Location 'plugin'
    try {
        Run 'xmake' @('config', '-y', '--mode=releasedbg', '--toolchain=msvc')
        foreach ($testTarget in @('CaptainGravStateTest', 'CaptainFTLGuardTest', 'CaptainContactTravelTest', 'CaptainContactsTest', 'CaptainOrbitTest', 'CaptainRadarTest', 'CaptainVesselRequestTest', 'CaptainVesselPolicyTest', 'CaptainPatrolTest', 'CaptainSystemHistoryTest', 'CaptainCruiseThrottleTest', 'CaptainHudLayoutTest', 'CaptainHudPoseTest', 'CaptainHudShaderTest', 'CaptainLandingCommandsTest', 'CaptainLandingTest', 'CaptainLogTest', 'CaptainTransitTest', 'CaptainMonitorFocusTest', 'CaptainMonitorImageTest', 'CaptainCrewGroupsTest', 'CaptainCrewSearchTest', 'CaptainDockingMotionTest')) {
            Run 'xmake' @('build', '-y', $testTarget)
            Run 'xmake' @('run', $testTarget)
        }
        Run 'xmake' @('build', '-y', 'PhoneTest')
    } finally { Pop-Location }
    $dll = @(Get-ChildItem (Join-Path $src 'plugin/build') -Filter 'PhoneTest.dll' -Recurse -File)
    if ($dll.Count -ne 1) { throw "Expected one freshly built PhoneTest.dll, found $($dll.Count)." }
    $dllText = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($dll[0].FullName))
    if (-not $dllText.Contains($expectedDiagnostic)) {
        throw "The compiled PhoneTest.dll does not contain the expected Captain Controls $captainVersion diagnostic. Refusing to package it."
    }

    $stage = Join-Path $work 'MO2'
    $plugins = Join-Path $stage 'SFSE/Plugins'
    $web = Join-Path $plugins 'PhoneTest/web'
    New-Item -ItemType Directory -Force $web | Out-Null
    Copy-Item -LiteralPath $dll[0].FullName -Destination (Join-Path $plugins 'PhoneTest.dll')
    Copy-Item -LiteralPath $menuPath -Destination (Join-Path $web 'captainnav.json')
    if (-not $dllText.Contains('captain logistics: optional DLL connected (ABI 1.1)')) {
        throw 'Missing Logistics bridge ABI 1.1 diagnostic; refusing to package.'
    }
    $manifest = [ordered]@{
        logistics_bridge_abi = '1.1'
        captain_version = $captainVersion
        build_script_revision = $buildScriptRevision
        repository_commit = $sourceCommit
        starphone_source_commit = $commit
        built_utc = [DateTime]::UtcNow.ToString('o')
        patch_sha256 = $patchHash
        applied_patch_sha256 = $appliedPatchHash
        menu_sha256 = $menuHash
        dll_sha256 = (Get-FileHash -LiteralPath $dll[0].FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $stage 'CAPTAIN_BUILD.json') -Encoding utf8

    # Bundle independently installable companion apps/assets inside the existing artifact.
    # They do not enter the core MO2 overlay and each can be disabled separately.
    $extras = Join-Path $stage 'Optional_Addons'
    New-Item -ItemType Directory -Force $extras | Out-Null
    foreach ($addon in @('Followers', 'RealFuel', 'Monitors', 'ThirdPersonTablet')) {
        $addonSource = Join-Path $src ('defaults/addons/' + $addon)
        $addonManifestPath = Join-Path $addonSource 'CAPTAIN_ADDON.json'
        if (-not (Test-Path -LiteralPath $addonManifestPath -PathType Leaf)) {
            throw "Missing optional $addon manifest in the applied patch."
        }
        $addonManifest = [System.IO.File]::ReadAllText($addonManifestPath) | ConvertFrom-Json
        if ($addonManifest.captain_version -ne $captainVersion) {
            throw "Optional $addon requires a different Captain Controls version."
        }
        $addonVersion = if ($addonManifest.addon_version) { [string]$addonManifest.addon_version } else { $captainVersion }
        if ($addonVersion -notmatch '^\d+\.\d+\.\d+(\.\d+)?$') {
            throw "Invalid optional $addon version: $addonVersion"
        }
        $addonArchive = Join-Path $extras ('CaptainControls_' + $addon + '_v' + $addonVersion + '.zip')
        $requiredFiles = if ($addon -eq 'Monitors') {
            @('CaptainMonitorPrototype.esm', 'Meshes/CaptainControls/CaptainMonitorPrototype.nif', 'Meshes/CaptainControls/CaptainWallConsole.nif', 'Materials/CaptainControls/CaptainMonitorScreen.mat', 'Textures/CaptainControls/CaptainMonitorScreen.dds')
        } elseif ($addon -eq 'ThirdPersonTablet') {
            @('meshes/animtextdata/tables/graphs/Player_Melee.agx', 'meshes/animtextdata/tables/graphs/Player_Gun.agx')
        } elseif ($addon -eq 'Followers') {
            @('SFSE/Plugins/PhoneTest/web/captainfollowers.json')
        } else {
            @('SFSE/Plugins/PhoneTest/web/captainfuel.json')
        }
        if ($addon -eq 'Monitors') {
            if ($addonManifest.addon_version -ne '0.5.27') {
                throw 'Expected the Monitors 0.5.27 display variants.'
            }
            $geometryFiles = @($addonManifest.required_geometry_files)
            if ($geometryFiles.Count -ne 25) {
                throw 'The five displays require exactly 25 geometry assets.'
            }
            foreach ($geometryFile in $geometryFiles) {
                if ($geometryFile -notmatch '^Geometries/[a-f0-9]{20}/[a-f0-9]{20}\.mesh$') {
                    throw "Invalid wall geometry path: $geometryFile"
                }
            }
            $modelFiles = @($addonManifest.required_model_files)
            if ($modelFiles.Count -ne 5) { throw 'Expected five buildable Captain display models.' }
            foreach ($modelFile in $modelFiles) {
                if ($modelFile -notmatch '^Meshes/CaptainControls/Captain[A-Za-z]+\.nif$') { throw "Invalid display model path: $modelFile" }
            }
            $requiredFiles = @($requiredFiles) + $geometryFiles + $modelFiles
        }
        foreach ($requiredFile in $requiredFiles) {
            if (-not (Test-Path -LiteralPath (Join-Path $addonSource $requiredFile) -PathType Leaf)) {
                throw "Missing optional $addon file: $requiredFile"
            }
        }
        Compress-Archive -Path (Join-Path $addonSource '*') -DestinationPath $addonArchive -Force
    }

    # Keep the existing workflow's output path. CAPTAIN_BUILD.json records the actual version.
    $archive = Join-Path $root 'CaptainControls_v0.2_MO2.zip'
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $archive -Force
    Write-Host "Built and version-checked Captain Controls $captainVersion`: $archive" -ForegroundColor Green
    Write-Host 'Install as one MO2 overlay below StarPhone. Disable older Captain Controls overlays; keep StarPhone enabled.'
} finally { Pop-Location }
