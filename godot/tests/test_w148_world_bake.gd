extends RefCounted
## W148 THE GROUND IS COMPUTED ONCE (scripts/world/world_bake.gd, tools/bake_world.sh). Every start of the game routed the roads and rails, searched the waterfalls and airstrips, sampled the
## coast and drew the world map picture again (31 s of a fast core, most of it on a worker thread beside the game). The results are a file now.
##  B1 the file belongs to the code of today (after a change to the ground: tools/bake_world.sh)
##  B2 [old fails] the ground of the game comes from it: every road, rail, fall and strip is a hit, the map is there at once and no worker thread draws it
##  B3 NOTHING CHANGED: computed again from nothing, all results are equal to the stored ones, value for value and pixel for pixel
## Old behaviour: W148B_OLD=1.

const TIMEOUT_SECONDS := 140.0


func run(_host: Node) -> void:
	var r := load(WorldBake.PATH) as WorldBakeData
	TestLib.check(r != null and r.fingerprint == WorldBake.fingerprint(), "B1 the bake belongs to the ground's code (if not: tools/bake_world.sh)")
	if r == null:
		return
	TestLib.check(not TerrainRoads.built and not RailNet.built and not LandscapeSites.built, "B3 set-up: nothing of the ground is built yet")
	WorldBake.recording = true
	WorldBake.store = {}
	TerrainHeight.warm()
	WaterWorld.shore_map()
	TerrainMap.build_now()
	WorldBake.recording = false
	var bad: Array[String] = []
	for k: String in r.data:
		var a: Variant = r.data[k]
		var b: Variant = WorldBake.store.get(k)
		var same := var_to_bytes(a) == var_to_bytes(b)
		if not same and (k == "shore" or k == "map"):
			same = _pixels(a) == _pixels(b)
		if not same:
			bad.append(k)
	TestLib.check(bad.is_empty() and WorldBake.store.size() == r.data.size(), "B3 computed from nothing, all %d results are the stored ones (different: %s)" % [r.data.size(), str(bad.slice(0, 8))])
	TerrainRoads.built = false                                       # and once more, the way the game starts
	RailNet.built = false
	LandscapeSites.built = false
	WaterWorld._shore_tex = null
	TerrainMap.ready = false
	TerrainMap.texture = null
	WorldBake.hits = 0
	var t0 := Time.get_ticks_msec()
	TerrainHeight.warm()
	WaterWorld.shore_map()
	TerrainMap.start()
	var ms := Time.get_ticks_msec() - t0
	TestLib.check(WorldBake.hits >= r.data.size() - 1 and TerrainMap.ready and TerrainMap._task < 0 and TerrainMap.texture.get_width() == TerrainMap.RES,
		"B2 [old fails] the ground, the coast and the world map come from the file in %d ms (%d of %d results used), no worker thread draws the map" % [ms, WorldBake.hits, r.data.size()])
	TerrainMap.shutdown()


func _pixels(b: Variant) -> PackedByteArray:
	var img := Image.new()
	if not (b is PackedByteArray) or img.load_webp_from_buffer(b) != OK:
		return PackedByteArray()
	img.convert(Image.FORMAT_RGBA8)
	return img.get_data()
