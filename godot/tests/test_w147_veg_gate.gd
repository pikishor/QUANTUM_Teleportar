extends RefCounted
## WAVE 147, the price of a vegetation cell (VegScatter.cell). A car at 60 km/h in the forest meets about as many new cells a second as the one vegetation thread could
## scatter (about 10 ms each, nearly all of it TerrainHeight.height_at for spots that then stayed empty), so the refills fell behind and plants popped
## (tests/test_popin_forest_w134_b.gd, driving). The spot's own roll is looked at before its ground now.
##   G1 the plants are the SAME: cells of every layer in the west forest, the hills, the desert, the coast, by a river and over a coarse grid of the whole map, float for float
##   G2 [old fails] the same cells cost at most 0.6 of the old order's time (both timed in turn on this thread, the best of three each, so a loaded machine cannot decide it)
## W147G_OLD=1: the old order: G2 fails.
## Run: tools/test.sh tests/test_w147_veg_gate.gd

const TIMEOUT_SECONDS := 145
const SPOTS := [Vector2(-2460, -1030), Vector2(-1540, -200), Vector2(-2400, -490), Vector2(1500, 1400), Vector2(-900, 1300), Vector2(900, -1500), Vector2(2300, 300), Vector2(200, 1700)]


func _run(cells: Array, on: bool) -> Array:
	VegScatter.gate_on = on
	var out := []
	for c: Array in cells:
		out.append(VegScatter.cell(c[0], c[1], c[2]))
	return out


func run(_host: Node) -> void:
	VegScatter.warm()
	var was := VegScatter.gate_on
	var cells := []
	for s: Vector2 in SPOTS:
		for layer in VegScatter.LAYERS:
			for k in 4:
				cells.append([layer, int(floor(s.x / VegScatter.CELL)) + (k % 2) * 3, int(floor(s.y / VegScatter.CELL)) + (k / 2) * 3])
	for i in 90:                                                       # grass on the steep high ground (the slope rule) and along the roads (the cut benches)
		var sp: Vector2 = TerrainRoads._sp[(i * 97) % TerrainRoads._sp.size()]
		cells.append([VegScatter.T_GRASS, int(floor(sp.x / VegScatter.CELL)), int(floor(sp.y / VegScatter.CELL))])
		cells.append([VegScatter.T_GRASS, 50 + (i % 10) * 6, -50 - (i / 10) * 7])
	var half := int(TerrainHeight.WORLD_HALF / VegScatter.CELL)
	var step := maxi(1, half / 9)
	for cj in range(-half, half, step):
		for ci in range(-half, half, step):
			cells.append([(absi(ci * 5 + cj * 3) / step) % VegScatter.LAYERS, ci, cj])
	var a := _run(cells, false)
	var b := _run(cells, true)
	var same := 0
	var plants := 0
	var per := {}
	for i in cells.size():
		var old: PackedFloat32Array = a[i]
		same += 1 if old == (b[i] as PackedFloat32Array) else 0
		plants += old.size() / VegScatter.STRIDE
		per[cells[i][0]] = int(per.get(cells[i][0], 0)) + old.size() / VegScatter.STRIDE
	var layers_seen := 0
	for l in per:
		layers_seen += 1 if int(per[l]) > 0 else 0
	TestLib.check(same == cells.size() and plants > 3000 and layers_seen >= 5, "G1 the plants are the same, float for float: %d of %d cells, %d plants (by layer %s)" % [same, cells.size(), plants, str(per)])
	var forest := []
	for s: Vector2 in SPOTS.slice(0, 3):
		for layer in VegScatter.LAYERS:
			for k in 3:
				forest.append([layer, int(floor(s.x / VegScatter.CELL)) + k, int(floor(s.y / VegScatter.CELL)) - k])
	var best := [INF, INF]
	for turn in 3:
		for side in 2:
			var t0 := Time.get_ticks_usec()
			_run(forest, was if side == 1 else false)
			best[side] = minf(best[side], float(Time.get_ticks_usec() - t0) * 0.001)
	VegScatter.gate_on = was
	TestLib.check(best[1] <= best[0] * 0.6, "G2 [old fails] %d forest cells: %.1f ms each with the ground sampled first, %.1f ms with the roll first (x%.2f, at most x0.60)" % [forest.size(), best[0] / forest.size(), best[1] / forest.size(),
		best[1] / best[0]])
	for layer in VegScatter.LAYERS:
		var lc := forest.filter(func(c: Array) -> bool: return c[0] == layer)
		var ms := []
		for on in [false, true]:
			var t0 := Time.get_ticks_usec()
			_run(lc, on)
			ms.append(float(Time.get_ticks_usec() - t0) * 0.001 / lc.size())
		print("  layer %d: %.1f -> %.1f ms a cell" % [layer, ms[0], ms[1]])
	VegScatter.gate_on = was
