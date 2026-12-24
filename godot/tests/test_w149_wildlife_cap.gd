extends RefCounted
## W149 THE WILDLIFE POOL HAS A LIMIT (the node count of a trip into the wilds). tests/dev_w149_node_census.gd on the tour of tests/test_w147_memory_tour.gd: what a
## second look at the same far places added was almost only pooled animal bodies, a body for every animal of every kind met on the way (6 to 7 nodes each), as many
## as the dice of the herds gave: +136 nodes in one run, +276 in the next (the T2 limit is 250), and the same bodies were a part of the hour's F8 node step.
## The real main scene as a phone, the wildlife director off so the test places the herds:
##   C1 [old fails] three herds of three kinds (17 animals) are released: at most POOL_MAX bodies wait, the others were freed at once
##   C2 [old fails] other herds, then the first ones again: as many bodies wait as after the first time, the node count is the same but for the kinds' own size
##   C3 reuse still works: a herd of a kind that waits in the pool builds no new body
##   C4 the kind released last keeps its bodies: the limit takes from the kind with the most waiting bodies
## W149P_OLD=1: no limit (C1 and C2 fail).

const TIMEOUT_SECONDS := 120
const Lib := preload("res://tests/w120_reach_lib.gd")


func _nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _nodes(ch)
	return c


func _herds(ww: WildlifeWorld, at: Vector3, kinds: Array) -> int:
	var n := 0
	for i in kinds.size():
		n += ww.spawn_group(kinds[i][0], at + Vector3(14.0 + 9.0 * i, 0.0, 6.0 - 7.0 * i), kinds[i][1])
	return n


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var L := Lib.new()
	await L.start(h)
	Game.set_quality(0)
	var ww := WildlifeWorld.instance
	TestLib.check(ww != null, "the wildlife world is there")
	if ww == null:
		await L.finish()
		return
	WildlifeWorld.pool_cap = OS.get_environment("W149P_OLD") != "1"
	ww.director = false
	ww.force_active = true
	ww.clear()
	await L.f(6)
	for id in ww._free.keys():                                        # set-up: an empty pool to start from
		for c in ww._free[id]:
			(c as Node).queue_free()
	ww._free.clear()
	await L.f(4)
	var at := L.p.global_position
	var placed := _herds(ww, at, [[&"deer", 6], [&"boar", 6], [&"fox", 5]])
	await L.f(10)
	ww.clear()
	await L.f(4)
	var pooled1 := ww.pooled_count()
	var nodes1 := _nodes(ww)
	TestLib.check(placed >= 15 and pooled1 <= WildlifeWorld.POOL_MAX and ww.pool_capped == placed - pooled1,
		"C1 [old fails] %d animals of three kinds were released: %d wait in the pool (limit %d), %d were freed at once" % [placed, pooled1, WildlifeWorld.POOL_MAX, ww.pool_capped])
	var placed2 := _herds(ww, at, [[&"sheep", 6], [&"boar", 6], [&"coyote", 5]])
	await L.f(10)
	ww.clear()
	await L.f(4)
	var placed3 := _herds(ww, at, [[&"deer", 6], [&"boar", 6], [&"fox", 5]])
	await L.f(10)
	ww.clear()
	await L.f(4)
	TestLib.check(placed2 >= 15 and placed3 == placed and ww.pooled_count() == pooled1 and absi(_nodes(ww) - nodes1) <= WildlifeWorld.POOL_MAX * 2,
		"C2 [old fails] other herds, then the first herds again: the wildlife holds %d nodes (%d after the first time; the kinds in the pool may differ by 2 nodes a body), %d bodies pooled (%d)" % [_nodes(ww), nodes1,
			ww.pooled_count(), pooled1])
	var kind: StringName = &""
	var kind_n := 0
	for id in ww._free:
		if (ww._free[id] as Array).size() > kind_n:
			kind_n = (ww._free[id] as Array).size()
			kind = id
	var before := _nodes(ww)
	var again := ww.spawn_group(kind, at + Vector3(14.0, 0.0, 6.0), mini(kind_n, 3))
	TestLib.check(again > 0 and _nodes(ww) == before, "C3 a herd of a kind that waits in the pool takes its bodies from it (%d %s, no new node)" % [again, kind])
	ww.clear()
	await L.f(4)
	var last := _herds(ww, at, [[&"goat", 4]])
	await L.f(6)
	ww.clear()
	await L.f(4)
	TestLib.check(last == 4 and (ww._free.get(&"goat", []) as Array).size() == 4 and ww.pooled_count() <= WildlifeWorld.POOL_MAX,
		"C4 the kind released last keeps its bodies (%d goats pooled of %d, %d in all)" % [(ww._free.get(&"goat", []) as Array).size(), last, ww.pooled_count()])
	ww.clear()
	ww.director = true
	ww.force_active = false
	WildlifeWorld.pool_cap = true
	await L.finish()
