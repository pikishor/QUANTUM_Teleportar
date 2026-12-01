extends RefCounted
## w134-world look-dev bot: the world seen from the air (owner round 9: "from above it looks very hazy not clear"). The real game; the hero is HELD in the air at each view
## (as when flying), the game camera (cine) sits just behind and above him looking ahead and down like a helicopter's. Prints the frame's draws / triangles per view.
##   W134_AIR="x,z,alt,yaw_deg;..."  (yaw 0 = north -Z, 90 = west -X)    tools/bot.sh res://tests/bot_w134_air.gd OUT EVERY COUNT   (EVERY frames per view)
var _views: Array = []
var _i := 0
var _f := 0
var _hud: CanvasLayer = null


func _init() -> void:
	for s in OS.get_environment("W134_AIR").split(";", false):
		var a := s.split(",")
		_views.append([float(a[0]), float(a[1]), float(a[2]), float(a[3])])


func step(_t: float, _d: float) -> bool:
	var p := Game.player as Player
	if p == null:
		return false
	var every := int((Dev.get(&"_args") as Dictionary).get("every", "40")) if Dev.get(&"_args") is Dictionary else 40
	if _f == 2:
		Game.state = &"play"
		p.max_hp = 1.0e6
		p.hp = p.max_hp
		if Game.enemies != null:
			(Game.enemies as EnemyManager).clear()
		if Encounters.current != null:
			Encounters.current.enabled = false
		var city := Game.world as City
		if city != null and city.day_night != null:
			city.day_night.frozen = true
			city.day_night.set_hour(float(OS.get_environment("W134_HOUR")) if OS.get_environment("W134_HOUR") != "" else 12.0)
		for n in Game.world.get_tree().root.find_children("*", "Weather", true, false):
			(n as Weather).set_state(&"clear", true)
		_hud = Game.get_tree().root.find_child("Hud", true, false) as CanvasLayer
	if _hud != null:
		_hud.visible = false
	if _f >= 3 and _i < _views.size():
		var k := (_f - 3) % maxi(every, 1)
		var v: Array = _views[_i]
		var x: float = v[0]
		var z: float = v[1]
		var g := maxf(TerrainHeight.height_at(x, z), 0.0)
		var at := Vector3(x, g + float(v[2]), z)
		var yaw := deg_to_rad(float(v[3]))
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		p.global_position = at
		p.velocity = Vector3.ZERO
		if k == 0:
			var city := Game.world as City
			if city != null and city.terrain != null:
				city.terrain.settle(at)
			if city != null and city.vegetation != null:
				city.vegetation.settle(at)
		var cam := at - fwd * 14.0 + Vector3(0.0, 5.0, 0.0)
		var tgt := at + fwd * float(v[2]) * 2.4
		tgt.y = maxf(TerrainHeight.height_at(tgt.x, tgt.z), 0.0)
		p.camera_rig.cine_set(Transform3D(Basis.IDENTITY, cam).looking_at(tgt, Vector3.UP), 70.0)
		if k == every - 1:
			var s := PerfProbe.snapshot(Game.get_viewport())
			var env := Game.get_viewport().world_3d.environment
			if VegetationWorld.instance != null:
				print("W134AIR veg ", VegetationWorld.instance.slot_counts(), " eye_alt ", VegetationWorld.instance.eye_alt, " stats ", VegetationWorld.instance.stats())
			print("W134AIR view %d at %s alt %.0f: draws %d total %d prims %d fog %.5f" % [_i, at, v[2], int(s["draws"]), int(s["total_draws"]), int(s["total_prims"]), env.fog_density if env != null else -1.0])
	_f += 1
	if _f >= 3 and (_f - 3) % maxi(every, 1) == 0 and _f > 3:
		_i += 1
	return _i >= _views.size()
