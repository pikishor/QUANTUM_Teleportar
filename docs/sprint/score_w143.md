# Wave 143 score (main 42f0f02f)

Scorer: independent reviewer, touch only. Method and strictness as in `docs/sprint/score_w142.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- Fresh hardlinked copy of `godot/` imported (deleted afterwards, nothing from it committed). Vulkan Mobile on lavapipe under `xvfb-run -s "-screen 0 844x390x24"`, every Godot run under `flock /tmp/w137_godot.lock`. Audio not heard (dummy driver), so Audio is scored from tests only.
- **Frames are now 844x390** (the probe sets `PHONE`; every frame kept here is 844x390). The W142 "not seated" and "map did not open" failures are gone.
- **Run 1, blast proof** (`test_w143_blast_proof.gd`, LOW, rendered, RESULT PASS): tank shell, aircraft bomb, rocket and quantum bomb go off 18 m ahead of the hero with a sedan 5 m beside each; frames at 0-4 s. `scorer_LOW_*` and `scorer_proof_log.txt`.
- **Run 2, critic probe** (`dev_w136_critic.gd`, fingers only, LOW, C_FPS=7, phases walk, drive, map, foes, veh): RESULT PASS. Walk reached its street; sedan drive seated, GAS, 40 s, moved 147 m; minimap opened by finger, ZOOM x3, CLOSE; **all 79 foes: 67 DROPPED, 12 ALIVE after 12 s (all are big bosses, every one lost hp, none took 0)**; 12 vehicles entered by finger (ENTER 12 of 12). `scorer_probe_*` frames and `scorer_probe_summary.txt`.
- **Run 3, headless suites, all PASS**: `test_w142_vehicle_fire` (tank FIRE / SHELL / COAX / SMOKE, apc FIRE / HMG, sport car FIRE, each by a real finger: fires and hits, tank shell explodes at the amped r 10.5), `test_w142_air_fire`, `test_w143_foe_damage` (reef_lurker 704 -> 637, kraken_arm 832 -> 798 by finger), `test_w143_payoff_touch` (hook, outcome line, "STREAK x2 NEXT JOB +20% PAY", pay 335 then 402), `test_w143_missions_audio`, `test_w143_visuals`.
- **Not done (a gap, not a pass)**: MED / HIGH probe, flights, bank / slope, flick tests, heat rides, touch-audit. **No run here pressed a vehicle FIRE button inside a rendered frame**: the vehicle weapons are proven by the finger suites above (numbers), the rendered blasts are scripted ordnance of the same blast-table entries, not the hero's own shot. A burning car in a frame comes from the scripted blast, not from the hero driving and shooting. Water foes were shot in the probe with FIRE by finger (frames `scorer_probe_foe_reef_lurker.jpg`, `scorer_probe_foe_kraken_arm.jpg`).

## Does the game feel amped?
Now yes on the part that was unproven.
- **Blasts, fire, shake, flash, burning cars: PROVEN in frames.** All four blasts: fireball true, flash true, shake 0.65-0.67, own fire true, 6 burning fields at 2 s, fire spread +12 to +19 in 4 s, the sedan 5 m away blown into a burning husk (tank shell r 10.5, bomb r 18.0, rocket r 9.8, quantum bomb r 21.0). `scorer_LOW_quantum_bomb_0s.jpg` is a white-violet flash over the street, 1-2 s show a fireball and wreck, 3-4 s show tall flame columns and a burning car. Fire reads well and is the strongest new visual. Note: "flame tongues +0" in the log (BlastFx.flame_ons did not count), the cars burn through the wreck fire path.
- **Water foes: FIXED.** reef_lurker DROPPED in 3.6 s (704 -> -2), kraken_arm 4.8 s (832 -> -8), after three waves at 0 damage. In the sweep: sea_leviathan 5760 -> 1843, deep_kraken 5120 -> 2614 (both alive at 12 s, real damage).
- **Foes**: em:brute dropped in 3.2 s, em:stalker 1.2 s (W142: 1104 / 192 untouched, a probe fault). Hero loss worst 40 in 2 game s (cap holds), 187 over 50 s vs the gunship. Bosses are still large pools: em:smelter 8448 -> 8072, em:hound 6336 -> 5983, em:skimmer 6688 -> 6279 lose only 4-6 percent in 12 s.
- **Vehicles**: loadouts as W142 (tank FIRE, COAX 300, SHELL, ARMS, SMOKE 3; heli FIRE, ROCKET 28, FLARE 12; p_cub FIRE, ROCKET 28, FLARE 12; apc FIRE, HMG 250). Moved: tank 22 m, apc 31 m, heli 111 m up to 81 m, plane 20 m.

## Checks of the wave 142 / 143 changes
| Change | Evidence | Verdict |
|---|---|---|
| Bigger blasts, flame, flash, shake | 4 of 4 blasts in 844x390 frames | PROVEN |
| Quantum blasts leave fire | quantum bomb own fire true, 6 fields | PROVEN |
| Fire burns vehicles | sedan beside each blast becomes a burning husk (frames 2-4 s) | PROVEN (scripted blast, not hero fire) |
| Vehicle weapons fire and explode | vehicle_fire PASS: tank hits 30000 -> 28997, shell r 10.5; apc, sport hit | PROVEN by suite, not in a frame |
| Armed planes | p_cub FIRE, ROCKET 28, FLARE 12, air_fire PASS | PROVEN (suite) |
| Water foes damageable | reef_lurker, kraken_arm dropped in probe by finger | PROVEN |
| Mission payoff and streak | payoff_touch PASS (hook, outcome, STREAK x2, pay 402) | PROVEN by suite, not seen in a probe frame |
| Building shadows | visuals suite PASS (30 of 30 shaded streets); city frames still read as one flat toy-box | BUILT, effect small |
| Louder blasts | missions_audio PASS (layers, shock wave, music surge) | NOT HEARD (dummy audio) |
| Probe at 844x390 | frames 844x390, drive seated, map opened | PROVEN |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | W143 | Change |
|---|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | +1 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 4 | 0 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | +1 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | +1 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 0 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 5 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **5.4** | **+0.3** |

## Notes per area
- **Visuals 5 (+1)**: the fire, flash and burning wrecks are a real, visible spectacle (`scorer_LOW_quantum_bomb_2s.jpg`, `scorer_LOW_tank_shell_4s.jpg`). Not more: streets and facades outside a blast look as W142 (`scorer_probe_walk_1.jpg`), the hero is the same stiff model, shadows are subtle.
- **Animation / feel 4**: shake is 0.65 and the flash is strong, but the hero still has one pose and no recoil / hit-react shown; held.
- **Controls 6 (+1)**: the 844x390 probe fixes ENTER 12 of 12, drive seated, map open / zoom / close all by finger; the heli and plane HUDs are still crowded (`scorer_probe_veh_heli_2.jpg`). Not higher: no flick / multi-touch / audit this run.
- **Combat 7**: all water foes now take damage and 67 of 79 foes drop in 12 s; held at 7, not 8, because the biggest bosses lose 4-6 percent in 12 s and the vehicle-FIRE-into-blast loop was not seen in one rendered play.
- **Vehicles 7**: weapon suites pass for tank, apc, sport car, planes; burning cars seen. Held: no hero-fired weapon in a frame, no burn-while-driving test here.
- **World 5**: map works (zoom x3), nothing new in the world.
- **Missions 5 (+1)**: story hook, outcome line and streak pay are real (suite); not seen in a rendered probe frame, so only one point.
- **Audio 4**: layered blast audio and a surge are tested, but nothing was heard.
- **Stability 6**: both rendered runs RESULT PASS, no game script errors; the engine error "Parameter material is null" appears 44 times in the probe and the usual leaks at exit; orphans 126 after the veh phase. CI not rerun.
- **Store 5**: no change seen.

## Lowest areas
Animation / feel and Audio: 4 each.

## Top 3 gaps to reach 8/10
1. **Look and animation (Visuals 5, Animation 4)**: the hero is one stiff pose and the city outside a blast is the same flat toy-box; the 8/10 bar needs a posed, animated hero (run, aim, recoil, hit-react, vault) and a city that reads lit and lived in (materials, props, density), seen in plain walk frames, not just in blasts.
2. **Prove it hero-driven and heard**: a probe phase where the hero drives, presses vehicle FIRE and a quantum blast by finger and the frames show his own fire, a burning car he set alight, and a mission card with the streak; plus audio captured (real driver or a recorded bus level) so Audio and Missions can be scored from play, not suites.
3. **Depth over polish (World 5, Store 5, Stability 6)**: the world and mission loop add nothing new for 8 waves (same districts, same job types), the big bosses are slow to hurt (4-6 percent in 12 s) and engine errors (material null x44, leaks, orphans) persist; fix the error spam, add a real map of goals, and the first-hour flow a store reviewer sees.
