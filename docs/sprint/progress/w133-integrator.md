# w133-integrator progress
Base of the wave: origin/main 004a7a71 (branch claude/determined-bardeen-mvwr5u holds WIP snapshot commits on top; final commit goes on top of origin/main).
- [05:20] started; read state. Next: import, full suite in slices.
- [05:22] import OK; full suite running in background: scratchpad suite/run_suite.sh (resumable, results in scratchpad suite/wave/results.txt). HEAD copy (origin/main) in scratchpad head/.
- [~06:00] test_critic_w133 FAILed twice in suite (Q1 pinned birth at 53 m 'fresh'): measurement bug, the pinners (vendors/life/field_folk/street_life) run after crowd.step, so the frame of the pin still shows the slot's previous occupant. Test now judges a far pinned birth on its first drawn frame (pin_wait, _drawn_at). New PASS, W133C_OLD=1 still FAIL 4.
- [~07:10] suite 301/372: FAIL critic_w133 (fixed), full_quick (timeout 140 s), integration (timeout, old); FLAKY airfield_w129, airfield_perf_w129, combat_feel, machanim_w129, outskirts_sites
- [~07:40] suite done 372: 364 PASS, 5 FLAKY (airfield_w129, airfield_perf_w129, combat_feel, machanim_w129, outskirts_sites), 3 FAIL: critic_w133 (test sampling fixed), full_quick + integration time out on HEAD copy the same (old). Next: perf run 1 (scratchpad suite/perf1.log).
- [~07:58] perf run 1 (of 2): LOW 69/90 death 104 OK, MED 113/135 death 150 OK, HIGH 132/154 death 171 OK; AIR LOW heli 117 > 111 FAIL; AIR MED timed out after 3 views (foot_hangar never finished); killed during AIR HIGH. Investigating with AIR_VIEWS (air_perf.sh alone, not perf_report).
