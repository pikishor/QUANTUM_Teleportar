# w139-damage

Two jobs from `docs/sprint/score_w138.md`: one damage cap on every source of damage to the hero, and a pouncer that can be relied on.
Test: `godot/tests/test_w139_damage.gd`. It runs the real main scene at 844x390. Every aim swipe and FIRE press is a real finger (`InputEventScreenTouch` and drags through `tests/w116_fingers.gd`). Only the set-up (spawning foes) is done by hand.
Switches back to the wave 138 code: `W139D_OLD=1` (the damage cap) and `W139P_OLD=1` (the pouncer).
No limit was raised and no existing test was changed.

## What the trace found

A stack print in `Player.damage` was added for the trace and then removed. The critic's own probe (`tests/dev_w136_critic.gd`, `C_PHASES=foes`) was then run under xvfb with the Vulkan Mobile renderer on lavapipe, LOW, 844x390, on the old code:

| Probe line (old code) | Hits behind it |
|---|---|
| `sand_leviathan DROPPED in 6.6 s, hero lost 391 hp` | Leviathan hits (`alien_creature.gd:1302/1238`), acid globs and splashes (`alien_world.gd:858/872`), and **kamikaze strikers of the city** (`drone.gd:701` -> `BlastTable` -> `Player.damage`, 19.3 and 19.8 hp). The strikers did not go through `AlienWorld.hurt_hero`. |
| `mountain_titan ... 136 hp`, `broodmother ... 183 hp` | All creature hits, every one through `AlienWorld.hurt_hero` |

Two causes added up:

1. **A real bypass.** The wave 138 cap sat in `AlienWorld.hurt_hero`, so it covered creatures only. Every other source called `Player.damage` directly and landed on top of a creature's capped 40 hp:
   - EnemyManager bolts and kamikaze strikers;
   - BlastTable blasts, specialist pulses and shells, verb-boss rams and hazards;
   - wildlife bites, traffic, trains, snake crashes and set pieces;
   - `hurt_driver`.

   In game time the old code gave 40 + 19.8 = 59.8 hp in 2 s (world clock 20.77 to 21.90 s).
2. **The probe's clock.** The critic's `t` counts loop passes. Each pass is an aim (up to 4 x 2 frames) plus 0.15 s, but it adds only 0.2 s to `t`. Under lavapipe up to 8 physics steps run per frame, so **`t = 6.6 s` was 32 s of game time** (AlienWorld clock 7.15 to 39.4 s, 2000 physics frames). One "2 s" of the probe was about 10 game seconds, which holds several capped 40 hp windows. This is why pausing the city events "changed nothing": most of the measured spike was creature damage that the cap had already allowed, just counted over about 10 s.

The pouncer: `C_FPS=7` (new option) runs the probe headless at lavapipe's frame rate and reproduces the failure (ALIVE 12.2 s at 35 and 52 hp, moved 17 to 18 m). A per-pass trace showed what happens after a leap that hits: the pouncer stood **inside the hero (0.00 to 0.05 m)** for the rest of the 12 s. It walked at him whenever it was under 5 m away and only leapt from over 4 m, so it never left. No carbine shot reaches a body inside the hero's own capsule.

## Fixes

