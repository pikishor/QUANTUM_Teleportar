extends RefCounted
## WAVE 137 controls audit: WHERE THE PLAY BUTTONS STAND. The real main scene as an 844x390 phone, on foot on the street, REAL fingers.
##   2  LEFT HAND: no button stands on the minimap or on another button (MORE closed and open), a tap on MORE opens MORE and not the map;
##   6  BUTTONS 140 % and 80 %: no two drawn buttons touch, in any mode of the table, and a finger at 80 % of JUMP's radius toward FIRE presses JUMP (FIRE took it);
##   13 HUD SIZE 80 %: every button still answers on 44 real px and the main ones are still drawn 56 px across;
##   14 MORE open with ULT and GADGET: no two drawn buttons touch, and a finger on the rim of ULT toward GADGET is ULT's;
##   the table itself is sound in both hands (TouchControls.layout_problems, the rule the MOVE BUTTONS editor holds a drop to).
## Fails on the code before wave 137: MORE on the minimap in LEFT HAND (the map opened), FIRE over JUMP at 140 %, 41 px targets at HUD SIZE 80 %.
## Run: tools/test.sh tests/test_w137_touch_layout.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
const MODES: Array[StringName] = [&"foot", &"car", &"tank", &"air", &"interior"]
var a: Audit
var tc: TouchControls
var p: Player


func _setup(left: bool, size: float, hud_scale: float) -> void:
	a.release_all_fingers()
	UiSettings.s_left_hand = left
	UiSettings.s_button_size = size
	UiSettings.s_hud_scale = hud_scale
	Game.state = &"play"
	tc.more_open = false
	await a.pframes(6)


## The lines of the lib's geometry check for the touch buttons on screen now (small targets, overlaps, off screen).
func _bad(ctx: String) -> Array[String]:
	return a.geometry(ctx, a.touch_controls())


func _report(ctx: String, what: String, drawn := true) -> void:
	var bad: Array[String] = []
	for line in _bad(ctx):
		if drawn or not line.contains("is drawn"):                # BUTTONS 80 % is the player's own choice of a smaller disc: what answers is held to 44 px all the same
			bad.append(line)
	for line in bad:
		print("LAYOUT: ", line)
	TestLib.check(bad.is_empty(), "%s: %s (%d faults%s)" % [ctx, what, bad.size(), "" if bad.is_empty() else ": " + bad[0]])


## What is drawn of button `b`: half its width and half its height, canvas px.
func _half(b: Dictionary) -> Vector2:
	var r: float = tc.call(&"draw_radius", b) if tc.has_method(&"draw_radius") else float(b["r"]) * tc._scale() * UiSettings.s_button_size
	return Vector2(r * (1.12 if TouchControls.spot(b).get("chip", false) else 1.0), r)


