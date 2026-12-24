# w148-play progress (combat, controls, missions)

Branch `w148-play`, from the Wave 147 merge 3cd62578 (main has not moved). Nothing removed from the city, map, job recipes or old tests.

| # | Item | State |
|---|---|---|
| 1 | Second weapon verb: QUANTUM PULSE (`scripts/combat/pulse.gd`), a disc beside FIRE (contextual, always in MORE), WARP in aircraft; PHASE WARD troopers from heat 2 | done, `test_w148_pulse` (W148P_OLD=1 fails). WARP has no job-level flight proof or frame |
| 2 | Multi-touch checks; SWAP slide-off cancels; vehicle tray folds on a drive input, not a clock | done, `test_w148_multitouch` (W148T_OLD=1 fails T6), `test_w146_vehicle_hud` V2/V4 changed from the timer rule to the event rule |
| 3 | A lock per job worked by PULSE: rescue cage, escort checkpoint, heist blackout box, stealth car alarm, demolition fuel stack (`job_twists.gd`) | `test_w148_locks` (W147M_OLD=1 fails). Full finger play (`tests/dev_w148_play.gd`, by hand): rescue, escort, demolition, stealth reached the result card; escort lost the VIP in some runs; HEIST NOT finished |
| 4 | Frames of gates, respray, pit ram, chain with a flare ring on each verb (`tests/dev_w148_verbs_shots.gd`) | staged, LOW only; MED and HIGH not taken |
| 5 | "stood stuck": blind walker / sniper stepping to and fro on its stand-off radius | fixed (W148S_OLD=1); hunters w130 a to d pass |
| - | Found by play: the night hunt included the HOUND boss at one star (now from 4 stars, W148H_OLD=1) | fixed |
| - | Found by play: HEIST could be sent to a walk-in shop door, which offers no ENTER (34 of 81 spots) | fixed, `test_w148_heist_door` (W148D_OLD=1 fails) |

Perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2) on the final code, all OK: LOW 97 total draws, MED 273,697 primitives, HIGH 376,551 primitives.

Open: HEIST finger run stalls inside at the safe (cause not found); demolition's stack takes only the few props near it; `test_w147_jobs_air` and `_b` pass.

## Checker section (w148-play check)

Read the diff, looked at the builder's frames, played the jobs again. What was wrong or weak, and what was done:

| Found | Fix | Proof |
|---|---|---|
| HEIST could not be finished: cracking the safe inside an office opened that job's own MISSION COMPLETE card, which stopped the game in the middle of the heist (the "stall at the safe") | `ResultCard` waits while a Mission Board job runs | `test_w148_heist_play` (card to result by finger, 41 game s); `W148C_OLD=1` fails it |
| LEAVE with the data in hand said "TAP LEAVE AGAIN TO GIVE UP THE JOB", although leaving is the next step | `InteriorTasks.job_in_progress` no longer counts it | seen in the heist run |
| The test player indoors followed street routes and pushed against walls; in the getaway it stood and fought | the room's own walk grid; it runs | heist by finger in an office, a checkpoint post, an office reached from an apartment start and a bar |
| The blackout did nothing for the way inside | it opens the puzzle gates round the safe; PULSE also drops an energy barrier like COLLAPSE | `test_w148_warp` V3 |
| WARP was only a hop, not shown, not flown in a job | its wake hurts a job's bandits, missiles lose the craft, the disc shows on every flown job, a light tunnel is drawn | `test_w148_warp` V2, `test_w148_warp_race` (AIR RACE by finger, 2 warps); `W148P_OLD=1` fails V2 and V3 |
| The verb flare was opaque pillars that hid the car; the PULSE ring was a flat slab | one additive wave front mesh for both | frames, LOW MED HIGH |
| The frame script drove at 15 km/h in reverse gear | heading set, GAS held, about 50 to 85 km/h | frames |
| The job locks were flat single-colour boxes | drums on a pallet, a cabinet, a car, a checkpoint, a cage with painted shading, one draw each | frames LOW HIGH |

Every frame is staged (hero or car set down near the thing), not free play.

Frames: `w148-play-frames/` (844x390; low, med, high). Missing in HIGH: the convoy chain and the demolition stack (both runs hit their 900 s limit on the software renderer).

Finger runs from card to result card, not in god mode:
- ESCORT 3 of 3, DEMOLITION 2 of 2, RESCUE 1 of 1, STEALTH 1 of 1.
- HEIST: 4 of 4 in the suite test after the last fix to the test player. Before that fix it failed about 1 run in 3, because the test player could pick "nowhere" as its getaway goal and stand still.
- DEMOLITION needs 172 to 194 game s; it is a hand-run script, not a suite test.

Regression found and fixed: with the tray that folds on a drive input, lifting off with UP hid ARMS, and `test_air_w126` failed 3 checks. UP no longer counts as a drive input; the test passes unchanged.

Not mine, open: `test_melee_gadgets` "the decoy raises the suspicion of an unaware enemy near it" is a flake that was there before: 3 of 6 runs fail with the scripts of 3cd62578, 2 of 5 here.

Perf on the final drawing code, all OK: LOW 96 total draws / 144,354 primitives, MED 125 / 273,697, HIGH 143 / 376,551; air views OK.
