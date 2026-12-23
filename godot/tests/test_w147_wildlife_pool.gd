extends RefCounted
## WAVE 147, the first hour's memory (score_w146 Stability: "memory +9 % over the hour"; gap 2: "fix the +9 % memory growth"). What tests/dev_w147_mem_probe.gd found:
## the growth is what is LOADED AND BUILT when a part of the world is first seen (a second tour of the same six far places adds x1.002 to x1.010), and beside it pools
## that only ever grew. The wildlife pool is the one that is pure waste in the city: every animal ever released stayed a hidden skinned body (35 after one tour of the
## wilds: 107 nodes, 2.1 MB) although no animal lives in the city where the rest of the hour is played.
## The real main scene as a phone (844x390), the wildlife director off so the test places the herds:
##   W1 two herds stand by the hero and are released: their bodies wait in the pool (reuse still works: a herd spawned at once takes them back, no new node)
##   W2 inside POOL_IDLE_S nothing is freed (a hero who walks back into the wilds a moment later pays nothing)
##   W3 [old fails] with no live animal for POOL_IDLE_S the pool is freed, a few bodies a frame: 0 pooled, and the node count of the wildlife is back to what it was
##      before the herds
##   W4 a new herd after the trim is built again and lives (the trim costs a rebuild, never an animal)
##   W5 a live animal keeps the pool: while one animal lives nothing is trimmed
## W147W_OLD=1 keeps the pool for ever (WildlifeWorld.pool_trim = false): W3 fails.
## Run: tools/test.sh tests/test_w147_wildlife_pool.gd

const TIMEOUT_SECONDS := 120
const Lib := preload("res://tests/w120_reach_lib.gd")


func _nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _nodes(ch)
	return c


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
	WildlifeWorld.pool_trim = OS.get_environment("W147W_OLD") != "1"
	ww.director = false
	ww.force_active = true
	ww.clear()
	await L.f(6)
	# set-up: an empty pool to start from (whatever the boot released)
	for id in ww._free.keys():
		for c in ww._free[id]:
			(c as Node).queue_free()
	ww._free.clear()
	await L.f(4)
	var nodes0 := _nodes(ww)
	var at := L.p.global_position
	var placed := ww.spawn_group(&"deer", at + Vector3(14.0, 0.0, 6.0), 4) + ww.spawn_group(&"fox", at + Vector3(-12.0, 0.0, 8.0), 2)
	await L.f(10)
	var live := ww.critters.size()
	var nodes_live := _nodes(ww)
	ww.clear()
	await L.f(4)
	var pooled := ww.pooled_count()
	var again := ww.spawn_group(&"deer", at + Vector3(14.0, 0.0, 6.0), 3)
	var nodes_again := _nodes(ww)
	ww.clear()
	await L.f(4)
	TestLib.check(placed >= 4 and live == placed and pooled == placed and again == 3 and nodes_again == nodes_live and ww.pooled_count() == placed,
		"W1 %d animals stood by the hero and were released: %d wait in the pool; a herd spawned at once reuses them (%d placed, nodes %d -> %d, %d pooled again)" % [placed, pooled, again, nodes_live, nodes_again, ww.pooled_count()])
	ww._idle_t = WildlifeWorld.POOL_IDLE_S - 2.0          # set-up: the clock of the idle pool, two seconds before the trim
	await L.f(30)
	TestLib.check(ww.pooled_count() == placed and ww.pool_trimmed == 0, "W2 inside the idle time nothing is freed (%d pooled, %d trimmed)" % [ww.pooled_count(), ww.pool_trimmed])
	ww._idle_t = WildlifeWorld.POOL_IDLE_S
	await L.f(40)
	TestLib.check(ww.pooled_count() == 0 and ww.pool_trimmed == placed and _nodes(ww) == nodes0,
		"W3 [old fails] no live animal for %.0f s: the pool is freed (%d pooled, %d bodies freed), the wildlife's nodes are back to %d (they were %d with the pool, %d before the herds)" % [WildlifeWorld.POOL_IDLE_S,
			ww.pooled_count(), ww.pool_trimmed, _nodes(ww), nodes_again, nodes0])
	var herd := ww.spawn_group(&"deer", at + Vector3(14.0, 0.0, 6.0), 4)
	await L.f(10)
	var alive := 0
	for c in ww.critters:
		alive += 1 if is_instance_valid(c) and c.visible and not c.dying else 0
	TestLib.check(herd == 4 and alive == 4, "W4 a herd after the trim is built again and lives (%d placed, %d alive and shown)" % [herd, alive])
	# W5: one animal lives: the rest of the herd, released, stays pooled however long
	var keep: Critter = ww.critters[0]
	for c in ww.critters.duplicate():
		if c != keep:
			ww._release(c)
	var trimmed0 := ww.pool_trimmed
	ww._idle_t = WildlifeWorld.POOL_IDLE_S * 3.0
	await L.f(30)
	TestLib.check(ww.critters.size() >= 1 and ww.pooled_count() == 3 and ww.pool_trimmed == trimmed0, "W5 while an animal lives the pool is kept (%d live, %d pooled, %d more trimmed)" % [ww.critters.size(), ww.pooled_count(),
		ww.pool_trimmed - trimmed0])
	ww.clear()
	ww.director = true
	ww.force_active = false
	WildlifeWorld.pool_trim = true
	await L.finish()
