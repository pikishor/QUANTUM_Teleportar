extends RefCounted
## w134-world: vegetation triangles per slot at the dressing test's spot (dev probe; W134V_OLD=1 for the old numbers).
const TIMEOUT_SECONDS := 120

func run(h: Node) -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	for i in 10:
		await h.get_tree().physics_frame
	var city := Game.world as City
	var spot := Vector3(-1320.0, 0.0, -520.0)
	for t in [1, 2]:
		city.vegetation.set_quality(t)
		city.vegetation.settle(Vector3(spot.x, TerrainHeight.height_at(spot.x, spot.z) + 1.0, spot.z))
		await h.get_tree().physics_frame
		var tot := 0
		var rows := []
		for k in city.vegetation._slots.keys():
			var s: Dictionary = city.vegetation._slots[k]
			if int(s["n"]) > 0:
				rows.append([int(s["n"]) * int(s["mtris"]), k, int(s["n"])])
				tot += int(s["n"]) * int(s["mtris"])
		rows.sort()
		rows.reverse()
		print("TIER %d total %d eye_alt %.1f" % [t, tot, city.vegetation.eye_alt])
		for r in rows.slice(0, 14):
			print("   %-10s n %5d tris %6d" % [r[1], r[2], r[0]])
	TestLib.check(true, "ran")
	main.queue_free()
	await h.get_tree().physics_frame
