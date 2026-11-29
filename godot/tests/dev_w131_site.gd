extends RefCounted
## w131-testarea dev probe: saves the world map and scores candidate sites for the TEST AREA (flat, dry, no road, no site, no town). Run: tools/test.sh tests/dev_w131_site.gd
const TIMEOUT_SECONDS := 600
func run(_h: Node) -> void:
	TerrainMap.build_now()
	var img := TerrainMap.texture.get_image()
	img.save_png("/tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/worldmap.png")
	var towns := SettlementData.towns()
	var best: Array = []
	var step := 150.0
	var x := -4000.0
	while x <= 4000.0:
		var z := -4000.0
		while z <= 4000.0:
			if absf(x) < 1500.0 and absf(z) < 1500.0:
				z += step
				continue
			var lo := 1e9
			var hi := -1e9
			var bad := ""
			var u := -400.0
			while u <= 400.0 and bad == "":
				var v := -320.0
				while v <= 320.0:
					var px := x + u
					var pz := z + v
					var hh := TerrainHeight.height_at(px, pz)
					lo = minf(lo, hh)
					hi = maxf(hi, hh)
					if TerrainHeight.is_water(px, pz):
						bad = "water"
						break
					if float(TerrainRoads.nearest(px, pz)[0]) < 30.0:
						bad = "road"
						break
					if OutskirtsSites.inside(px, pz, 40.0) >= 0:
						bad = "site"
						break
					if LandscapeSites.inside_strip(px, pz, 40.0):
						bad = "strip"
						break
					v += 40.0
				u += 40.0
			if bad == "":
				for t in towns:
					var c: Vector3 = t.get("c", t.get("pos", Vector3.INF)) if t.has("c") or t.has("pos") else Vector3.INF
					if c.is_finite() and Vector2(c.x - x, c.z - z).length() < 700.0:
						bad = "town"
			if bad == "":
				best.append([hi - lo, x, z, lo, hi, TerrainBase.biome_at(x, z, lo)])
			z += step
		x += step
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(25, best.size()):
		print("CAND range=%.1f at (%.0f, %.0f) lo=%.1f hi=%.1f %s" % best[i])
	print("towns keys: ", towns[0].keys() if towns.size() > 0 else [])
	TestLib.check(true, "probe ran")
