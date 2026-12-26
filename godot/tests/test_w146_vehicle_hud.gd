extends RefCounted
## WAVE 146 THE HELI AND TANK HUD ARE TRIMMED LIKE THE ON-FOOT MORE TRAY (score_w145: "Controls 7 ... Not higher: the heli / plane and tank HUDs still show 8 to 10 discs").
## The real main scene as a phone (844x390), REAL touch events only (tests/touch_audit_lib.gd: InputEventScreenTouch). For a GUNSHIP (helicopter) and a TANK:
##   V1 ENTER by finger boards it; the first frame shows the whole set, the rare extras included (gunship: VIEW and ARMS; tank: VIEW, SHELL and ARMS), so they are seen and learned
##   V2 [old fails] w148 (the tray must not depend on a timer; was "folded after 12 s"): 14 s with no finger down the extras are all still there; the first push of the stick
##      folds them into MORE: fewer discs; FIRE, the second arm, UP / DOWN or BRAKE, EXIT, FLARE / SMOKE, MORE and PAUSE are all still there (nothing a fight needs is folded)
##      w149 CI: PULSE is not one of them by the clock but by its own rule (Pulse.near: something to use it on within reach). A Vael near at boarding and gone 14 s later is no
##      folded button, so PULSE is judged by that rule, both ways: with a target beside the folded HUD it must be on screen, without one it must not
##   V3 nothing is lost: a finger on MORE brings every extra back, and a finger on ARMS picks the next arm, a finger on VIEW changes the view
##   V4 [old fails] w148 (was "folds after 8 s"): a tray nobody touches is still open 10 s later, and the next push of the stick folds it
##   V5 a car keeps its set (VIEW stays on screen long after boarding: the owner's seven circles)
## W146V_OLD=1 (the wave 145 HUD): V2 and V4 fail.
## Run: tools/test.sh tests/test_w146_vehicle_hud.gd      frames: C_SHOTS=<dir> under xvfb (w146_vhud_*.jpg)
const TIMEOUT_SECONDS := 300
const WAIT_EXTRAS := 14.0
const WAIT_TRAY := 10.0
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
const WIDTH := {&"tank": 3.3, &"gunship": 5.2, &"sedan": 1.9}
const KEEP := {&"gunship": ["fire", "aim", "jump", "crouch", "interact", "flare", "more", "pause"], &"tank": ["fire", "aim", "jump", "interact", "flare", "more", "pause"]}
const EXTRAS := {&"gunship": ["veh_view", "ammo_type"], &"tank": ["veh_view", "ammo_type", "arms_next"]}
var a
var p: Player
var shots := ""


func _shot(name: String) -> void:
	if shots == "":
		return
	await a.frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = a.root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w146_vhud_%s.jpg" % [shots, name], 0.88)


func _discs() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in a.touch_controls():
		if c["kind"] == "disc":
			out.append(String(c["id"]))
	return out


func _seconds(s: float) -> void:
	await a.host.get_tree().create_timer(s, false).timeout


## The left thumb pushes the stick a little forward for a quarter of a second and lifts (a real finger).
func _drive_push() -> void:
	var from: Vector2 = a.vp() * Vector2(0.18, 0.7)
	a.finger_down(from, 0)
	await a.pframes(3)
	a.finger_move(from + Vector2(0.0, -a.px(60.0)), 0)
	await a.pframes(12)
	a.finger_up(0)
	await a.pframes(6)


