class_name TerrainFarBake
extends RefCounted
## w149-speed: the far ring of the land (TerrainWorld LOD2: about 100 tiles of 1 km, the same in every game) was computed again at every start: 122 000 samples of the
## height function in script on two worker threads, about 3 s of a fast core and far more on a phone, in the first seconds of play beside the game (the engine's
## function profiler on tests/cpu_probe.gd: 18 ms of script a frame in TerrainMesher.build, against 7 ms for the whole game on the main thread).
## The heights (float32, exact) and the three shade weights of every vertex (the 8 bits the mesh keeps of them) are stored once in assets/world/far_terrain.res by
## tools/bake_world.sh; TerrainMesher.build takes them instead of asking the height function and builds normals, triangles and skirt from them as before.
## tests/test_w149_far_bake.gd builds every tile both ways and compares the meshes. A bake that does not belong to the ground's code is not used (WorldBake.fingerprint).
## Old behaviour: W149F_OLD=1.

const PATH := "res://assets/world/far_terrain.res"

static var enabled := OS.get_environment("W149F_OLD") != "1"
static var hits := 0
static var _loaded := false
static var _tiles := {}
static var _mutex := Mutex.new()


static func key_of(x0: float, z0: float, size: float, cells: int) -> String:
	return "%d:%d:%d:%d" % [int(round(x0)), int(round(z0)), int(round(size)), cells]


## Call on the main thread before the first tile is asked for (the worker threads then only read).
static func warm() -> void:
	_mutex.lock()
	if not _loaded:
		_loaded = true
		if ResourceLoader.exists(PATH):
			var r := load(PATH) as WorldBakeData
			if r != null and (not FileAccess.file_exists(WorldBake.SOURCES[0]) or not OS.has_feature("editor") or r.fingerprint == WorldBake.fingerprint()):
				_tiles = r.data
			elif r != null:
				push_warning("TerrainFarBake: the ground's code changed, the far terrain bake is not used (run tools/bake_world.sh)")
	_mutex.unlock()


## {"hs": PackedFloat32Array ((cells + 3) squared), "col": PackedByteArray (3 a vertex, (cells + 1) squared)} of the tile, or {} when it is not stored.
static func tile(x0: float, z0: float, size: float, cells: int) -> Dictionary:
	if not enabled or not WorldBake.usable():
		return {}
	if not _loaded:
		warm()
	var v: Variant = _tiles.get(key_of(x0, z0, size, cells))
	if not (v is Dictionary):
		return {}
	var d: Dictionary = v
	var n3 := cells + 3
	var n1 := cells + 1
	if (d.get("hs") as PackedFloat32Array).size() != n3 * n3 or (d.get("col") as PackedByteArray).size() != n1 * n1 * 3:
		return {}
	hits += 1
	return d


## What the bake stores of one tile, computed from the height function (tools/bake_world.gd, tests).
static func compute(x0: float, z0: float, size: float, cells: int) -> Dictionary:
	var cell := size / float(cells)
	var n1 := cells + 1
	var n3 := cells + 3
	var hs := PackedFloat32Array()
	hs.resize(n3 * n3)
	for j in n3:
		var z := z0 + float(j - 1) * cell
		for i in n3:
			hs[j * n3 + i] = TerrainHeight.height_at(x0 + float(i - 1) * cell, z)
	var col := PackedByteArray()
	col.resize(n1 * n1 * 3)
	for j in n1:
		var z := z0 + float(j) * cell
		for i in n1:
			var c := TerrainBase.shade_weights(x0 + float(i) * cell, z, hs[(j + 1) * n3 + i + 1])
			var o := (j * n1 + i) * 3
			col[o] = int(clampf(c.r * 255.0, 0.0, 255.0))              # the 8 bits a mesh keeps of a vertex colour (the renderer cuts, it does not round)
			col[o + 1] = int(clampf(c.g * 255.0, 0.0, 255.0))
			col[o + 2] = int(clampf(c.b * 255.0, 0.0, 255.0))
	return {"hs": hs, "col": col}


static func reset() -> void:
	_loaded = false
	_tiles = {}
	hits = 0
