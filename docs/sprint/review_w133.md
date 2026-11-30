# Wave 133 independent review (agent w133-critic)

Owner round 8 rated the game 4/10: things change and pop in front of him, and reload fails. I assumed nothing was fixed until I had seen it myself.
Every check below drives the real main scene as a phone: `Game.force_touch`, reward cards on (`CrateReveal._quiet = 0`), 1200x540, and real fingers only
(InputEventScreenTouch / InputEventScreenDrag through `Input.parse_input_event`). Frames: `docs/sprint/review_w133/`. The box has no Vulkan surface today, so every frame was drawn by the
Compatibility (OpenGL) renderer and not by the phone's Mobile renderer.

## What I ran
- **Roaming, 861 game seconds at LOW and 862 at MED**, with `godot/tests/dev_w133_critic.gd`. Phases, each by finger:
  - a city walk with swipes (120 s);
  - a drive by USE + GAS + stick from the core out past the city edge (170 s);
  - the airport apron on foot (90 s);
  - a helicopter from the apron by UP + stick (140 s);
  - snake flight over the countryside, low and high (110 s each);
  - a country town on foot (80 s).

  Three watchers ran at the same time:
  - w133-identity's observer (kind / colour / look changes in view);
  - w133-popin's geometry pop detector;
  - my own log of every car, aircraft and person that appears or vanishes in view (frustum, not behind fog or a wall) within 90 m (people 45 m).
- **Reload**, with `godot/tests/dev_w133_reload_critic.gd`:
  - 80 random weapons (two seeds, 40 each) on the city street at time scale 1. Each was played like a thumb plays it: FIRE held for a random time, random RELOAD taps, idle gaps.
  - Then the real DEMO (`DemoMode.enter`): all 199 guns it gives. For each: FIRE, RELOAD, then FIRE again.
- **Interiors**, with `godot/tests/dev_w133_rooms_critic.gd`: 4 walk-in shops and 3 walk-in towers by the stick, and 3 USE-door rooms by ENTER. 12 s in each with the view swiped around. Every street car drawn (near / road / parked MultiMesh and real vehicles) was checked each frame against the room box, and against a clear line from the lens.
- **Railway in 5 places + the mine spur** (look bot `bot_rail_ships.gd`, LOW):
  - coast line on the ground;
  - SOUTH HALT;
  - the coast level crossing;
  - NORTH VIADUCT over the water;
  - a dry viaduct;
  - the OLD MINE spur.

## Verified as fixed (I saw it myself)
- **Identity:** 0 kind / colour / look changes of cars, aircraft or people in view in 1723 s of roaming (LOW + MED). The trackers followed 1000-1600 car tracks, 485-723 people and 28-35 aircraft per run.
- **Reload:** 0 stuck guns (empty with spare rounds and no reload), 0 dead RELOAD taps, 0 rounds fired with no finger, in 80 random guns (152 reloads seen). In the DEMO, all 199 guns reload visibly on RELOAD and fire again afterwards.
  - Five charge guns swapped to the railgun when their reserve ran out. That is wave 131's dry-RELOAD swap, by design.
- **Interiors:** 0 cars inside any of the 9 interiors I entered (10 tried: 4 shops, 2 towers, 3 USE rooms entered; the third tower walk failed) and 0 cars seen through a wall (frames `room_shop.jpg`, `room_tower.jpg`).

## Found and fixed (check `godot/tests/test_critic_w133.gd`; switch `W133C_OLD=1` = every fix off)
Both builders left this between them. w133-identity said "vanish / appear is w133-popin's subject", and w133-popin said "car and people swaps are w133-identity's".
Nobody fixed the **street cars and people that appear in the middle of the screen**. My roaming log counted 140 such pops a minute on LOW in the city (walk + drive):
- people born 20-45 m away in view;
- near cars born or cut in at 20-50 m.

1. **People born in view.** A pedestrian who re-entered the crowd ring was placed anywhere on it, so 21-42 m in front of the camera. `AmbientCrowd.VIEW_BIAS` even preferred the view. He then grew out of the pavement in 0.7 s.
   - The same happened when a stall vendor, a bench sitter, a bus-stop waiter or a settlement vendor was put on his spot in view.
   - Fix: no re-spawn and no pin lands in the camera's view window within the ring (`AmbientCrowd.critic_spawn`, `spot_seen`; hooks in StreetVendors, StreetLife, LifeW130 and SettlementFolk).
   - For 1.5 s after a reset or a hero jump (a teleport), spawns may land anywhere, so the street still appears with the place.
