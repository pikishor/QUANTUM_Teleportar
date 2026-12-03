# w137-combat progress log

GOAL: fix every finding of docs/sprint/audit_w137/combat.md (18 rows + note 3b), each with a check that fails on the wave 136 code.

TESTS (new, all PASS on the new code; run on the old scripts they FAIL: A 18 of 26, B 9 of 15, C 7 of 19 checks, every row has at least one failing check):
- godot/tests/test_combat_w137.gd (A, weapon logic: rows 1, 2, 4, 6, 7, 8, 14, 15, 16, 18)
- godot/tests/test_combat_w137_b.gd (B, the phone, real fingers: rows 3, 9, 10, 12, 17)
- godot/tests/test_combat_w137_c.gd (C, aliens, roster foes, death: rows 5, 11, 13)

FINDINGS
1. crash, STICKY NOVA on a wall / the ground never explodes, errors every frame, keeps its live slot: FIXED (test_combat_w137 "row 1").
   throwables.gd: the host damage and BlastCredit run only for a live host; the blast and `return true` always run. a new run / respawn (Throwables._on_run) also clears what is live.
2. broken, BLINK leaves the weapon ray world-only with no exclude: FIXED (test_combat_w137 "row 2"). _blink_to_aim restores mask world + vehicle and the hero exclude.
3. broken, no AIM / scope on the street on a phone: FIXED (test_combat_w137_b "row 3", real finger). New edge chip SCOPE (action aim) on the left row, shown on foot on the street
   only while the weapon in hand is scoped (zoom <= ScopeView.SCOPED_FOV: snipers, ZENITH, PULSE LANCE, railgun). The carbine set is unchanged (5 circles, auto-aim).
3b. note, chip visibility per mode only: FIXED with rows 3 and 17 (SCOPE follows the weapon def; RELOAD shows in flight).
4. broken, MELEE button / burn / zap-dissolve / well / crit singularity / whip give no kill credit: FIXED (test_combat_w137 "row 4": MELEE button, burn tick, whip).
   BlastCredit.dealt after each damage call (melee.gd, _tick_burn, _well, _singularity, _whip_pull, WeaponMech status ticks; ticks with marker = false).
5. poor, damage numbers show the weapon damage, not the hp taken: FIXED (test_combat_w137_c "row 5": plate brute front plate, number 1 for 1.4 hp lost, steel-blue soak colour).
   _hit_target and _melee_hit read hp before / after; a hit soaked by more than half shows in SOAK_COLOR.
6. poor, EMBERFANG lunge / blade LUNGE teleport through cars and off roof edges: FIXED (test_combat_w137 "row 6": car 4 m ahead, roof edge 2 m ahead).
   New PlayerWeapon.dash_reach: a body-sized sphere swept at 0.75 and 1.3 m (world + vehicle layers) and a ground probe (at most 1.5 m drop) under the end point; used by both lunges.
7. poor, blade swings have no height limit: FIXED (test_combat_w137 "row 7": a man 10 m up is not cut, the man in front still is).
8. poor, MELEE button through walls, ignores shields, hit sound on a miss, energy on a whiff: FIXED (test_combat_w137 "row 8": wall, frontal shield, whiff energy).
   Line of sight (PlayerWeapon.melee_reach_clear), light blows stopped by a frontal shield (heavy / finisher break it), the hit sound and the energy only when a blow lands, a whoosh on a miss.
9. poor, quick tap of a charge weapon does nothing: FIXED (test_combat_w137_b "row 9", real finger on FIRE). Fizzle (dry click + muzzle puff) and the toast HOLD FIRE TO CHARGE (first 4 times).
10. poor, THROW and GADGET fail silently: FIXED (test_combat_w137_b "row 10"). New CombatCue (scripts/combat/combat_cue.gd): deny sound + reason toast (NO <GRENADE> +1 IN n s,
    TOO MANY OUT, <GADGET> n s, NO ENERGY, NO ANCHOR IN SIGHT). THROW shows its count (THROW 2), GADGET shows its seconds and a cooldown sweep.
11. poor, every open-world death respawns at one city point: FIXED (test_combat_w137_c "row 11": death at (800, 800) and in the forest come back within 200 m; near the spawn still the spawn;
    a ride can be called right after). Player._on_respawn: a real death more than 200 m from the spawn comes back on the nearest street (city) or the nearest dry ground (outside);
    interiors and a held campaign step keep their own rule. The vehicle wipe on respawn is unchanged (the hover-bike / garage call works at once).
12. poor, auto-fire with charge weapons and blades: FIXED (test_combat_w137_b "row 12": no shot when the target slides off mid-charge, the full charge lands on him when held).
    AimAssist.wants_auto_fire by kind: charge = hold to full and let go on target, drop the charge when the target leaves; melee = only inside reach (or the lunge dash).
