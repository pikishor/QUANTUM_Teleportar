extends SceneTree
## tools/bake_world.sh: computes every result that WorldBake stores and writes assets/world/world_bake.res. No arguments. Run it after a change to the ground (WorldBake.SOURCES).
func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var bake: GDScript = load("res://scripts/world/world_bake.gd")
	bake.recording = true
	bake.store = {}
	(load("res://scripts/world/terrain_height.gd") as GDScript).warm()
	(load("res://scripts/world/water_world.gd") as GDScript).shore_map()
	(load("res://scripts/terrain/terrain_map.gd") as GDScript).build_now()
	var r: Resource = (load("res://scripts/world/world_bake_data.gd") as GDScript).new()
	r.fingerprint = bake.fingerprint()
	r.data = bake.store
	DirAccess.make_dir_recursive_absolute("res://assets/world")
	var err := ResourceSaver.save(r, bake.PATH, ResourceSaver.FLAG_COMPRESS)
	print("WORLD BAKE ", "written" if err == OK else "FAILED %d" % err, ": ", bake.store.size(), " results, ", FileAccess.get_file_as_bytes(bake.PATH).size(), " bytes")
	quit(0 if err == OK else 1)
