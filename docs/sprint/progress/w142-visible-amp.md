# w142 visible amp
Changes: ExplosionPool.VIS_AMP 1.3 (fireball and shock disc, same quads); BlastFx.blast_flash (screen flash scaled by size and distance), SHAKE_AMP 1.6, FLAME_AMP 1.6 with 1.5x longer flames, flame_on (tongue on cars in a burning field), fire tick 4 to 6 flames, SCORCH_AMP 1.3, quantum blasts get an extra shell and pulse ring, warm shock ring now on MED (r>=6) and LOW (r>=8).
Test: tests/test_visible_amp_w142.gd (new, 7/7; does not compile on old code). test_blastfx_w128, test_blast_arsenal, test_quantum_weapons_w141 pass.
Perf (PERF_CHECK=1, PERF_AIR=0): LOW total draws 98 (limit 100), MED total prims 278177 (limit 280k), HIGH OK; all verdict OK. Air gate not rerun.
Frames: LOW_* and MED_* jpgs here (grenade gr_frag, rocket la_rocket, tank shell ord_tank_he, quantum gr_collapse; 844x390, 14 m, 0.5 s). Baseline before was in /tmp only.
Not done: lingering-fire spread was not frame-captured (no timed fire capture); no cost-free pooling beyond existing cloud caps.

## Checker
- Test run to the end under flock: test_visible_amp_w142 RESULT PASS (7/7).
- Mutation check (VIS_AMP 1.0, FLAME_AMP 1.0): the fireball check and the flame-size check FAIL (2 of 7), so those two fail on old values. The blast_flash and flame_on checks fail on origin/main only by compile error (the methods do not exist), as the builder said.
- Quantum shell/ring check is WEAK: with the extra dome and ring disabled it still passes (1 dome, 3-4 rings either way; the ring count varies run to run). That change is not proven by the test and is visually slight; treat as unproven.
- Not verified: LOW/MED ring frames, fire spread, scorch width in frames. LOW draws 98/100 and MED 278177/280k leave almost no headroom: the warm ring on LOW/MED spent the last of the budget.
