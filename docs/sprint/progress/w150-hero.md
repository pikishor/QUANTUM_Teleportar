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
## Next
Last reruns of older tests (list in the hand-back); air views of MED and HIGH in parts.
## Open
Nobody has listened to the music; no run on a real phone; TRY IT uses the DEMO, so a running game is saved and left first.
