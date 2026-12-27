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
	# w149-speed: the far ring of the land (scripts/terrain/terrain_far_bake.gd): the heights and shade weights of every far tile outside the city plateau
	bake.recording = false
	var far: GDScript = load("res://scripts/terrain/terrain_far_bake.gd")
	var tw: GDScript = load("res://scripts/terrain/terrain_world.gd")
	var tiles := {}
	var origin: float = tw._far_origin()
	var per: int = tw._far_per_axis()
	var size: float = tw.FAR_TILE
	var cells: int = tw.FAR_CELLS
	for tj in per:
		for ti in per:
			var x0 := -origin + float(ti) * size
			var z0 := -origin + float(tj) * size
			tiles[far.key_of(x0, z0, size, cells)] = far.compute(x0, z0, size, cells)
	var fr: Resource = (load("res://scripts/world/world_bake_data.gd") as GDScript).new()
	fr.fingerprint = bake.fingerprint()
	fr.data = tiles
	var err2 := ResourceSaver.save(fr, far.PATH, ResourceSaver.FLAG_COMPRESS)
	print("FAR TERRAIN BAKE ", "written" if err2 == OK else "FAILED %d" % err2, ": ", tiles.size(), " tiles, ", FileAccess.get_file_as_bytes(far.PATH).size(), " bytes")
	quit(0 if err == OK and err2 == OK else 1)
