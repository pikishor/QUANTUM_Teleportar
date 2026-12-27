extends RefCounted
## w149-speed probe (not a suite test): WHERE the CPU frame of the 12-enemy fight goes, by knock-out. The engine binary has no symbols and the script profiler shows no
## big function any more (w148), so the frame is measured with one part of the game switched off at a time: the difference to the full frame is what that part costs
## (its scripts AND the engine work it causes: transforms, physics queries, skeletons). Set-up as tests/cpu_probe.gd (headless, --fixed-fps 30, LOW+, touch layout).
## Measured: the MAIN THREAD's CPU time per frame (/proc/self/task/<pid>/stat, 10 ms ticks over K_FRAMES frames) and the wall time; the first is what a quota or a busy
## neighbour does not change. Run:  CPU_LOWPLUS=1 CPU_ENEMIES=12 godot --headless --fixed-fps 30 --path . res://tests/runner.tscn -- --test=res://tests/dev_w149_cpu_knock.gd --timeout=880 --quality=0 --low-plus
##   K_FRAMES=n (default 150)   K_ONLY=a,b   knock-outs by name
const TIMEOUT_SECONDS := 880

var host: Node
var frames_n := 150


static func main_ticks() -> int:
	var f := FileAccess.open("/proc/self/task/%d/stat" % OS.get_process_id(), FileAccess.READ)
	if f == null:
		return 0
	var parts := f.get_line().get_slice(") ", 1).split(" ")
	return int(parts[11]) + int(parts[12])


static func all_ticks() -> int:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return 0
	var parts := f.get_line().get_slice(") ", 1).split(" ")
	return int(parts[11]) + int(parts[12])


func _measure() -> Array:
	for i in 12:
		await host.get_tree().process_frame
	var c0 := main_ticks()
	var a0 := all_ticks()
	var t0 := Time.get_ticks_usec()
	var ph := 0.0
	var pr := 0.0
	for i in frames_n:
		await host.get_tree().process_frame
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		pr += Performance.get_monitor(Performance.TIME_PROCESS)
	return [float(main_ticks() - c0) * 10.0 / float(frames_n), float(all_ticks() - a0) * 10.0 / float(frames_n), float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames_n),
		ph * 1000.0 / float(frames_n), pr * 1000.0 / float(frames_n)]


func _find(cls: String) -> Array:
	return host.get_tree().root.find_children("*", cls, true, false)


func run(h: Node) -> void:
	host = h
	if OS.get_environment("K_FRAMES") != "":
		frames_n = int(OS.get_environment("K_FRAMES"))
	Game.force_touch = true
	UiUtil.display_cache = true
	LowPlus.throttle = true
	var enemies_n := int(OS.get_environment("CPU_ENEMIES")) if OS.get_environment("CPU_ENEMIES") != "" else 12
	seed(20260101)
	RenderRes.user_mode = -1
	RenderRes.gov_mode = -1
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 20:
		await host.get_tree().process_frame
	if OS.get_environment("CPU_LOWPLUS") != "":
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
	for i in 90:
		await host.get_tree().process_frame
	# the knock-outs: name -> [nodes to stop (process_mode DISABLED), or a Callable pair]
	var world: Node = Game.world
	var kos: Array = []
	kos.append(["(full frame)", []])
	kos.append(["(full frame again)", []])
	for c in main.get_children():
		kos.append(["main/" + str(c.name), [c]])
	if world != null:
		for c in world.get_children():
			kos.append(["world/" + str(c.name), [c]])
	kos.append(["all AnimationMixer", _find("AnimationMixer")])
	kos.append(["all Skeleton3D", _find("Skeleton3D")])
	kos.append(["all CanvasLayer", _find("CanvasLayer")])
	kos.append(["all AudioStreamPlayer*", _find("AudioStreamPlayer") + _find("AudioStreamPlayer3D")])
	kos.append(["(full frame, end)", []])
	var only := OS.get_environment("K_ONLY")
	var base := 0.0
	var rows: Array = []
	for ko: Array in kos:
		if only != "" and not str(ko[0]).begins_with("(") and not only.split(",").has(str(ko[0])):
			continue
		var saved: Array = []
		for n: Node in ko[1]:
			if is_instance_valid(n) and n != p.get_parent() and not (n is Player):
				saved.append([n, n.process_mode])
				n.process_mode = Node.PROCESS_MODE_DISABLED
		var m: Array = await _measure()
		for s: Array in saved:
			if is_instance_valid(s[0]):
				(s[0] as Node).process_mode = s[1]
		for i in 6:
			await host.get_tree().process_frame
		if base == 0.0:
			base = float(m[0])
		rows.append([base - float(m[0]), ko[0], m])
		print("KNOCK %-34s main %.2f ms (%+.2f)  all threads %.2f  wall %.2f  physics %.2f  process %.2f  [%d nodes off]" % [ko[0], m[0], float(m[0]) - base, m[1], m[2], m[3], m[4], saved.size()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("KNOCK SORTED (main-thread ms a frame saved by switching the part off; the full frame is %.2f ms)" % base)
	for r: Array in rows:
		if absf(float(r[0])) >= 0.15:
			print("  %+6.2f  %s" % [-float(r[0]), r[1]])
	TestLib.check(true, "knock-out table printed")