| # | Fault (score_w138) | Status | Fix | Check (fails on old) |
|---|---|---|---|---|
| 1 | Big monsters take far more than 40 hp per 2 s (leviathan 148-154, titan 137-140, broodmother 90-129) | FIXED (in game time) | The cap now lives in `Player.damage` (and `hurt_driver`), the one choke point. It allows at most `HURT_CAP` 0.4 of the normal health (`Upgrades.max_hp`, never an inflated test value) per `HURT_WINDOW` 2 s of game time (`Player.hurt_clock`, which advances only in play). It counts the hp actually lost, after the difficulty, armour and cover multipliers. A hit over what is left is cut, and a hit with nothing left does not land (no flinch).<br>`AlienWorld.hurt_room` now asks the player for room (in raw damage), so a creature attack with nothing left still does not land, and AlienWorld keeps no log of its own.<br>The cap is cleared on a new life and whenever hp is back at full (a rest, a refill or a checkpoint; test_boss's set-up restores full hp between two pulses). It is kept through a fall out of the world.<br>A hit of 3x the normal health or more (300 hp) is treated as a deliberate death (a script, or a test's killing blow) and is not capped. The biggest attack in the game deals 150 hp (ult_mega 500 x 0.3), so no attack reaches it. | #1: in one moment a creature bite, two kamikaze-size blasts and a train cost 40.0 hp (old **108**), and the full cap is back 2 s later.<br>#2: the critic's pass as traced: sand leviathan, finger FIRE and swipes, city events and human foes live, and two strikers arriving with its first hit. Worst 40.0 hp in any 2 game s (old **74.6**). |
| 2 | Pouncer leaps away and survives in 2 of 4 runs | FIXED | Every leap now ends with a 0.7 s hop back to a 6 m ring (`POUNCE_RING`). While the leap cools down the pouncer holds that ring and backs off when inside 5 m. It stays in front of the gun and far enough away for its next leap (which needs over 4 m). | #3: after its leap it stands 5.94 m clear, and finger FIRE drops it in 0.4 s. Old: 0.03 m, alive after 6 s of fire. |

Probe: `tests/dev_w135_critic.gd` now prints, for each foe, the **worst loss in any 2 s of game time** (read each physics frame from `Player.hurt_clock`) and the game seconds the pass lasted, next to the old numbers. `tests/dev_w136_critic.gd` takes `C_FPS=7` to reproduce the xvfb timing headless.

## Runs
Every run used `flock /tmp/w137_godot.lock`.

- `test_w139_damage`, new code: PASS, 11 of 11 checks.
- `test_w139_damage`, old code (`W139D_OLD=1 W139P_OLD=1`): FAIL on 5 of 11 checks. These are every `[old fails]` check (108 hp at once, worst 74.6 per 2 s, pouncer at 0.03 m and not dropped) plus "it leapt onto the hero": the old pouncer walked onto him without a leap that landed.
- Critic probe on the new code, xvfb, Mobile renderer, LOW, 844x390. The probe's own `t` still reads "6.2 s" for the leviathan, but that was 36.4 game seconds.

  | Foe | Probe result | Hero lost | Worst in any 2 game s | Game time |
  |---|---|---|---|---|
  | sand_leviathan | dropped | 432 hp | **40** | 36.4 s |
  | mountain_titan | dropped | 136 hp | **40** | 26.5 s |
  | broodmother | dropped | 160 hp | **40** | 12.4 s |
  | storm_drake | dropped | 91 hp | **40** | 19.2 s |
  | air_gunship | alive | 265 hp | **40** | 53.7 s |
  | pouncer | **dropped 4 of 4** (0.8 to 2.2 probe s) | 0 to 18 hp | - | - |