## Pairs of the table that can be on screen together in `mode` and whose drawn shapes are over each other.
func _table_overlaps(mode: StringName) -> Array[String]:
	var out: Array[String] = []
	var vp := a.vp()
	var list := TouchControls.buttons_of(mode)
	for i in list.size():
		for j in range(i + 1, list.size()):
			var x: Dictionary = list[i]
			var y: Dictionary = list[j]
			if TouchControls.exclusive(x, y):
				continue
			var d := TouchControls.centre_at(x, vp) - TouchControls.centre_at(y, vp)
			if d.length() < 1.0:
				continue                                              # two labels of one slot
			var hx := _half(x)
			var hy := _half(y)
			var over := false
			if TouchControls.spot(x).get("chip", false) or TouchControls.spot(y).get("chip", false):
				over = absf(d.x) < hx.x + hy.x - 1.0 and absf(d.y) < hx.y + hy.y - 1.0
			else:
				over = d.length() < hx.y + hy.y - 1.0
			if over:
				out.append("%s: %s over %s" % [mode, x["label"], y["label"]])
	return out


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137layout")
	TestLib.check(ok, "main.tscn boots as an 844x390 phone with the touch controls")
	if not ok:
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	p = Game.player as Player
	tc = a.tc
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	(Game.enemies as EnemyManager).clear()
	p.teleport_to(STREET)
	await a.pframes(30)
	var hero_before := WeaponDefs.hero_mode
	WeaponDefs.hero_mode = true                                   # ULT is in MORE
	var gadget_before := Gear.gadget
	Gear.gadget = Gear.GADGET_IDS[0]                              # and so is GADGET
	var tcs: Script = TouchControls
	var us: Script = UiSettings
	us.set(&"s_touch_aim", true)                                  # the two chips a default frame leaves out are laid out with the rest (AIM BUTTON ALWAYS, TELEPORT BUTTON ON)
	us.set(&"s_touch_teleport", true)

	# 2. LEFT HAND
	await _setup(true, 1.0, 1.0)
	_report("left hand", "no button on the minimap or on another")
	var more := a.hud_button("more")
	TestLib.check(not more.is_empty(), "LEFT HAND: MORE is on the screen")
	if not more.is_empty():
		var mm: Rect2 = tc.call(&"_minimap_rect")
		TestLib.check(not mm.grow(4.0).has_point(a.centre_of(more)), "LEFT HAND: MORE does not stand on the minimap (%s in %s)" % [str(a.centre_of(more).round()), str(mm)])
		await a.fast_tap(a.centre_of(more))
		await a.pframes(4)
		TestLib.check(tc.more_open and not MapScreen.up, "LEFT HAND: a tap on MORE opens MORE, not the map (more %s, map %s)" % [tc.more_open, MapScreen.up])
		if MapScreen.up:
			a.map_screen().close_screen()
			await a.pframes(4)
		tc.more_open = true
		await a.pframes(4)
		_report("left hand, MORE open", "no button on the minimap or on another")
		for c: Dictionary in a.touch_controls():
			if c["src"] == "touch" and c["kind"] == "disc" and c["id"] != "pause":
				TestLib.check(not mm.has_point(c["centre"]), "LEFT HAND, MORE open: %s is not on the minimap" % c["id"])
	for left: bool in [false, true]:
		UiSettings.s_left_hand = left
		var probs: Variant = tcs.call(&"layout_problems", a.vp()) if tc.has_method(&"hit_radius") else ["no layout_problems"]
		TestLib.check(probs is Array and (probs as Array).is_empty(), "the table is sound, left hand %s: %s" % [left, str(probs)])

	# 6. BUTTONS 140 % and 80 %
	for size: float in [1.4, 0.8]:
		await _setup(false, size, 1.0)
		_report("buttons %d%%" % int(size * 100.0), "no two buttons touch, every one answers on 44 px", size >= 1.0)
		tc.more_open = true
		await a.pframes(4)
		_report("buttons %d%%, MORE open" % int(size * 100.0), "no two buttons touch", size >= 1.0)
		tc.more_open = false
		for left: bool in [false, true]:
			UiSettings.s_left_hand = left
			for mode in MODES:
				var over := _table_overlaps(mode)
				TestLib.check(over.is_empty(), "buttons %d%%, left hand %s, %s: no two drawn buttons of the table touch (%s)" % [int(size * 100.0), left, mode, ", ".join(over.slice(0, 4))])
		UiSettings.s_left_hand = false
	await _setup(false, 1.4, 1.0)
	var jump := a.hud_button("jump")
	var fire := a.hud_button("fire")
	TestLib.check(not jump.is_empty() and not fire.is_empty(), "JUMP and FIRE are on the street screen")
	if not jump.is_empty() and not fire.is_empty():
		var jc: Vector2 = jump["centre"]
		var at := jc + ((fire["centre"] as Vector2) - jc).normalized() * float(jump["r"]) * 0.8
		a.finger_down(at, 0)
		var jumped := false
		var fired := false
		for f in 4:                                                # the press is read on every frame the finger is down
			await a.tree.process_frame
			jumped = jumped or Input.is_action_pressed(&"jump")
			fired = fired or Input.is_action_pressed(&"fire")
		TestLib.check(jumped and not fired, "140 %%: a finger at 80 %% of JUMP's radius toward FIRE presses JUMP (jump %s, fire %s)" % [jumped, fired])
		a.finger_up(0)
		await a.pframes(3)

	# 13. HUD SIZE 80 %
	await _setup(false, 1.0, 0.8)
	_report("hud size 80%", "every button answers on 44 px, the main ones are drawn 56 px")
	tc.more_open = true
	await a.pframes(4)
	_report("hud size 80%, MORE open", "every button answers on 44 px")

	# 14. MORE with ULT and GADGET
	await _setup(false, 1.0, 1.0)
	tc.more_open = true
	await a.pframes(4)
	_report("MORE open", "no two buttons touch")
	var ult := a.hud_button("ultimate")
	var gadget := a.hud_button("gadget")
	TestLib.check(not ult.is_empty() and not gadget.is_empty(), "ULT and GADGET are in MORE")
	if not ult.is_empty() and not gadget.is_empty() and tc.has_method(&"button_under"):
		var uc: Vector2 = ult["centre"]
		var rim := uc + ((gadget["centre"] as Vector2) - uc).normalized() * float(ult["r"]) * 0.97
		var got: Dictionary = tc.call(&"button_under", rim)
		TestLib.check(got.get("action", &"") == &"ultimate", "a finger on the rim of ULT toward GADGET is ULT's (%s)" % got.get("action", &""))
	else:
		TestLib.check(tc.has_method(&"button_under"), "the touch layer picks the button nearest the finger")
	WeaponDefs.hero_mode = hero_before
	Gear.gadget = gadget_before
	us.set(&"s_touch_aim", false)
	us.set(&"s_touch_teleport", false)
	await _setup(false, 1.0, 1.0)
	await a.shutdown()
