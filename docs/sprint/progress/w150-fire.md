# w150-fire progress

Done: damage stays and is saved (DamageLedger, DamageKeeper), REPAIR CITY, rooms behind broken windows and breaches, crater depth, rubble, wreck husks, broken and burnt prop remains,
FireFx (flames, embers, smoke columns, lamps, heat shimmer), car lamps / loose bumper / sprung door. Frames: docs/sprint/w150_fire/. Staged perf gate LOW/MED/HIGH OK.

Open:
- Air-view perf (tools/air_perf.sh) not run: the shared Godot lock never came free in the 2 h limit.
- LOW has 2 draws spare in the staged view; a damaged street adds draws (marks, rubble, flames, husks). Not measured.
- No touch test of the REPAIR CITY buttons; no fail-first test for fire or car damage; car damage by place not looked at in frames.
- Not done: water / muzzle / impact / electric effects, new shock wave and bouncing burning pieces, people walking round husks, trees and rail / airport objects breaking.
- Burning-wreck flame brightness was lowered after the last frames.
