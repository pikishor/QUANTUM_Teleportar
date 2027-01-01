extends RefCounted
func run(_h: Node) -> void:
	TerrainHeight.warm()
	for r in RailNet.routes():
		for st: Dictionary in r["stations"]:
			var pa := RailNet.point_at(r, float(st["s"]))
			var t := Vector3((pa[1] as Vector3).x, 0.0, (pa[1] as Vector3).z).normalized()
			var rt := RailNet.right_of(t)
			var o: Vector3 = pa[0]
			var s := "%s bed %.1f mode %d elev %s:" % [st["name"], o.y, RailNet.mode_at(r, float(st["s"])), r["elev"]]
			for lat in [0.0, 3.0, 6.0, 9.0, 14.0, 22.0]:
				var q := o + rt * float(lat)
				s += " %.1f" % (TerrainHeight.height_at(q.x, q.z) - o.y)
			print("GROUND ", s)
	TestLib.check(true, "listed")
