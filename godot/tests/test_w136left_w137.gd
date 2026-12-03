extends RefCounted
## w137-w136left: the WATER leftovers of the wave 136 review (docs/sprint/review_w136.md "Found, not fixed").
##  A. NORTH CREEK ran at 2.8 m into a 45-60 m slot canyon and crossed UNDER the HIGHLINE RIVER (surface 44-47 m) like an aqueduct at (100, -1800): the river's strip hung over
##     the canyon. Fix: the creek no longer "joins" a river 41 m above it; it ends in CREEK POND, a pond at its own level in the hollow of the basin (WaterLayout "into").
##  B. EASTWATER FALLS had its plunge pool ON the river (1.6 m from the water): a rim dam across the channel, a pit 5.8 m under the water line, stepped slabs of water at
##     (1991, 57). HIGHLINE FALLS stood on the creek canyon the same way. Fix: a fall is only placed where its pool and rim are clear of river and lake water.
##  C. The pad of a mountain site cut 3-4 m under the HIGHLINE's water line (river points 26-28) and the fall pool dug under EASTWATER. Fix: nothing carved after the rivers
##     digs under a river's water or the first metres of its banks (WaterLayout.keep).
## Checks 1-6 are measured on the real terrain functions; check 7 is the hero in the real main scene as a phone (Game.force_touch, the left thumb on the stick,
## InputEventScreenTouch / Drag) walking across the old junction.
## W137L_OLD=1 = the wave 136 water: FAIL. Run: tools/test.sh tests/test_w136left_w137.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")


