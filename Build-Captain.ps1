# Build a fresh Captain Controls overlay from the pinned StarPhone source snapshot.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$captainVersion = '0.5.28.2'
$buildScriptRevision = '0.5.28.2-liga-remote-individual-logistics-bridge1.1-loaderfix-nav0.5.28.3'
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
# Embedded navigation overlay, applied after the original Logistics bridge.
$navigationPayload = @'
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
AAAEAAQADAEAANMoAAAAAA==
'@
$navigationZip = Join-Path $work 'CaptainNavigationFix.zip'
$navigationDir = Join-Path $work 'NavigationFix'
[System.IO.File]::WriteAllBytes($navigationZip, [Convert]::FromBase64String($navigationPayload))
if ((Get-FileHash -LiteralPath $navigationZip -Algorithm SHA256).Hash.ToLowerInvariant() -ne '7be81dda3bf1ce5c2ef4aa21e64c5e6592bd0155466d66a285d3b388adcc1337') {
    throw 'Embedded navigation archive failed integrity verification.'
}
Expand-Archive -LiteralPath $navigationZip -DestinationPath $navigationDir -Force
foreach ($navigationFile in @('apply_navigation.py', 'captain_direct_cruise_policy.h', 'direct_cruise.inc', 'test_navigation.py')) {
    if (-not (Test-Path -LiteralPath (Join-Path $navigationDir $navigationFile) -PathType Leaf)) {
        throw "Missing embedded navigation file: $navigationFile"
    }
}
Write-Host 'Embedded navigation revision 0.5.28.3 extracted and verified.'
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
    Run 'python' @((Join-Path $navigationDir 'apply_navigation.py'), $src)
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
    if (-not $dllText.Contains('captain navigation fix 0.5.28.3 ready')) { throw 'Navigation fix missing in compiled DLL.' }
    $manifest = [ordered]@{
        logistics_bridge_abi = '1.1'
        navigation_revision = '0.5.28.3'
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
