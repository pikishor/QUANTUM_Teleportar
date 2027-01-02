extends RefCounted
## Dev: triangles of a walk-in floor by kind of piece and tier (not part of the suite).
const TIMEOUT_SECONDS := 100
const Lib := preload("res://tests/w120_reach_lib.gd")
func run(h: Node) -> void:
	var L := Lib.new()
	await L.start(h)
	var tf := TowerFloors.instance
	tf.nearest(Game.SPAWN)
	for kind: StringName in [&"office", &"hotel", &"apartment", &"shopflat", &"warehouse"]:
		var tw := {}
		for t in tf.towers:
			if t["kind"] == kind and TowerFloors.inner_v(t) > 20.0 and TowerFloors.inner_u(t) > 20.0:
				tw = t
				break
		tf.open(tw)
		for tier in [0, 1, 2]:
			for k in [0, 1]:
				tf._floor = k
				tf._indoors = true
				tf._tier = tier
				var by := {}
				tf._compose()
				var whole := tf._v.size() / 3
				var boxes := tf._room_boxes(k)
				for b: Array in boxes:
					tf._v.clear()
					tf._nm.clear()
					tf._c.clear()
					tf._uv.clear()
					TowerDress.furniture(tf, [b], tf._levels[k], true)
					var key := String(b[9]) + (":" + String(b[10]) if b.size() > 10 else "")
					by[key] = int(by.get(key, 0)) + tf._v.size() / 3
				var keys := by.keys()
				keys.sort_custom(func(a: String, c: String) -> bool: return by[a] > by[c])
				var s := ""
				for i in mini(12, keys.size()):
					s += "%s %d  " % [keys[i], by[keys[i]]]
				print("COST %s tier %d floor %d tris %d | %s" % [kind, tier, k, whole, s])
	tf.close()
	TestLib.check(true, "x")
	await L.finish()
