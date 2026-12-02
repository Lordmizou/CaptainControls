CAPTAIN CONTROLS v0.5.12 - GITHUB SOURCE UPDATE
Faster tablet pages, continuous throttle hold, undocking and local patrol

BUILD THIS WITH YOUR EXISTING GITHUB WORKFLOW.
This ZIP contains source-update files. The installable MO2 mod is produced
by your GitHub Actions build.

INSTALL
1. Replace these two files at the root of your Captain Controls repository:
     CaptainApp.patch
     captainnav.json
2. Commit both files. Run "Build Captain Controls" from that new commit, or
   use the existing push-triggered build. Re-running an older failed job
   builds its old files.
3. Download the successful artifact and extract it. Your existing workflow
   still uses the old artifact name CaptainControls-v0.2-MO2 and contains
   CaptainControls_v0.2_MO2.zip. Those packaging names do not identify the
   Captain Controls version inside.
4. Install that inner mod ZIP in MO2 as Captain Controls 0.5.12. Keep the
   original StarPhone and its required assets enabled. Put this Captain
   overlay below StarPhone in MO2's left pane and disable older Captain or
   diagnostic overlays so their PhoneTest.dll cannot override this build.
5. Launch through SFSE in the same profile. The Captain page should say
   CAPTAIN CONTROLS 0.5.12.

No Build-Captain.ps1 or workflow changes are required for these instructions.
CaptainApp.patch is a complete replacement against the pinned original
StarPhone source. It is not an extra patch to apply over an already patched
source tree. Do not apply the older ApplySpaceLoadFix.py to the new DLL.

FASTER TABLET PAGES
The renderer now reuses letter and icon bitmaps instead of rasterizing every
glyph again during selection movement. It also reuses unchanged screen
pixels and quest text layout, and skips redraws for identical live updates.
The normal and 180-degree slate layouts perform their vertical filtering
once per row instead of once per pixel.

New input and moving pages use a 16 ms refresh target; the lower camera and
idle refresh budgets remain. Page transitions, selection movement and list
scrolling settle sooner. These changes reduce measured CPU work in the
standalone renderer; actual smoothness still depends on the running game.

THROTTLE HOLD
Open Captain > Engineering > Throttle.

Choose Hold 0%, 25%, 50%, 75% or 100%. The pad closes and the order starts
after the existing approximately 2.5-second close delay. Captain then sends
the selected forward-velocity setting every 500 ms while the hold is active.
Reopening the pad keeps the hold active, so you can use Quests or Engineering
while moving around the ship.

"Release hold" stops further velocity commands. It does not brake the ship.
Choose "Hold 0% - Stop" when you want Captain to keep requesting a stop.
The status shows your requested setting, not a measured ship speed.

A game menu pauses repeats. Cruise, grav travel, docking, landing, manual
piloting, a changed home ship/system or a loaded save release the hold when
detected. Accepted takeoff, undock, patrol, cruise and grav-jump orders release
it. A released hold does not restart automatically; select a setting again
when you want it back. Pending repeats are not replayed after a pause.

The five presets use the same documented forward-velocity operation as the
previous single-shot throttle. This version calls its verified native wrapper
directly for repeats, avoiding repeated console compilation and notifications.
The game and other mods still determine the resulting physical movement.

UNDOCK
Open Captain > Undock while aboard your docked home ship. The page shows
the current docking state. Select "Confirm instant undock".

This is INSTANT undocking: it skips the normal undocking sequence. The pad
closes, the ship and save are checked again, and the ship-specific
SpaceshipReference.InstantUndock command is sent once. Captain then checks
for three stable undocked observations. Returning from the command alone is
not treated as proof that undocking succeeded, and the command is not retried.

The button refuses the request if your ship is already undocked, you are not
aboard your own ship, cruise is active, or a landing/grav/load transition
prevents the command. No fuel or FTL setting is changed by this command.

LOCAL PATROL - EXPERIMENTAL IN-GAME
Open Captain > Patrol while aboard your home ship in ordinary space, off the
pilot seat, with cruise and grav travel inactive. Select "Start wide patrol".
The pad closes and the order starts after its close delay.

The route is a repeating 24-point circle near the starting position. Its
planned radius is 2.5 km (2500 space-coordinate units), with the starting
position on its perimeter and the route plane following the ship's initial
orientation. Captain requests native path speed 0.5 and turning speed 0.25.
Those are engine settings, not measured physical speeds. Route size and the
actual flight behavior still require confirmation in the game.

