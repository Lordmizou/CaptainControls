CAPTAIN CONTROLS 0.5.28.2 — ONE-TIME LOGISTICS BRIDGE ABI 1.1

This is the small source update for your EXISTING Captain Controls GitHub repo.
It is not a MO2 installation and does not contain any freight gameplay DLL.
Your uploaded built artifact reports 0.5.28.2, repository commit
453eb46cc28fc7a6e81a6ee3815f9147ea912783. The recovered source's normalized
patch SHA256 matches the artifact's applied_patch_sha256 exactly, and the
CRLF menu hash matches the artifact. The original source includes the LIGA
remote individual orders update.

INSTALL
1. Back up or branch your existing repository. Keep CaptainApp.patch,
   captainnav.json, CREW_PAGE_TEST.json, CREW_REMOTE_NATIVE_TEST.json,
   LIGA_REMOTE_BRIDGE_TEST.json and all existing workflow files untouched.
2. Upload ONLY Build-Captain.ps1 and the LogisticsBridge/ folder from this
   archive to that repository root. LOGISTICS_BRIDGE_README.txt is optional.
   Do not upload the earlier full 0.5.28.1 Logistics source archives.
3. Run the existing Captain Controls GitHub build. Python 3 must be available
   on PATH (the Windows hosted runner normally includes it).
4. Verify CAPTAIN_BUILD.json in the built artifact reports captain_version
   0.5.28.2 and logistics_bridge_abi 1.1. Install the newly built Captain core
   in MO2 as usual, replacing ONLY your existing Captain core. Do not replace
   or remove your other working addons; StarPhone remains enabled.
5. Build/install Captain Logistics separately from its own repository.
   Without its JSON and companion DLL, the freight tile is absent and no
   freight DLL is loaded. Do not install source ZIPs directly in MO2.

GUARDS
The build checks exact normalized patch and menu hashes before cloning or
compiling. If you have advanced beyond 0.5.28.2, it deliberately refuses to
build rather than overwriting your updates. The bridge overlay is applied
only in the temporary upstream source checkout, after the existing cumulative
patch. Each insertion requires exactly one anchor. Original source patch and
menu files are not included or edited. No new build target or native freight
engine is compiled into PhoneTest.dll. Existing addon packaging is unchanged.

VALIDATION
All bridge insertion anchors matched once in reconstructed postimage hunks
from the exact 0.5.28.2 patch. No full upstream source checkout or Windows
build/runtime test performed here. The actual CI build must compile the
existing Captain code and bridge, and the game must be tested separately.

Rollback: restore previous Build-Captain.ps1 from Git and remove the
LogisticsBridge folder, or reinstall your existing 0.5.28.2 compiled core.
Use a backup save for Logistics tests. Removing the bridge does not migrate
an in-progress freight job; finish/cancel first or revert the test save.
