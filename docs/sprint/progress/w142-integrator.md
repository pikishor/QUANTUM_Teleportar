# w142 integrator
Merged worktree-wf_399c0c0b-d44-1 (visible-amp) and -2 (vehicle-fire), no conflicts.
Fix: BlastFx.puff lets K_SPRAY/K_FLASH take the oldest slot when the cloud pool is full (flames now live 1.5x longer and starved the water splash). test_blastfx_w128 failed 3/3 before, passes after.
Suite: 439 pass / 9 flaky / 12 first-fail; pre-existing on origin/main: test_anim_w128, test_full_quick, test_integration.
Perf: LOW 96/100 draws, MED 279034/280000 prims, HIGH ok, AIR 0/1/2 pass.
visual_qa 27/27
