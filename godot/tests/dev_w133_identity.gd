extends RefCounted
## w133-identity PROBE (owner round 8 item 1). The real main scene as a phone (touch forced, reward cards on, 1200x540 = phone aspect), REAL fingers only (tests/w116_fingers.gd):
## walks the market street with the stick and the look swipe, gets into the starter car by USE and drives with GAS and the stick, then at the airport flies a helicopter (UP, stick)
## past the air traffic. tests/identity_watch_w133.gd logs every thing in view (frustum + 400 m) whose kind / colour / look changes.
## Run (minutes, not a suite test):  PROBE_Q=0 PROBE_SECS=60 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/dev_w133_identity.gd --timeout=900
## PROBE_PHASES=foot,drive,fly (default all). The set-up moves (the hero beside the car, at the airport, a helicopter on the apron) are set-up, every control is a finger.

const TIMEOUT_SECONDS := 140
const Fingers := preload("res://tests/w116_fingers.gd")
const Watch := preload("res://tests/identity_watch_w133.gd")
var host: Node
var fg: Fingers
var w: Watch


func _secs(s: float, act := Callable()) -> void:
	var t0 := Time.get_ticks_msec()
	var last := t0
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await host.get_tree().process_frame
		var now := Time.get_ticks_msec()
		var dt := float(now - last) / 1000.0 * Engine.time_scale
		last = now
		w.step(dt)
		if act.is_valid():
			act.call(float(now - t0) / 1000.0)


func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	host.get_tree().root.size = Vector2i(1200, 540)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	var q := int(OS.get_environment("PROBE_Q")) if OS.get_environment("PROBE_Q") != "" else 1
	Game.set_quality(q)
	await TestLib.frames(host, 30)
	if Encounters.current != null:
		Encounters.current.enabled = false
	fg = Fingers.new(host)
	w = Watch.new(host.get_tree())
	var secs := float(OS.get_environment("PROBE_SECS")) if OS.get_environment("PROBE_SECS") != "" else 40.0
	var phases := OS.get_environment("PROBE_PHASES") if OS.get_environment("PROBE_PHASES") != "" else "foot,drive,fly"
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	var tag := "Q%d" % q
	if "foot" in phases:
		await _secs(secs, func(t: float) -> void:
			var k := int(t / 6.0)
			fg.stick(Vector2(0.0, -1.0))
			if fmod(t, 6.0) < 0.05 and k > 0:
				fg.look(220.0 if k % 2 == 0 else -260.0, 0.0, 6))
		fg.up_all()
		print(w.report(tag + " foot"))
	if "drive" in phases and vm != null:
		var car := vm.starter
		if car == null or not is_instance_valid(car):
			car = vm.spawn_parked(&"sport", p.global_position + Vector3(4, 0, 0), 0.0)
		p.teleport_to(car.global_position + car.global_transform.basis.x * 2.4 + Vector3(0, 0.5, 0))      # set-up: the hero beside the car
		await _secs(0.6)
		var c0 := w.changes.size()
		var ok := fg.press(4, &"interact")
		await _secs(0.2)
		fg.up(4)
		await _secs(1.0)
		print("drive: in car %s" % str(ok and p.get(&"vehicle") != null))
		fg.press(5, &"move_forward")
		await _secs(secs * 1.5, func(t: float) -> void:
			var ph := fmod(t, 14.0)
			fg.stick(Vector2(-0.7 if ph > 9.0 and ph < 10.2 else (0.0 if ph < 12.0 else 0.6), 0.0) if ph > 9.0 else Vector2(0.0, -0.2)))
		fg.up_all()
		print(w.report(tag + " drive (from change %d)" % c0))
		if p.get(&"vehicle") != null:
			fg.press(4, &"interact")
			await _secs(0.2)
			fg.up(4)
			await _secs(1.0)
	if "fly" in phases and AirTraffic.instance != null:
		var at := AirTraffic.instance
		var st: Vector3 = Airport.to_world(at.flights[0].stand)
		p.teleport_to(st + Vector3(50, 1.0, 40))                                    # set-up: the hero on the apron by the gates
		await _secs(1.0)
		Engine.time_scale = 3.0                                                     # minutes of air traffic: the laps end, the next kinds come
		await _secs(secs * 0.6, func(t: float) -> void:
			if fmod(t, 5.0) < 0.05:
				fg.look(300.0, 0.0, 6))
		Engine.time_scale = 1.0
		var heli := vm.spawn_parked(&"heli", p.global_position + Vector3(6, 0, 0), 0.0)                      # set-up: a helicopter beside him
		await _secs(0.5)
		if heli != null:
			p.teleport_to(heli.global_position + Vector3(-3.0, 0.5, 0.0))
			await _secs(0.5)
			fg.press(4, &"interact")
			await _secs(0.2)
			fg.up(4)
			await _secs(1.0)
			fg.press(1, &"jump")
			await _secs(5.0)
			fg.up(1)
			Engine.time_scale = 2.0
			await _secs(secs, func(t: float) -> void:
				fg.stick(Vector2(0.4 if fmod(t, 16.0) > 10.0 else 0.0, -0.8)))
			Engine.time_scale = 1.0
			fg.up_all()
		print(w.report(tag + " fly"))
	print(w.report(tag + " ALL", 120))
	fg.up_all()
	Engine.time_scale = 1.0
	TestLib.check(true, "probe ran")
