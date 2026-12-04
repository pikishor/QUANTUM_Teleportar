extends RefCounted
## w137-world (audit docs/sprint/audit_w137/world.md, findings 9, 10, 13): lost in the land, lightning under a roof, the saved hour.
## The real main scene at the phone's 844x390, the phone HUD; the walk into the tower is the left thumb on the stick (tests/w137_world_lib.gd), start points by teleport.
##   10  on the street floor of a walk-in tower in a storm: a lightning strike does not flash the screen, the room's air is not the storm's haze; out on the street the
##       flash is there again                                                                              [old: the whole floor flashed white, hazy rooms]
##   9   a hero 70 m under the terrain 1.5 km out in the hills is put back on the ground WHERE HE IS (he was sent to a city street, up to 3 km away); a body nobody
##       drives (dead, the title) that drops onto a terrain chunk without its collider yet stays on the surface (only the walk had the guard)
##   13  the time of day is saved and loaded with the progress (every launch began at 21:00)
## W137W_OLD=1 = the wave 136 code (this check fails).   Run: tools/test.sh tests/test_world_w137_c.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w137_world_lib.gd")

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	L.listen()
	print("world: ", "NEW (w137-world)" if WorldW137.on else "OLD (W137W_OLD=1)")
	await _roof()
	await _lost()
	_hour()
	await L.finish()


## One lightning strike and the picture it makes, as a factor of the base exposure. Read in the strike's own frame (Weather writes the exposure from its flash level
## in `_apply_env`): the flash lasts a quarter of a second, and one long frame of a loaded machine is longer than that, so a read a frame later could miss it.
func _strike(w: Weather, env: Environment) -> float:
	w.strike()
	w._apply_env()
	return env.tonemap_exposure / float(env.get_meta(&"base_exposure", 1.0))


func _roof() -> void:
	var atm := Game.atmosphere as Atmosphere
	var w := atm.weather
	var env: Environment = L.host.get_viewport().world_3d.environment
	var tf := TowerFloors.instance
	if tf.towers.is_empty():
		tf._collect()
	var tw := {}
	for t in tf.towers:
		if not t.has("h") and (tw.is_empty() or TowerFloors.door_pos(t).distance_to(Game.SPAWN) < TowerFloors.door_pos(tw).distance_to(Game.SPAWN)):
			tw = t
	Weather.cycle_enabled = false
	UiSettings.s_reduce_flash = false
	var front := TowerFloors.door_pos(tw, 3.0)
	var deep := TowerFloors.at(tw, TowerFloors.door_u(tw), TowerFloors.inner_v(tw) - 7.0)
	await L.tp(front, Lib.yaw_to(front, deep))
	w.set_state(&"clear", true)
	await L.secs(0.5)
	var fog_clear := env.fog_density
	w.set_state(&"storm", true)
	await L.secs(0.5)
	var fog_storm := env.fog_density
	var ex := _strike(w, env)
	TestLib.check(ex > 1.3 and fog_storm > fog_clear * 1.5, "on the street a storm is hazy (x %.1f) and a strike flashes (exposure x %.2f)" % [fog_storm / fog_clear, ex])
	await L.secs(1.0)
	var r := await L.step(deep, 9.0)
	await L.secs(1.0)
	var cam := L.host.get_viewport().get_camera_3d()
	TestLib.check(r["reached"] and TowerFloors.inside(L.p.global_position) and TowerFloors.inside(cam.global_position), "the stick walks him 7 m into the tower, the lens under its ceiling too")
	ex = _strike(w, env)
	TestLib.check(absf(ex - 1.0) < 0.01 and Weather.flash <= 0.0, "a lightning strike does not flash the tower floor (exposure x %.2f) [old: x 1.7]" % ex)
	await L.f(2)
	TestLib.check(env.fog_density < fog_clear * 1.1, "the room's air is clear, not the storm's haze (x %.2f of the clear state) [old: x 2]" % (env.fog_density / fog_clear))
	r = await L.step(front, 9.0)
	await L.face(deep)                                 # the lens behind him is out on the street now (walking out, it was still in the doorway)
	await L.secs(1.0)
	cam = L.host.get_viewport().get_camera_3d()
	TestLib.check(not TowerFloors.inside(cam.global_position), "out on the sidewalk, the lens too")
	ex = _strike(w, env)
	TestLib.check(r["reached"] and ex > 1.3 and env.fog_density > fog_clear * 1.5, "back on the street the storm is there again (exposure x %.2f, haze x %.1f)" % [ex, env.fog_density / fog_clear])
	Weather.cycle_enabled = true
	w.set_state(&"clear", true)
	Weather.flash = 0.0


