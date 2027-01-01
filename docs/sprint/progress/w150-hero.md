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

## Done
## Next
