extends RefCounted
## w134-world: finds dense forest along the outskirts roads (dev probe, prints candidates).
const TIMEOUT_SECONDS := 140

func run(_h: Node) -> void:
	VegScatter.warm()
	TerrainRoads.ensure()
	var best: Array = []
	var sp: PackedVector2Array = TerrainRoads._sp
	for i in range(0, sp.size(), 12):
		var nx: int = TerrainRoads._sn[i]
		if nx < 0:
			continue
		var p := sp[i]
		if TerrainHeight.city_distance(p.x, p.y) < 400.0:
			continue
		var n := 0
		var ci := int(floor(p.x / VegScatter.CELL))
		var cj := int(floor(p.y / VegScatter.CELL))
		for a in range(-2, 3):
			for b in range(-2, 3):
				n += VegScatter.cell(VegScatter.T_TREES, ci + a, cj + b).size() / VegScatter.STRIDE
		var g := 0
		for a in range(-1, 2):
			for b in range(-1, 2):
				g += VegScatter.cell(VegScatter.T_SHRUBS, ci + a, cj + b).size() / VegScatter.STRIDE
		var dir := (sp[nx] - p).normalized()
		best.append([n, g, p, dir, TerrainRoads._sr[i], TerrainHeight.height_at(p.x, p.y)])
	best.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for k in mini(25, best.size()):
		print("FOREST trees=%d shrubs=%d at %s dir %s road %d h %.0f" % best[k])
	TestLib.check(true, "ran")
