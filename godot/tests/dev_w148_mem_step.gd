extends RefCounted
## w148 dev probe (not in the suite): WHERE does the memory of the first trip out of the city sit? The real main scene; the hero at home for a while, one far place at a time, home again; static
## memory after each. Then the owners are emptied one by one and what each gave back is printed. Run: tools/test.sh tests/dev_w148_mem_step.gd (use --timeout=400)

const HOME := Vector3(-150.0, 2.0, -120.0)
const TOUR: Array[Vector3] = [Vector3(708.0, 3.0, 159.0), Vector3(956.0, 6.0, 793.0), Vector3(-155.0, 6.0, 1146.0), Vector3(-900.0, 6.0, -700.0)]
var host: Node
var last := 0.0
var lastn := 0


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func _m(tag: String) -> void:
	var m := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var n := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("MEMSTEP %-44s %.1f MB (%+.1f), nodes %d (%+d), res %d" % [tag, m, m - last, n, n - lastn, int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])
	last = m
	lastn = n


func _census() -> Dictionary:
	var d := {}
	for n in host.get_tree().root.find_children("*", "", true, false):
		var parts := String(host.get_tree().root.get_path_to(n)).split("/")
		var k := "/".join(parts.slice(2, 5))
		for c in "0123456789@":
			k = k.replace(c, "")
		d[k] = int(d.get(k, 0)) + 1
	return d


func run(h: Node) -> void:
	host = h
	Sfx.muted = OS.get_environment("MEM_AUDIO") != "1"
	TestMode.god = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(30)
	Game.state = &"play"
	var p := Game.player as Player
	p.global_position = HOME
	Landscape.instance.played = Landscape.WAKE_AFTER - 1.0             # the minutes of the hour before the first trip are only waiting (W148M_OLD=1: nothing wakes)
	VegetationWorld.instance._played = Landscape.WAKE_AFTER - 11.0
	for k in 6:
		await _f(150)
		_m("home %d" % k)
	var c0 := _census()
	var aud := 0
	var k0 := _cached()
	for k: String in k0:
		if k.contains("/audio/"):
			aud += int(k0[k])
	print("MEMFILE audio files in memory at home: %d KB" % (aud / 1024))
	for spot in ([] as Array[Vector3]) if OS.get_environment("MEM_NOTOUR") == "1" else TOUR:
		var r0 := _cached()
		p.global_position = spot
		p.velocity = Vector3.ZERO
		await _f(200)
		_m("at %s" % str(spot))
		p.global_position = HOME
		p.velocity = Vector3.ZERO
		await _f(260)
		_m("home after it")
		var r1 := _cached()
		var fresh: Array = []
		for k in r1:
			if not r0.has(k):
				fresh.append([r1[k], k])
		fresh.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for r: Array in fresh.slice(0, 14):
			print("MEMFILE %6d KB %s" % [int(r[0]) / 1024, r[1]])
	(Game.world as City)._chunks._idle = 44.0
	await _f(300)
	_m("home, 45 s later")
	var c1 := _census()
	var rows: Array = []
	for k in c1:
		var dv := int(c1[k]) - int(c0.get(k, 0))
		if absi(dv) >= 8:
			rows.append([dv, k])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows:
		print("MEMNODES %+d %s" % r)
	var tw: Node = null
	for n in host.get_tree().root.find_children("*", "", true, false):
		var sc := n.get_script() as Script
		if sc != null and sc.resource_path.ends_with("vegetation_world.gd"):
			print("MEMSTEP veg cells %d" % n._cells.size())
			n._cells.clear()
			_m("vegetation cells dropped")
		if sc != null and sc.resource_path.ends_with("terrain_world.gd"):
			tw = n
	VegScatter._lines.clear()
	_m("avenue lines dropped")
	if tw != null:
		print("MEMSTEP terrain chunks %d far %d" % [tw._chunks.size(), tw._far.size()])
	host.get_tree().paused = true
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	var world: Node = host.get_tree().root.find_child("World", true, false)
	var kids: Array = []
	for n in world.get_children() + world.get_parent().get_children():
		kids.append(weakref(n))
	for wr: WeakRef in kids:
		var n: Node = wr.get_ref()
		if n == null or n == world:
			continue
		var nm := String(n.name)
		n.queue_free()
		await host.get_tree().process_frame
		await host.get_tree().process_frame
		var m := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		if absf(m - last) > 0.3:
			_m("freed node " + nm)
	SettlementKit.reset_cache()
	_m("settlement kit cache dropped")


## Every file under res://assets in the resource cache -> bytes of its imported form.
func _cached() -> Dictionary:
	var d := {}
	var stack: Array[String] = ["res://assets"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for fn in DirAccess.get_files_at(dir):
			var path := dir + "/" + fn
			if not fn.ends_with(".import") and not fn.ends_with(".uid") and ResourceLoader.has_cached(path):
				var bytes := FileAccess.get_file_as_bytes(path).size()
				var cf := ConfigFile.new()
				if cf.load(path + ".import") == OK:
					for k in cf.get_section_keys("remap") if cf.has_section("remap") else PackedStringArray():
						if k.begins_with("path"):
							bytes = FileAccess.get_file_as_bytes(cf.get_value("remap", k)).size()
				d[path] = bytes
	return d
