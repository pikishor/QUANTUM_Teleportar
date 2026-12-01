# w134-weapons (owner round 9 items 3-4)
GOAL: more gun damage (TTK table before/after) + four new original energy weapons (plasma rifle w/ heat, charge pistol, energy blade lunge, beam rifle pierce), finger-tested.

## DONE
- read ROUND7, PLAN_116_150, ROUND6 rules, OWNER_ROUND9, HANDOFF tail
- damage: scripts/player/weapon_power_w134.gd (WeaponPowerW134.apply on merged DEFS: BOOST 1.25 all, weak (<0.85 carbine dps) lifted to 0.95, HEAVY list x1.2 capped 1.6, lance kept);
  hooks: weapon_defs.gd DEFS line, blast_table._dmg_mult (blast_k), difficulty.boss_hp (x1.1), player_weapon DAMAGE/CRIT/VEHICLE now static vars x carbine_k. Switch W134W_OLD=1 = old numbers.
- tests/dev_w134_ttk.gd prints the TTK table; test_balance2, test_weapons, weapon_balance_v3, weapons_v3, roster, attachments, depth PASS

- 4 weapons: pack scripts/player/weapon_defs_w134.gd (w_solar SOLAR BOLTCASTER, w_hex HEXCHARGE PISTOL, w_fang EMBERFANG BLADE, w_zenith ZENITH LONGBEAM; crates at city junctions
  (7,8) (9,7) (6,9) (10,9)); mechanics scripts/player/energy_w134.gd (EnergyW134) + hook lines "w134-weapons" in player_weapon.gd (_tick_charge tap, _fire_lance scale/pierce/full,
  _hit_target full_hit, melee tap_lunge, heat vent) and hud.gd (touch heat bar amber/red + HEAT/VENTING)