func _spawn(kind: StringName) -> Vehicle:
	var vm := Game.vehicles as VehicleManager
	DemoMenu.spawn_vehicle(kind)
	var best: Vehicle = null
	for v: Vehicle in vm.list:
		if is_instance_valid(v) and v.kind == kind and (best == null or v.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = v
	return best


func _board(v: Vehicle) -> bool:
	p.global_position = v.global_position + v.global_transform.basis.x * (float(WIDTH.get(v.kind, 2.0)) * 0.5 + 1.2) + Vector3(0, 0.3, 0)
	var vm := Game.vehicles as VehicleManager
	for o: Vehicle in vm.list.duplicate():                     # set-up: a passing street car must not be the nearest door (ENTER boards the nearest)
		if is_instance_valid(o) and o != v and o.global_position.distance_to(p.global_position) < 16.0:
			vm._release(o)
	await a.until(func() -> bool: return not a.hud_button("interact").is_empty(), 200)
	for k in 3:
		if p.vehicle == null and not a.hud_button("interact").is_empty():
			await a.tap_hud("interact", 6)
			await a.until(func() -> bool: return p.vehicle != null, 120)
	await a.pframes(6)
	return p.vehicle == v


func _leave(v: Vehicle) -> void:
	var vm := Game.vehicles as VehicleManager
	if p.vehicle != null:
		vm.exit_vehicle()
	await a.pframes(10)
	if is_instance_valid(v):
		vm._release(v)
	await a.pframes(4)


func run(h: Node) -> void:
	a = Audit.new()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var ok: bool = await a.boot(h, "w146vhud")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	var board := (Game.missions as Missions).board
	board.auto_open = false
	board.first_pending = false
	var god_was: bool = TestMode.god
	TestMode.god = true
	p = Game.player as Player
	(Game.enemies as EnemyManager).clear()
	await a.frames(20)
	for kind: StringName in [&"gunship", &"tank"]:
		await _craft(kind)
	# V5 a car keeps its set
	p.teleport_to(STREET + Vector3(0, 0.5, 0))
	await a.pframes(20)
	var car := _spawn(&"sedan")
	if car != null and await _board(car):
		await _seconds(1.0)
		await _drive_push()
		var ids := _discs()
		TestLib.check(ids.has("veh_view") and ids.has("horn") and ids.has("more"), "V5 a car keeps VIEW, HORN and MORE on screen after a drive input (%s)" % [", ".join(ids)])
		await _leave(car)
	else:
		TestLib.check(false, "V5 a sedan to drive")
	TestMode.god = god_was
	await a.shutdown()


## w149 CI: is the PULSE disc right for this moment (on screen when, and only when, there is something to use it on)?
func _pulse_right(ids: Array[String]) -> bool:
	return ids.has("pulse") == Pulse.of_hero().near()


## A PULSE target (a sealed lock's group) beside the vehicle.
func _pulse_target() -> Node3D:
	var n := Node3D.new()
	n.add_to_group(&"pulse_target")
	(Game.world as Node).add_child(n)
	n.global_position = p.vehicle.global_position + Vector3(0.0, 1.0, 6.0)
	return n


func _craft(kind: StringName) -> void:
	var tc: TouchControls = a.tc
	p.teleport_to(STREET + Vector3(0, 0.5, 0))
	p.camera_rig.reset_view(-PI * 0.5, 0.05)
	await a.pframes(20)
	var v := _spawn(kind)
	TestLib.check(v != null, "a %s to board" % kind)
	if v == null:
		return
	var boarded: bool = await _board(v)
	TestLib.check(boarded, "V1 ENTER by finger boards the %s (in %s)" % [kind, str(p.vehicle.kind) if p.vehicle != null else "nothing"])
	if not boarded:
		await _leave(v)
		return
	var target: Node3D = null
	if kind == &"tank":                                     # set-up: something to PULSE is near on the first frame and gone during the wait (CI had a Vael there: the race, every run)
		target = _pulse_target()
		await a.until(func() -> bool: return Pulse.of_hero().near(), 60)
	var first := _discs()
	if target != null:
		TestLib.check(first.has("pulse"), "V1 with a target beside the tank PULSE is on screen")
		target.free()
	var ex: Array = EXTRAS[kind]
	var has_ex := true
	for id: String in ex:
		has_ex = has_ex and first.has(id)
	TestLib.check(has_ex, "V1 the %s's first frame shows its extras %s (%d discs: %s)" % [kind, str(ex), first.size(), ", ".join(first)])
	await _shot("%s_0_board" % kind)
	# V2 the extras fold on the first drive input, not on a clock
	await _seconds(WAIT_EXTRAS)
	var waited := _discs()
	var still_there := true
	for id: String in ex:
		still_there = still_there and waited.has(id)
	TestLib.check(still_there, "V2 [old fails] %.0f s with no finger down the %s's extras are still on screen (%s)" % [WAIT_EXTRAS, kind, ", ".join(waited)])
	await _drive_push()
	var base := _discs()
	var pulse_ok := _pulse_right(base)
	var none_ex := true
	for id: String in ex:
		none_ex = none_ex and not base.has(id)
	var keep_ok := true
	var missing: Array[String] = []
	for id: String in first:                                # every disc of the first frame that is not an extra is still there
		if id != "pulse" and not ex.has(id) and not base.has(id):
			keep_ok = false
			missing.append(id)
	for id: String in KEEP[kind]:
		if not base.has(id) and not missing.has(id) and first.has(id):
			keep_ok = false
			missing.append(id)
	TestLib.check(none_ex and base.filter(func(i: String) -> bool: return i != "pulse").size() <= first.filter(func(i: String) -> bool: return i != "pulse").size() - ex.size(),
		"V2 the first push of the stick folded the %s's extras into MORE: %d discs (was %d): %s" % [kind, base.size(), first.size(), ", ".join(base)])
	TestLib.check(keep_ok, "V2 nothing a fight needs is folded in the %s (missing: %s)" % [kind, str(missing)])
	TestLib.check(pulse_ok, "V2 PULSE follows its target, not the fold, in the %s" % kind)
	if kind == &"tank":
		target = _pulse_target()
		await a.until(func() -> bool: return Pulse.of_hero().near(), 60)
		var with := _discs()
		var from := p.vehicle.global_position
		var casts0 := Pulse.of_hero().casts
		var tapped: bool = await a.tap_hud("pulse")
		await a.pframes(40)
		TestLib.check(tapped and Pulse.of_hero().casts == casts0 + 1 and p.vehicle.global_position.distance_to(from) < 20.0,
			"V2 [w149 CI, old fails] a finger on PULSE in the tank pulses round it (%d cast; the old code jumped it 130 m: moved %.0f m)" % [Pulse.of_hero().casts - casts0, p.vehicle.global_position.distance_to(from)])
		TestLib.check(with.has("pulse") and not with.has("arms_next"), "V2 [w149 CI, old fails] a target beside the folded tank HUD brings PULSE back without MORE (%s)" % ", ".join(with))
		target.free()
		await a.pframes(30)
	await _shot("%s_1_base" % kind)
	# V3 MORE brings them back, and they work
	TestLib.check(await a.tap_hud("more"), "V3 MORE takes a finger in the %s" % kind)
	await a.pframes(3)
	var open := _discs()
	var back_ok := true
	for id: String in ex:
		back_ok = back_ok and open.has(id)
	TestLib.check(tc.more_open and back_ok, "V3 a finger on MORE brings every %s extra back (%s)" % [kind, ", ".join(open)])
	await _shot("%s_2_tray" % kind)
	var arms_id := "arms_next" if kind == &"tank" else "ammo_type"
	var vw: Object = v.get("weapons")
	var arms_obj: Object = (vw.get("tarms") if kind == &"tank" else vw.get("arms")) if vw != null else null
	var cur0: Variant = arms_obj.call(&"current") if arms_obj != null and arms_obj.has_method(&"current") else null
	TestLib.check(await a.tap_hud(arms_id, 4), "V3 ARMS takes a finger from the tray")
	await a.pframes(6)
	var cur1: Variant = arms_obj.call(&"current") if arms_obj != null and arms_obj.has_method(&"current") else null
	TestLib.check(cur0 != null and cur1 != cur0, "V3 the finger on ARMS picked the next arm of the %s (%s -> %s)" % [kind, str(cur0), str(cur1)])
	var view0 := p.camera_rig.veh_view
	TestLib.check(await a.tap_hud("veh_view", 4), "V3 VIEW takes a finger from the tray")
	await a.pframes(6)
	TestLib.check(p.camera_rig.veh_view != view0, "V3 the finger on VIEW changed the %s view (%d -> %d)" % [kind, view0, p.camera_rig.veh_view])
	if p.camera_rig.veh_view != view0:
		p.camera_rig.veh_view = view0
	# V4 the tray waits for a finger, then a drive input folds it
	var f0 := tc.more_folds
	await _seconds(WAIT_TRAY)
	var idle := _discs()
	var still := true
	for id: String in ex:
		still = still and idle.has(id)
	TestLib.check(tc.more_open and still, "V4 [old fails] %.0f s untouched, the %s's tray is still open (%s)" % [WAIT_TRAY, kind, ", ".join(idle)])
	await _drive_push()
	var after := _discs()
	var folded := true
	for id: String in ex:
		folded = folded and not after.has(id)
	TestLib.check(not tc.more_open and tc.more_folds > f0 and folded, "V4 the next push of the stick folds the %s's tray (%d discs: %s)" % [kind, after.size(), ", ".join(after)])
	await _leave(v)
