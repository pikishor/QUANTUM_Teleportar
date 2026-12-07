# w141 weapons (quantum amp)
- WeaponPowerW134: AMP 3.2 on every hero weapon (carbine 17.5 -> 56), 50 per-round floor (single-round, interval >= 0.3 s, non-melee), lance no longer exempt; blast_k x AMP.
- Difficulty.mult("hp") x 3.2 (foes and bosses, and the balance model reads it); companion fire x3.2. Hero 40 hp / 2 s cap untouched.
- BlastTable: radius x1.5 for damaging blasts; fire/plasma blasts >= 40 dmg with no field leave a burning one. BlastOps: fires capped at 6, spread 2 generations, ignite props, cars take 3x fire dmg.
- Test: godot/tests/test_quantum_weapons_w141.gd. test_balance2, test_player, test_blast_arsenal pass.
- Not done: more enemy numbers (caps are perf-tied), perf_report not run, vehicle armament belongs to another task.

## Checker (w141 weapons)
- Reviewed the diff; no code changes needed.
- test_quantum_weapons_w141.gd: PASS under flock. With W134W_OLD=1 (old numbers) 6 of 10 checks FAIL (amp on, weapon floor, carbine damage, enemy hp mult, blast radius, frag fire field). The fire cap and spread checks call new APIs (fire_count, fire_spread_n, MAX_FIRES), which do not exist on the old code, so they error there.
- Fire spread check steps the zone directly, not via touch input.
- Wider suite: ran tests grepping Difficulty/WeaponDefs/BlastTable/fire_field until the time limit; no failure was printed before it was stopped, so coverage is partial, not complete.
- NOT run: PERF_CHECK perf gate (tools/perf_report.sh 0 1 2). Still the open risk. score_w140.md not in worktree.