func run(h: Node) -> void:
	var L := Lib.new()
	await L.start(h)
	WaterLayout.ensure()
	var paths := WaterLayout.paths
	# 1. no river crosses another river's water at another level (the aqueduct)
	var cross := 0
	var cworst := 0.0
	var cwhere := ""
	for i in paths.size():
		for j in range(i + 1, paths.size()):
			var pa: PackedVector2Array = paths[i]["pos"]
			var pb: PackedVector2Array = paths[j]["pos"]
			for b in pb.size():
				for a in pa.size():
					var reach: float = float(paths[i]["hw"][a]) + float(paths[j]["hw"][b]) + 6.0
					if pa[a].distance_squared_to(pb[b]) > reach * reach:
						continue
					var diff := absf(float(paths[i]["surface"][a]) - float(paths[j]["surface"][b]))
					if diff > 1.0:
						cross += 1
						if diff > cworst:
							cworst = diff
							cwhere = "%s / %s at %.0f, %.0f" % [paths[i]["name"], paths[j]["name"], pb[b].x, pb[b].y]
	TestLib.check(cross == 0, "no river runs under or over another river's water: %d point pairs meet at different levels (worst %.1f m, %s)" % [cross, cworst, cwhere])
	# 2. NORTH CREEK ends in standing water of its own level
	var creek: Dictionary = paths[2]
	var cpos: PackedVector2Array = creek["pos"]
	var cend := cpos[cpos.size() - 1]
	var csurf: float = creek["surface"][cpos.size() - 1]
	var lake := -1
	for li in WaterLayout.LAKES.size():
		if cend.distance_to(WaterLayout.LAKES[li]["c"]) < float(WaterLayout.LAKES[li]["r"]):
			lake = li
	var lvl := WaterLayout.lake_level[lake] if lake >= 0 else -999.0
	TestLib.check(String(creek["name"]) == "NORTH CREEK" and lake >= 0 and absf(lvl - csurf) < 0.3, "NORTH CREEK ends in a lake at its own level (end %.0f, %.0f surface %.2f, lake %s level %.2f)" % [cend.x, cend.y, csurf, String(WaterLayout.LAKES[lake]["name"]) if lake >= 0 else "none", lvl])
	if lake >= 0:
		var lc: Vector2 = WaterLayout.LAKES[lake]["c"]
		var dep := TerrainHeight.depth_at(lc.x, lc.y)
		var dry := 0
		for k in 16:
			var q := lc + Vector2.from_angle(TAU * float(k) / 16.0) * (float(WaterLayout.LAKES[lake]["r"]) + 14.0)
			if TerrainHeight.height_at(q.x, q.y) > lvl + 0.3 or WaterLayout.river_gap(q.x, q.y) < 8.0:
				dry += 1
		TestLib.check(dep > 2.0 and dry == 16, "the pond holds its water: %.1f m deep in the middle, %d of 16 points of its shore stand above the water (or are the creek's mouth)" % [dep, dry])
	# 3. no slot canyon: the creek's bed is never cut more than 30 m into the land
	var cut := 0.0
	for i in cpos.size():
		cut = maxf(cut, TerrainHeight.base_height(cpos[i].x, cpos[i].y) - float(creek["surface"][i]))
	TestLib.check(cut < 30.0, "NORTH CREEK runs in a valley, not a slot canyon: its water lies at most %.1f m under the land it was cut into (limit 30)" % cut)
	# 4. the HIGHLINE's strip has ground under both edges where the creek used to cross (and everywhere else)
	var hang := 0
	var hworst := 0.0
	for rp: Dictionary in paths:
		var pos: PackedVector2Array = rp["pos"]
		var dir: PackedVector2Array = rp["dir"]
		for i in pos.size():
			var nrm := Vector2(-dir[i].y, dir[i].x)
			for s: float in [-1.0, 1.0]:
				var q := pos[i] + nrm * s * float(rp["hw"][i])
				var gap: float = float(rp["surface"][i]) - TerrainHeight.height_at(q.x, q.y)
				if gap > 8.0:
					hang += 1
					print("  hang %s %d side %d at %.0f, %.0f gap %.1f (own carve gap %.1f)" % [rp["name"], i, int(s), q.x, q.y, gap, float(rp["surface"][i]) - WaterLayout.carve(q.x, q.y, TerrainHeight.base_height(q.x, q.y))])
					hworst = maxf(hworst, gap)
	TestLib.check(hang == 0, "every river's water has ground under its edges: %d edge points hang more than 8 m over the ground (worst %.1f m)" % [hang, hworst])
	# 5. nothing carved after the rivers digs under a river's water or the first 2 m of its banks
	var dug := 0
	var dworst := 0.0
	var dwhere := ""
	var n := 0
	for rp: Dictionary in paths:
		var pos: PackedVector2Array = rp["pos"]
		var dir: PackedVector2Array = rp["dir"]
		for i in pos.size():
			var nrm := Vector2(-dir[i].y, dir[i].x)
			var hw: float = rp["hw"][i]
			for k in range(-5, 6):
				var q := pos[i] + nrm * ((hw + 2.0) * float(k) / 5.0)
				var own := WaterLayout.carve(q.x, q.y, TerrainHeight.base_height(q.x, q.y))
				var d := own - TerrainHeight.height_at(q.x, q.y)
				n += 1
				if d > 0.3:
					dug += 1
					if d > dworst:
						dworst = d
						dwhere = "%s point %d" % [rp["name"], i]
	TestLib.check(n > 5000 and dug == 0, "no pad, road bench or waterfall pool digs under a river's water line: %d of %d samples lie under the river's own bed and banks (worst %.1f m at %s)" % [dug, n, dworst, dwhere])
	# 6. every waterfall's pool and rim keep clear of river and lake water, and no fall dams a river
	var falls := LandscapeSites.falls()
	var wet := 0
	var names := ""
	for f: Dictionary in falls:
		var pc: Vector2 = f["pool"]
		var d := WaterLayout.inland_distance(pc.x, pc.y, 200.0)
		if d < float(f["pool_r"]) + 11.0:
			wet += 1
			names += " %s (%.1f m)" % [f["name"], d]
	TestLib.check(falls.size() == 6 and wet == 0, "all %d waterfalls have their pool and rim clear of river water: %d sit on a river:%s" % [falls.size(), wet, names])
	var dam := 0
	for rp: Dictionary in paths:
		var pos: PackedVector2Array = rp["pos"]
		for i in pos.size():
			if TerrainHeight.height_at(pos[i].x, pos[i].y) > TerrainHeight.height_pre(pos[i].x, pos[i].y) + 0.3:
				dam += 1
	TestLib.check(dam == 0, "no waterfall rim or face is built up in the middle of a river: %d river points raised by a fall" % dam)
	# 8. the terrain MESH (LOD0 cells of 7.8 m, linear between its vertices) never stands above the water in the middle of a river: no bars of ground across it, no slabs
	var cell := TerrainWorld.CHUNK / float(TerrainWorld.LOD0_CELLS)
	var bars := 0
	var fills := 0
	var bn := 0
	var bworst := 0.0
	var bwhere := ""
	for rp: Dictionary in paths:
		var pos: PackedVector2Array = rp["pos"]
		for i in pos.size() - 1:
			if TerrainHeight.height_at(pos[i].x, pos[i].y) > float(rp["surface"][i]) - 0.2:
				continue                                        # a stretch under a road or rail fill (the water is hidden there)
			for k in 4:
				var q := pos[i].lerp(pos[i + 1], float(k) / 4.0)
				var sq := lerpf(float(rp["surface"][i]), float(rp["surface"][i + 1]), float(k) / 4.0)
				var gx := floorf(q.x / cell) * cell
				var gz := floorf(q.y / cell) * cell
				var fx := (q.x - gx) / cell
				var fz := (q.y - gz) / cell
				var h00 := TerrainHeight.height_at(gx, gz)
				var h10 := TerrainHeight.height_at(gx + cell, gz)
				var h01 := TerrainHeight.height_at(gx, gz + cell)
				var h11 := TerrainHeight.height_at(gx + cell, gz + cell)
				var ta := (h00 + (h10 - h00) * fx + (h11 - h10) * fz) if fx >= fz else (h00 + (h11 - h01) * fx + (h01 - h00) * fz)             # split along 00 - 11
				var tb := (h00 + (h10 - h00) * fx + (h01 - h00) * fz) if fx + fz <= 1.0 else (h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz))   # split along 10 - 01
				var over := maxf(ta, tb) - sq
				bn += 1
				if over > 0.0:
					var fill := false                             # a corner of the cell built up by a road or rail embankment beside the water (wave 136 too): not the river's own shape
					for c: Vector2 in [Vector2(gx, gz), Vector2(gx + cell, gz), Vector2(gx, gz + cell), Vector2(gx + cell, gz + cell)]:
						if TerrainHeight.height_at(c.x, c.y) > WaterLayout.carve(c.x, c.y, TerrainHeight.base_height(c.x, c.y)) + 0.3:
							fill = true
					if fill or TerrainHeight.height_at(q.x, q.y) > sq - 0.2:
						fills += 1
						continue
					bars += 1
					print("  bar %s %d at %.0f, %.0f: mesh %.2f over the water, analytic ground %.2f under it, corners %.2f %.2f %.2f %.2f over" % [rp["name"], i, q.x, q.y, over, sq - TerrainHeight.height_at(q.x, q.y), h00 - sq, h10 - sq, h01 - sq, h11 - sq])
					if over > bworst:
						bworst = over
						bwhere = "%s point %d (%.0f, %.0f)" % [rp["name"], i, q.x, q.y]
	TestLib.check(bn > 2000 and bars == 0, "the terrain mesh holds every river: at %d of %d points along the middle of the water the meshed ground stands above the surface (worst %.2f m at %s; %d more beside a road or rail embankment)" % [bars, bn, bworst, bwhere, fills])
	# 7. the hero walks by finger across the place where the creek's slot canyon met the HIGHLINE
	var start := Vector3(168.0, 0.0, -1762.0)
	var goal := Vector3(104.0, 0.0, -1766.0)
	start.y = TerrainHeight.height_at(start.x, start.z) + 0.5
	await L.tp(start, Lib.yaw_to(start, goal))
	var y0 := L.p.global_position.y
	var low := 0.0
	var t := 0.0
	L.fg.stick(Vector2(0.0, -1.0))
	while t < 14.0 and Lib.flat(L.p.global_position, goal) > 4.0:
		await L.secs(0.1)
		t += 0.1
		low = maxf(low, y0 - L.p.global_position.y)
	L.fg.stick(Vector2.ZERO)
	var left := Lib.flat(L.p.global_position, goal)
	TestLib.check(low < 12.0 and left < 30.0, "a hero who walks by finger across the old creek junction stays on the hillside: he went down %.1f m at most (old: into the 40 m slot canyon), %.0f m short of the far side" % [low, left])
	await L.finish()