13. poor, DECOY / PHASE SHROUD do nothing to aliens and roster foes, FLASH only freezes: FIXED (test_combat_w137_c "row 13": decoy draws a hive grunt, flash and shroud make
    a grunt / a mercenary lose the hero). AlienCreature.hear(pos, amount), lose_target(sec): hero_pos() is the decoy / INF for a moment; no blow lands on the hero meanwhile; bosses are not fooled.
14. poor, gravity pulls and the whip move enemies through walls: FIXED (test_combat_w137 "row 14": whip behind a wall, throwable singularity pull against a wall).
    One helper PlayerWeapon.slide_enemy (flat move, a chest-high world ray stops it 0.5 m short of a wall) for the well, impact pull, crit singularity, whip, throwable singularity,
    WeaponMech._pull. The whip also needs a line of sight and |dy| <= 2.2 m.
15. polish, overheat erased by a weapon swap: FIXED (test_combat_w137 "row 15"). Heat kept per weapon id while holstered, vented / cooled by the time spent holstered.
16. polish, range falloff replaced the wall penalty: FIXED (test_combat_w137 "row 16"). k = wall_k * falloff.
17. polish, RELOAD chip hidden in snake flight: FIXED (test_combat_w137_b "row 17", real fingers: FLY, then RELOAD in flight reloads; no overlap in the flight set).
18. polish, RELOAD / ALT dropped during the swap and after a shot: FIXED (test_combat_w137 "row 18"). 0.4 s input buffer for both; a buffered press that cannot run plays the deny cue.

RELATED TESTS RUN (new code): see the end of this file.
PERF: no mesh, draw call or node added in the world (the SCOPE chip is one more 2D chip, shown only with a scoped weapon). Extra rays only while a pull / dash / melee blow runs.

RELATED TESTS (new code, each under flock + timeout): PASS test_combat_w137, test_combat_w137_b, test_combat_w137_c, test_melee_gadgets, test_weapon_altfire,
test_energy_weapons_w134, test_critic_w134_b, test_energy_destructive_weapons, test_aim_assist, test_controls_w118, test_touch_buttons_r7, test_player, test_weapons,
test_weapons_depth, test_enemy_roster2, test_alien_world, test_play_critic_w113, test_shooting_accuracy, test_weapon_roster, test_hud_camera_final, test_director_fixes_b,
test_director_round2_a, test_radio_ui, test_weapons_v3, test_shotgun_ttk_w135.
test_integration: times out (EXIT 3, 120 s cap) in its building section before any combat / respawn step, with no script error; not attributed to this change (its death near
the spawn still respawns at the spawn under the 200 m rule).

CHECKER PASS (wave 137)
- Re-ran A / B / C on the new code (PASS) and on the wave 136 scripts (`git checkout HEAD~1 -- godot/scripts`): A fails 18 of 26, B 9 of 15, C 7 of 19; every row 1..18 has a failing check.
- REGRESSION FOUND AND FIXED (row 13): hero_pos() is not finite while a foe is blinded, and every mechanic read it raw. A foe blinded in the middle of an attack (FLASH, PHASE SHROUD)
  turned its own position, heading, aim and shots into NaN: 14 of the species (mercenaries, strider, crawler, beam sniper, shade / veil stalker, turrets, medic, drones) vanished
  from the world. Fix: AlienCreature._target_pos() (the last place it knew the hero while blinded, never INF) is what the mechanics of alien_creature.gd, roster_foe.gd and
  roster_human.gd steer / aim / leap at; hero_pos() and flat_dist() stay "lost" (INF), so no new attack starts and nothing lands on the hero.
  Check: godot/tests/test_combat_w137_d.gd (every alien and roster species fights, is blinded at shifting moments; all bodies, aims and projectiles stay finite). It FAILS on the
  builder's commit f71e28c5 (14 species NaN) and passes now.
- Row 6, added check (test_combat_w137 "row 6: the EMBERFANG lunge at a man behind a car"): the tap lunge had no check of its own.
- Row 12, added check (test_combat_w137 "row 12: auto-fire with a blade"): the melee half of the row had no check.
- test_integration: see the checker's verdict at the end of this file.
- test_integration (checker): it times out the same way (EXIT 3, 120 s) on the wave 136 scripts on this shared machine, so the timeout is NOT caused by this change. It was not
  seen passing here on either code; run it again on a quiet machine.
- Related tests re-run after the checker's fix, all PASS: test_combat_w137 (28 checks), _b, _c, _d, test_enemy_roster2, test_alien_world, test_melee_gadgets, test_touch_buttons_r7,
  test_controls_w118, test_aim_assist.
