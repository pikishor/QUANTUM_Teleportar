# w148-play progress (combat, controls, missions)

Branch `w148-play`, from the Wave 147 merge 3cd62578 (main has not moved). Nothing removed from the city, map, job recipes or old tests.

| # | Item | State |
|---|---|---|
| 1 | Second weapon verb: QUANTUM PULSE (`scripts/combat/pulse.gd`), a disc beside FIRE (contextual, always in MORE), WARP in aircraft; PHASE WARD troopers from heat 2 | done, `test_w148_pulse` 13/13 (W148P_OLD=1 fails 8) |
| 2 | Multi-touch checks; SWAP slide-off cancels; vehicle tray folds on a drive input, not a clock | done, `test_w148_multitouch` (W148T_OLD=1 fails T6), `test_w146_vehicle_hud` V2/V4 changed to the event rule |
| 3 | A lock per job worked by PULSE: rescue cage, escort checkpoint, heist blackout box, stealth car alarm, demolition fuel stack (`job_twists.gd`) | rescue, escort, stealth, demolition finger-played to the end (`test_w148_jobs*`); heist: see below |
| 4 | Frames of gates, respray, pit ram, chain with a flare ring on each verb (`tests/dev_w148_verbs_shots.gd`, staged, LOW) | done at LOW |
| 5 | "stood stuck": blind walker / sniper stepping to and fro on its stand-off radius | fixed (W148S_OLD=1) |
| - | Found by play: the night hunt included the HOUND boss at one star (now from 4 stars, W148H_OLD=1) | fixed |
| - | Found by play: HEIST could be sent to a walk-in shop door, which offers no ENTER (W148D_OLD=1) | fixed, `test_w148_heist_door` |

Perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2): all OK. LOW total draws 98, MED total prims 273,697, HIGH OK.
