extends RefCounted
## W148 CI: what the district rows cost the start of the game. They added about 0.4 s to the start-up frame that builds the street detail (CI run 51787597943:
## test_map_no_freeze measured 1690 ms for the first opening of the map, limit 1500). Now a row's meshes are made when first drawn, and the search for a facade starts at
## the block's nearest footprint. The rows themselves are the same.
## Run: tools/test.sh tests/test_w148_rows_spread.gd

const Rows := preload("res://scripts/world/city_district_rows.gd")


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await TestLib.frames(host, 3)
	var sd := StreetDetail.instance
	if not sd.built:
		sd.build()
	var dr: Rows = sd.district_rows
	var meshes := 0
	for it: Dictionary in dr.items:
		for key in ["full", "near", "far"]:
			meshes += 1 if it.has(key) else 0
		for sg: Array in it.get("segs", []):
			for g: Dictionary in sg:
				meshes += 0 if g.is_empty() else 1
	TestLib.check(dr.items.size() == 20 and meshes < 90, "R1 [old fails] the start of the game makes only the meshes it draws (%d of %d)" % [meshes, dr.items.size() * 9])
	var walked: int = dr.walked if "walked" in dr else -1
	var same := walked >= 0
	var asked := 0
	var found := 0
	var steps := [0, 0]
	for it: Dictionary in dr.items if same else []:
		var u: float = it["u0"]
		while u <= float(it["u1"]):
			for sg: float in [-1.0, 1.0]:
				var got: Array = []
				for i in 2:
					Rows.shortcut = i == 0
					var w0: int = dr.walked
					got.append(dr._facade(int(it["a"]), float(it["line"]), u, sg, 1.5))
					steps[i] += dr.walked - w0
				asked += 1
				found += 1 if got[0] != INF else 0
				same = same and got[0] == got[1]
			u += 0.7
	Rows.shortcut = true
	TestLib.check(same and found > 100 and steps[0] * 3 < steps[1], "R2 [old fails] the same facades (%d asked, %d found) in under a third of the steps (%d, was %d)" % [asked, found, steps[0], steps[1]])
	city.queue_free()
	await TestLib.frames(host, 2)
