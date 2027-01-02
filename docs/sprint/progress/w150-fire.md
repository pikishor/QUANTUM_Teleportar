# w150-fire progress

Done: damage stays and is saved (DamageLedger, DamageKeeper), REPAIR CITY, rooms behind broken windows and breaches, crater depth, rubble, wreck husks, broken and burnt prop remains,
FireFx (flames, embers, smoke columns, lamps, heat shimmer), car lamps / loose bumper / sprung door. Frames: docs/sprint/w150_fire/. Staged perf gate LOW/MED/HIGH OK.

Open:
- Air-view perf (tools/air_perf.sh) not run: the shared Godot lock never came free in the 2 h limit.
- LOW has 2 draws spare in the staged view; a damaged street adds draws (marks, rubble, flames, husks). Not measured.
- No touch test of the REPAIR CITY buttons; no fail-first test for fire or car damage; car damage by place not looked at in frames.
- Not done: water / muzzle / impact / electric effects, new shock wave and bouncing burning pieces, people walking round husks, trees and rail / airport objects breaking.
- Burning-wreck flame brightness was lowered after the last frames.

## Checker section (supersedes "Open" above where it differs)
Done by the checker:
- Burning pieces fly out of fire blasts, bounce and burn on where they stop; broken lumps in place of dice; ragged holes, calmer glass rims.
- Lamp posts, street trees and furniture go down in a blast or under a tank and stay down, saved; a car that blew up is charred at once; wrecks are charred and rusty (they looked like orange camouflage).
- People and traffic go round wrecks. REPAIR CITY (OPTIONS and DEMO) and NEW GAME tested by finger.
- All wrecks are one draw call, on LOW the rubble too: a battered street in the staged view is 100 / 100 draws on LOW (PERF_DAMAGED=1 tools/perf_report.sh 0).
- The perf bot starts from a whole city: user://damage.cfg of an earlier run had put the staged view over budget.
- FireFx leaves no nodes behind when the game scene is freed.
- test_w149_handling H6: the run-over tree no longer stands up when the view is far away (the owner's order); it lies, and stands again after REPAIR CITY.
- Frames: checker_night_med.jpg, checker_day_low.jpg, checker_day_high.jpg.
Still weak:
- Water, muzzle, impact and electric effects are as in wave 149; no new fire spread between cars and furniture indoors.
- Rail and airport objects: not verified that they stay broken.
- A burning car a few metres from the camera fills the picture with flame.
- Wrecks lose their collision near street doors and markers, so they never block; they can still be seen standing there.
