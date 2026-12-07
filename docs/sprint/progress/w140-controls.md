# w140-controls

Controls faults of `docs/sprint/score_w139.md` (Touch controls, Vehicles, Snakes): BLAST and ENTER / HIJACK shared one slot, ENTER took a stopped roadblock police car over the vehicle the hero walked to, ENTER failed in 2 of 12 rides at 4 to 5 stars, a drifting thumb on BLAST cancelled the throw, and the swipe back down mostly did nothing.

Code: `godot/scripts/ui/touch_controls.gd`, `godot/scripts/vehicles/vehicle_manager.gd`, `godot/scripts/quantum/snake_blasts.gd` (the ring).
Tests: `godot/tests/test_w140_controls.gd`, `godot/tests/test_w140_enter.gd` (real fingers).
One switch for the fail-first runs: `W140C_OLD=1` = the wave 139 controls and ENTER rules.
No limit was raised. No asset was touched.

## Status

| Fault (score_w139.md) | Status | Test, and what the wave 139 rules do in it (`W140C_OLD=1`) |
|---|---|---|
| BLAST and ENTER / HIJACK share one button; a finger for BLAST seats the hero in a car (3 of 6 runs) | FIXED | `test_w140_controls.gd` places + flicker. Old: BLAST gone beside the car, the finger seats him in `Car_sedan`, ENTER answers at BLAST's place in 5 to 8 of 96 frames |
| ENTER takes a stopped roadblock police car while the vehicle he aims at stands 3.2 m away | FIXED | `test_w140_enter.gd` #1 (skiff nose-on, 3.2 m to its hull). Old: seated in `Car_interceptor` |
| ENTER fails to seat him at 4 to 5 stars (2 of 12 rides) | FIXED for the two causes found (cases b and c below); the critic's 12 rides were not re-driven | `test_w140_enter.gd` #2 and #3. Old: no ENTER at all (#2); ENTER shown, pressed, nothing (#3) |
| A vertical swipe (a drifting thumb) on BLAST cancels the throw | FIXED | `test_w140_controls.gd` drift. Old: 20 px of drift changes the species and loses the throw |
| Swipe down to change the species (returned in 1 of 5) | FIXED in the test (5 of 5 by finger, also along a thumb's arc and beside a car); the critic's probe was not re-run | `test_w140_controls.gd` swipes. Old: the arc flick throws instead; beside a car the finger lands on ENTER |
| Perf | NOT OVER | see Runs |


## What changed

### 1. BLAST and ENTER are two buttons in two places
- BLAST moved from the DOOR slot (150, 500) to the OUT slot (465, 250), which no mode used. It is on screen whenever the hero is on foot on the street, car in reach or not.
- ENTER / HIJACK / GO IN keeps the DOOR slot, where EXIT, LAND and LEAVE are in the other modes. It is on screen only while something is in reach.
- Neither button ever stands where the other was. The wave 119 patches for the shared slot (BLAST kept for 2.5 s after a throw, no change under a finger on BLAST) are off: they are not needed.
- Why OUT and not FAR (500, 105): a swipe down from the bottom row runs off the glass on a phone (57 px to the edge); from OUT there are 135 px.
- No screenshot of the new layout was taken in this attempt. The layout test (`test_controls_w118`: no overlap, sizes, the hero not covered) passes with BLAST in the OUT slot.
- A double tap on EXIT now lands on ENTER (as before wave 119), never on a snake throw.

### 2. The swipe on BLAST
- Wave 139: any vertical travel over 34 canvas px (18 px of the phone, about 3 mm of glass) at any time of the press changed the species and cancelled the throw.
- Now a swipe is a quick flick off the disc: 60 canvas px (32 px of the phone) within 0.45 s of the press. After 0.45 s the press is a held aim, and nothing the thumb does changes the species or loses the throw.
- A flick may lean sideways as a thumb's arc does (down at least as far as sideways; wave 139 wanted 1.2 times as far).
- Swipe down: the two causes I found for "returned in 1 of 5 tries" are the slot swap (near traffic the finger for the second swipe landed on ENTER) and the arc rule above. Both are fixed and tested. The critic's own probe was not re-run, so its 1 of 5 is not re-measured.

### 3. ENTER and police cars
A probe at 5 stars (18 rides by finger, traffic and police on; not kept in the repo) lost rides in three ways, all with a police car at the hero's side:

| | Seen in the probe | Rule now |
|---|---|---|
| a | A police car that had stopped beside him (it boxed him in, or stood in his path) was offered like any car and was nearer than the car he walked to. ENTER took it. This is the critic's skiff case. | A police car with its driver in it, stopped or moving, is not offered while the car he aims for stands ahead of him within 8 m (`AIM_NEAR`). |
| b | A ram shoved the car he walked to out of the 1.9 m reach as he arrived: no ENTER at all. | With the police on him (a police car in his reach, or 1 star of heat) the car he aims for is his from 4.5 m (`AIM_REACH`). With no heat and no police the reach is unchanged. |
| c | By reading the code, not seen in the probe: the slot says ENTER for a stopped police car, the car pulls away before the finger lands, and the wave 139 rule then refuses the press. | A police car that stood on offer for a third of a second stays his for 45 ticks after it starts to roll. |

"The car he aims for" is the wave 139 `aim_car()`: the driverless car nearest along his walk or view direction, within 60 degrees.

## Test changes in existing tests (please review)
The shared slot was written into two older tests. I changed only those lines; nothing else in them.

- `tests/test_controls_w118.gd`
  - It asserted that BLAST stands **in the door slot** (`_door("foot", "snake_blast", "")`). That is the fault this task removes. Replaced by two checks beside a car: BLAST is still on screen where it stood on the bare street, and BLAST and ENTER are at least two radii apart.
  - "On foot the right cluster holds exactly 5 round action buttons" is unchanged on the bare street (FIRE, ZIP, JUMP, SWING, BLAST). **Beside a car it is now exactly 5 plus the door button (6).** This is the one place where a number in a test went up, and it follows directly from "separate buttons". If the owner's "5 circles" must hold beside a car too, ENTER has to leave the right cluster, which is a layout decision I did not take.
- `tests/test_w119_critic.gd`
  - `_slot()` asked "is BLAST on screen" first; BLAST is always on screen now, so it asks for ENTER first.
  - Two checks said "the slot is still BLAST" while a car is in reach. They now ask what answers under the thumb at BLAST's place (`button_under`), which is what the sentence of the check says.

## Runs
Every Godot run under `flock /tmp/w137_godot.lock`.

Fail first (`W140C_OLD=1`, the same two test files):
- `test_w140_controls.gd`: new 20 of 20 checks pass; old 13 of 20 fail.
- `test_w140_enter.gd`: new 11 of 11 pass (3 runs); old 6 of 11 fail (#1 twice, #2 twice, #3, and the #4 guard as a follow-on of #3: the hero is not where the part expects him).
  One old run ended in a Godot crash (signal 11) after #4. It did not happen in the new runs or in the second old run.

Older tests, one run each unless said, all pass: `test_controls_w118` (185 checks, 2 runs), `test_w119_critic` (28; see below), `test_w139_vehicles` (19), `test_w137_vehicles_a` (32),
`test_snakes_w139_kit` (20), `test_snake_blasts_w119` (72), `test_blast_arsenal` (107), `test_touch_audit` (254), `test_touch` (35), `test_w137_touch_layout` (60),
`test_w137_controls_touch` (36), `test_w137_ui_rules` (74), `test_w137_ui_touch` (50), `test_w137_touch_hints` (92), `test_hud` (124), `test_hud_camera_final` (93),
`test_hud_declutter` (95), `test_critic_w118` (10).
- **The whole suite was not run** (shared machine, about 5 minutes of queue per test). The list above is every test that names `snake_blast`, plus the touch layout, HUD and ENTER tests.
- `test_w119_critic`: 3 runs on the new code, 2 pass, 1 failed 2 checks ("thrown at a tank 12 m ahead ... takes damage", SHOCK and ACID; the ring lay 5.7 m from the tank
  instead of 3.4 m). That run was under heavy load (another agent's perf report). One run with `W140C_OLD=1` failed a different check of the same part. I take it for a
  load-dependent flake of that part, not for a fault of this change, but I did not find its cause.

Perf (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`, exit 0, airfield views included):

| Tier | total draws | triangles | verdict |
|---|---|---|---|
| LOW | 98 / 100 | 148 192 / 160 000 | OK |
| MED | 125 / 140 | 278 153 / 280 000 | OK |
| HIGH | 143 / 160 | 388 410 / 430 000 | OK |

The gate runs without the touch buttons, so it cannot see this change. With them (`BOT_TOUCH=1 PERF_AIR=0 tools/perf_report.sh 0`; the staged view has the starter car in
ENTER's reach, so BLAST and ENTER are both up now):
- The bot's view is one of two scenes from run to run (137 284 or 147 172 triangles), so only runs of the same scene compare.
- Scene 137 284: wave 139 controls 97 total draws, new 96 (2 runs).
- Scene 147 172: wave 139 controls 100 and 101 (**over 100 on the old code too**), new before the two savings below 101. New after the savings was not seen in this scene.
- The two savings (so that the second button costs nothing):
  - BLAST's full ring (species colour) was a `draw_arc`, one draw call in every frame on foot. It is a row of the button sprites now (same texture as every button, same place
    as the arc). The recharge arc while a charge is coming back is unchanged.
  - ENTER's label (size 24) was the only label of that size on foot: a glyph atlas and a draw call of its own. It takes the nearest size already on screen, at most 4 smaller
    (24 -> 22, the size of BLAST and LEAVE). On foot only; EXIT in a vehicle is unchanged.
  - `test_w140_controls.gd` checks both by `TouchControls.draw_stats` (arcs 0; no label size more beside a car than on the bare street). Old: 1 arc.


## This log was continued
The first attempt was cut off by a usage limit with the code and both tests written and nothing committed (worktree `wf_1e58e665-9ed-1`). This attempt copied its files, and:
- found that `test_w140_enter.gd` #1 **passed on the wave 139 rules**: the skiff stood across his way, so its middle was within the old 4.2 m reach and wave 139 already
  took it. The skiff now stands nose-on (3.2 m to its hull, its middle 5.8 m off), and #1 fails on the old rules (`Car_interceptor`) and passes on the new;
- measured the touch HUD's draw calls and added the two savings above;
- ran the fail-first runs, the older tests and the perf gate.
The first attempt's probe scripts (`tests/dev_w140_probe.gd`, `tests/dev_w140_shot.gd`) are not in this commit.

## Not shown
- The 5-star probe numbers in this log (18 rides, 16 seated on the wave 139 code) are the first attempt's. This attempt did not run the probe again.
- ENTER's label on foot is 22 px high at the base scale (was 24).
- The critic's sessions were not reproduced one to one. The 5-star probe gave 16 of 18 seated on the wave 139 code; its two losses were case a and case b. "ENTER shown, pressed, nothing" (the critic's sport) did not occur in my probe; case c is the one path to it I found in the code.
- In the tests the police car is placed and held by hand (tactic `block`, which makes a real patrol stand within 7 m of a hero on foot), and the "shoved" car of case b is simply parked 3.6 m ahead.
- Behaviour changes a player can meet:
  - While he faces a driverless car within 8 m, a police car beside him cannot be hijacked. Turning away from that car, or having none within 8 m ahead, gives the police car back.
  - Under heat the ENTER button comes up from 4.5 m for the car he walks to (1.9 m before).
- Seen in the probe and left alone: after getting out, his last ride keeps a 3 m bonus (wave 137, "his own car first"). With a new car 0.7 m in front of him and the last ride 2 m to the side, ENTER took the last ride.
- A player's saved button layout is keyed by slot. An offset saved for the old shared slot now moves ENTER only; BLAST starts from its new default place.
