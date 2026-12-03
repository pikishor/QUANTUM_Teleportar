extends RefCounted
## Wave 137, the UI audit (docs/sprint/audit_w137/ui.md), part 2 of 3: THE MENUS, on the real main scene as a phone (844x390, touch forced), pressed by a REAL finger
## (tests/touch_audit_lib.gd sends InputEventScreenTouch). Every check fails on the code before the wave.
##   #1   HUD SIZE 110 / 120 %: no menu button leaves the screen (the menus were scaled with the play HUD and their bottom rows went under the edge)
##   #3   NEW GAME with a save asks first: one tap erases nothing
##   #12  RESET PAGE asks first, and stands away from BACK
##   #13  RESET PROGRESS in the pause options is off and says why
##   #19  played, paused, left: the title offers CONTINUE
##   #20  EXTRAS > ABOUT: credits, licences, privacy
## Run: tools/test.sh tests/test_w137_ui_menus.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit


func _btn(id: String) -> Dictionary:
	a.hud._ensure_layout()
	for b: Dictionary in a.hud.buttons:
		if String(b["id"]) == id:
			return b
	return {}


func _tap_id(id: String) -> bool:
	var c := a.find(a.controls(), id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	return true


## The buttons of the screen that is up which do not lie whole on the screen.
func _outside(tag: String) -> Array[String]:
	var out: Array[String] = []
	a.hud._layout_key = ""
	a.hud._ensure_layout()
	var vp := a.vp()
	for b: Dictionary in a.hud.buttons:
		var r: Rect2 = b["rect"]
		if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > vp.x + 0.5 or r.end.y > vp.y + 0.5:
			out.append("%s/%s (%d..%d of %d)" % [tag, b["id"], int(r.position.y), int(r.end.y), int(vp.y)])
	return out


func _walk(state: StringName, paths: Array) -> Array[String]:
	var bad: Array[String] = []
	var seen := 0
	for path: Array in paths:
		await a.to_root(state)
		var ok := true
		for id: StringName in path:
			ok = ok and a.hud.press_button(id)
		if not ok:
			bad.append("%s %s: cannot be opened" % [state, str(path)])
			continue
		await a.frames(1)
		seen += a.hud.buttons.size()
		bad.append_array(_outside("%s%s" % [state, str(path)]))
	if seen < paths.size() * 2:
		bad.append("%s: only %d buttons seen" % [state, seen])
	return bad


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137menus")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		return
	var prog := Game.progress as Progress
	var st := a.hud.settings

	# --- #19: an early quit is a run to continue --------------------------------------------------------------------------
	prog.new_campaign()                                      # a campaign nobody has played yet
	prog.save_file()
	var cf0 := ConfigFile.new()
	cf0.load(prog.path)
	var marked0: bool = cf0.get_value("meta", "started", false) == true
	await a.to_root(&"play")
	await a.to_root(&"paused")                               # the player played and paused ...
	prog.save_file()                                          # ... the pause saved (autosave is off in the test) ...
	await a.to_root(&"menu")                                 # ... and came back to the title
	var cf1 := ConfigFile.new()
	cf1.load(prog.path)
	TestLib.check(not marked0 and cf1.get_value("meta", "started", false) == true and not a.find(a.controls(), "continue").is_empty(), "#19 after playing and pausing once the save is marked as played and the title offers CONTINUE (unplayed: %s, played: %s)" % [marked0, cf1.get_value("meta", "started", "no mark")])

	# --- #3: NEW GAME asks before it erases -------------------------------------------------------------------------------
	prog.credits = 777
	prog.save_file()
	await a.goto(&"menu", ["menu_gear"])
	var has_new := not a.find(a.controls(), "deploy").is_empty()
	TestLib.check(has_new, "#3 EXTRAS offers NEW GAME when there is a save")
	if has_new:
		await _tap_id("deploy")
		TestLib.check(Game.state == &"menu" and prog.credits == 777 and prog.has_save(), "#3 one tap on NEW GAME erases nothing (state %s, %d credits)" % [Game.state, prog.credits])
		TestLib.check(a.hud.get(&"newgame_armed") == true and str(_btn("deploy").get("label", "")).contains("TAP AGAIN"), "#3 the button asks: %s" % str(_btn("deploy").get("label", "")))
		await _tap_id("options")
		await a.goto(&"menu", ["menu_gear"])
		TestLib.check(a.hud.get(&"newgame_armed") != true, "#3 leaving the screen takes the question back")
		await _tap_id("deploy")
		await _tap_id("deploy")
		TestLib.check(Game.state != &"menu" and prog.credits == 0, "#3 the second tap starts the new game (state %s, %d credits)" % [Game.state, prog.credits])
	prog.credits = 777
	prog.save_file()

	# --- #12: RESET PAGE asks first ---------------------------------------------------------------------------------------
	await a.goto(&"menu", ["options"])
	st.left_hand = true
	st.publish(false)
	a.hud._layout_key = ""
	var back := _btn("options_back")
	var reset := _btn("opt_reset_tab")
	TestLib.check(not back.is_empty() and not reset.is_empty(), "#12 OPTIONS has BACK and RESET PAGE")
	if not back.is_empty() and not reset.is_empty():
		var gap := maxf((reset["rect"] as Rect2).position.x - (back["rect"] as Rect2).end.x, (back["rect"] as Rect2).position.x - (reset["rect"] as Rect2).end.x)
		TestLib.check(gap >= 100.0, "#12 RESET PAGE stands away from BACK (%d canvas px between them)" % int(gap))
		await _tap_id("opt_reset_tab")
		TestLib.check(st.left_hand, "#12 one tap on RESET PAGE resets nothing")
		TestLib.check(str(_btn("opt_reset_tab").get("label", "")).contains("TAP AGAIN"), "#12 it asks: %s" % str(_btn("opt_reset_tab").get("label", "")))
		await _tap_id("opt_tab_1")
		await _tap_id("opt_tab_0")
		TestLib.check(st.left_hand and not str(_btn("opt_reset_tab").get("label", "")).contains("TAP AGAIN"), "#12 another button takes the question back")
		await _tap_id("opt_reset_tab")
		await _tap_id("opt_reset_tab")
		TestLib.check(not st.left_hand, "#12 the second tap resets the page")
	st.left_hand = false
	st.publish(false)

	# --- #13: RESET PROGRESS in the pause menu ----------------------------------------------------------------------------
	await a.goto(&"paused", ["options", "opt_tab_4"])
	var rp := _btn("opt_reset")
	TestLib.check(not rp.is_empty() and rp.get("disabled", false) == true, "#13 RESET PROGRESS is shown as off in the pause options")
	TestLib.check(str(rp.get("hint", "")).to_lower().contains("title"), "#13 its line says where it works ('%s')" % str(rp.get("hint", "")))
	var msgs: Array[String] = []
	var on_msg := func(t: String, _s: float) -> void: msgs.append(t)
	Game.message.connect(on_msg)
	await _tap_id("opt_reset")
	await _tap_id("opt_reset")
	Game.message.disconnect(on_msg)
	TestLib.check(not OptionsScreen.reset_armed and prog.credits == 777 and prog.has_save(), "#13 tapping it twice in the pause menu erases nothing and arms nothing")
	TestLib.check(not msgs.is_empty() and msgs[0].contains("TITLE"), "#13 the tap answers with why %s" % str(msgs))
	await a.goto(&"menu", ["options", "opt_tab_4"])
	TestLib.check(_btn("opt_reset").get("disabled", false) != true, "#13 on the title screen RESET PROGRESS is on")

	# --- #20: ABOUT -------------------------------------------------------------------------------------------------------
	var about := load("res://scripts/ui/about_screen.gd") as GDScript
	TestLib.check(about != null, "#20 there is an ABOUT screen")
	for state: StringName in [&"menu"]:
		await a.goto(state, ["menu_gear"])
		var has := not a.find(a.controls(), "about").is_empty()
		TestLib.check(has, "#20 EXTRAS of the %s screen has ABOUT" % ("title" if state == &"menu" else "pause"))
		if not has or about == null:
			continue
		await _tap_id("about")
		TestLib.check(a.hud.get(&"_about_open") == true, "#20 a tap opens it")
		var pages := int(about.call(&"page_count", a.hud))
		TestLib.check(pages >= 3, "#20 it has the about page, the credits and the licence pages (%d)" % pages)
		var small: Array[String] = []
		for id in ["about_back", "about_next", "about_prev"]:
			var b := _btn(id)
			if b.is_empty() or a.px((b["rect"] as Rect2).size.y) < 43.5 or a.px((b["rect"] as Rect2).size.x) < 43.5:
				small.append(id)
		TestLib.check(small.is_empty() and _outside("about").is_empty(), "#20 BACK, PREV and NEXT are there, on the screen and finger sized %s %s" % [str(small), str(_outside("about"))])
		await _tap_id("about_next")
		TestLib.check(int(about.get(&"page")) == 1, "#20 NEXT turns the page")
		await _tap_id("about_prev")
		TestLib.check(int(about.get(&"page")) == 0, "#20 PREV turns it back")
		await a.back_key()
		TestLib.check(a.hud.get(&"_about_open") != true and Game.state == state, "#20 the phone's BACK key closes it")
		await _tap_id("about")
		await _tap_id("about_back")
		TestLib.check(a.hud.get(&"_about_open") != true, "#20 its BACK button closes it")
	if about != null:
		var lic: PackedStringArray = about.call(&"licence_text")
		var joined := "\n".join(lic)
		TestLib.check(joined.contains("Godot Engine") and joined.contains("Permission is hereby granted") and joined.to_lower().contains("freetype"), "#20 the licence pages carry the engine's MIT text and its components (%d lines)" % lic.size())
		var first := ""
		for line: String in (about.get_script_constant_map()["PAGES"][0][1] as Array):
			first += line + "\n"
		TestLib.check(first.contains("no personal data") and first.contains("vibration"), "#20 the first page says what the game collects (nothing) and the one permission it uses")
		var credits := ""
		for line: String in (about.get_script_constant_map()["PAGES"][1][1] as Array):
			credits += line + "\n"
		TestLib.check(credits.contains("Godot Engine") or credits.contains("GODOT ENGINE"), "#20 the credits name the engine")
		TestLib.check(credits.contains("FluidR3") and credits.contains("Frank Wen") and credits.contains("MIT"), "#20 the credits carry the notice of the one part that is not CC0: the music's SoundFont (docs/THIRD_PARTY.md)")
		for l in ["es", "hi"]:
			var miss: Array[String] = []
			for pg: Array in about.get_script_constant_map()["PAGES"]:
				for line: String in pg[1]:
					if line != "" and line != "QUANTUM TELEPORTAR" and not Tr.has_tr(l, line):
						miss.append(line)
			TestLib.check(miss.is_empty(), "#20 %s: every line of ABOUT and CREDITS has a translation %s" % [l, str(miss)])

	# --- #1: HUD SIZE never pushes a menu button off the screen --------------------------------------------------------------
	var title_paths := [[], [&"options"], [&"options", &"opt_tab_1"], [&"options", &"opt_tab_2"], [&"options", &"opt_tab_3"], [&"options", &"opt_tab_4"], [&"options", &"opt_controls"],
		[&"menu_gear"], [&"menu_gear", &"about"]]
	var pause_paths := [[], [&"options"], [&"options", &"opt_tab_1"], [&"options", &"opt_tab_4"], [&"menu_gear"], [&"board_open"], [&"loadout"], [&"hero_open"]]
	var hs0 := st.hud_scale
	for hs: float in [1.0, 1.1, 1.2]:
		st.hud_scale = hs
		st.publish(false)
		var bad := await _walk(&"menu", title_paths)
		bad.append_array(await _walk(&"paused", pause_paths))
		TestLib.check(bad.is_empty(), "#1 HUD SIZE %d %%: every button of the title, OPTIONS, EXTRAS, ABOUT and the pause screens is on the screen (%d off: %s)" % [roundi(hs * 100.0), bad.size(), str(bad.slice(0, 6))])
	var ms: Variant = (load("res://scripts/ui/ui_util.gd") as GDScript).call(&"menu_scale", a.vp()) if (load("res://scripts/ui/ui_util.gd") as GDScript).has_method(&"menu_scale") else null
	TestLib.check(ms is float and is_equal_approx(float(ms), a.vp().y / UiUtil.BASE_H), "#1 at HUD SIZE 120 %% the menus are drawn at 100 %% (%s)" % str(ms))
	st.hud_scale = 0.8
	st.publish(false)
	var ms2: Variant = (load("res://scripts/ui/ui_util.gd") as GDScript).call(&"menu_scale", a.vp()) if (load("res://scripts/ui/ui_util.gd") as GDScript).has_method(&"menu_scale") else null
	TestLib.check(ms2 is float and float(ms2) < a.vp().y / UiUtil.BASE_H, "#1 a smaller HUD SIZE still makes the menus smaller, as before (%s)" % str(ms2))
	st.hud_scale = hs0
	st.publish(false)
	await a.to_root(&"menu")
	await a.shutdown()
