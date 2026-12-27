extends RefCounted
## w149-speed probe (not a suite test): WHICH nodes a second look at the same far places adds (tests/test_w147_memory_tour.gd T2 failed 1 run in 3 on its node limit).
## The tour of that test, three times; after each one a census of every node by "owner system / class or script", and the difference to the tour before.
## Run: godot --headless --path . res://tests/runner.tscn -- --test=res://tests/dev_w149_node_census.gd --timeout=280
const TIMEOUT_SECONDS := 280
const Tour := preload("res://tests/test_w147_memory_tour.gd")

var host: Node


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


static func census(root: Node) -> Dictionary:
	var out := {}
	var stack: Array = [[root, "", 0]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var path: String = it[1]
		var depth: int = it[2]
		var s: Script = n.get_script()
		var kind := s.resource_path.get_file() if s != null and s.resource_path != "" else n.get_class()
		var here := path
		if depth >= 3 and depth <= 6:                                   # root / runner / host / main / <system> / <part> / <sub>: named to that depth
			here = path + "/" + str(n.name).rstrip("0123456789").lstrip("@").rstrip("@")
		var key := here + " : " + kind
		out[key] = int(out.get(key, 0)) + 1
		for c in n.get_children(true):
			stack.append([c, here, depth + 1])
	return out


static func diff(a: Dictionary, b: Dictionary, top := 14) -> String:
	var rows: Array = []
	for k in b:
		var d := int(b[k]) - int(a.get(k, 0))
		if d != 0:
			rows.append([d, k])
	for k in a:
		if not b.has(k):
			rows.append([-int(a[k]), k])
	rows.sort_custom(func(x, y): return absi(x[0]) > absi(y[0]))
	var s := ""
	for i in mini(top, rows.size()):
		s += "    %+5d  %s\n" % [rows[i][0], rows[i][1]]
	return s


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	TestMode.god = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(30)
	Game.state = &"play"
	var p := Game.player as Player
	p.global_position = Tour.HOME
	await _f(120)
	var last := census(host.get_tree().root)
	var n_last := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for t in 2:
		var k := 0
		for spot in Tour.TOUR:
			p.global_position = spot
			p.velocity = Vector3.ZERO
			await _f(110)
			if t == 0:
				var cl := census(host.get_tree().root)
				print("CENSUS tour 1, standing at far place %d: %+d nodes against home\n%s" % [k, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - n_last, diff(last, cl, 24)])
			k += 1
		p.global_position = Tour.HOME
		p.velocity = Vector3.ZERO
		await _f(150)
		var c := census(host.get_tree().root)
		var n := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		print("CENSUS back home after tour %d: %+d nodes (%d), %.1f MB\n%s" % [t + 1, n - n_last, n, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, diff(last, c, 30)])
		last = c
		n_last = n
	TestLib.check(true, "census printed")
	Game.state = &"menu"
	main.queue_free()
	await _f(3)
