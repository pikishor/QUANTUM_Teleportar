extends RefCounted
## Wave 150, HERO POWERS by real touches at 844x390: the card on the title, every move with a picture and one line, TRY IT (the sandbox, the hero in a place where the move can be done, the plate that lights up when
## it is done), the first lesson, Spanish and Hindi. Wave 149 has no such screen: P1 fails there. Run: tools/test.sh tests/test_w150_powers.gd
const TIMEOUT_SECONDS := 140

var host: Node
var root: Window
var hud: Hud
var p: Player


func _touch(at: Vector2, down: bool, i := 1) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func _frames(n: int) -> void:
	for i in n:
		await host.get_tree().process_frame


func _ticks(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame


func _tap(id: StringName) -> bool:
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			var at := (b["rect"] as Rect2).get_center()
			_touch(at, true)
			await _frames(2)
			_touch(at, false)
			await _frames(3)
			return true
	return false


func _button(id: StringName) -> Dictionary:
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			return b
	return {}


func run(h: Node) -> void:
	host = h
	root = h.get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(844, 390)
	# every row is complete, in three languages
	var bad: Array = []
	for r: Dictionary in PowerCatalog.ROWS:
		if not PowerCatalog.has_icon(r["icon"]) or String(r["how"]).length() < 8 or String(r["how"]).length() > 92:
			bad.append(r["id"])
		for lang: String in ["es", "hi"]:
			for k: String in [r["name"], r["how"]]:
				if not Tr.table(lang).has(k):
					bad.append("%s: %s" % [lang, k])
	TestLib.check(bad.is_empty() and PowerCatalog.ROWS.size() >= 55, "P0 %d moves and powers, each with a picture and one line in English, Spanish and Hindi %s" % [PowerCatalog.ROWS.size(), str(bad)])
	Game.force_touch = true
	Game.autostart = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await _ticks(15)
	hud = h.get_tree().get_first_node_in_group(&"hud") as Hud
	p = Game.player as Player
	(hud.touch as TouchControls).controls_on = true
	Game.state = &"menu"
	await _frames(4)
	# P1 the card and the screen
	TestLib.check(await _tap(&"powers") and hud._powers_open, "P1 HERO POWERS is a card on the title")
	var screen := Rect2(Vector2.ZERO, Vector2(844.0, 390.0))
	var small: Array = []
	var seen := {}
	for t in PowerCatalog.CATS.size():
		await _tap(StringName("pw_tab_%d" % t))
		for b: Dictionary in hud.buttons:
			var r: Rect2 = b["rect"]
			if not screen.grow(1.0).encloses(r) or r.size.y < 36.0:
				small.append("%s %s" % [b["id"], str(r)])
			for o: Dictionary in hud.buttons:
				if o != b and (o["rect"] as Rect2).grow(-1.0).intersects(r):
					small.append("%s on %s" % [b["id"], o["id"]])
			if String(b["id"]).begins_with("pw_sel_"):
				seen[String(b["id"]).substr(7)] = true
	TestLib.check(seen.size() == PowerCatalog.ROWS.size(), "P1 its six tabs show all %d of them (%d)" % [PowerCatalog.ROWS.size(), seen.size()])
	TestLib.check(small.is_empty(), "P1 every card is on the screen, finger sized, none on another %s" % str(small.slice(0, 4)))
	# P2 TRY IT: the slam
	await _tap(&"pw_tab_1")
	TestLib.check(await _tap(&"pw_sel_slam") and PowersScreen.sel == &"slam", "P2 a tap on GROUND SLAM picks it")
	TestLib.check(await _tap(&"pw_try") and DemoMode.active and Game.state == &"play" and PowerTry.up() and PowerTry.instance.id == &"slam", "P2 TRY IT: in the sandbox, the plate of the move is up")
	await _ticks(50)
	TestLib.check(TouchControls.hint_action() == &"slam_now" and p.global_position.y > 10.0, "P2 he stands on a roof (%.0f m), SLAM is the ringed button" % p.global_position.y)
	TestLib.check(not PowerTry.instance.done, "P2 not done yet")
	PowerTry.instance._layout()
	TestLib.check(screen.encloses(PowerTry.instance._plate) and screen.encloses(PowerTry.instance._x_r), "P2 the plate is on the screen")
	var tc := hud.touch as TouchControls
	var hit := false
	for b: Dictionary in TouchControls.BUTTONS:
		if tc.button_visible(b) and PowerTry.instance._plate.grow(tc.draw_radius(b) * 0.9).has_point(tc._button_center(b)):
			hit = true
	TestLib.check(not hit, "P2 and covers no button")
	Input.action_press(&"jump")
	await _ticks(12)
	Input.action_press(&"slam_now")
	await _ticks(4)
	Input.action_release(&"slam_now")
	Input.action_release(&"jump")
	await _ticks(20)
	TestLib.check(PowerTry.instance.done, "P2 he slams: DONE")
	# NEXT goes on, the cross ends it
	PowerTry.instance._layout()
	_touch(PowerTry.instance._next_r.get_center(), true)
	_touch(PowerTry.instance._next_r.get_center(), false)
	await _ticks(3)
	TestLib.check(PowerTry.up() and PowerTry.instance.id != &"slam", "P2 NEXT: the next move (%s)" % PowerTry.instance.id)
	PowerTry.instance._layout()
	_touch(PowerTry.instance._x_r.get_center(), true)
	_touch(PowerTry.instance._x_r.get_center(), false)
	await _ticks(2)
	TestLib.check(not PowerTry.up(), "P2 the cross ends it")
	# P3 every move can be set up: the place is found, nobody falls through the street, the picture is there
	var odd: Array = []
	for r: Dictionary in PowerCatalog.ROWS:
		if r["place"] == &"range" and r["id"] != &"sv_net":
			continue
		PowerTry.instance.begin(r["id"])
		await _ticks(6)
		if p.global_position.y < -1.0 or not PowerTry.up():
			odd.append(r["id"])
	PowerTry.instance.end()
	TestLib.check(odd.is_empty(), "P3 every place is sound %s" % str(odd))
	# P4 the first lesson: teleport, swing, fly, the wheel; SKIP ends it for good
	p.snake.cancel()
	PowerTry.open(&"", true)
	TestLib.check(PowerTry.up() and PowerTry.instance.lesson and PowerTry.instance.id == &"blink", "P4 the lesson begins with TELEPORT")
	await _ticks(40)
	p.quick_blink.go(p, Vector3.ZERO)
	await _ticks(4)
	TestLib.check(PowerTry.instance.done, "P4 he teleports: done")
	await _ticks(130)
	TestLib.check(PowerTry.instance.id == &"swing", "P4 then SWING (%s)" % PowerTry.instance.id)
	hud.settings.moves_lesson_done = false
	PowerTry.instance.end()
	PowerTry.first_lesson(hud)
	await _ticks(3)
	PowerTry.instance._layout()
	_touch(PowerTry.instance._next_r.get_center(), true)
	_touch(PowerTry.instance._next_r.get_center(), false)
	await _ticks(2)
	TestLib.check(not PowerTry.up() and hud.settings.moves_lesson_done and not PowerTry.first_lesson(hud), "P4 SKIP in the first run ends it for good")
	# P4b (integration) the first run does not teach what he has just done, makes room when he does something else, and keeps out of buildings
	hud.settings.moves_lesson_done = false
	p.snake.cancel()
	PowerTry.first_lesson(hud)
	p.quick_blink.count += 1                                   # his first tap, in the moment the plate appears
	p.snake.swings += 1                                        # and a swing right after it
	await _ticks(6)
	TestLib.check(PowerTry.instance.done, "P4b the tap that came with the plate counts")
	await _ticks(130)
	TestLib.check(PowerTry.up() and PowerTry.instance.id != &"blink" and PowerTry.instance.id != &"swing", "P4b a move he has already used is not taught again (%s)" % PowerTry.instance.id)
	PowerTry.instance._layout()
	var full := PowerTry.instance._plate.size
	PowerTry.instance.t = 13.99
	await _ticks(6)
	PowerTry.instance._layout()
	TestLib.check(PowerTry.instance._plate.get_area() < full.x * full.y * 0.6, "P4b left alone it shrinks to one line (%s, was %s)" % [PowerTry.instance._plate.size, full])
	PowerTry.instance.end()
	hud.settings.moves_lesson_done = true
	# P5 from the pause menu of the sandbox
	Game.state = &"paused"
	await _frames(3)
	TestLib.check(await _tap(&"powers") and hud._powers_open and await _tap(&"pw_back") and not hud._powers_open, "P5 HERO POWERS is in the pause menu too, BACK closes it")
	DemoMode.quit()
	await _frames(3)
	main.queue_free()
	await _ticks(3)
