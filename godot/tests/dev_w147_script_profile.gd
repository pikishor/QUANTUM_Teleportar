extends RefCounted
## w147 dev probe (not in the suite): a SCRIPT PROFILE of the fight frame by script file. PerfTimers times 17 systems and adds up to a quarter of the frame; this
## probe times every script. The set-up of tests/cpu_probe.gd (the real main scene headless, LOW+, touch layout, 12 aware enemies, the hero walking; run with
## --fixed-fps 30: a frame is two physics ticks). Every node whose script has _process or _physics_process and is processing is taken off the engine's callback
## (set_process(false) / set_physics_process(false)) and called from here instead, in tree order, with a clock round each call; new nodes are picked up every 20
## frames. The table is ms per FRAME by script (its _process and its _physics_process, all its nodes together) and the node count. What is NOT in it: the engine
## (physics server, scene tree, audio mix, the dummy renderer), signals, timers, _input and draw calls (_draw runs inside the engine's redraw).
## A node that puts itself to sleep with set_process(false) is still called here (the probe cannot see the call): its row reads too high. Rows are a map.
##   godot --headless --fixed-fps 30 --path . res://tests/runner.tscn -- --test=res://tests/dev_w147_script_profile.gd --timeout=300
##   env W147_PROF_OUT=<file>, CPU_FRAMES (default 240), CPU_ENEMIES (default 12), CPU_TIER (0), W147_PROF_PLAIN=1 (LOW, not LOW+)

var host: Node
var proc: Array[Node] = []
var phys: Array[Node] = []
var seen := {}
var us_proc := {}          ## script path -> usec in _process
var us_phys := {}
var n_nodes := {}
var has_proc := {}         ## script -> bool
var has_phys := {}
var sampling := false


func _script_has(sc: Script, m: StringName, cache: Dictionary) -> bool:
	if not cache.has(sc):
		var found := false
		var x := sc
		while x != null and not found:
			for d in x.get_script_method_list():
				if d["name"] == m:
					found = true
					break
			x = x.get_base_script()
		cache[sc] = found
	return cache[sc]


func _scan() -> void:
	var stack: Array[Node] = [host.get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if seen.has(n.get_instance_id()) or n == host:
			continue
		var sc := n.get_script() as Script
		if sc == null:
			continue
		seen[n.get_instance_id()] = true
		if _script_has(sc, &"_process", has_proc) and n.is_processing():
			n.set_process(false)
			proc.append(n)
		if _script_has(sc, &"_physics_process", has_phys) and n.is_physics_processing():
			n.set_physics_process(false)
			phys.append(n)
		n_nodes[sc.resource_path] = int(n_nodes.get(sc.resource_path, 0)) + 1


func _run(list: Array[Node], method: StringName, acc: Dictionary, dt: float) -> void:
	var i := 0
	while i < list.size():
		var n := list[i]
		if not is_instance_valid(n) or not n.is_inside_tree():
			list.remove_at(i)
			continue
		i += 1
		if not n.can_process():
			continue
		var key: String = (n.get_script() as Script).resource_path
		var t0 := Time.get_ticks_usec()
		n.call(method, dt)
		if sampling:
			acc[key] = float(acc.get(key, 0.0)) + float(Time.get_ticks_usec() - t0)


func _on_phys() -> void:
	_run(phys, &"_physics_process", us_phys, 1.0 / float(Engine.physics_ticks_per_second))


func run(h: Node) -> void:
	host = h
	Game.force_touch = true
	var frames_n := int(OS.get_environment("CPU_FRAMES")) if OS.get_environment("CPU_FRAMES") != "" else 240
	var enemies_n := int(OS.get_environment("CPU_ENEMIES")) if OS.get_environment("CPU_ENEMIES") != "" else 12
	seed(20260101)
	RenderRes.user_mode = -1
	RenderRes.gov_mode = -1
	Game.quality = int(OS.get_environment("CPU_TIER")) if OS.get_environment("CPU_TIER") != "" else 0
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 20:
		await host.get_tree().process_frame
	if OS.get_environment("W147_PROF_PLAIN") != "1" and Game.has_method(&"set_low_plus"):
		Game.call(&"set_low_plus", true)
	var p := Game.player as Player
	var em := Game.enemies as EnemyManager
	em.patrol_groups().clear()
	em.clear()
	p.invuln = 1.0e6
	p.hp = p.max_hp
	p.teleport_to(Game.SPAWN)
	p.camera_rig.reset_view(-PI * 0.5, -0.1)
	p.yaw = -PI * 0.5
	var types: Array = [&"sentinel", &"operative", &"operative", &"sentinel", &"operative", &"striker"]
	for i in enemies_n:
		em.spawn(types[i % types.size()], Game.SPAWN + Vector3(14.0 + 3.0 * i, 0.0, -6.0 + 4.0 * i), true)
	Game.state = &"play"
	Input.action_press(&"move_forward")
	for i in 60:
		await host.get_tree().process_frame
	host.get_tree().physics_frame.connect(_on_phys)
	var times := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in frames_n + 30:
		if i % 20 == 0:
			_scan()
		if i == 30:
			sampling = true
			last = Time.get_ticks_usec()
		await host.get_tree().process_frame
		_run(proc, &"_process", us_proc, host.get_process_delta_time())
		if sampling:
			var now := Time.get_ticks_usec()
			times.append(float(now - last) / 1000.0)
			last = now
	sampling = false
	host.get_tree().physics_frame.disconnect(_on_phys)
	Input.action_release(&"move_forward")
	var sum := 0.0
	for t in times:
		sum += t
	var avg := sum / float(times.size())
	var rows: Array = []
	var keys := {}
	for k in us_proc:
		keys[k] = true
	for k in us_phys:
		keys[k] = true
	var total := 0.0
	for k in keys:
		var a := float(us_proc.get(k, 0.0)) / 1000.0 / float(frames_n)
		var b := float(us_phys.get(k, 0.0)) / 1000.0 / float(frames_n)
		rows.append([a + b, a, b, k])
		total += a + b
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var out: Array[String] = ["SCRIPT PROFILE tier %d low_plus %s, %d enemies, %d frames: frame %.2f ms, scripts %.2f ms (%.0f %%), %d nodes in _process, %d in _physics_process" % [Game.quality,
		str(Game.get(&"low_plus")), enemies_n, frames_n, avg, total, 100.0 * total / maxf(avg, 0.001), proc.size(), phys.size()], "   total   _process  _physics  nodes  script"]
	for r in rows.slice(0, 45):
		out.append("  %6.3f   %6.3f   %6.3f   %4d  %s" % [float(r[0]), float(r[1]), float(r[2]), int(n_nodes.get(r[3], 0)), str(r[3]).trim_prefix("res://")])
	for s in out:
		print(s)
	var f := OS.get_environment("W147_PROF_OUT")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		if fa != null:
			fa.store_string("\n".join(out) + "\n")
	TestLib.check(true, "profile ran")
