extends RefCounted
## w147 dev probe (not in the suite): WHAT stays when the far world has been seen once? The first hour's memory grew x1.09 and its nodes 4031 -> 5000 at the minute the
## hero first stood in the outskirts, and neither came back. The real main scene, the live streams on (traffic, encounters); the hero is set down (set-up) at a list of
## far places for a few seconds each, brought home, and the tree is counted by owner (the path under the world down to 3 levels, and the class) before and after.
## Round 2 repeats the tour: what a second look adds is a leak, what the first adds and keeps is a cache.
##   W147_PROBE_OUT=<file> writes the table there.
## Run: tools/test.sh tests/dev_w147_mem_probe.gd

const TIMEOUT_SECONDS := 140
const TOUR: Array[Vector3] = [Vector3(960.0, 6.0, 1097.0), Vector3(708.0, 3.0, 159.0), Vector3(-900.0, 6.0, -700.0), Vector3(316.0, 3.0, -144.0), Vector3(-600.0, 6.0, 900.0), Vector3(1200.0, 6.0, -900.0)]
const HOME := Vector3(-150.0, 2.0, -120.0)

var host: Node
var out: Array[String] = []
var depth := maxi(int(OS.get_environment("W147_PROBE_DEPTH")), 3)


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func _key(n: Node, root: Node) -> String:
	var parts: Array[String] = []
	var x := n
	while x != null and x != root:
		parts.push_front(String(x.name).rstrip("0123456789@_"))
		x = x.get_parent()
	return "/".join(parts.slice(2, 2 + depth)) + " [" + n.get_class() + "]"


func _census(root: Node) -> Dictionary:
	var d := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var k := _key(n, root)
		d[k] = int(d.get(k, 0)) + 1
		for c in n.get_children():
			stack.append(c)
	return d


## Every file under res://assets that the resource cache holds now (path -> bytes on disk of its imported form, 0 when unknown).
func _cached() -> Dictionary:
	var d := {}
	var stack: Array[String] = ["res://assets"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for fn in DirAccess.get_files_at(dir):
			if fn.ends_with(".import") or fn.ends_with(".uid") or fn.ends_with(".md") or fn.ends_with(".txt"):
				continue
			var path := dir + "/" + fn
			if ResourceLoader.has_cached(path):
				var fa := FileAccess.open(path, FileAccess.READ)
				d[path] = fa.get_length() if fa != null else 0
	return d


func _cache_diff(a: Dictionary, b: Dictionary, tag: String) -> void:
	var rows: Array = []
	var total := 0
	for k in b:
		if not a.has(k):
			rows.append([int(b[k]), k])
			total += int(b[k])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))
	_say("  files newly in the resource cache, %s: %d files, %.1f MB on disk" % [tag, rows.size(), float(total) / 1048576.0])
	for r in rows.slice(0, 40):
		_say("    %7.2f MB  %s" % [float(r[0]) / 1048576.0, str(r[1])])
	var gone := 0
	for k in a:
		if not b.has(k):
			gone += 1
	_say("  files that left the cache: %d" % gone)


func _stat(tag: String) -> Dictionary:
	var s := {"mem": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}
	_say("%-14s memory %.1f MB, nodes %d, objects %d, resources %d, orphans %d" % [tag, s["mem"], s["nodes"], s["objects"], s["res"], s["orphans"]])
	return s


func _say(s: String) -> void:
	print(s)
	out.append(s)


func _diff(a: Dictionary, b: Dictionary, tag: String) -> void:
	var rows: Array = []
	for k in b:
		var dv := int(b[k]) - int(a.get(k, 0))
		if dv != 0:
			rows.append([dv, k])
	for k in a:
		if not b.has(k):
			rows.append([-int(a[k]), k])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return absi(int(x[0])) > absi(int(y[0])))
	_say("  node change by owner, %s (top 25):" % tag)
	for r in rows.slice(0, 25):
		_say("    %+6d  %s" % [int(r[0]), str(r[1])])


func _tour(p: Player) -> void:
	for spot in TOUR:
		if OS.get_environment("W147_PROBE_STAY") != "1":       # STAY: the same frames at home (what time alone adds: the far ring builds in the background)
			p.global_position = spot
		p.velocity = Vector3.ZERO
		await _f(150)
		_stat("  at %s" % str(spot))
	p.global_position = HOME
	p.velocity = Vector3.ZERO
	await _f(240)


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
	await _f(240)
	var root := host.get_tree().root
	var c0 := _census(root)
	var r0 := _cached()
	var s0 := _stat("home, start")
	await _tour(p)
	var c1 := _census(root)
	var s1 := _stat("after tour 1")
	_diff(c0, c1, "tour 1 against the start")
	_cache_diff(r0, _cached(), "tour 1 against the start")
	await _tour(p)
	var c2 := _census(root)
	var s2 := _stat("after tour 2")
	_diff(c1, c2, "tour 2 against tour 1")
	_say("tour 1: memory x%.3f nodes %+d objects %+d | tour 2: memory x%.3f nodes %+d objects %+d" % [float(s1["mem"]) / float(s0["mem"]), int(s1["nodes"]) - int(s0["nodes"]), int(s1["objects"]) - int(s0["objects"]),
		float(s2["mem"]) / float(s1["mem"]), int(s2["nodes"]) - int(s1["nodes"]), int(s2["objects"]) - int(s1["objects"])])
	if OS.get_environment("W147_PROBE_DRAIN") == "1":          # what each idle pool weighs: freed by hand here, the memory is read after each
		var ww := WildlifeWorld.instance
		if ww != null:
			var n := 0
			ww.clear()
			for id in ww._free:
				for c in ww._free[id]:
					(c as Node).queue_free()
					n += 1
			ww._free.clear()
			await _f(5)
			_stat("wildlife -%d" % n)
		var cc = Game.world.get("chunks") if Game.world != null else null
		_say("chunks holder: %s" % str(cc))
		var veg := host.get_tree().root.find_child("Vegetation", true, false)
		_say("veg: %s pool %s" % [str(veg), str(veg.get("_pool").size()) if veg != null else "-"])
		var names: Array[String] = []
		for ch in Game.world.get_children():
			names.append(String(ch.name))
		_say("World children: %s" % str(names))
		names.reverse()
		for nm in names:
			var nd := Game.world.get_node_or_null(nm)
			if nd != null:
				var cnt := _census(nd)
				var tot := 0
				for k in cnt:
					tot += int(cnt[k])
				nd.queue_free()
				await _f(5)
				_stat("freed %s (%d nodes)" % [nm, tot])
	var f := OS.get_environment("W147_PROBE_OUT")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		if fa != null:
			fa.store_string("\n".join(out) + "\n")
	TestLib.check(true, "probe ran")