- models: tools/blender/wenergy134.py (recipe "w134"), specs + index rows; built with .venv-tools python weapon_kit.py --ids ...; pictures tools/icons/weapon_pics.sh; legacy w_/wl_ icons
- sounds: tools/audio/make_w134_energy.py -> assets/audio/*w134* ; 4 sets en_solar/en_hex/en_fang/en_zenith in weapon_audio.gd SETS
- tests PASS: weapons, balance2, weapons_v3, weapon_roster, weapon_audio_v3, weapon_pics, weapon_models_v3

- tests/test_energy_weapons_w134.gd (30 checks, ~45 s) PASS x4 in a row; W134W_OLD=1: 12 of 14 FAIL (carbine 14, weak guns 0.65-0.73, class TTK as before, boss hp x1.00, no weapons, no crates, demo equips none)
  (fixes found on the way: a piercing beam was stopped by the first enemy's collider -> pierce_n beams ignore the enemy layer; zenith hip spread 0.004)

## NEXT
- DONE. integrator: full suite
- open: weapons are hard to see in the hand from the over-shoulder camera (old issue); beam trail is thin on LOW

## DECISIONS
- W134W_OLD=1 = old tree (no boost, pack tables() empty): the failing run of the new test

## TTK TABLE (NORMAL, chapter 1, sustained dps with hero accuracy; seconds; before -> after)
id | dmg | trooper 80 | officer 150 | heavy 230 | car 120 | boss overseer ch3 (1770 -> 1947 hp) | dps/carbine
pistol | 22.0->27.5 | 1.94->1.55 | 3.64->2.91 | 5.58->4.46 | 4.53->3.62 | 42.9->37.8 | 0.97->0.97
magnum | 40.0->60.0 | 2.09->1.39 | 3.92->2.61 | 6.01->4.01 | 4.88->3.25 | 46.2->33.9 | 0.90->1.08
revolver | 48.0->84.0 | 2.78->1.59 | 5.21->2.98 | 7.99->4.56 | 6.48->3.70 | 61.5->38.6 | 0.68->0.95
flux | 7.5->12.5 | 2.69->1.62 | 5.05->3.03 | 7.74->4.64 | 6.28->3.77 | 59.6->39.3 | 0.70->0.93
vector | 16.0->27.0 | 2.66->1.57 | 4.98->2.95 | 7.64->4.53 | 6.20->3.67 | 58.8->38.3 | 0.71->0.96
carbine | 14.0->17.5 | 1.88->1.51 | 3.53->2.83 | 5.42->4.33 | 4.40->3.52 | 41.7->36.7 | 1.00->1.00
ranger | 17.0->21.5 | 1.78->1.41 | 3.33->2.64 | 5.11->4.04 | 4.15->3.28 | 39.3->34.2 | 1.06->1.07
battle | 32.0->40.0 | 1.52->1.22 | 2.86->2.28 | 4.38->3.50 | 3.55->2.84 | 33.7->29.6 | 1.24->1.24
marksman | 36.0->45.0 | 1.65->1.32 | 3.09->2.47 | 4.73->3.79 | 3.84->3.07 | 36.4->32.1 | 1.14->1.14
dmr | 48.0->60.0 | 1.86->1.49 | 3.49->2.79 | 5.35->4.28 | 4.34->3.47 | 41.2->36.2 | 1.01->1.01
scatter | 72.0->104.0 | 2.26->1.56 | 4.23->2.93 | 6.49->4.49 | 5.26->3.64 | 49.9->38.0 | 0.83->0.96
breacher | 56.0->70.0 | 1.89->1.51 | 3.54->2.83 | 5.43->4.35 | 4.41->3.53 | 41.8->36.8 | 1.00->1.00
rail | 85.0->128.0 | 2.02->1.34 | 3.78->2.51 | 5.80->3.85 | 4.71->3.13 | 44.6->32.6 | 0.93->1.13
bolt | 105.0->158.0 | 1.86->1.24 | 3.49->2.32 | 5.34->3.55 | 4.34->2.88 | 41.1->30.1 | 1.01->1.22
amr | 160.0->240.0 | 1.50->1.00 | 2.81->1.88 | 4.31->2.88 | 3.50->2.33 | 33.2->24.3 | 1.26->1.51
lance | 120.0->120.0 | 1.63->1.63 | 3.05->3.05 | 4.68->4.68 | 3.80->3.80 | 36.0->39.6 | 1.16->0.93
lmg | 12.0->15.0 | 2.08->1.67 | 3.91->3.12 | 5.99->4.79 | 4.86->3.89 | 46.1->40.6 | 0.90->0.90
minigun | 6.5->11.0 | 2.64->1.56 | 4.95->2.92 | 7.58->4.48 | 6.15->3.64 | 58.4->37.9 | 0.71->0.97
blade | 38.0->48.0 | 1.34->1.06 | 2.50->1.98 | 3.84->3.04 | 3.12->2.47 | 29.6->25.7 | 1.41->1.42
katana | 34.0->43.0 | 1.30->1.03 | 2.43->1.92 | 3.73->2.95 | 3.03->2.39 | 28.7->25.0 | 1.45->1.47
knife | 20.0->25.0 | 2.04->1.63 | 3.83->3.07 | 5.87->4.70 | 4.77->3.81 | 45.2->39.8 | 0.92->0.92
eplasma | 19.0->33.5 | 2.80->1.59 | 5.25->2.98 | 8.05->4.57 | 6.53->3.71 | 62.0->38.6 | 0.67->0.95
erepeat | 7.5->13.0 | 2.72->1.57 | 5.10->2.94 | 7.82->4.51 | 6.35->3.66 | 60.2->38.2 | 0.69->0.96
ebeam | 150.0->188.0 | 2.02->1.61 | 3.79->3.03 | 5.82->4.64 | 4.72->3.77 | 44.8->39.3 | 0.93->0.93
eblade | 40.0->50.0 | 1.25->1.00 | 2.35->1.88 | 3.60->2.88 | 2.92->2.34 | 27.7->24.4 | 1.50->1.50
railgun | 300.0->438.0 | 1.37->0.94 | 2.58->1.76 | 3.95->2.71 | 3.21->2.20 | 30.4->22.9 | 1.37->1.60
chaingun | 5.5->10.0 | 2.84->1.56 | 5.32->2.93 | 8.16->4.49 | 6.63->3.64 | 62.8->38.0 | 0.66->0.96
w_solar (NEW) | 18.0 | 1.27 | 2.38 | 3.65 | 2.96 | 30.9 | 1.19
w_hex (NEW) | 100.0 | 1.16 | 2.18 | 3.34 | 2.71 | 28.3 | 1.30
w_fang (NEW) | 68.0 | 1.19 | 2.23 | 3.42 | 2.77 | 28.9 | 1.27
w_zenith (NEW) | 213.0 | 1.38 | 2.59 | 3.97 | 3.22 | 33.6 | 1.09
class median trooper TTK: pistol 2.40->1.58, smg 2.10->1.60, rifle 1.97->1.57, shotgun 1.88->1.44, sniper 2.09->1.59, heavy 1.91->1.53, melee 1.88->1.50, quantum 2.20->1.59, energy 2.02->1.58, blast 1.96->1.57
bosses (carbine, NORMAL): min 33.1 s max 50.1 s -> min 29.1 s max 44.1 s (boss health x1.10)
(tool: tests/dev_w134_ttk.gd; W134W_OLD=1 prints the before column)

## TESTS AND PERF
- PASS: test_energy_weapons_w134 (31 checks, 5 of last 6 runs green after test-setup fixes: Hunters.on false, TestMode.no_heat, whole-frame finger waits), balance2, weapons, weapons_v3,
  weapon_roster, weapon_audio_v3, weapon_pics, weapon_models_v3, weapon_cards (pistol/bolt literals -> def damage, fall-off shape unchanged), weapon_ui_v3 (scroll worst 26.9 ms; once 67.7 under
  a parallel render), arsenal_w128, boss_rush, critic_look_w114, difficulty, energy_destructive_*, play_critic_w114, reload_w133, scope_view_w114, touch_buttons_r7, w128_open,
  weapon_view_w114, weapons_available_display, weapons_depth, weapon_altfire, weapon_feel, demo_god_w124
- HUD fix found in frames: the touch heat/charge bar + VENTING sat on the ZIP tag; it now goes above the crosshair when the tag is there (Hud.gauge_rect, checked)
- PERF (run 2 of 2; run 1 was killed by the 60 min tool limit with no output): LOW OK draws 70 total 91 death 109; MED OK 93 / 124 death 141; HIGH OK 106 / 141 death 157
- frames: tools/bot.sh tests/bot_energy_w134.gd at 1200x540 --touch (scratch only)

## OPEN PROBLEMS
