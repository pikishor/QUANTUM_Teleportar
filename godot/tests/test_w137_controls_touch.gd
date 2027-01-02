extends RefCounted
## WAVE 137 controls audit 10: OPTIONS > CONTROLS ON A PHONE. The real main scene as an 844x390 phone (touch only), REAL fingers.
##   the BUTTON LAYOUT row promises what a phone gets (it said "Move, resize and remap buttons" and opened a keyboard page);
##   the screen has a TOUCH tab and no KEYBOARD tab; no row asks a phone to press a key; every target of the screen and of the editor answers on 44 px;
##   KEEP TOUCH BUTTONS is a switch that is saved;
##   MOVE BUTTONS: a finger drags a button to a new place, the place is saved, and in play the button is THERE and answers there;
##   a drop on another button is refused (the button goes back, the screen says so); RESET puts every button back; BACK leaves the editor.
## Integration of wave 137: MOVE BUTTONS opens the one touch layout editor of the game (scripts/ui/touch_layout.gd, the ui area's editor that also sizes the buttons); the
## places are saved as `touch_layout`, the rule a drop is held to is still TouchControls.layout_problems.
## Fails on the code before wave 137: the old hint, a KEYBOARD tab on a phone, no TOUCH tab, nothing to drag.
## Run: tools/test.sh tests/test_w137_controls_touch.gd

const TIMEOUT_SECONDS := 130
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
var a: Audit
var tc: TouchControls
var hud: Hud


func _has(id: String) -> bool:
	for b: Dictionary in hud.buttons:
		if String(b["id"]) == id:
			return true
	return false


func _rect(id: String) -> Rect2:
	for b: Dictionary in hud.buttons:
		if String(b["id"]) == id:
			return b["rect"]
	return Rect2()


## A real finger taps the menu button `id`; false when it is not on the screen.
func _tap(id: String) -> bool:
	if not _has(id):
		return false
	await a.tap(_rect(id).get_center())
	await a.frames(3)
	return true


func _open_controls() -> void:
	a.release_all_fingers()
	Game.state = &"paused"
	hud._options_open = true
	UiSettings.s_opt_page = 2
	ControlsScreen.reset_ui()
	hud._layout_key = ""
	await a.frames(4)


