extends RefCounted
## w150-fire look-dev bot: a parked sedan from the play camera: whole, hit at the front left corner, hit in the right flank, then a street with wrecks, broken poles and rubble (its draw calls and
## triangles are printed: the staged perf view has no damage in it). OUT=<dir> TAG=<name>. Run like tests/bot_w150_fire_frames.gd.

var _f := 0
var _out := OS.get_environment("OUT")
var _tag := OS.get_environment("TAG")
var _car: Vehicle
var _at := Vector3.ZERO


func _shot(nm: String) -> void:
	(Engine.get_main_loop() as SceneTree).root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _tag, nm])
	print("W150 %s draws %d prims %d" % [nm, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _view(from: Vector3, to: Vector3) -> void:
	var p := Game.player as Player
	p.teleport_to(from)
	p.camera_rig.reset_view(atan2(-(to.x - from.x), -(to.z - from.z)), -0.16)
	p.camera_rig.snap()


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
	RenderingServer.render_loop_enabled = _f < 12 or [50, 80, 110, 200, 260, 300].any(func(k: int) -> bool: return _f <= k and _f > k - 4)
	for v: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(&"vehicle"):
		var vv := v as Vehicle
		if vv != null and vv != _car and _f < 190 and _at != Vector3.ZERO and vv.global_position.distance_to(_at) < 25.0:
			vv.global_position += Vector3(0.0, -60.0, 0.0)
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(13.0)
	var c2: CarV2 = _car.visual.v2 if _car != null and _car.visual != null else null
	match _f:
		15:
			_at = Game.SPAWN + Vector3(0.0, 0.1, -7.0)
			var vm := Game.vehicles as VehicleManager
			_car = vm.spawn_parked(&"sedan", _at, PI * 0.25)
			if _car == null:
				_car = vm.list.back()
				_car.activate(_at, PI * 0.25)
			_view(Game.SPAWN + Vector3(0.0, 0.3, -1.5), _at)
		50:
			_shot("0_whole")
			for k in 3:
				c2.add_dent(Vector3(-0.75, 0.55 + 0.1 * k, -2.3), Vector3(0.35, 0.0, 1.0), 0.28)
			_view(_at + Basis(Vector3.UP, PI * 0.25) * Vector3(-2.2, 0.2, -5.6), _at)
		80:
			_shot("1_corner")
			for k in 3:
				c2.add_dent(Vector3(0.95, 0.65, 0.4 * k - 0.4), Vector3(-1.0, 0.0, 0.1), 0.3)
			_view(_at + Basis(Vector3.UP, PI * 0.25) * Vector3(5.0, 0.2, -2.0), _at)
		110:
			_shot("2_flank")
			_car.explode()
			var vm := Game.vehicles as VehicleManager
			for k in 5:
				DamageLedger.add_wreck(Game.SPAWN + Vector3(-9.0 + 4.5 * k, 0.05, -13.0 - 3.0 * (k % 2)), 0.5 * k, [&"sedan", &"van", &"taxi", &"pickup", &"suv"][k])
			for k in 6:
				BlastTable.apply(&"la_rocket", Game.SPAWN + Vector3(-15.0 + 6.0 * k, 0.4, -12.0 - 3.0 * (k % 3)), p)
			_view(Game.SPAWN, Game.SPAWN + Vector3(0.0, 0.0, -14.0))
		200: _shot("3_burning_street")
		260: _shot("4_street")
		300:
			_shot("5_street_later")
			return true
	return false
