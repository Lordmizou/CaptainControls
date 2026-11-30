CAPTAIN CONTROLS v0.2 — PHONE APP TEST / SOURCE BUILD KIT
Starfield Steam 1.16.244.0 | StarPhone source e9bd27f24543848160e1a718e527a834a78068b3

This is NOT a compiled game mod. The patch applies to the exact original source ZIP supplied in chat; neither the C++ changes nor the game behavior have been compiled or run here. The original source uses CommonLibSF and its MSVC/xmake dependency stack; those Windows dependencies were unavailable in this environment. No existing game DLL has been binary patched.

ONE MO2 MOD AFTER BUILD
  SFSE/Plugins/PhoneTest.dll                    (rebuilt phone)
  SFSE/Plugins/PhoneTest/web/captainnav.json     (local command UI)
No CaptainControls.dll, extra hotkeys, ESM, or separate preview. Keep the original StarPhone installation and RemoteGravJump v0.3 installed. Disable CaptainControls v0.1 and the old phone-only preview. Place the new overlay after StarPhone in MO2's left panel. Do not overwrite the original StarPhone files directly. Roll back simply by disabling the overlay.

BUILD OPTION A — Windows
Install Git for Windows, xmake, and Visual Studio 2022 Build Tools with Desktop development with C++ and Windows SDK. Extract the entire kit, open PowerShell in that folder, then run:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Captain.ps1
The script downloads the exact upstream source revision, initializes its pinned submodules, checks/applies the patch, builds PhoneTest, and packages CaptainControls_v0.2_MO2.zip. Internet access required. It does not modify the game or any existing checkout. If compilation fails, send the full output; no replacement DLL is produced. The upstream dependency ecosystem can change.

BUILD OPTION B — GitHub Actions (no local MSVC installation)
Create a repository you control, add all extracted kit files including .github/workflows/build.yml (preserve the path), and enable Actions. Open Actions > Build Captain Controls > Run workflow if it did not automatically trigger. Open the successful run and download the CaptainControls-v0.2-MO2 artifact; extract its inner CaptainControls_v0.2_MO2.zip, which is the MO2 mod. GitHub-hosted runner availability, permissions, dependencies and compilation must still be verified. No GitHub workflow was run by this kit's author.

TEST ONLY IN THIS ORDER, ON A DISPOSABLE SAVE
1. Open StarPhone: a new Captain tile should appear next to Charge. Verify normal SolNet still works; Captain opens directly and Back returns to the home grid. Captain pages do not need SolNet signal.
2. Captain > Ship status. This uses the phone's existing telemetry reader (snapshot on entry). Send PhoneTest.log if it fails.
3. Captain > Interstellar > Sol or Alpha Centauri > Confirm destination selection. This logs the choice ONLY, not a jump. Native direct dispatch remains disabled pending validation.
4. Captain > Cruise > Read local destinations. Read-only bounded body enumeration using CommonLibSF's BSGalaxy API. Lists planets/moons with FormIDs if the ship's current system can resolve; no stations, course setting, or cruise activation yet. Not guaranteed exhaustive.
5. Engineering > Engine -1 (or +1 if a point is free) > Execute once. Stationary, aboard your home ship in space, no FTL or cruise. Uses the existing phone console bridge with explicit ship ID, addpower/removepower eng 1; whether these commands work when standing or with an explicit reference is unverified. Checks the known grav state AVs and cruise state; rejects if they are unavailable or active. Not a complete flight-state interlock. One confirmation click permits one dispatch; back/history/refresh cannot replay it. Check the actual power pips in the cockpit afterward for verification; the command bridge has no success result. Test engine only; GRV, shields and weapon groups are deliberately disabled. No guessed power-record reads or writes.

LOG: Documents\My Games\Starfield\SFSE\Logs\PhoneTest.log (or wherever existing PhoneTest.log is written). Look for lines with captain:. The first power command begins with 'engine power probe begin' and logs before/after dispatch. Stop immediately if a crash or unwanted behavior occurs and disable the overlay. Keep your working map-based remote FTL untouched.
