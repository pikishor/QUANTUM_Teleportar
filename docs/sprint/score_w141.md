# Wave 141 / 141b score (main 3eb829c4, CI green)

Scorer: independent reviewer, touch only. Method and strictness as in `docs/sprint/score_w140.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- The real main scene by the wave 136 critic probe (`dev_w136_critic.gd`, fingers only) at **844x390**, from a temporary hardlinked copy of `godot/` imported fresh (deleted afterwards, nothing from it committed). Vulkan Mobile on lavapipe under xvfb, every run under `flock /tmp/w137_godot.lock`, `C_FPS=7`. Audio not heard (dummy driver).
- **LOW**: walk, a 40 s sedan drive, map, **all 79 foes**, vehicles: sedan, sport, van (first run; it hit its 5000 s limit in the veh phase), then tank, heli, p_cub, bike, apc.
- **MED**: walk, drive, map, 8 foes (em:brute, em:stalker, em:sentinel, reef_lurker, kraken_arm, deep_kraken, air_gunship, mech_colossus; that run ran out of time before the veh phase), then a vehicle rerun that finished only the tank (heli and sedan timed out at 560 s).
- **Not done this wave (a gap in the scoring, not a pass)**: flights, bank/slope, the snake-kit flick tests, the heat-2.5 rides, the touch-audit menu/save probe, hit-stop and `_hit_kick` diagnostic lines, chase-camera ray counts, and any FIRE press from a vehicle. Scores for Controls, World, Missions, Audio, Stability and Store-readiness therefore hold on W140 evidence plus what was seen here; none was raised.
- Frames: `docs/sprint/score_w141/` (`LOW_*`, `MED_*`).

## Does the game feel amped? (`docs/design/quantum_amped.md`)
Partly. Numbers are amped, the look in frames is not yet.
- **Enemy hp 3.2x holds and the hero still wins fast.** At LOW, 64 of 79 foes dropped in 12 s (W140 66 of 79). Ordinary foes died in 0.2 to 8 s (em:sentinel 0.6 s, em:brute 1216 hp in 5.2 s). The bosses are large pools now: em:smelter 8448 hp, overseer 5280, bulwark 7040, mech colossus 6400, sea leviathan 5760 (took it to 427), air gunship 5440, storm drake 4160. 15 stayed alive after 12 s (W140 13). The hero's gun reads as strong against the 3.2x hp.
- **Hero damage cap holds**: worst loss in any 2 game s was 40 hp, at 8 foes, none above.
- **Water foes**: deep kraken is damageable (5120 -> 2560 LOW, 2342 MED). **reef_lurker (704 -> 704) and kraken_arm (832 -> 832) took 0 damage at LOW and MED**, so "water foes can be damaged" is only true for the kraken body in this probe.
- **Blast radius, spreading fire**: not clearly visible in any frame. `LOW_foe_em_brute.jpg` shows a small spark at the foe; no wide blast or spreading fire was seen. The probe uses the base gun by finger and no timed fire-spread check was made, so this is unproven, not disproven.
- **Vehicle loadouts**: seen as touch buttons after ENTER, each seat:
  - tank: FIRE, COAX 300, SHELL, ARMS, SMOKE 3, HUD "TANK CANNON 40 / COAX MACHINE GUN 300" (`LOW_veh_tank_2.jpg`, `MED_veh_tank_2.jpg`);
  - heli: FIRE, ROCKET 28, FLARE 12, ARMS, HUD "MINIGUN 700 / ROCKET POD 28" (`LOW_veh_heli_2.jpg`);
  - apc: FIRE, HMG 250, ARMS, SMOKE 3; sport car: FIRE;
  - **p_cub plane: no weapon button at all** (UP, DOWN, EXIT only); sedan, van and bike: none.
  Whether they fire and blast was not tested by finger here.
- **Verdict**: the fights are bigger and last longer against bosses; vehicles now carry visible arsenals. The screen itself still reads as the same toy-box city, so it is "amped on paper, partly in play", not yet "everything is amped up".

## Checks of the wave 141 changes in play
| Change | In play at 844x390 | Verdict |
|---|---|---|
| Foes 3.2x hp | seen in every hp readout above | BUILT, holds |
| Hero cap 40 per 2 s | max 40 | HOLDS |
| Vehicle weapons with touch buttons | tank, heli, apc, sport show them; plane none | BUILT, firing unproven |
| ENTER | 8 of 8 seated at LOW (sedan, sport, van, tank, heli, p_cub, bike, apc), MED tank 1 of 1, no heat | OK (no heat) |
| Tank / heli moved | tank 23 m, apc 30 m, heli 108 m up to 81 m; sedan drive 198 m in 40 s straight (W140 49 m) | better |
| Water foes damageable | kraken yes; reef lurker and kraken arm 0 damage | PARTLY |
| em:* recoil / hit-stop / camera | not measured | UNPROVEN |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | Change |
|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 0 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | +1 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | +1 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 0 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 0 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **+0.2** |

## Notes per area
- **Visuals 4**: frames unchanged in look: same toy cars, flat props, equal-box skyline (`LOW_drive_03.jpg`, `MED_drive_03.jpg`). The amped pillar has added no visible spectacle in what was played.
- **Animation / feel 4**: the hero is still a single stiff firing pose (`LOW_foe_em_brute.jpg`). The 141b recoil and hit-stop fixes could not be confirmed (no diagnostics run), so no credit.
- **Controls 5**: ENTER reliable; vehicle weapon buttons appear without crowding on the tank (`LOW_veh_tank_2.jpg`), but the heli HUD is dense (7 buttons) and the flick, menu and save probes were not rerun.
- **Combat 6 -> 7**: 3.2x hp makes bosses real fights (hero lost 203 hp to the air gunship at MED, 444 to W140's sand leviathan; this run 164 to the broodmother, 173 to the mountain titan), foes still drop in seconds when ordinary. Held below 8: behaviour is shallow (most foes moved under 5 m), two water foes take no damage, and blast/fire amping is not visible.
- **Vehicles 6 -> 7**: four classes now have arsenals with ammo counts and HUD lines; tank, apc and heli all drive. The plane has none, and firing was not tested.
- **World 5, Missions 4, Audio 4, Store 5**: nothing new seen or heard.
- **Stability 6**: 0 game script errors; one engine error "Parameter material is null" in `material_casts_shadows`. Both long runs hit the harness time limit on lavapipe (5000 s LOW all-foes + vehicles, 2900 s MED); the game was alive, so that is a probe-speed limit, not a crash. Orphans 126 after the LOW foes phase, unchanged since W137. CI was not rerun.

## Lowest areas
Visuals, Animation / feel, Missions and Audio: 4 each.

## Top 3 weaknesses
1. **The amp is not visible**: blasts, spreading fire and quantum weapons did not read in frames; the world still looks like W140.
2. **Water foes and unproven fixes**: reef lurker and kraken arm take 0 damage; em:* recoil, hit-stop and the camera fix were not shown in play; the p_cub plane has no weapons.
3. **Shallow fights and slow bosses**: most foes stand within 5 m of where they spawned, and 15 of 79 survive 12 s.
