extends RefCounted
## W149 THE FAR RING OF THE LAND IS COMPUTED ONCE (scripts/terrain/terrain_far_bake.gd, tools/bake_world.sh). Every start built about 100 far tiles from the height function in script
## on two worker threads beside the game: 18 ms of script a frame in the first seconds of play on a fast core (the function profiler on tests/cpu_probe.gd), many times that
## on a phone. The heights and shade weights are a file now.
##  F1 the file belongs to the code of today and holds every far tile outside the city (after a change to the ground: tools/bake_world.sh)
##  F2 [old fails] the game's far tiles come from it: TerrainWorld queues every one of them with stored heights, and the height function is not asked for them
##  F3 NOTHING CHANGED: every tile built from the height function is the stored tile: positions, normals, triangles, skirt and the colours the mesh keeps, value for value
## Old behaviour: W149F_OLD=1.

const TIMEOUT_SECONDS := 140.0


func run(_host: Node) -> void:
	var r := load(TerrainFarBake.PATH) as WorldBakeData
	TestLib.check(r != null and r.fingerprint == WorldBake.fingerprint(), "F1 the far terrain bake belongs to the ground's code (if not: tools/bake_world.sh)")
	if r == null:
		return
	TerrainHeight.warm()
	var origin := TerrainWorld._far_origin()
	var per := TerrainWorld._far_per_axis()
	var size := TerrainWorld.FAR_TILE
	var cells := TerrainWorld.FAR_CELLS
	var want := 0
	var have := 0
	var differ: Array[String] = []
	var live_ms := 0
	var baked_ms := 0
	for tj in per:
		for ti in per:
			var x0 := -origin + float(ti) * size
			var z0 := -origin + float(tj) * size
			if TerrainWorld._inside_plateau(Rect2(x0, z0, size, size)):
				continue
			want += 1
			var pre := TerrainFarBake.tile(x0, z0, size, cells)
			if pre.is_empty():
				continue
			have += 1
			var t0 := Time.get_ticks_usec()
			var a := TerrainMesher.build(x0, z0, size, cells, TerrainWorld.SKIRT_FAR, TerrainWorld.FAR_SINK, false)
			var t1 := Time.get_ticks_usec()
			var b := TerrainMesher.build(x0, z0, size, cells, TerrainWorld.SKIRT_FAR, TerrainWorld.FAR_SINK, false, Vector2i.ZERO, pre)
			live_ms += t1 - t0
			baked_ms += Time.get_ticks_usec() - t1
			var same := var_to_bytes(a["verts"]) == var_to_bytes(b["verts"]) and var_to_bytes(a["norms"]) == var_to_bytes(b["norms"]) and var_to_bytes(a["idx"]) == var_to_bytes(b["idx"]) \
				and float(a["min_y"]) == float(b["min_y"]) and float(a["max_y"]) == float(b["max_y"])
			if same:                                                  # the colours as the mesh keeps them (8 bits a channel)
				var ma := TerrainMesher.to_mesh(a).surface_get_arrays(0)
				var mb := TerrainMesher.to_mesh(b).surface_get_arrays(0)
				same = var_to_bytes(ma[Mesh.ARRAY_COLOR]) == var_to_bytes(mb[Mesh.ARRAY_COLOR]) and var_to_bytes(ma[Mesh.ARRAY_VERTEX]) == var_to_bytes(mb[Mesh.ARRAY_VERTEX]) \
					and var_to_bytes(ma[Mesh.ARRAY_NORMAL]) == var_to_bytes(mb[Mesh.ARRAY_NORMAL])
			if not same:
				differ.append("%d,%d" % [ti, tj])
	TestLib.check(want > 60 and r.data.size() >= want, "F1 the file holds the far tiles (%d stored, %d outside the city)" % [r.data.size(), want])
	TestLib.check(have == want, "F2 [old fails] every far tile of the game has stored heights (%d of %d)" % [have, want])
	TestLib.check(have > 0 and differ.is_empty(), "F3 nothing changed: %d tiles built from the height function are the stored tiles, mesh for mesh (different: %s)" % [have, str(differ.slice(0, 8))])
	# the game's own path: TerrainWorld asks the bake when it queues a far tile
	var tw := TerrainWorld.new()
	tw.threaded = false
	tw._root_far = Node3D.new()
	tw.add_child(tw._root_far)
	TerrainFarBake.hits = 0
	for i in 6:
		tw._queue_far(Vector3(3000.0, 0.0, 3000.0))
		tw._collect(1, true)
	TestLib.check(tw._far.size() == 6 and TerrainFarBake.hits == 6, "F2 [old fails] TerrainWorld builds its far tiles from the stored heights (%d tiles, %d from the file)" % [tw._far.size(), TerrainFarBake.hits])
	print("  one tile from the height function %.1f ms, from the stored heights %.1f ms (this machine)" % [float(live_ms) / 1000.0 / maxf(float(have), 1.0), float(baked_ms) / 1000.0 / maxf(float(have), 1.0)])
	tw.free()
