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

Perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2), all OK: LOW 98 total draws, MED 273,697 primitives, HIGH 376,551 primitives. Measured before the verb flare ring (one draw, 0.9 s, only in driving jobs).

Open: HEIST finger run stalls inside at the safe (cause not found); demolition's stack takes only the few props near it; `test_w147_jobs_air` and `_b` pass.
