# Wave 142 score (main 68263681 + fix 14e944ec)

Scorer: independent reviewer, touch only. Method and strictness as in `docs/sprint/score_w141.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- The real main scene by the wave 136 critic probe (`dev_w136_critic.gd`, fingers only), Vulkan Mobile on lavapipe under xvfb, from a temporary hardlinked copy of `godot/` imported fresh (deleted afterwards, nothing from it committed). Every run under `flock /tmp/w137_godot.lock`, `C_FPS=7`. Audio not heard (dummy driver). One LOW run, 1036 s wall, RESULT: PASS.
- Correction to the W141 text: the probe forces its window to 1200x540 (`tree.root.size`), so frames are 1200x540, not 844x390 (`--resolution 844x390` was passed but has no effect on the captured frames).
- **Played**: walk (reached its street), 6 foes at LOW (em:brute, em:stalker, air_gunship, mech_colossus, reef_lurker, kraken_arm), 5 vehicles entered by finger (sedan, tank, heli, p_cub, apc).
- **Probe failures, not passes**: the drive phase reported "not seated" (no 40 s drive) and the map tap reported "did not open", so Controls, World and the long drive are unscored this wave.
- **Not done (a gap in the scoring, not a pass)**: MED, the 79-foe sweep, flights, bank/slope, flick tests, heat rides, touch-audit, hit-stop / `_hit_kick` diagnostics, and **any FIRE press from a vehicle or any blast / fire-spread / vehicle-burn check**. No frame shows a blast, flame, flash, shake or a burning vehicle. The wave 142 headline (bigger blasts, burning cars, hero ride spared) is therefore UNPROVEN in play here; the only part that could be seen is the new plane arsenal.
- Frames: `docs/sprint/score_w142/` (10 frames, `LOW_*`).

## Does the game feel amped? (`docs/design/quantum_amped.md`)
Still partly, and this probe could not show the new part.
- **Foes (6 only)**: em:brute 1216 -> 1104 in 12 s (W141: dead in 5.2 s), em:stalker 192 -> 192, air_gunship 5440 -> 5058, mech_colossus 6400 -> 3158, reef_lurker 704 -> 704 and kraken_arm 832 -> 832 (0 damage again, third wave running). Hero loss worst 40 in 2 game s (cap holds). The slow brute and untouched stalker may be probe aim/timing at 7 fps (the foe moved 59 m), but they are worse than W141 and not explained; no credit for them.
- **Vehicle loadouts** (touch buttons after ENTER): tank FIRE, COAX 300, SHELL, ARMS, SMOKE 3 (`LOW_veh_tank_2.jpg`); heli FIRE, ROCKET 28, FLARE 12, ARMS, HUD "MINIGUN 700 / ROCKET POD 28" (`LOW_veh_heli_2.jpg`); apc FIRE, HMG 250, ARMS, SMOKE 3; **p_cub plane now FIRE, ROCKET 28, FLARE 12, ARMS (W141: none)**; sedan none (`LOW_veh_sedan_2.jpg`). ENTER 5 of 5. Moved: tank 22 m, apc 20 m, heli 108 m up to 81 m, plane 20 m, sedan 19 m.
- **Verdict**: arsenals are now on every armed class including the plane; the explosive spectacle the wave was built for was not captured.

## Checks of the wave 142 changes in play
| Change | In play | Verdict |
|---|---|---|
| Bigger blasts, flame, flash, shake | no blast triggered or seen | UNPROVEN |
| Fire burns vehicles | not tested | UNPROVEN |
| Armed planes | p_cub shows FIRE, ROCKET 28, FLARE 12, ARMS | BUILT, firing unproven |
| Hero's ride spared from fire below HARD | ENTER ok 5 of 5, nobody thrown out, no heat/fire exposure tested | UNPROVEN (not contradicted) |
| Water foes damageable | reef_lurker, kraken_arm 0 damage | STILL BROKEN in probe |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | Change |
|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 0 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 0 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 0 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **0.0** |

## Notes per area
- **Visuals 4**: walk frame (`LOW_walk_1.jpg`) and vehicle frames look as W141; no flame, flash or scorch seen because nothing was blown up.
- **Animation / feel 4**: hero still one stiff pose (`LOW_foe_em_brute.jpg`); shake and hit-stop not measured.
- **Controls 5**: ENTER 5 of 5, vehicle buttons readable, but heli and plane HUDs are crowded (`LOW_veh_heli_2.jpg`) and this run's drive "not seated" and map-tap failures are unexplained (may be harness).
- **Combat 7**: held, not raised. Big bosses still real pools (colossus lost 3242 hp), but brute/stalker barely scratched and two water foes take 0 damage; blast amping unseen.
- **Vehicles 7**: plane arsenal is a real gain (the W141 gap), offset by no firing test and no burn test; held.
- **World 5, Missions 4, Audio 4, Store 5**: nothing new seen or heard.
- **Stability 6**: RESULT PASS, 0 game script errors; the engine error "Parameter material is null" (material_casts_shadows and three siblings) persists at exit; orphans 9 at this scope. CI not rerun.

## Lowest areas
Visuals, Animation / feel, Missions and Audio: 4 each.

## Top 3 gaps
1. **Wave 142's blasts, fire and burning vehicles are unproven**: no probe fires a vehicle weapon or checks a blast frame; a scripted tank-shell / bomb / molotov run with frames at 1 s steps is needed before any credit.
2. **Water foes take 0 damage** (reef_lurker 704, kraken_arm 832, unchanged three waves) and em:brute / em:stalker barely dropped in 12 s this run.
3. **Probe regressions and look**: drive "not seated" and the minimap tap failed, frames are 1200x540 not phone size, and the city still reads as the same flat toy-box.