- Pouncer on the new code, headless with `C_FPS=7`: dropped 8 of 8. On the old code: alive in 2 of 6 and 1 of 6 runs.
- Perf gate `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0. LOW total draws 96 of 100, MED triangles 278153 of 280k, every air view PASS. The change adds no nodes and no draws.
- Regressions: all PASS on the final code. The list: test_player, test_stability, test_player_robustness, test_player_polish, test_snake_combat, test_director_round2_b/_c, test_director_fixes_a, test_companion, test_superhero_hero, test_hero_polish, test_progress, test_testmode, test_casual_w131, test_w137_audio_scene, test_combat_w137_c, test_integration, test_missions_w137_c, test_wave2_integration, test_hero_power, test_game_feel, test_character_motion, test_w138_vehicles_b, test_alien_world, test_new_enemies_bosses, test_hunters_w130_c, test_enemy_look_w136, test_enemy_variety, test_enemies, test_enemy_roster2, test_damage_everywhere, test_real_fight, test_boss, test_boss_rush, test_verb_bosses, test_interior_gameplay, test_ai_tactics2, test_w136left_w137_c, test_blasts_liquid_damage, test_traffic_ai, test_campaign_runner, test_hud_gameplay, test_enemy_types, test_missions, test_w138_integration_radio, test_quantum, test_chase_set_pieces.
  - test_boss failed 1 check ("the overseer pulse in the open hits for 30") before the full-hp rule was added. Its set-up restores full hp between two pulses less than 2 s apart. It PASSES with the rule.
- Many existing tests deal a killing blow with `p.damage(999)` or more. That is why a hit of 3x the normal health stays uncapped.

## Notes
- The next score should read the new "worst in 2 game s" column. The old pass counter `t` will still show "100+ hp per 2 s" under lavapipe, because its "2 s" spans several real 2 s windows.
- With the cap, a hero at 100 hp needs at least 5 s to die from anything except a deliberate death.

## Checker

Reviewed the diff of deed99b2 and 653e44a7 and re-ran the builder's test, every run under `flock /tmp/w137_godot.lock`.

| Run of `test_w139_damage` (builder's 11 checks) | Result |
|---|---|
| New code | PASS, 11 of 11 |
| `W139D_OLD=1 W139P_OLD=1` | FAIL, 5 of 11 |
| `W139D_OLD=1` only | FAIL, 2 of 11 (the two `[old fails]` checks of #1 and #2) |
| `W139P_OLD=1` only | FAIL, 3 of 11 (the three pouncer checks of #3) |

So each of #1, #2 and #3 fails on the old code of its own fix.

One fault found and fixed: **a creature on a driven vehicle (or on a shield dome, or the snake shield) was no longer limited.** The builder's code made `AlienWorld` drop its own log and ask only the player's limit. Hits that never reach the hero's hp (the hull takes 60 % while he drives) are not in the player's log, so six leviathan bites in one moment cost the hull 122.4 hp. In wave 138 the same six bites cost it 24.

- Fix (`alien_world.gd`): `AlienWorld` keeps its wave 138 log of creature hits again and `hurt_room` is the smaller of its own room and the player's. `W139V_OLD=1` switches back to the builder's first version.
- Test: `test_w139_damage.gd` #4. The hero drives a sedan (set-up by hand, no UI in this check), six 34 hp creature hits at once: the hull loses 24.0 hp, the driver 0. With `W139V_OLD=1`: FAIL, 122.4 hp.
- Side effect: where the difficulty factor is under 1, creature damage is limited to 40 hp times that factor, as in wave 138, instead of a flat 40.

The full-health reset: kept. With it the hero cannot go under 60 hp inside one 2 s window, so death from full health still takes more than 4 s, and `test_boss` stays untouched.

Checked and found right: no game attack passes 300 raw hp to `Player.damage` (the 3x exception is reached only by scripted kills), the limit sits after invulnerability, the shield and the snake shield, and the limit's clock runs only in `_tick`.

Final code:
- `test_w139_damage`: PASS, 15 of 15.
- PASS: test_w138_vehicles_b, test_alien_world, test_boss, test_player, test_damage_everywhere, test_real_fight, test_new_enemies_bosses, test_enemy_roster2, test_hunters_w130_c. The builder's other 38 regression tests were not re-run.
- `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: **not finished**. The run was stopped by the one-hour limit of the checker's background job during the HIGH air views, so there is no exit code. What it reported before that: LOW, MED and HIGH verdict OK (LOW total draws 95, MED triangles 278153), air views PASS on LOW and MED. The checker's change is game logic only (no nodes, no draws).
- Not re-run: the xvfb critic probe (the builder's 40 hp table and the pouncer 4 of 4 and 8 of 8 counts are his).
