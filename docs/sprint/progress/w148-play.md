# w148-play progress (combat, controls, missions)

Branch `w148-play`, from the Wave 147 merge 3cd62578. Nothing removed from the city, map, job recipes or old tests.

| # | Item | State |
|---|---|---|
| 1 | Second weapon verb: QUANTUM PULSE (`scripts/combat/pulse.gd`), a disc beside FIRE (contextual, always in MORE), WARP in aircraft; PHASE WARD troopers from heat 2 | done, `test_w148_pulse` (W148P_OLD=1 fails) |
| 2 | Multi-touch checks; SWAP slide-off cancels; vehicle tray folds on a drive input, not a clock | done, `test_w148_multitouch`, `test_w146_vehicle_hud` V2/V4 changed to the event rule (W148T_OLD=1) |
| 3 | Locks for rescue, escort, heist, stealth, demolition | in progress |
| 4 | Frames | open |
| 5 | "stood stuck": blind walker / sniper stepping to and fro on its stand-off radius | fixed (W148S_OLD=1) |
| - | Found by play: the night hunt included the HOUND boss at one star (now from 4 stars, W148H_OLD=1) | fixed |
