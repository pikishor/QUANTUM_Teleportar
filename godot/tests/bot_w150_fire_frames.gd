extends RefCounted
## w150-fire look-dev bot: the normal play camera at a facade: clean street, a fire growing, a rocket on the wall, the damage left behind, "later" (the fresh marks' time is up), a wrecked car.
## By day and by night. OUT=<dir> TAG=<name> (W150F_OLD=1 gives the "before" frames).
##   ENGINE_ARGS="--fixed-fps 10" BOT_RES=844x390 QUALITY=2 BOT_USER_ARGS="--touch" tools/bot.sh res://tests/bot_w150_fire_frames.gd /tmp/x 100000 1

var _f := 0
var _base := Vector3.ZERO
var _wall := Vector3.ZERO
var _n := Vector3.BACK
var _out := OS.get_environment("OUT")
var _tag := OS.get_environment("TAG")
var _hour := 23.0 if OS.get_environment("NIGHT") == "1" else 12.0
var _round := 1 if OS.get_environment("NIGHT") == "1" else 0
var _car: Vehicle


func _shot(nm: String) -> void:
	var img := (Engine.get_main_loop() as SceneTree).root.get_texture().get_image()
	img.save_png("%s/%s_%s_%s.png" % [_out, _tag, "day" if _round == 0 else "night", nm])


func _find_wall() -> bool:
	var space := (Engine.get_main_loop() as SceneTree).root.world_3d.direct_space_state
	var from := Game.player.global_position + Vector3(0.0, 1.4, 0.0)
	var best := 1.0e9
	for k in 64:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 64.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 60.0, Game.L_WORLD)
		var h := space.intersect_ray(q)
		if h.is_empty() or absf((h["normal"] as Vector3).y) > 0.2 or (h["collider"] as Node).has_meta(&"bk_index"):
			continue
		var n: Vector3 = h["normal"]
		var at: Vector3 = h["position"]
		var d := from.distance_to(at)
		if d > 7.0 and d < best and FX.marks.wall_fits(Vector3(at.x, 3.0, at.z), n, 5.0, 4.0):
			best = d
			_wall = Vector3(at.x, 0.0, at.z)
			_n = n
	return best < 1.0e9


func _aim(dist: float, side: float) -> void:
	var p := Game.player as Player
	var t := Vector3.UP.cross(_n).normalized()
	p.teleport_to(_wall + _n * dist + t * side + Vector3(0.0, 0.3, 0.0))
	var look := (-_n - t * side / dist).normalized()
	p.camera_rig.yaw = atan2(-look.x, -look.z)
	p.camera_rig.pitch = -0.07


func step(_t: float, _dt: float) -> bool:
	if Game.player == null or Game.enemies == null or Game.world == null:
		return false
	var p := Game.player as Player
	Game.state = &"play"
	p.hp = p.max_hp
	p.invuln = 100.0
	Game.heat = 0.0
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	_f += 1
	# draw only the frames that are saved (and the few before): software rendering
	RenderingServer.render_loop_enabled = _f < 20 or [60, 68, 85, 88, 110, 111, 113, 119, 260, 300, 345, 390, 540].any(func(k: int) -> bool: return _f <= k and _f > k - 4)
	# the street is cleared of traffic for the picture (the subject is the wall)
	for v: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(&"vehicle"):
		var vv := v as Vehicle
		if vv != null and vv != _car and _wall != Vector3.ZERO and vv.global_position.distance_to(_wall) < 30.0:
			vv.global_position += Vector3(0.0, -60.0, 0.0)
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(_hour)
	var t := Vector3.UP.cross(_n).normalized()
	match _f:
		20:
			if not _find_wall():
				print("W150 no wall")
				return true
			print("W150 wall ", _wall, " n ", _n)
			_aim(13.0, 2.0)
		60:
			_shot("0_clean")
			BlastOps.shared(Engine.get_main_loop() as SceneTree).fire_field(_wall + _n * 4.5 - t * 2.0, 2.6, 14.0, 5.0, null)
		68: _shot("1_fire_start")
		85: _shot("2_fire")
		88: _shot("3_fire_b")
		110:
			_shot("4_fire_later")
			BlastTable.apply(&"la_rocket", _wall + _n * 0.4 + t * 2.5 + Vector3(0.0, 2.2, 0.0), p)
			BlastTable.apply(&"la_rocket", _wall + _n * 0.8 - t * 1.0 + Vector3(0.0, 3.0, 0.0), p)
		111: _shot("5_boom_a")
		113: _shot("6_boom_b")
		119: _shot("7_boom_c")
		135:
			BlastTable.apply(&"la_rocket", _wall + _n * 0.4 + t * 2.5 + Vector3(0.0, 2.2, 0.0), p)
			BlastTable.apply(&"la_rocket", _wall + _n * 3.0 + t * 0.5, p)
		230:
			_aim(10.0, 0.5)
		260:
			_shot("8_damage")
			FX.marks._clock += 400.0                 # "later": the time of every fresh mark is up
			p.decals.clear()
			BlastOps.shared(Engine.get_main_loop() as SceneTree).reset()
		300: _shot("9_damage_later")
		302:
			(Game.vehicles as VehicleManager).respawn_time = 10.0
			_car = (Game.vehicles as VehicleManager).spawn_parked(&"sedan", _wall + _n * 6.0 - t * 2.0, atan2(t.x, t.z))
			if _car == null:                                  # the tier's car cap is full: move one of the street's cars there
				_car = (Game.vehicles as VehicleManager).list.back()
				_car.activate(_wall + _n * 6.0 - t * 2.0, atan2(t.x, t.z))
		330:
			print("W150 car ", _car, " ", _car.global_position if _car != null else Vector3.ZERO, " active ", _car.active if _car != null else false)
			if _car != null:
				_car.explode()
		345: _shot("10_car_boom")
		390: _shot("11_car_burn")
		500:
			_aim(9.0, -1.0)
			print("W150 wrecks ", DamageLedger.wrecks.size(), " husks ", DamageKeeper.current.husks.size(), " marks ", DamageLedger.total)
		540:
			_shot("12_husk")
			return true
	return false
