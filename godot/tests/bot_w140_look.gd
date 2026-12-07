extends RefCounted
## w140-visuals look-dev bot: the cars and the chase lens in the real game at phone size. Saves W140_OUT/<tag>_<view>.png, one per view:
##   car_noon   a sedan seated at noon, chase lens (the paint by day)
##   car_dusk   the same at 18.6 h
##   car_night  the same at 21.5 h
##   car_wall   noon, a low slab (a median wall, not a facade) right behind the sedan: the chase lens over it (W140V_OLD=1: against it)
##   ground_forest / ground_plains / ground_desert   on foot outside the city at 10.5 h, the chase lens over the near terrain (the LOW relief: W140V_OLD=1 = flat)
##   BOT_RES=844x390 QUALITY=0 W140_OUT=/dir W140_TAG=after tools/bot.sh res://tests/bot_w140_look.gd /tmp/x 100000 1
const VIEWS := ["car_noon", "car_dusk", "car_night", "car_wall", "ground_forest", "ground_plains", "ground_desert"]
const HOURS := [12.0, 18.6, 21.5, 12.0, 10.5, 10.5, 10.5]
const WAIT := 75

var _i := -1
var _f := 0
var _car: Vehicle
var _wall: StaticBody3D
var _out := OS.get_environment("W140_OUT")
var _tag := OS.get_environment("W140_TAG")


func step(_t: float, _d: float) -> bool:
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	if p == null or vm == null or Game.world == null:
		return false
	_f += 1
	if _i < 0:
		if _f < 20:
			return false
		Game.state = &"play"
		TestMode.god = true
		for n in Game.world.get_tree().root.find_children("*", "AutoQuality", true, false):
			(n as AutoQuality).enabled = false
		if Game.enemies != null:
			(Game.enemies as EnemyManager).clear()
		if Encounters.current != null:
			Encounters.current.enabled = false
		for n in Game.world.get_tree().root.find_children("*", "Weather", true, false):
			(n as Weather).set_state(&"clear", true)
		DirAccess.make_dir_recursive_absolute(_out)
		var spot := Vector3(12.0, 0.5, 40.0)
		p.teleport_to(spot + Vector3(4.0, 0.0, 0.0))
		for v in vm.list.duplicate():
			if v != vm.starter:
				vm._release(v)
		_car = vm.spawn_parked(&"sedan", spot, 0.6)
		vm.enter(_car)
		_i = 0
		_f = 0
		_begin()
		return false
	var hud := Game.world.get_tree().root.find_child("Hud", true, false) as CanvasLayer
	if hud != null:
		hud.visible = false
	if _f < (WAIT * 3 if String(VIEWS[_i]).begins_with("ground") else WAIT):
		return false
	var img := p.get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [_out, _tag, VIEWS[_i]])
	print("W140SHOT ", VIEWS[_i])
	_i += 1
	_f = 0
	if _i >= VIEWS.size():
		return true
	_begin()
	return false


func _begin() -> void:
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(HOURS[_i])
	if String(VIEWS[_i]).begins_with("ground"):
		var vm := Game.vehicles as VehicleManager
		vm.exit_vehicle()
		if _wall != null:
			_wall.queue_free()
			_wall = null
		var want := StringName(String(VIEWS[_i]).substr(7))
		for r in range(1500, 4300, 200):
			var found := false
			for a in 36:
				var x := cos(TAU * a / 36.0) * r
				var z := sin(TAU * a / 36.0) * r
				var hh := TerrainHeight.height_at(x, z)
				if ArtDirection.biome_at(Vector3(x, hh, z)) == want and absf(TerrainHeight.height_at(x + 4.0, z) - hh) < 1.2 and absf(TerrainHeight.height_at(x, z + 4.0) - hh) < 1.2:
					(Game.player as Player).teleport_to(Vector3(x, hh + 1.0, z))
					print("W140GROUND ", want, " ", Vector3(x, hh, z))
					found = true
					break
			if found:
				break
	if VIEWS[_i] == "car_wall" and _car != null:
		var rig := (Game.player as Player).camera_rig
		var cam := rig.camera.global_position
		var tgt := _car.global_position + Vector3(0.0, 0.85, 0.0)
		var flat := Vector2(cam.x - tgt.x, cam.z - tgt.z)
		var at := Vector3(tgt.x + flat.x * 0.7, 0.0, tgt.z + flat.y * 0.7)
		var top := lerpf(tgt.y, cam.y, 0.7) + 0.3
		_wall = StaticBody3D.new()
		_wall.collision_layer = Game.L_WORLD
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(9.0, top, 0.5)
		cs.shape = bs
		_wall.add_child(cs)
		var mi := MeshInstance3D.new()                       # a plain grey slab: what the score saw
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		_wall.add_child(mi)
		Game.world.add_child(_wall)
		_wall.global_transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.y)), Vector3(at.x, top * 0.5, at.z))
