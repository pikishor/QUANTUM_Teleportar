extends RefCounted
## w136-leftovers look bot: the sea leviathan at its deep-water lair (AlienSites lair_deep), seen from a camera 4 m above the sea, while it swims, marks its ring, erupts and
## surfaces. One frame every FL_EVERY s to FL_OUT/lev_<n>_<state>.png. Run: FL_OUT=dir BOT_RES=1200x540 QUALITY=1 tools/bot.sh res://tests/bot_leviathan_w136.gd dir/seq 100000 1

var _t := 0.0
var _next := 3.0
var _n := 0
var _p: Player
var _b: Node3D
var _cam: Camera3D
var _sea := Vector3.ZERO
var _out := OS.get_environment("FL_OUT")
var _every := float(OS.get_environment("FL_EVERY")) if OS.get_environment("FL_EVERY") != "" else 1.5


func step(_t_unused: float, delta: float) -> bool:
	_t += delta
	if _p == null:
		if _t < 2.0:
			return false
		_p = Game.player as Player
		TestMode.god = true
		(Game.enemies as EnemyManager).clear()
		if Encounters.current != null:
			Encounters.current.enabled = false
		var city := Game.world as City
		if city != null and city.day_night != null:
			city.day_night.frozen = true
			city.day_night.set_hour(12.0)
		for cl in _p.get_tree().root.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
		var ds := AlienSites.by_id(&"lair_deep")
		_sea = Vector3(ds["pos"].x, TerrainHeight.SEA_LEVEL, ds["pos"].z)
		_p.teleport_to(_sea + Vector3(0.0, 0.3, 0.0))
		var w := AlienWorld.instance
		w.force_active = true
		w.ambient_enabled = false
		w.clear_all()
		var b := w.roster.spawn_boss(&"sea_leviathan", _sea + Vector3(0.0, 0.0, -40.0))
		if b == null:
			b = w.spawn_one(&"sea_leviathan", _sea + Vector3(0.0, 0.0, -40.0), &"", false) as RosterBoss
		b.lair = _sea + Vector3(0.0, 0.0, -40.0)
		b.aggro = true
		_b = b
		_cam = _p.camera_rig.camera
		_p.camera_rig.set_process(false)
		_p.camera_rig.set_physics_process(false)
		_cam.fov = 60.0
		DirAccess.make_dir_recursive_absolute(_out)
		print("BOTLEV sea ", _sea, " boss ", b != null)
		return false
	_p.global_position = Vector3(_sea.x, TerrainHeight.SEA_LEVEL + 0.3, _sea.z)
	if _b != null and is_instance_valid(_b):
		var at := _b.global_position
		var from := _sea + (Vector3(_sea.x, 0.0, _sea.z) - Vector3(at.x, 0.0, at.z)).normalized() * 6.0 + Vector3(0.0, 4.0, 0.0)
		if Vector2(at.x - _sea.x, at.z - _sea.z).length() < 4.0:
			from = _sea + Vector3(14.0, 5.0, 14.0)
		_cam.global_position = from
		_cam.look_at(Vector3(at.x, TerrainHeight.SEA_LEVEL + 1.5, at.z))
	if _t >= _next:
		_next += _every
		var st := String(_b.get(&"state")) if _b != null and is_instance_valid(_b) else "gone"
		var img := _p.get_viewport().get_texture().get_image()
		img.save_png("%s/lev_%02d_%s.png" % [_out, _n, st])
		print("BOTLEV ", _n, " ", st, " at ", _b.global_position if _b != null else Vector3.ZERO)
		_n += 1
	return _t > 50.0
