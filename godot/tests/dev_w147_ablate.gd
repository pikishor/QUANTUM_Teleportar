extends RefCounted
## w147 dev probe (not in the suite): WHERE does the CPU frame of a fight go, system by system, the untimed half included? The set-up of tests/cpu_probe.gd (the real
## main scene headless, LOW+, touch layout, 12 aware enemies, the hero walking; run with --fixed-fps 30 so a frame is two physics ticks). Then every autoload, every
## child of Main and every child of the World is switched off in turn (process_mode DISABLED) for W147_ABL_FRAMES frames and the frame time is read against the frames
## just before it. The saving is what that subtree costs in a frame (script + its share of the physics and the scene tree). A subtree that others wait on can read
## too high (their work stops too): the table is a map of where to look, not a bill.
##   tools/test.sh is too short for it; run: godot --headless --fixed-fps 30 --path . res://tests/runner.tscn -- --test=res://tests/dev_w147_ablate.gd --timeout=600
##   env W147_ABL_OUT=<file>, W147_ABL_FRAMES (default 40), CPU_ENEMIES (default 12)

var host: Node


func _median(n: int) -> float:
	var times := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in n:
		await host.get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
	times.sort()
	var keep := maxi(1, int(times.size() * 0.8))             # the mean of the fastest 80 %: a streaming hitch in the window does not decide the row
	var sum := 0.0
	for i in keep:
		sum += times[i]
	return sum / float(keep)


func run(h: Node) -> void:
	host = h
	Game.force_touch = true
	var frames_n := int(OS.get_environment("W147_ABL_FRAMES")) if OS.get_environment("W147_ABL_FRAMES") != "" else 40
	var enemies_n := int(OS.get_environment("CPU_ENEMIES")) if OS.get_environment("CPU_ENEMIES") != "" else 12
	seed(20260101)
	RenderRes.user_mode = -1
	RenderRes.gov_mode = -1
	Game.quality = 0
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 20:
		await host.get_tree().process_frame
	if Game.has_method(&"set_low_plus"):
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
	for i in 90:
		await host.get_tree().process_frame
	var cands: Array[Node] = []
	for n in host.get_tree().root.get_children():
		if n != host:
			cands.append(n)
	for n in main.get_children():
		cands.append(n)
	if Game.world != null:
		for n in Game.world.get_children():
			cands.append(n)
	var rows: Array = []
	var base_all := await _median(frames_n * 2)
	for n in cands:
		if not is_instance_valid(n) or n == p:
			continue
		var b := await _median(frames_n)
		var mode := n.process_mode
		n.process_mode = Node.PROCESS_MODE_DISABLED
		var off := await _median(frames_n)
		if is_instance_valid(n):
			n.process_mode = mode
		p.invuln = 1.0e6
		p.hp = p.max_hp
		rows.append([b - off, String(n.get_path()).trim_prefix("/root/"), b, off])
		for i in 6:
			await host.get_tree().process_frame
	# the hero last: his own tick (the camera and the weapon with him)
	var b2 := await _median(frames_n)
	var pm := p.process_mode
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var off2 := await _median(frames_n)
	p.process_mode = pm
	rows.append([b2 - off2, "Player", b2, off2])
	Input.action_release(&"move_forward")
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var out: Array[String] = ["ABLATION frame %.2f ms (mean of the fastest 80 %% of %d frames), %d enemies, LOW+; saving = frame before - frame with the subtree off" % [base_all, frames_n * 2, enemies_n]]
	for r in rows.slice(0, 30):
		out.append("  %6.2f ms  %-44s (%.2f -> %.2f)" % [float(r[0]), str(r[1]), float(r[2]), float(r[3])])
	out.append(PerfTimers.table())
	for s in out:
		print(s)
	var f := OS.get_environment("W147_ABL_OUT")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		if fa != null:
			fa.store_string("\n".join(out) + "\n")
	TestLib.check(true, "ablation ran")
