# Build a fresh Captain Controls overlay from the pinned StarPhone source snapshot.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$captainVersion = '0.5.28.2'
$buildScriptRevision = '0.5.28.2-liga-remote-individual-logistics-bridge1.1-embedded'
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
# Self-contained bridge payload: exact original ABI 1.1 overlay and source files.
# GitHub only needs this one root-level script; no repository subfolders required.
$bridgePayload = @'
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
'@
$bridgeZip = Join-Path $work 'CaptainLogisticsBridge.zip'
$bridgeDir = Join-Path $work 'LogisticsBridge'
[System.IO.File]::WriteAllBytes($bridgeZip, [Convert]::FromBase64String($bridgePayload))
if ((Get-FileHash -LiteralPath $bridgeZip -Algorithm SHA256).Hash.ToLowerInvariant() -ne 'ccad0ee04bc1ee8e977487c35ead7a62fa692fa8e252e2de226239943190c2e1') {
    throw 'Embedded Logistics bridge archive failed integrity verification.'
}
Expand-Archive -LiteralPath $bridgeZip -DestinationPath $bridgeDir -Force
foreach ($bridgeFile in @('apply_bridge.py', 'src/logistics_abi.h', 'src/captain_logistics_bridge.inc', 'src/captain_logistics_page.inc')) {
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
