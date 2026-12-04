extends RefCounted
## w137 integration (CI round 1): the UPGRADES card's buy strip reads HOLD TO BUY <price> since w137-missions #21, a longer line than BUY <price>, and it was drawn at a FIXED
## title size. On the CI runner's wider device font (DejaVu, no condensed face) it was wider than its strip; Hud._text grows a menu box around a too wide line, so on the
## leftmost card it ran off the screen (test_ui_kit_screens, CI 47276255470 shard 2: 'HOLD TO BUY  670' at x -15.6 at 1280x720). The line now fits its strip like every
## other card text. The runner's wide font is stood in for by the UI face with wider glyph spacing. Real scene (main.tscn), the hero menu opened by its buttons.
## (2) a finger on an upgrade card always gets its answer (a short tap only starts the hold: the ui_tap is all it shows), also when the press comes right after another ui cue: the
## ui_ family's 30 ms gap swallowed it (test_touch_audit_screens on CI: "buy_damage 'BUY  670'" dead). Real touch events.
## Run: tools/test.sh tests/test_w137_integration_shopfit.gd

var host: Node
var hud: Hud


func frames(n: int) -> void:
	await TestLib.frames(host, n)


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	TestMode.reset_toggles()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await frames(30)
	var huds := main.find_children("*", "Hud", true, false)
	if huds.is_empty():
		TestLib.check(false, "main.tscn has the Hud")
		return
	hud = huds[0] as Hud
	if hud.touch != null:
		hud.touch.controls_on = true
	var fv := UiUtil.font() as FontVariation
	var spacing0 := fv.spacing_glyph
	var win := host.get_window()
	var old := win.size
	for wide: int in [spacing0, 5]:                         # the game's face, then a device face as wide as the runner's
		fv.spacing_glyph = wide
		for size: Vector2i in [Vector2i(844, 390), Vector2i(1200, 540), Vector2i(1280, 720)]:
			win.size = size
			await frames(4)
			await _check(size, wide)
	fv.spacing_glyph = spacing0
	await _answer()
	win.size = old
	Game.state = &"menu"
	main.queue_free()
	await frames(3)


func _check(size: Vector2i, wide: int) -> void:
	Game.state = &"play"
	Game.state = &"paused"
	hud._on_state(&"paused")
	hud.screen_age = 5.0
	hud._sub_t = 5.0
	Game.progress.credits = 100000                         # every card affordable: every strip reads HOLD TO BUY
	hud._layout_key = ""
	hud._ensure_layout()
	hud.press_button(&"hero_open")
	hud._layout_key = ""
	hud._ensure_layout()
	hud.scan_log.clear()
	hud.scan_text = true
	hud._screen.queue_redraw()
	for i in 90:
		await frames(1)
		if not hud.scan_log.is_empty():
			break
	await frames(1)
	hud.scan_text = false
	var screen := Rect2(Vector2.ZERO, hud.get_viewport().get_visible_rect().size).grow(2.0)
	var strips := 0
	var bad: Array[String] = []
	for e: Dictionary in hud.scan_log:
		var t := String(e["text"])
		if not (t.begins_with("HOLD TO BUY") or t.begins_with("BUY ")):
			continue
		strips += 1
		var r: Rect2 = e["rect"]
		var card := Rect2()
		for b: Dictionary in hud.buttons:
			if String(b["id"]).begins_with("buy_") and (b["rect"] as Rect2).has_point(r.get_center()):
				card = b["rect"]
		if not screen.encloses(r) or not card.grow(1.0).encloses(r):
			bad.append("'%s' %s outside its card %s" % [t, str(r), str(card)])
	TestLib.check(strips >= 3 and bad.is_empty(), "@%dx%d glyph spacing %d: every buy strip line lies inside its card and on the screen (%d strips): %s" % [size.x, size.y, wide, strips, "; ".join(bad.slice(0, 3))])
	Game.state = &"menu"
	hud._on_state(&"menu")


func _answer() -> void:
	Game.state = &"play"
	Game.state = &"paused"
	hud._on_state(&"paused")
	hud.screen_age = 5.0
	hud._sub_t = 5.0
	Game.progress.credits = 100000
	hud._layout_key = ""
	hud._ensure_layout()
	hud.press_button(&"hero_open")
	hud._layout_key = ""
	hud._ensure_layout()
	await frames(3)
	var card := Rect2()
	for b: Dictionary in hud.buttons:
		if String(b["id"]) == "buy_damage":
			card = b["rect"]
	TestLib.check(card.has_area(), "the UPGRADES page shows the DAMAGE card")
	var was_muted := Sfx.muted
	Sfx.muted = false
	var answered := 0
	for i in 3:
		await frames(4)
		Sfx.play(&"ui_click")                            # the cue of the press before (a tab, a page) ...
		Sfx.last_played = &""
		var down := InputEventScreenTouch.new()           # ... and in the same frame a finger on the card
		down.index = 0
		down.position = card.get_center()
		down.pressed = true
		Input.parse_input_event(down)
		await frames(2)
		var up := down.duplicate() as InputEventScreenTouch
		up.pressed = false
		Input.parse_input_event(up)
		await frames(2)
		if Sfx.last_played == &"ui_tap":
			answered += 1
	Sfx.muted = was_muted
	TestLib.check(answered == 3, "a finger on an upgrade card right after another ui cue is answered every time (%d of 3)" % answered)
	TestLib.check(int(Game.progress.credits) == 100000, "a short tap bought nothing (the hold buys)")
	Game.state = &"menu"
	hud._on_state(&"menu")
