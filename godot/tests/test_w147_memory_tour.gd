extends RefCounted
## WAVE 147, the first hour's memory (score_w146: "memory +9 % over the hour"). The hour's own stamps showed the shape (steps when a part of the world is first seen, flat
## from minute 40), tests/dev_w147_mem_probe.gd found what the steps are: far terrain tiles built in the background in the first two minutes of ANY session (about
## 18 MB, the hero standing still), the models and textures of what is first met out there (drones, a bike, the land foliage: 33 files), and pools. A LEAK would be
## something a SECOND look at the same places adds. This test is that second look, as a guard:
##   the real main scene, the live streams on; the hero is set down (set-up) at three far places and brought home, twice.
##   T1 the first tour may add what the world needs (printed, not judged: it is the cache filling)
##   T2 the second tour adds next to nothing: static memory x1.02 or less, 250 nodes or fewer, no orphan node
##   T3 back home the wildlife pool does not outlive its idle time (WildlifeWorld.POOL_IDLE_S, tests/test_w147_wildlife_pool.gd has the fail-first run)
## Run: tools/test.sh tests/test_w147_memory_tour.gd

const TIMEOUT_SECONDS := 140
const TOUR: Array[Vector3] = [Vector3(960.0, 6.0, 1097.0), Vector3(-900.0, 6.0, -700.0), Vector3(-600.0, 6.0, 900.0)]
const HOME := Vector3(-150.0, 2.0, -120.0)
const MEM_X := 1.02
const NODES_MORE := 250

var host: Node


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func _stat() -> Dictionary:
	return {"mem": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}


func _tour(p: Player) -> void:
	for spot in TOUR:
		p.global_position = spot
		p.velocity = Vector3.ZERO
		await _f(110)
	p.global_position = HOME
	p.velocity = Vector3.ZERO
	await _f(150)


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	TestMode.god = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(30)
	Game.state = &"play"
	var p := Game.player as Player
	p.global_position = HOME
	await _f(120)
	var s0 := _stat()
	await _tour(p)
	var s1 := _stat()
	await _tour(p)
	var s2 := _stat()
	print("  start %.1f MB / %d nodes; after tour 1 %.1f MB / %d nodes; after tour 2 %.1f MB / %d nodes" % [float(s0["mem"]), int(s0["nodes"]), float(s1["mem"]), int(s1["nodes"]), float(s2["mem"]), int(s2["nodes"])])
	TestLib.check(float(s1["mem"]) > 0.0, "T1 the first tour of three far places: static memory x%.3f, %+d nodes (the far ring, the first sight of the wilds: printed, not judged)" % [float(s1["mem"]) / float(s0["mem"]),
		int(s1["nodes"]) - int(s0["nodes"])])
	TestLib.check(float(s2["mem"]) <= float(s1["mem"]) * MEM_X and int(s2["nodes"]) - int(s1["nodes"]) <= NODES_MORE and int(s2["orphans"]) == 0,
		"T2 the second tour of the same places adds next to nothing: static memory x%.3f (limit x%.2f), %+d nodes (limit +%d), %d orphan nodes" % [float(s2["mem"]) / float(s1["mem"]), MEM_X, int(s2["nodes"]) - int(s1["nodes"]),
			NODES_MORE, int(s2["orphans"])])
	var ww := WildlifeWorld.instance
	if ww != null:
		var pooled := ww.pooled_count()
		ww._idle_t = maxf(ww._idle_t, WildlifeWorld.POOL_IDLE_S) if ww.critters.is_empty() else ww._idle_t      # set-up: the idle clock run forward (the hero has stood at home, no animal near)
		await _f(60)
		TestLib.check(not ww.critters.is_empty() or ww.pooled_count() == 0, "T3 at home in the city the idle wildlife pool is freed (%d bodies pooled after the tours, %d now, %d live)" % [pooled, ww.pooled_count(), ww.critters.size()])
	Game.state = &"menu"
	main.queue_free()
	await _f(3)
