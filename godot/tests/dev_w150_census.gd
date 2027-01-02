extends RefCounted
## Dev: sizes of the walk-in buildings by kind (not part of the suite).
const TIMEOUT_SECONDS := 100
const Lib := preload("res://tests/w120_reach_lib.gd")
func run(h: Node) -> void:
	var L := Lib.new()
	await L.start(h)
	var tf := TowerFloors.instance
	tf.nearest(Game.SPAWN)
	var by := {}
	for tw in tf.towers:
		var k := "%s" % tw["kind"]
		if not by.has(k): by[k] = []
		by[k].append([snappedf(TowerFloors.inner_u(tw), 0.5), snappedf(TowerFloors.inner_v(tw), 0.5), TowerFloors.levels_of(tw["lot"], TowerFloors.top_of(tw)).size() - 1, snappedf(TowerFloors.door_u(tw), 0.5), tw["lot"].index])
	for k in by:
		var a: Array = by[k]
		print("KIND ", k, " n ", a.size())
		var hist := {}
		for r in a:
			var key := "%dx%d" % [int(r[0] / 3.0) * 3, int(r[1] / 3.0) * 3]
			hist[key] = hist.get(key, 0) + 1
		print("  ", hist)
		print("  ", a.slice(0, 6))
	TestLib.check(true, "x")
	await L.finish()
