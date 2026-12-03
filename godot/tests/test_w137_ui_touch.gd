extends RefCounted
## Wave 137, the UI audit (docs/sprint/audit_w137/ui.md), part 3 of 3: THE TOUCH LAYER, on the real main scene as a phone (844x390, touch forced), pressed by a REAL
## finger (tests/touch_audit_lib.gd sends InputEventScreenTouch / InputEventScreenDrag). Every check fails on the code before the wave.
##   #4   OPTIONS > CONTROLS > BUTTON LAYOUT opens a touch layout editor on a phone: drag a button, size it, reset; the layout is saved and the game uses it
##   #5   a first-use hint points at the button it names; the map hint comes on foot, without a car
##   #11  a tap on the FPS readout of a release build does not change the graphics
##   #15  the phone's BACK key goes on from the death screen; BACK never closes the app while the game loads
## Run: tools/test.sh tests/test_w137_ui_touch.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var tl: GDScript


func _tap_id(id: String) -> bool:
	var c := a.find(a.controls(), id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	return true


func _slot(action: StringName) -> Dictionary:
	for sl: Dictionary in tl.call(&"slots", &"foot"):
		if (sl["b"] as Dictionary)["action"] == action:
			return sl
	return {}


func _btn_rect(id: String) -> Rect2:
	a.hud._ensure_layout()
	for b: Dictionary in a.hud.buttons:
		if String(b["id"]) == id:
			return b["rect"]
	return Rect2()


func _centre(b: Dictionary) -> Vector2:
	return TouchControls.centre_at(b, a.vp())


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137touch")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		return
	TestLib.check(not a.tree.quit_on_go_back, "#15 the engine's own 'BACK closes the app' is off")
	TestLib.check(a.root.find_children("*", "BackKey", true, false).size() == 1, "#15 one node answers the BACK key (%d)" % a.root.find_children("*", "BackKey", true, false).size())
	TestLib.check(FileAccess.get_file_as_string("res://scripts/main.gd").find("BackKey.ensure(") >= 0 and FileAccess.get_file_as_string("res://scripts/main.gd").find("BackKey.ensure(") < FileAccess.get_file_as_string("res://scripts/main.gd").find("LoadingOverlay.new()"),
		"#15 main.gd takes the BACK key before it builds anything (BACK during the load closed the app)")
	await _editor()
	await _hints()
	await _perf()
	await _back()
	await a.to_root(&"menu")
	await a.shutdown()


# --- #4 -------------------------------------------------------------------------------------------------------------------
func _editor() -> void:
	tl = load("res://scripts/ui/touch_layout.gd") as GDScript
	TestLib.check(tl != null, "#4 there is a touch layout editor")
	await a.goto(&"menu", ["options", "opt_controls", "ctl_touch_move"])         # w137 integration: BUTTON LAYOUT opens the TOUCH tab, its MOVE BUTTONS the editor
	var open := not a.find(a.controls(), "ctl_tl_mode").is_empty()
	TestLib.check(open and a.find(a.controls(), "ctl_row_jump").is_empty(), "#4 on a phone BUTTON LAYOUT > MOVE BUTTONS opens the touch layout editor, not the keyboard remap list")
	if tl == null or not open:
		return
	var st := a.hud.settings
	var jump := _slot(&"jump")
	var fire := _slot(&"fire")
	TestLib.check(not jump.is_empty() and not fire.is_empty(), "#4 the editor shows the JUMP and FIRE buttons of the on-foot layout")
	var jb: Dictionary = jump["b"]
	var c0 := _centre(jb)
	var r0 := float(tl.call(&"radius", jb))
	var to := Vector2(a.vp().x * 0.5, a.vp().y * 0.78)
	await a.drag(c0, to, 8)
	var c1 := _centre(jb)
	TestLib.check(c1.distance_to(to) < 3.0, "#4 a finger drags JUMP to the middle of the screen (%s -> %s, wanted %s)" % [str(c0.round()), str(c1.round()), str(to.round())])
	TestLib.check((UiSettings.new(st.path).get(&"touch_layout") as Dictionary).has(jump["key"]), "#4 the new place is saved in the settings file")
	# sizes
	await a.tap(c1)                                          # a tap selects it
	TestLib.check(str(tl.get(&"sel")) == str(jump["key"]) and _centre(jb).distance_to(c1) < 1.0, "#4 a tap selects the button and does not move it")
	await _tap_id("ctl_tl_plus")
	var r1 := float(tl.call(&"radius", jb))
	TestLib.check(is_equal_approx(r1, r0 * 1.1), "#4 BIGGER grows it by a tenth (%.1f -> %.1f)" % [r0, r1])
	await _tap_id("ctl_tl_minus")
	await _tap_id("ctl_tl_minus")
	var r2 := float(tl.call(&"radius", jb))
	TestLib.check(is_equal_approx(r2, r0 * 0.9), "#4 SMALLER shrinks it (%.1f)" % r2)
	for i in 6:
		await _tap_id("ctl_tl_minus")
	TestLib.check(float(tl.call(&"radius", jb)) >= r0 * 0.8 - 0.01, "#4 a button never gets smaller than 80 %% (%.1f of %.1f)" % [float(tl.call(&"radius", jb)), r0])
	await _tap_id("ctl_tl_plus")
	await _tap_id("ctl_tl_plus")                           # back to 100 %
	# a move onto another button is taken back
	var denied0 := int(tl.get(&"denied"))
	var before := _centre(jb)
	await a.drag(before, _centre(fire["b"]), 8)
	TestLib.check(_centre(jb).distance_to(before) < 1.0 and int(tl.get(&"denied")) == denied0 + 1, "#4 JUMP dropped on FIRE goes back where it was")
	var on_map := TouchLayout.minimap_at(a.vp()).get_center()
	await a.drag(before, on_map, 8)
	TestLib.check(_centre(jb).distance_to(before) < 1.0 and int(tl.get(&"denied")) == denied0 + 2, "#4 JUMP dropped on the minimap goes back too")
	await a.drag(before, Vector2(a.vp().x * 0.5, 60.0), 8)
	var top := _centre(jb)
	var panel := _btn_rect("ctl_tl_mode").merge(_btn_rect("ctl_back")).merge(_btn_rect("ctl_tl_reset"))
	var denied1 := int(tl.get(&"denied"))
	await a.drag(top, _btn_rect("ctl_tl_minus").get_center(), 8)            # onto the editor's own SMALLER button. w137 integration: the panel stands on the minimap and the SKIP SET PIECE chip, and
	var hidden := _centre(jb)                                                # the editor holds a moved button to the table's own rule, so the drop is refused and JUMP never hides under the panel
	TestLib.check(not panel.grow(-4.0).has_point(hidden) and hidden.distance_to(top) < 1.0 and int(tl.get(&"denied")) == denied1 + 1 and TouchLayout.note == TouchLayout.NO_ROOM, "#4 a button dropped on the editor's own panel does not hide under it: it goes back and the editor says %s (%s -> %s)" % [TouchLayout.NO_ROOM, str(top.round()), str(hidden.round())])
	await a.drag(hidden, before, 8)
	TestLib.check(a.hud.touch_editor_open() and _centre(jb).distance_to(before) < 3.0, "#4 and it can be taken back from there (%s)" % str(_centre(jb).round()))
	await a.drag(before, Vector2(a.vp().x * 0.5, a.vp().y + 400.0), 6)
	var edge := _centre(jb)
	var rr := float(tl.call(&"radius", jb)) * UiUtil.ui_scale(a.vp())
	TestLib.check(edge.y + rr <= a.vp().y + 0.5 and edge.distance_to(before) > 50.0, "#4 a button dragged past the edge stays whole on the screen (%s)" % str(edge.round()))
	await a.drag(_centre(jb), to, 8)
	var put := _centre(jb)
	# the game uses it
	await a.to_root(&"play")
	var hb := a.hud_button("jump")
	TestLib.check(not hb.is_empty() and a.centre_of(hb).distance_to(to) < 3.0, "#4 in play JUMP stands where it was put (%s, wanted %s, editor had it at %s)" % [str(a.centre_of(hb).round()) if not hb.is_empty() else "not on screen", str(to.round()), str(put.round())])
	Input.action_release(&"jump")
	a.finger_down(to, 5)
	await a.frames(2)
	TestLib.check(Input.is_action_pressed(&"jump"), "#4 a finger there jumps")
	a.finger_up(5)
	await a.frames(2)
	a.finger_down(c0, 5)
	await a.frames(2)
	TestLib.check(not Input.is_action_pressed(&"jump"), "#4 and the old place of JUMP does nothing")
	a.finger_up(5)
	await a.frames(2)
	# the other modes, and RESET
	await a.goto(&"paused", ["options", "opt_controls", "ctl_touch_move"])
	TestLib.check(not a.find(a.controls(), "ctl_tl_mode").is_empty(), "#4 the editor opens from the pause menu too")
	var mode0 := str(tl.get(&"mode"))
	await _tap_id("ctl_tl_mode")
	TestLib.check(str(tl.get(&"mode")) != mode0 and not (tl.call(&"slots", tl.get(&"mode")) as Array).is_empty(), "#4 MODE shows the buttons of the next mode (%s -> %s)" % [mode0, str(tl.get(&"mode"))])
	await _tap_id("ctl_tl_reset")
	TestLib.check(st.get(&"touch_layout") == {} and (UiSettings.new(st.path).get(&"touch_layout") as Dictionary).is_empty(), "#4 RESET puts every button back, in the file too")
	TestLib.check(_centre(jb).distance_to(c0) < 1.0, "#4 JUMP is back in its place")
	var small: Array[String] = []
	a.hud._ensure_layout()
	for b: Dictionary in a.hud.buttons:
		if a.px((b["rect"] as Rect2).size.y) < 43.5:
			small.append(String(b["id"]))
	TestLib.check(small.is_empty(), "#4 every button of the editor is finger sized %s" % str(small))
	await _tap_id("ctl_back")
	TestLib.check(not a.hud.touch_editor_open() and not a.find(a.controls(), "ctl_touch_move").is_empty(), "#4 BACK leaves the editor for the TOUCH tab")
	await _tap_id("ctl_back")
	TestLib.check(UiSettings.s_opt_page != 2 and a.hud._options_open, "#4 BACK returns to OPTIONS")


# --- #5 -------------------------------------------------------------------------------------------------------------------
func _hints() -> void:
	await a.to_root(&"play")
	var fu := Game.story.get(&"first_use") as FirstUse
	TestLib.check(fu != null, "the story has its first-use hints")
	if fu == null:
		return
	var prog := Game.progress as Progress
	var idx := {}
	for i in FirstUse.HINTS.size():
		idx[FirstUse.HINTS[i]["id"]] = i
	fu.force = true
	fu.touch_override = 1
	fu.cur = idx[&"aim"]
	var t: Variant = fu.call(&"target") if fu.has_method(&"target") else null
	var fire := a.hud_button("fire")
	TestLib.check(t is Dictionary and not (t as Dictionary).is_empty() and ((t as Dictionary)["centre"] as Vector2).distance_to(a.centre_of(fire)) < 2.0, "#5 the aim hint points at the FIRE button on screen")
	TestLib.check(fu.label().contains("FIRE"), "#5 and names it ('%s')" % fu.label())
	fu.cur = idx[&"move"]
	t = fu.call(&"target") if fu.has_method(&"target") else null
	TestLib.check(t is Dictionary and not (t as Dictionary).is_empty() and ((t as Dictionary)["centre"] as Vector2).x < a.vp().x * 0.5, "#5 the move hint points at the stick side")
	# the map hint: on foot, no car near, half a minute in (it waited for a ride in a car, with the minimap named nowhere)
	fu.cur = -1
	for h: Dictionary in FirstUse.HINTS:
		if h["id"] != &"map":
			prog.mark_cine(FirstUse.seen_id(h["id"]))
	prog.cine_seen.erase(FirstUse.seen_id(&"map"))
	fu.set(&"_play", 31.0)
	fu.set(&"_quiet", 0.0)
	TestLib.check(Game.player.get("vehicle") == null, "the hero is on foot")
	fu.tick(0.1)
	TestLib.check(fu.cur == int(idx[&"map"]) and fu.label().contains("MINIMAP"), "#5 on foot the map hint comes after half a minute and names the minimap ('%s')" % fu.label())
	t = fu.call(&"target") if fu.has_method(&"target") else null
	var mm := a.hud_button("minimap")
	TestLib.check(t is Dictionary and not (t as Dictionary).is_empty() and not mm.is_empty() and ((t as Dictionary)["centre"] as Vector2).distance_to(a.centre_of(mm)) < 40.0, "#5 and points at the minimap")
	# a hint whose button is not on screen never blocks the next one
	fu.cur = -1
	fu.set(&"_quiet", 0.0)
	for h: Dictionary in FirstUse.HINTS:
		prog.cine_seen.erase(FirstUse.seen_id(h["id"]))
	prog.mark_cine(FirstUse.seen_id(&"move"))
	prog.mark_cine(FirstUse.seen_id(&"aim"))
	prog.mark_cine(FirstUse.seen_id(&"teleport"))
	fu.set(&"_play", 46.0)                                  # WEAPON is ready (its button is on screen); VEHICLE (no car near) and COVER (no enemy) wait
	fu.tick(0.1)
	TestLib.check(fu.cur >= 0, "#5 hints that wait for a car or an enemy do not hold back the others (showing '%s')" % fu.label())
	fu.cur = -1
	fu.force = false
	fu.touch_override = -1
	for h: Dictionary in FirstUse.HINTS:
		prog.mark_cine(FirstUse.seen_id(h["id"]))


# --- #11 ------------------------------------------------------------------------------------------------------------------
func _perf() -> void:
	await a.to_root(&"play")
	var tcs := load("res://scripts/ui/touch_controls.gd") as GDScript
	a.tc.show_perf(true)
	await a.frames(2)
	var box: Rect2 = a.tc.call(&"_perf_box")
	var q0 := Game.tier_index()
	tcs.set(&"release_like", true)                           # as an exported build (the test runs in the editor binary, where the tap stays a developer's shortcut)
	await a.tap(box.get_center(), 3)
	TestLib.check(Game.tier_index() == q0, "#11 a tap on the FPS readout of a release build leaves the graphics alone (%d -> %d)" % [q0, Game.tier_index()])
	a.tc.call(&"_refresh_perf")
	var txt := str(a.tc.get(&"_perf_text"))
	TestLib.check(not txt.contains("tap to change"), "#11 and the readout no longer says 'tap to change'")
	tcs.set(&"release_like", false)
	Game.set_tier_index(q0)
	a.tc.show_perf(false)
	TestLib.check(a.hud.settings.get(&"fps_box") == false, "#11 FPS DISPLAY is a saved setting (off again)")
	await a.goto(&"paused", ["options", "opt_tab_1"])
	await _tap_id("opt_fpsbox")
	TestLib.check(a.hud.settings.get(&"fps_box") == true and UiSettings.new(a.hud.settings.path).get(&"fps_box") == true, "#11 OPTIONS > FPS DISPLAY turns it on and saves it")
	await _tap_id("opt_fpsbox")
	TestLib.check(a.hud.settings.get(&"fps_box") == false, "#11 and off again")


# --- #15 ------------------------------------------------------------------------------------------------------------------
func _back() -> void:
	await a.to_root(&"play")
	Game.die()
	await a.frames(6)
	TestLib.check(Game.state == &"dead", "the hero is dead (state %s)" % Game.state)
	a.hud.screen_age = 0.0
	await a.back_key()
	TestLib.check(BackKey.last != &"" and Game.state == &"dead", "#15 BACK on the death screen is answered at once (inside the short lock it waits: '%s')" % BackKey.last)
	a.hud.screen_age = 5.0
	await a.back_key()
	await a.frames(6)
	TestLib.check(BackKey.last == &"continue" and Game.state == &"play", "#15 BACK on the death screen goes on, as a tap does ('%s', state %s)" % [BackKey.last, Game.state])
	await a.to_root(&"play")
	# a cutscene: BACK skips it, as a tap does
	var ci := Cinematics.instance
	TestLib.check(ci != null, "the game has its cutscenes")
	if ci != null:
		var force0 := ci.force
		ci.force = true
		var started := ci.play(&"intro")
		await a.frames(3)
		TestLib.check(started and ci.active and Game.state == &"cutscene", "the intro cutscene runs (state %s)" % Game.state)
		ci.t = maxf(ci.t, 2.0)                               # past the short lock in which a tap does not skip either
		await a.back_key()
		await a.frames(4)
		TestLib.check(BackKey.last == &"skip" and not ci.active and Game.state == &"play", "#15 BACK skips a cutscene ('%s', state %s)" % [BackKey.last, Game.state])
		if ci.active:
			ci.skip()
		ci.force = force0
	# the win screen: BACK goes on to the next sector, as a tap does
	await a.to_root(&"play")
	Game.win()
	await a.frames(6)
	TestLib.check(Game.state == &"win", "the sector is cleared (state %s)" % Game.state)
	a.hud.screen_age = 0.0
	await a.back_key()
	TestLib.check(BackKey.last == &"locked" and Game.state == &"win", "#15 BACK on the win screen waits out the short lock, as a tap does ('%s')" % BackKey.last)
	a.hud.screen_age = 5.0
	await a.back_key()
	await a.frames(6)
	TestLib.check(BackKey.last == &"continue" and Game.state != &"win", "#15 BACK on the win screen goes on ('%s', state %s)" % [BackKey.last, Game.state])
	await a.to_root(&"play")
