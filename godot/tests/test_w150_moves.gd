extends RefCounted
## Wave 150, the moves in the blink of an eye, by real touches at 844x390 in the real game (main.tscn): TELEPORT tap and hold, no press lost between swing, blink, fly and slam, few buttons on foot, the POWERS
## wheel (hold, slide, release, slow time, every power and snake type). W150H_OLD=1 is the wave 149 layout: M1 to M5 fail there. Run: tools/test.sh tests/test_w150_moves.gd
const TIMEOUT_SECONDS := 140

var host: Node
var root: Window
var hud: Hud
var tc: TouchControls
var p: Player


func _touch(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func _drag(i: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = to
	e.relative = to - from
	root.push_input(e, true)


func _ticks(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await host.get_tree().process_frame


func _at(action: StringName) -> Vector2:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == action and tc.button_visible(b):
			return tc._button_center(b)
	return Vector2.INF


func _tap(action: StringName, i := 3) -> bool:
	var at := _at(action)
	if not at.is_finite():
		return false
	_touch(i, at, true)
	await _ticks(3)
	_touch(i, at, false)
	await _ticks(3)
	return true


func _shown() -> Array[StringName]:
	var out: Array[StringName] = []
	for b: Dictionary in TouchControls.BUTTONS:
		if tc.button_visible(b):
			out.append(b["action"])
	return out


func _street() -> void:
	p.snake.cancel()
	p.teleport_to(Game.SPAWN + Vector3(0.0, 0.1, 0.0))
	p.camera_rig.yaw = 0.0
	p.camera_rig.pitch = -0.02
	p.energy = p.max_energy
	p.snake.energy = SnakePower.max_energy()
	p.velocity = Vector3.ZERO
	await _ticks(20)


func run(h: Node) -> void:
	host = h
	root = h.get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(844, 390)
	Game.force_touch = true
	Game.autostart = true
	Difficulty.set_mode(0)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await _ticks(20)
	hud = h.get_tree().get_first_node_in_group(&"hud") as Hud
	tc = hud.touch as TouchControls
	p = Game.player as Player
	tc.controls_on = true
	tc.touch_capable = true
	SnakeTraversal.split_buttons = true
	if is_instance_valid(Game.enemies):
		(Game.enemies as EnemyManager).set_process(false)
		(Game.enemies as EnemyManager).clear()
	Game.state = &"play"
	await _street()
	# --- M1 few buttons at rest
	var rest := _shown()
	TestLib.check(rest.size() <= 9 and rest.has(&"teleport_now") and rest.has(&"fire") and rest.has(&"jump") and rest.has(&"snake") and rest.has(&"ability"),
		"M1 on foot at rest: %d buttons (wave 149: 12 and more) %s" % [rest.size(), str(rest)])
	var tp := {}
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == &"teleport_now":
			tp = b
	TestLib.check(not tp.is_empty() and tc.draw_radius(tp) * 2.0 >= 72.0 and tc._button_center(tp).x > 844.0 * 0.6 and tc._button_center(tp).y > 390.0 * 0.6, "M1 TELEPORT is large (%.0f px across) under the right thumb" % (tc.draw_radius(tp) * 2.0))
	# --- M2 a tap: there at once, where he looks; running: where he runs
	var from := p.global_position
	var t0 := Engine.get_physics_frames()
	await _tap(&"teleport_now")
	var took := Engine.get_physics_frames() - t0
	var d := p.global_position - from
	TestLib.check(p.quick_blink.count == 1 and d.length() > 8.0 and took <= 12, "M2 one tap moved him %.1f m in %d ticks (wave 149: a tap only threw a marker)" % [d.length(), took])
	await _street()
	var stick := Vector2(110.0, 300.0)
	_touch(0, stick, true)
	_drag(0, stick, stick + Vector2(60.0, 0.0))
	await _ticks(15)
	from = p.global_position
	await _tap(&"teleport_now")
	d = p.global_position - from
	TestLib.check(d.x > 6.0 and absf(d.z) < d.x * 0.5, "M2 running right, a tap takes him right (%s)" % str(d.snapped(Vector3.ONE * 0.1)))
	TestLib.check(Vector2(p.velocity.x, p.velocity.z).length() > 5.0, "M2 and he keeps running (%.1f m/s)" % Vector2(p.velocity.x, p.velocity.z).length())
	_touch(0, stick, false)
	# two taps in a quarter of a second: both count
	await _street()
	var n0 := p.quick_blink.count
	for k in 3:
		var at := _at(&"teleport_now")
		_touch(3, at, true)
		await _ticks(2)
		_touch(3, at, false)
		await _ticks(5)
	await _ticks(20)
	TestLib.check(p.quick_blink.count == n0 + 3, "M2 three fast taps are three blinks (%d)" % (p.quick_blink.count - n0))
	# a hold aims further
	await _street()
	from = p.global_position
	var at2 := _at(&"teleport_now")
	_touch(3, at2, true)
	await _wait(0.45)
	TestLib.check(p.quick_blink.held and (p.quantum as Quantum).aiming, "M2 holding it aims (slow motion and the marker)")
	_touch(3, at2, false)
	await _ticks(8)
	TestLib.check(p.global_position.distance_to(from) > 15.0, "M2 let go: %.0f m, further than a tap" % p.global_position.distance_to(from))
	# --- M3 the chain: jump, blink, fly, blink, slam
	await _street()
	await _tap(&"jump")
	await _ticks(10)
	var air := _shown()
	TestLib.check(air.has(&"slam_now") and air.has(&"fly"), "M3 in the air SLAM and FLY are there %s" % str(air))
	n0 = p.quick_blink.count
	await _tap(&"teleport_now")
	TestLib.check(p.quick_blink.count == n0 + 1, "M3 a blink out of a jump")
	await _tap(&"jump")
	await _ticks(10)
	await _tap(&"fly")
	await _ticks(10)
	TestLib.check(p.snake.mode == SnakeTraversal.Mode.FLY, "M3 FLY takes off (%s)" % p.snake.mode_name())
	await _ticks(20)
	p.global_position = Vector3(-60.0, 40.0, 0.0)                 # along the street, over its signs and cables
	p.camera_rig.yaw = -PI * 0.5
	await _ticks(10)
	from = p.global_position
	await _tap(&"teleport_now")
	TestLib.check(p.global_position.distance_to(from) > 12.0 and p.snake.mode == SnakeTraversal.Mode.FLY, "M3 a blink in flight: %.0f m on and still flying (from %s to %s, %s, %d blinks, shown %s, held %s, energy %.0f)" % [p.global_position.distance_to(from), str(from.round()), str(p.global_position.round()), p.snake.mode_name(), p.quick_blink.count, str(_at(&"teleport_now")), p.quick_blink.held, p.energy])
	var s0 := p.verbs.slams
	await _tap(&"slam_now")
	TestLib.check(p.verbs.slams == s0 + 1 and p.snake.mode == SnakeTraversal.Mode.NONE, "M3 SLAM out of the flight (wave 149: CROUCH only went down)")
	await _ticks(120)
	TestLib.check(p.is_on_floor() or p.global_position.y < from.y - 5.0, "M3 and he is down")
	# a slam pressed too early waits
	await _street()
	s0 = p.verbs.slams
	Input.action_press(&"jump")
	await _ticks(3)
	Input.action_press(&"slam_now")
	await _ticks(2)
	Input.action_release(&"slam_now")
	Input.action_release(&"jump")
	await _ticks(25)
	TestLib.check(p.verbs.slams == s0 + 1, "M3 a SLAM pressed as he leaves the ground is not lost")
	# running at a wall: up it
	# --- M4 the wheel
	await _street()
	var ab := _at(&"ability")
	_touch(3, ab, true)
	await _ticks(2)
	TestLib.check(tc.wheel.is_open and tc.wheel.kind == &"power" and Engine.time_scale < 0.5, "M4 POWERS: the wheel is up and the world is slow (x%.2f)" % Engine.time_scale)
	var ids := {}
	for it: Dictionary in tc.wheel.items:
		ids[it["id"]] = true
	var types := 0
	for sp: StringName in SnakeBlasts.SPECIES:
		types += 1 if ids.has(sp) else 0
	var all := ids.duplicate()
	for pg: StringName in [&"verbs", &"bombs"]:
		for it: Dictionary in PowerCatalog.wheel_items(pg):
			all[it["id"]] = true
	var missing: Array = []
	for id: StringName in [&"superpose", &"entangle", &"collapse", &"shield", &"slip", &"arc", &"marker", &"fly", &"zip", &"blast"] + SnakeRows.VERB_IDS + SnakeRows.WEB_IDS + SnakeRows.BOMB_IDS:
		if not all.has(id):
			missing.append(id)
	TestLib.check(types == SnakeBlasts.SPECIES.size() and missing.is_empty(), "M4 eight snake types and every power are on it (missing %s)" % str(missing))
	var small := 0
	var off := 0
	var screen := Rect2(Vector2.ZERO, Vector2(844.0, 390.0))
	for i in tc.wheel.items.size():
		small += 1 if tc.wheel.item_r(i) * 2.0 < 44.0 else 0
		off += 0 if screen.grow(-tc.wheel.item_r(i) + 1.0).has_point(tc.wheel.item_centre(i)) else 1
		for j in range(i + 1, tc.wheel.items.size()):
			if tc.wheel.item_centre(i).distance_to(tc.wheel.item_centre(j)) < tc.wheel.item_r(i) + tc.wheel.item_r(j) - 1.0:
				off += 1
	TestLib.check(small == 0 and off == 0, "M4 every disc is 44 px and more, on the screen, none on another (%d, %d)" % [small, off])
	# slide to FROST on the inner ring: a short slide
	var fi := -1
	for i in tc.wheel.items.size():
		if tc.wheel.items[i]["id"] == &"sp_frost":
			fi = i
	var to := ab + Vector2.from_angle(tc.wheel.item_angle(fi)) * RadialWheel.POWER_R[0] * tc._scale() / RadialWheel.GAIN
	_drag(3, ab, to)
	await _ticks(2)
	TestLib.check(tc.wheel.sel == fi, "M4 a slide of %.0f px picks the snake type" % to.distance_to(ab))
	_touch(3, to, false)
	await _ticks(3)
	TestLib.check(SnakeBlasts.instance.species == &"sp_frost" and not tc.wheel.is_open and Engine.time_scale > 0.9, "M4 let go: FROST, the wheel is gone, time runs")
	# slide to PHASE SHIELD
	_touch(3, ab, true)
	await _ticks(2)
	for i in tc.wheel.items.size():
		if tc.wheel.items[i]["id"] == &"shield":
			fi = i
	to = ab + Vector2.from_angle(tc.wheel.item_angle(fi)) * RadialWheel.POWER_R[1] * tc._scale() / RadialWheel.GAIN
	_drag(3, ab, to)
	await _ticks(2)
	var u0 := int(p.qverbs.uses.get(&"shield", 0))
	_touch(3, to, false)
	await _ticks(12)
	TestLib.check(int(p.qverbs.uses.get(&"shield", 0)) == u0 + 1, "M4 hold, slide, let go: PHASE SHIELD is up")
	# a bomb under the same finger: rest on BOMBS, then slide on
	_touch(3, ab, true)
	await _ticks(2)
	for i in tc.wheel.items.size():
		if tc.wheel.items[i]["id"] == &"bombs":
			fi = i
	to = ab + Vector2.from_angle(tc.wheel.item_angle(fi)) * RadialWheel.POWER_R[1] * tc._scale() / RadialWheel.GAIN
	_drag(3, ab, to)
	await _wait(0.5)
	var has_bomb := false
	for it: Dictionary in tc.wheel.items:
		has_bomb = has_bomb or it["id"] == &"sb_coil"
	TestLib.check(tc.wheel.is_open and has_bomb, "M4 a rest on BOMBS opens the bombs under the same finger")
	_touch(3, to, false)
	await _ticks(3)
	tc.wheel.close()
	# --- M5 everything that left the glass is still there: MORE and BUTTONS ALL
	TestLib.check(TouchControls.layout_problems(Vector2(844.0, 390.0)).is_empty(), "M5 no button touches another %s" % str(TouchControls.layout_problems(Vector2(844.0, 390.0))))
	UiSettings.s_all_buttons = true
	var full := _shown()
	TestLib.check(full.has(&"snake_zip") and full.has(&"snake_blast") and full.has(&"fly") and not full.has(&"teleport_now"), "M5 OPTIONS > BUTTONS: ALL brings the wave 149 set back (%d)" % full.size())
	TestLib.check(TouchControls.layout_problems(Vector2(844.0, 390.0)).is_empty(), "M5 and it is sound %s" % str(TouchControls.layout_problems(Vector2(844.0, 390.0))))
	UiSettings.s_all_buttons = false
	# --- M6 markers keep off the buttons
	var fire := Vector2.ZERO
	for b: Dictionary in TouchControls.BUTTONS:
		if b["need"] == &"more_btn":
			fire = tc._button_center(b)
	var plate := Rect2(fire - Vector2(40.0, 10.0), Vector2(80.0, 20.0))
	var moved := TouchControls.clear_of_buttons(plate, hud)
	var clear := true
	for b: Dictionary in TouchControls.BUTTONS:
		if tc.button_visible(b):
			var c := tc._button_center(b)
			clear = clear and Vector2(clampf(c.x, moved.position.x, moved.end.x), clampf(c.y, moved.position.y, moved.end.y)).distance_to(c) >= tc.draw_radius(b)
	TestLib.check(moved != plate and clear, "M6 a TARGET plate over MORE moves to a free place (%s)" % str(moved))
	# --- M7 the hints of the SIMPLE set name buttons that are on the screen, in three languages
	await _street()
	var odd: Array = []
	for i in FirstUse.HINTS.size():
		var hn := FirstUse.hint(i)
		if not FirstUse.SIMPLE.has(hn["id"]):
			continue
		var there := false
		for b: Dictionary in TouchControls.BUTTONS:
			there = there or (b["action"] == hn["show"] and tc.button_visible(b) and tc.label_en(b) == hn["btn"])
		if not there or not String(hn["touch"]).contains(hn["btn"]) or not Tr.has_tr("es", hn["touch"]) or not Tr.has_tr("hi", hn["touch"]):
			odd.append(hn["id"])
	TestLib.check(odd.is_empty(), "M7 the hints name TELEPORT and POWERS, and both are on the screen %s" % str(odd))
	main.queue_free()
	await _ticks(3)
	Engine.time_scale = 1.0
	Difficulty.set_mode(Difficulty.NORMAL)