func _lost() -> void:
	var p := L.p
	# 1.5 km out in the hills, 70 m under the terrain
	var x := CityLayout.WALK + 1500.0
	var z := 300.0
	var g := TerrainHeight.height_at(x, z)
	L.said.clear()
	p.global_position = Vector3(x, g - 70.0, z)
	p.velocity = Vector3.ZERO
	var moved := p.rescue_if_lost()
	var gp := p.global_position
	var gg := TerrainHeight.height_at(gp.x, gp.z)
	TestLib.check(moved and Lib.flat(gp, Vector3(x, 0.0, z)) < 20.0 and gp.y > gg - 0.5 and gp.y < gg + 3.0, "70 m under the hills 1.5 km out: back on the ground where he is (%.0f m off, %.1f m over it) [old: a city street %.0f m away]" % [Lib.flat(gp, Vector3(x, 0.0, z)), gp.y - gg, x - CityLayout.HALF])
	# a body nobody drives over a terrain chunk whose collider is not built yet
	var tw := (Game.world as City).terrain
	var spot := Vector3.INF
	for k in 40:
		var sx := -CityLayout.WALK - 900.0 - 37.0 * k
		var sz := -1700.0 - 53.0 * k
		if not tw.is_ground_ready(sx, sz) and WaterWorld.surface_y(sx, sz) == WaterWorld.NO_WATER and TerrainHeight.slope_at(sx, sz) < 0.3:
			spot = Vector3(sx, TerrainHeight.height_at(sx, sz), sz)
			break
	TestLib.check(spot.is_finite(), "a dry spot whose terrain collider is not built yet")
	if not spot.is_finite():
		return
	p.set_physics_process(false)
	p.global_position = spot + Vector3(0.0, 0.6, 0.0)
	p.velocity = Vector3(0.0, -6.0, 0.0)
	for i in 90:
		p._settle_tick(1.0 / 60.0)
	gp = p.global_position
	gg = TerrainHeight.height_at(gp.x, gp.z)
	TestLib.check(not tw.is_ground_ready(gp.x, gp.z) and gp.y > gg - 0.3, "a body nobody drives stays on the ground there (%.1f m under it after 1.5 s) [old: through it]" % maxf(gg - gp.y, 0.0))
	p.set_physics_process(true)
	await L.tp(Vector3(12.0, 0.5, 40.0), 0.0)


func _hour() -> void:
	var dn := (Game.world as City).day_night
	var pr := Game.progress as Progress
	dn.set_hour(10.0)
	TestLib.check(pr.save_file(), "the progress is saved at 10:00")
	dn.set_hour(3.0)
	TestLib.check(pr.load_file() and absf(dn.hour - 10.0) < 0.1, "loaded again it is 10:00 (%s) [old: the hour is not in the save]" % DayNight.clock_text(dn.hour))
	# a fresh launch: the save is read before the city exists
	var keep := DayNight.current
	DayNight.current = null
	DayNight.pending_hour = -1.0
	pr.load_file()
	TestLib.check(absf(DayNight.hour_now() - 10.0) < 0.1, "read before the city exists, the hour waits for it (%s) [old: 21:00]" % DayNight.clock_text(DayNight.hour_now()))
	DayNight.current = keep
	DayNight.pending_hour = -1.0
	dn.set_hour(DayNight.START_HOUR)
