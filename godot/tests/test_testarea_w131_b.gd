extends RefCounted
## WAVE 131 TEST GROUNDS, part B (part A: test_testarea_w131.gd), by REAL FINGERS on the real main scene (InputEventScreenTouch / Drag, window coordinates), Game.force_touch on,
## the phone-only layers on (CrateReveal._quiet = 0): FAST TRAVEL from the city's QUANTUM PAD to the grounds (the TEST GROUNDS button heads the list); the VEHICLE TRACK (a lap in a car:
## GAS held by a finger crosses the start line, the lap clock runs, END brings the hero back on foot and the car goes); the TANK COURSE (a tank, GAS, the flag marker, END); the AIR COURSE
## (a helicopter on the pad: the stick lifts it off, DOWN sets it back on the pad = a landing readout; END); a plane on the strip; the SNAKE COURSE (START, a gate counts, END).
## Run: tools/test.sh tests/test_testarea_w131_b.gd      (W131T_OLD=1: the old game without the grounds: every check fails)

const TIMEOUT_SECONDS := 140
const D := preload("res://scripts/testarea/test_area_data.gd")
const Fingers := preload("res://tests/w116_fingers.gd")
var host: Node
var ta: TestArea
var fg: Fingers


func _tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = host.get_tree().root.get_final_transform() * pos
		e.pressed = down
		Input.parse_input_event(e)
		for i in 2:
			await host.get_tree().physics_frame
			await host.get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await host.get_tree().physics_frame


