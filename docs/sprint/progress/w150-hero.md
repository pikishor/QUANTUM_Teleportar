# w150-hero log (branch w150-hero)

## Haptics API for the other parts (in now)
`Haptics` (godot/scripts/common/haptics.gd) is static; call it by event name from anywhere:
- `Haptics.play(&"door")`, `Haptics.play(&"land", 0.4)` (second argument 0..1.5 = strength). Unknown names do nothing and return false.
- `Haptics.blast(pos, radius)` for an explosion: size by radius, weaker with distance, silent when far. `WeaponAudio.explosion` already calls it: do not call it twice.
- `Haptics.hum(&"train_rails", 0..1)` every frame while something runs (separate pulses, thins out after 3 s). Hums: car_engine, bike_engine, boat_engine, heli_rotor, plane_engine, tank_tracks, train_rails, skid, nitro, wind.
- Events (the table `Haptics.EVENTS` is the list): shot_* by class, hit, hit_crit, kill, heavy_kill, melee, melee_hit, hurt, heavy_hurt, low_health, die, blast_small/medium/large/huge, explosion, teleport, jump,
  double_jump, super_jump, land, land_hard, swing_catch, swing_release, zip, wall_run, climb, fly_start, fly_boost, slam_dive, slam, ability, gear, vehicle_hurt, crash, heavy_crash, tank_gun, engine_start, door,
  ui, ui_confirm, denied, reward, level_up, reveal, wheel_open, wheel_tick.
- Priority: a strong event cuts a weak one off, never the other way round. OFF silences all. New events: add one row to `EVENTS`.
- `Sfx.play` of door_open / door_close / garage_door / car_door / ui_deny / ui_confirm / reward sounds is felt by itself (`Sfx.FELT`). The train ride rumbles by itself when `RailWorld.riding(hero)`.

## Done (code in, see tests)
1. TELEPORT button (tap / hold), SLAM and FLY in the air, ZIP / BLAST / RELOAD only when usable, one POWERS wheel (two rings, slow time), chained and buffered moves, BUTTONS: ALL = wave 149 set. `test_w150_moves`, `test_w150_touch_audit`.
2. HERO POWERS screen (title, pause), TRY IT, first lesson, Spanish and Hindi. `test_w150_powers`.
3. Haptics module, OFF / LIGHT / NORMAL / STRONG, TEST. `test_w150_haptics`.
4. Full-length score, 19 CC0 tracks, limit 100 MB. `test_w150_score`.
5. Parasol, passer-by, tank view, markers, chairs and people, pouncer. `test_w150_near`.
6. Found by the older tests and fixed: the layout editor moves the SIMPLE buttons; a lost finger lift no longer locks the TEST and DEMO menus; TEST VIBRATION answers a finger; a quick blink hurts nobody when no enemy is near.
Frames: `docs/sprint/w150_hero/before_after.jpg`, `wheel_and_powers.jpg`.
## Measured on the final code
Staged view: LOW 97 draws (limit 100) 135,364 tris, MED 123 (140) 228,243, HIGH 142 (160) 333,154: all OK. Airfield views LOW and MED all in budget, HIGH in parts.
`test_w150_near` with W150C_OLD=1 fails 7 of 13 (N1 to N5); `test_w150_moves` with W150H_OLD=1 failed 15 of 27.
`test_w146_first_hour` is unsteady with and without this branch (main: 2 of 3 runs fail; here: 2 of 4): the job its fingers draw can eat the 140 s.
## Open
Nobody has listened to the music; no run on a real phone; TRY IT uses the DEMO, so a running game is saved and left first.

## Checker (wave 150)
- Reran the six new tests on 29d99162: all PASS, no script errors. Fail-first: `test_w150_moves` with W150H_OLD=1 fails 15 of 27, `test_w150_near` with W150C_OLD=1 fails 7 of 13. The haptics, score, powers and touch-audit tests have no old-code switch (their systems are new).
- Frames of HUD, wheel, HERO POWERS, TRY IT, street and tank looked at; the tank boarded again from rest is whole in the picture. Nothing changed in the code.
- No deleted files.
- Weak, left as is: the TRY IT card at the bottom covers the hero's legs; the wheel covers most of the screen; music and vibration not heard or felt by anyone; no phone run. Perf staged rerun: LOW 97/100, 135,364 tris; HIGH 142/160, 333,154 tris, both OK. MED, airfield and older tests not rerun here.