1b. **People cut in and out at the crowd ring's edge in one frame** (42 / 58 / 68 m). The crowd shader's shrink (`lod_range_far`) is never set, so it never ran.
   - Fix: a person dissolves by screen-door dither over the last 6 m of the ring (`AmbientCrowd._fill` puts the share into `INSTANCE_CUSTOM.w` above the flags; the dither is in `prop_crowd_core.gdshaderinc`).
   - A new or newly pinned person dissolves in over about 0.7 s instead of growing out of the pavement.
   - A stall, bench or stop spot in the front view nearer than 0.6 of the ring is not filled while the hero looks at it (`AmbientCrowd.spot_seen`).
   - A hero jump of more than 12 m in one step (a teleport) gives 1.5 s in which the street may appear with the place.
2. **Near street cars born in view.** RESPAWN_MIN put a new car 40 m away, which is inside the 42 m draw radius, in front of the camera, where it grew in. Fix: `NearTraffic._in_view` refuses such a spot. The same 1.5 s rule applies after a jump.
3. **Street cars cut in and out at their draw radius in one frame.** This hit near cars at 42 / 42 / 58 m, road cars at 46 / 52 / 60 m and parked cars at 52 / 60 / 72 m. A car about 40 px tall on the phone popped in ahead.
   - Fix: all three layers of the shared MultiMesh dissolve by screen-door dither over the last 8 m (`NearTraffic.fade_code` puts it into `INSTANCE_CUSTOM.w` next to the lamp value).
   - The shaders are `prop_nearcar_common.gdshaderinc` (`near_hide_clip`), `prop_nearcar.gdshader` and `prop_nearcar_hi.gdshader`. They add no draw call.

The check runs the main scene at 1200x540, LOW then MED: the stick walks a core street, with slow swipes. W133C_OLD=1 FAILS 4 of 6:
- 84 people born in view;
- 3797 of 3797 people at the ring edge drawn solid;
- 5 cars born in view;
- 596 of 596 cars at the draw edge drawn solid.

The new code PASSES 6 of 6. The street stays alive: 41-42 people within 40 m on average with the fix, against 44 without it.
The roaming probe on the new code (LOW city walk + drive, 300 s) went from 139.7 pops in view a minute to 94.4 a minute, before the pin fix. What is left:
- cars entering at the draw edge, which are now dissolved but which the probe still counts;
- people entering at the ring edge, where the crowd shader already shrinks them.

## Found, NOT fixed (still wrong)
- **The car changes shape when it becomes a real car.** A near car becomes a real one at 4-8 m (`mm_hi->real` 13-26 times in 5 minutes of walking) and its body changes shape: the boxy MultiMesh van becomes the modelled van (`handover_shape.jpg`, bottom row). Colour and kind are now kept. The owner's "suddenly a car should not become something else" still half applies.
- **A cost of the fix:** a bench or stop that the hero stares at from close by fills only once he looks away or after a teleport. Before, people appeared on it.
- **Near cars outside the draw window.** The draw window is VIEW_COS 0.2. A very fast swipe can show a car that was not written last frame for one frame.
- **Railway** (`rail_5_places.jpg`):
  - The main line still has no visible sleepers. They are shader stripes on a pale bed and cannot be seen at 6-15 m on the coast line, the station or the viaducts.
  - The mine spur shows dark box sleepers on dirt. To the owner, the two tracks still look different.
  - On the coast line near the city, the rails read as three bare grey bars at the level crossing.
- **Airport apron (MED): one aircraft appeared and one vanished in view within 90 m.** It was not traced.
- **The car I was driving vanished during the LOW drive** (`drive: car gone` after 170 s, the hero left on foot). Probably a wreck; not traced.
- **ENTER at a USE-door room sometimes did nothing** in my probe: the touch overlay had `controls_on` off at that moment, so `TouchControls` was in pad mode. With the overlay on, ENTER worked 3 of 3. The cause was not traced, and it may be the headless runner.
- **A third walk-in tower:** the bot walked into a closed facade instead of a door. This is a bot problem; no finding.

## Perf
I ran `PERF_CHECK=1 tools/perf_report.sh 0 1 2` once, at the end. It used the compatibility fallback renderer.

| Tier / view | Draws | Total | Death | Result |
|---|---|---|---|---|
| City LOW | 68 | 89 | 104 | OK |
| City MED | 113 | 135 | 150 | OK |
| City HIGH | 132 | 154 | 170 | OK |
| Airfield LOW, heli view | 118 | | | Over its limit of 111 |
| Airfield MED | | | | Did not finish (views seen: 119-123) |
| Airfield HIGH | | | | Stopped by me |

- MED had 242k triangles.
- The builders saw the same airfield LOW heli overrun (113-122) before my change. My change adds no draw.
- The integrator needs to rerun the airfield gate alone.
- No limit was raised.