func _until(cond: Callable, s := 4.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		if cond.call():
			return true
		await host.get_tree().physics_frame
	return bool(cond.call())


func _press(id: String) -> bool:
	if ta == null or not ta.buttons.has(id):
		return false
	var b := ta.buttons[id] as Button
	if not is_instance_valid(b) or not b.is_visible_in_tree():
		return false
	await _tap(b.get_global_rect().get_center())
	await TestLib.frames(host, 3)
	return true


func _panel(id: StringName) -> bool:
	return await _until(func() -> bool: return ta != null and ta.station == id and not ta.buttons.is_empty(), 4.0)


func _end_by_finger() -> bool:
	var b := ta.end_button()
	if b == null:
		return false
	await _tap(b.get_global_rect().get_center())
	await TestLib.frames(host, 4)
	return ta.run == &""


## Holds a touch HUD button (by its action) for `s` seconds.
func _hold(action: StringName, s: float) -> bool:
	var ok := fg.press(4, action)
	await _secs(s)
	fg.up(4)
	await TestLib.frames(host, 2)
	return ok


func _goto(id: StringName) -> bool:
	ta.go_station(&"hub")                                     # (HUB is checked by fingers in part A)
	if not await _panel(&"hub"):
		return false
	return await _press("go_" + String(id)) and await _panel(id)


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.state = &"menu"
	TestLib.check(DemoMode.enter(), "demo mode is on")
	await TestLib.frames(host, 10)
	Game.state = &"play"
	await TestLib.frames(host, 4)
	if Encounters.current != null:
		Encounters.current.enabled = false
	ta = TestArea.instance
	fg = Fingers.new(host)
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	# --- fast travel: the city hub's QUANTUM PAD lists the grounds first; a finger on it goes there
	var rt := host.get_tree().root.find_child("RoamTravel", true, false) as RoamTravel
	var hub := RoamData.pad(&"hub")
	TestLib.check(not RoamData.pad(&"testarea").is_empty() and D.inside((RoamData.pad(&"testarea")["pos"] as Vector3).x, (RoamData.pad(&"testarea")["pos"] as Vector3).z), "the grounds have a QUANTUM PAD on the island")
	if rt == null or hub.is_empty() or ta == null:
		await _end(main)
		return
	p.teleport_to((hub["pos"] as Vector3) + Vector3(0.0, 0.5, 0.0))                  # set-up: the hero walks onto the city's pad
	var opened := await _until(func() -> bool: return rt.panel_open, 5.0)
	var tb: Button = rt._buttons.get(&"testarea") as Button
	TestLib.check(opened and tb != null and rt.destinations(&"hub")[0]["id"] == &"testarea", "standing on the city pad, the travel list has TEST GROUNDS at the top")
	if tb != null:
		await _tap(tb.get_global_rect().get_center())
	await _secs(1.0)
	TestLib.check(D.inside(p.global_position.x, p.global_position.z), "a finger on TEST GROUNDS teleports the hero to the island (%s)" % str(p.global_position))
	await _secs(0.5)
	# --- the vehicle track
	TestLib.check(await _goto(&"track"), "GO: VEHICLE TRACK opens the track panel")
	TestLib.check(await _press("track_sport") and ta.run == &"track" and p.vehicle != null and ta.end_button() != null, "LAP IN A SPORT CAR by a finger: the hero sits in it on the grid, the END strip is up")
	var car := p.vehicle as Vehicle
	var pos0 := car.global_position
	var gas := fg.press(4, &"move_forward")
	var jumped := await _until(func() -> bool: return ta.jumps > 0, 14.0)
	var top := car.speed
	fg.up(4)
	await TestLib.frames(host, 2)
	TestLib.check(gas and car.global_position.distance_to(pos0) > 20.0, "GAS held by a finger drives it (%.0f m, %.1f m/s)" % [car.global_position.distance_to(pos0), top])
	TestLib.check(ta.next_i >= 1 and ta._lap_started and ta.lap_t > 0.0, "it crossed the start line: the lap clock runs (%.1f s, gate %d)" % [ta.lap_t, ta.next_i])
	TestLib.check(jumped and ta.run_text().contains("JUMPS 1"), "up the first ramp at speed: a JUMP, counted on the strip (%s)" % ta.run_text().replace("\n", " / "))
	TestLib.check(ta.run_text().contains("LAP 1"), "the strip reads %s" % ta.run_text().replace("\n", " / "))
	TestLib.check(await _end_by_finger() and p.vehicle == null and not car.active, "END by a finger: the hero is out on foot and the car is gone")
	TestLib.check(_near_kiosk(&"track", 12.0), "the hero stands by the track kiosk again")
	# --- the tank course
	TestLib.check(await _goto(&"tank"), "GO: TANK COURSE opens its panel")
	TestLib.check(await _press("tank_tank") and ta.run == &"tank" and p.vehicle != null and (p.vehicle as Vehicle).cls == &"tank", "DRIVE A TANK by a finger: the hero is in a tank")
	var tank := p.vehicle as Vehicle
	var t0 := tank.global_position
	fg.stick(Vector2(0.0, -1.0))
	await _secs(3.0)
	fg.stick(Vector2.ZERO)
	TestLib.check(tank.global_position.distance_to(t0) > 3.0 and ta._marker.visible, "the stick drives the tank (%.1f m) and the next flag is marked" % tank.global_position.distance_to(t0))
	var use_ok := fg.press(4, &"interact")
	await TestLib.frames(host, 3)
	fg.up(4)
	var out := await _until(func() -> bool: return p.vehicle == null and ta.run == &"", 4.0)
	TestLib.check(use_ok and out and tank.active and is_instance_valid(tank), "USE by a finger: the hero climbs out, the run ends and the tank stays where he left it")
	ta.go_station(&"hub")
	# --- the air course: a helicopter
	TestLib.check(await _goto(&"air"), "GO: AIR COURSE opens its panel")
	TestLib.check(await _press("heli_heli") and ta.run == &"heli" and p.vehicle != null and (p.vehicle as Vehicle).craft != null, "RINGS: HELICOPTER by a finger: the hero sits in a helicopter on the pad")
	var heli := p.vehicle as Vehicle
	var y0 := heli.global_position.y
	var lift := fg.press(1, &"jump")
	var up := await _until(func() -> bool: return heli.craft.airborne and heli.global_position.y > y0 + 6.0, 12.0)
	fg.up(1)
	TestLib.check(lift and up, "UP held by a finger lifts it off (%.1f m up)" % (heli.global_position.y - y0))
	TestLib.check(ta._marker.visible and ta.run_text().contains("RINGS 0 / 10"), "the first ring is marked, the strip counts the rings")
	var down := fg.press(1, &"crouch")
	var landed := await _until(func() -> bool: return ta.landed, 25.0)
	fg.up(1)
	TestLib.check(down and landed and ta.touchdown.contains("PAD"), "DOWN held by a finger sets it back on the pad: a landing readout (%s)" % ta.touchdown)
	TestLib.check(await _end_by_finger() and p.vehicle == null and not heli.active, "END by a finger ends the air run, the helicopter goes")
	# --- a plane on the strip
	TestLib.check(ta.station == &"" and await _goto(&"air") and await _press("plane_plane") and ta.run == &"plane" and p.vehicle != null, "RINGS: PLANE by a finger: the hero sits in a plane")
	var pl := p.vehicle as Vehicle
	var pl_l := D.local(pl.global_position)
	TestLib.check(absf(pl_l.y - D.STRIP_C.y) < D.STRIP_W * 0.5 and pl.forward().x > 0.9, "it waits on the strip, nose along it (%s)" % str(pl_l))
	TestLib.check(await _end_by_finger() and p.vehicle == null, "END by a finger ends the plane run")
	# --- the snake course
	TestLib.check(await _goto(&"snake") and await _press("snake_start") and ta.run == &"snake", "START THE COURSE by a finger starts the snake course")
	var g: Vector4 = D.snake_gates()[0]
	p.teleport_to(Vector3(D.CENTRE.x + g.x, D.DECK_Y + g.z, D.CENTRE.y + g.y))      # set-up: the hero flies through the first gate (the swing itself is tested in test_swing / wave 117)
	TestLib.check(await _until(func() -> bool: return ta.next_i == 1, 2.0) and ta.run_text().contains("GATES 1 / 6"), "passing gate 1 counts it (%s)" % ta.run_text().replace("\n", " / "))
	var anch := 0
	for pyl in D.PYLONS:
		var q := PhysicsRayQueryParameters3D.create(Vector3(D.CENTRE.x + pyl.x - 12.0, D.DECK_Y + pyl.z * 0.7, D.CENTRE.y + pyl.y), Vector3(D.CENTRE.x + pyl.x, D.DECK_Y + pyl.z * 0.7, D.CENTRE.y + pyl.y), Game.L_WORLD)
		if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			anch += 1
	TestLib.check(anch == D.PYLONS.size(), "every pylon is solid on the world layer (the snakes anchor on it): %d of %d" % [anch, D.PYLONS.size()])
	TestLib.check(await _end_by_finger(), "END by a finger ends the snake course")
	await _end(main)


func _near_kiosk(id: StringName, r: float) -> bool:
	var p := Game.player as Player
	var k := D.world(D.kiosk(id))
	return Vector2(p.global_position.x - k.x, p.global_position.z - k.z).length() < r


func _end(main: Node) -> void:
	if fg != null:
		fg.up_all()
	if ta != null:
		ta._end_run(false)
		ta._close_panel()
	DemoMode.quit()
	TestMode.reset_toggles()
	CrateReveal._quiet = -1
	Game.force_touch = false
	Game.state = &"menu"
	main.queue_free()
	await TestLib.frames(host, 2)