func _jump_row() -> Dictionary:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == &"jump" and b["need"] == &"jump":
			return b
	return {}


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: AIM and TELEPORT of their own are chips of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL)
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137ctl")
	TestLib.check(ok, "main.tscn boots as an 844x390 phone with the touch controls")
	if not ok:
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	var p := Game.player as Player
	tc = a.tc
	hud = a.hud
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	(Game.enemies as EnemyManager).clear()
	p.teleport_to(STREET)
	await a.pframes(20)
	var cs: Script = ControlsScreen
	var tcs: Script = TouchControls
	var os: Script = OptionsScreen
	var vp := a.vp()

	# 1. what the row promises
	var hint := String(os.call(&"hint_of", &"opt_controls")) if cs.has_method(&"has_touch") else String(OptionsScreen.HINTS.get(&"opt_controls", ""))
	TestLib.check(hint.to_lower().contains("touch buttons") and hint.to_lower().contains("resize") and not hint.to_lower().contains("key"), "on a phone BUTTON LAYOUT promises what a phone gets (the editor moves and sizes): '%s'" % hint)

	# 2. the screen
	await _open_controls()
	TestLib.check(_has("ctl_tab_touch"), "the controls screen has a TOUCH tab")
	TestLib.check(not _has("ctl_tab_key"), "a phone is not offered a KEYBOARD tab")
	TestLib.check(_has("ctl_tab_pad") and _has("ctl_back"), "CONTROLLER and BACK are there")
	TestLib.check(_has("ctl_touch_move") and _has("ctl_touch_reset") and _has("ctl_touch_keep"), "the TOUCH tab opens first: MOVE BUTTONS, RESET PLACES, KEEP TOUCH BUTTONS")
	var rows := 0
	for b: Dictionary in hud.buttons:
		rows += 1 if String(b["id"]).begins_with("ctl_row_") else 0
	TestLib.check(rows == 0 and cs.get(&"listening") == &"", "no row of the first page asks a phone to press a key (%d)" % rows)
	var bad := a.geometry("controls", a.hud_controls())
	TestLib.check(bad.is_empty(), "every target of the controls screen answers on 44 px and none overlaps (%s)" % ", ".join(bad.slice(0, 3)))

	# 3. KEEP TOUCH BUTTONS
	var us: Script = UiSettings
	await _tap("ctl_touch_keep")
	TestLib.check(hud.settings.get(&"touch_always") == true and us.get(&"s_touch_always") == true, "a tap on KEEP TOUCH BUTTONS turns it on")
	var disk := UiSettings.new(hud.settings.path)
	disk.load_file()
	TestLib.check(disk.get(&"touch_always") == true, "and it is saved")
	await _tap("ctl_touch_keep")
	TestLib.check(hud.settings.get(&"touch_always") == false and us.get(&"s_touch_always") == false, "the next tap turns it off")

	# the two buttons a default play frame leaves out are the player's to switch on
	TestLib.check(_has("ctl_touch_aim") and _has("ctl_touch_tp"), "the TOUCH tab has AIM BUTTON and TELEPORT BUTTON")
	await _tap("ctl_touch_tp")
	await _tap("ctl_touch_aim")
	TestLib.check(hud.settings.get(&"touch_teleport") == true and us.get(&"s_touch_teleport") == true and hud.settings.get(&"touch_aim") == true and us.get(&"s_touch_aim") == true, "a tap turns each of them on")
	disk = UiSettings.new(hud.settings.path)
	disk.load_file()
	TestLib.check(disk.get(&"touch_teleport") == true and disk.get(&"touch_aim") == true, "and they are saved")
	hud._options_open = false
	UiSettings.s_opt_page = 0
	Game.state = &"play"
	hud._layout_key = ""
	await a.pframes(8)
	TestLib.check(not a.hud_button("aim").is_empty() and not a.hud_button("blink").is_empty(), "in play AIM and TELEPORT are on the street screen then")
	await _open_controls()
	await _tap("ctl_touch_tp")
	await _tap("ctl_touch_aim")
	TestLib.check(hud.settings.get(&"touch_teleport") == false and hud.settings.get(&"touch_aim") == false, "the next tap turns each of them off")
	Game.state = &"play"
	hud._options_open = false
	await a.pframes(6)
	TestLib.check(a.hud_button("aim").is_empty() and a.hud_button("blink").is_empty(), "and the default street frame is without them again")
	await _open_controls()

	# 4. MOVE BUTTONS
	TestLib.check(await _tap("ctl_touch_move") and cs.get(&"editing") == true, "a tap on MOVE BUTTONS opens the editor")
	if cs.get(&"editing") != true:
		await a.shutdown()
		return
	TestLib.check(_has("ctl_tl_mode") and _has("ctl_tl_reset") and _has("ctl_back"), "the editor has its mode, RESET and BACK")
	bad = a.geometry("editor", a.hud_controls())
	TestLib.check(bad.is_empty(), "every button of the editor answers on 44 px (%s)" % ", ".join(bad.slice(0, 3)))
	var jump := _jump_row()
	var key := String(tcs.call(&"offset_key", jump))
	TestLib.check(key == TouchLayout.key_of(jump), "the editor and the play layer name JUMP's place alike")
	var from: Vector2 = TouchControls.centre_at(jump, vp)
	var keep := Rect2()
	var delta := Vector2.ZERO
	TestLib.check((tcs.call(&"layout_problems", vp, keep) as Array).is_empty(), "at rest the editor's rule finds nothing wrong with the layout")
	for dist: float in [60.0, 40.0, 80.0]:                        # a place with room: the editor's own rule says which
		for i in 12:
			var d := Vector2.RIGHT.rotated(TAU * float(i) / 12.0) * dist
			var o: Vector2 = tcs.call(&"to_offset", jump, d, vp)
			UiSettings.s_touch_layout = {key: [o.x, o.y, 1.0]}
			var free := (tcs.call(&"layout_problems", vp, keep) as Array).is_empty()
			UiSettings.s_touch_layout = {}
			if free and delta == Vector2.ZERO:
				delta = d.round()
	TestLib.check(delta != Vector2.ZERO, "there is a free place near JUMP to move it to")
	var denied0 := TouchLayout.denied
	await a.drag(from, from + delta, 8)
	await a.frames(4)
	var now: Vector2 = TouchControls.centre_at(jump, vp)
	TestLib.check(TouchLayout.denied == denied0 and now.distance_to(from + delta) < 6.0, "a finger drags JUMP to a new place and it stays there (%s, wanted %s)" % [str(now.round()), str((from + delta).round())])
	TestLib.check((hud.settings.get(&"touch_layout") as Dictionary).has(key), "the place is in the settings")
	disk = UiSettings.new(hud.settings.path)
	disk.load_file()
	TestLib.check((disk.get(&"touch_layout") as Dictionary).has(key), "and in the file")

	# a drop on another button is refused
	var fire := {}
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == &"fire" and b["need"] == &"fire":
			fire = b
	var refused0 := TouchLayout.denied
	await a.drag(now, TouchControls.centre_at(fire, vp), 8)
	await a.frames(4)
	TestLib.check(TouchLayout.denied == refused0 + 1 and TouchControls.centre_at(jump, vp).distance_to(now) < 1.0, "JUMP dropped on FIRE goes back to where it was")
	TestLib.check(TouchLayout.note != "", "and the editor says why (%s)" % TouchLayout.note)
	TestLib.check((tcs.call(&"layout_problems", vp, keep) as Array).is_empty(), "the layout is sound after both drags")

	# DONE, and in play the button is where it was put
	TestLib.check(await _tap("ctl_back") and cs.get(&"editing") == false and _has("ctl_touch_move"), "BACK leaves the editor for the TOUCH tab")
	hud._options_open = false
	UiSettings.s_opt_page = 0
	Game.state = &"play"
	hud._layout_key = ""
	await a.pframes(8)
	var jb := a.hud_button("jump")
	TestLib.check(not jb.is_empty() and (jb["centre"] as Vector2).distance_to(now) < 2.0, "in play JUMP is drawn at its new place")
	a.finger_down(now, 0)
	var jumped := false
	for f in 4:
		await a.tree.process_frame
		jumped = jumped or Input.is_action_pressed(&"jump")
	a.finger_up(0)
	await a.pframes(3)
	TestLib.check(jumped, "and a finger there jumps")
	a.finger_down(from + (from - now).normalized() * float(jump["r"]) * tc._scale() * 0.6, 0)        # the far side of the old place
	var old := false
	for f in 4:
		await a.tree.process_frame
		old = old or Input.is_action_pressed(&"jump")
	a.finger_up(0)
	await a.pframes(3)
	TestLib.check(not old or delta.length() < float(jump["r"]) * tc._scale(), "the old place no longer jumps")

	# RESET
	await _open_controls()
	TestLib.check(await _tap("ctl_touch_reset"), "RESET PLACES is on the TOUCH tab")
	TestLib.check((hud.settings.get(&"touch_layout") as Dictionary).is_empty() and TouchControls.centre_at(jump, vp).distance_to(from) < 0.5, "RESET PLACES puts every button back")
	disk = UiSettings.new(hud.settings.path)
	disk.load_file()
	TestLib.check((disk.get(&"touch_layout") as Dictionary).is_empty(), "and the file agrees")
	hud._options_open = false
	UiSettings.s_opt_page = 0
	Game.state = &"play"
	await a.frames(3)
	await a.shutdown()