Reopen the tablet to check the current lap or choose "Stop patrol".
Stop cancels Captain's route; it does not apply a brake. Choose Engineering >
Throttle > Hold 0% when you want a continuing stop request. Starting patrol
releases throttle hold, and selecting a throttle preset stops patrol.

Patrol stops when manual piloting, cruise, grav travel, docking, landing,
combat, a ship/system change or a save load makes the route unavailable.
It also stops if its flight request is replaced, the ship stops making
progress or a leg exceeds its deadline. Opening the pad alone keeps patrol
active; a game menu pauses new waypoint updates.

EVERY SAVE ENDS THE CURRENT PATROL. This includes quicksaves, autosaves and
named/scripted saves. Captain cancels its own flight request and removes its
temporary route markers synchronously before the game's save serializer.
Patrol does not resume automatically after saving or loading. Select Start
wide patrol again when ready. A failed save attempt can also end the route.

The native route uses exact-runtime checks for Starfield 1.16.244. If its
movement bindings or pre-save hook cannot be verified, patrol is unavailable.
The new native flight behavior is experimental and has not been run in-game
in this workspace. The route has no planet-wide orbital planning, destination
travel or separately implemented obstacle-avoidance system.

PRESERVED FEATURES
- Captain > Quests retains the restored quest list, objective details and
  tracking. Enter opens details; Enter there toggles tracking. Hold Backspace
  to return to Captain Command. The user confirmed quests appear in 0.5.11a.
- The ship-specific takeoff command and its three-sample confirmation are
  retained. The integrated takeoff button was confirmed in the earlier game
  session; it has not been revalidated in-game for this build.
- The pad's input layer still leaves ship travel permissions alone, including
  FarTravel. The cruise status display and finite read-only diagnostics remain.
- The Windows ERROR-macro build correction from 0.5.11a is retained.

FIRST IN-GAME CHECKS FOR THIS BUILD
1. Open Captain, change pages, move through Engineering and scroll Quests.
   Check whether text/page movement feels more responsive and the chosen
   Engineering row remains selected after a status update.
2. In ordinary space, off the pilot seat and with cruise/FTL inactive, choose
   Hold 50%. Wait for the pad to close, then check whether the setting keeps
   affecting movement for at least 20 seconds. Reopen the pad and confirm the
   hold remains active. Test Release, then test Hold 0% separately.
3. While docked and aboard your own ship, try Confirm instant undock. Check
   the actual ship state and the confirmation message.
4. Retest opening the pad during cruise. Cruise and its selected course should
   retain the permissions introduced in the previous update.
5. In clear ordinary space, start a patrol and check whether it begins a wide
   turning route. Reopen the pad, check lap status, and use Stop patrol.
   Confirm that the route stops receiving commands; use Hold 0% separately
   if you want to stop the ship's motion.
6. Start patrol again and make a quicksave. Confirm its status becomes
   stopped. Load that save and confirm patrol remains stopped until you
   explicitly start another route.

If a command fails or the game crashes, keep PhoneTest.log from that session
and the matching crash log. The new THROTTLE, UNDOCK and PATROL lines distinguish a
queued request, repeated native dispatch, cancellation and observed result.

FTL TIMING
The option for 120 seconds per light year remains the separately supplied
FTL_2.1.1_Extended_Jump_Time_120sec_per_LY.zip overlay, for the matching complete
FTL 2.1.1 release. It is not bundled into this Captain source update. Earlier
session logs reported native FTL 0.68; this update does not upgrade FTL.
Interstellar FTL duration and local cruise settings remain separate.

VALIDATION STATUS
See VALIDATION.txt for the source checks, standalone renderer comparisons,
deterministic controller tests and exact-runtime signature inspection.
The full Windows/MSVC plugin build and the new behavior in Starfield have
not been run in this workspace. GitHub Actions supplies the Windows build;
the checks above verify the behavior in your installed mod setup.

CREDITS
Original StarPhone Pro Max: Stevenzsc / polytopia2077.
Original source: https://github.com/Stevenzsc/starfield-phone
Pinned snapshot: e9bd27f24543848160e1a718e527a834a78068b3
Original GPL-3.0 licensing remains applicable.
