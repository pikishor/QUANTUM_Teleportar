extends RefCounted
## Wave 137, the UI audit (docs/sprint/audit_w137/ui.md), part 1 of 3: the rules that need no main scene. Every check here fails on the code before the wave.
##   #2 #23  the Android presets ask for VIBRATE and nothing else
##   #5      every first-use hint of a phone names a button that exists, and nothing waits for another hint
##   #6 #22  the touch layer, the garage, the result card, the option hints, the loading steps and ABOUT have Spanish and Hindi text
##   #7      a first launch takes the phone's language
##   #8      TEXT SIZE 150 % makes an unbounded menu line 150 %
##   #9      rockets and delayed blasts stand still while the game is paused
##   #10     a graphics tier the player picked is never lowered; AUTO lowers and gives back
##   #14     the hint of the civilian option says what it does
##   #16     the first-launch notice is shown once
##   #17     no story or footer text under 18 px
##   #18     the ship engine and the crossing bell play on the SFX bus
##   #19     an early quit (played, paused, left) is a save to continue
##   #21     the loading cover stays while the build holds it
## Run: tools/test.sh tests/test_w137_ui_rules.gd

const TIMEOUT_SECONDS := 100


func _script(path: String) -> GDScript:
	return load(path) as GDScript


func _src(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func run(host: Node) -> void:
	_presets()
	_hints()
	_words()
	_language()
	_text_size()
	_option_hint()
	_small_text()
	_buses()
	_saves()
	await _paused_time(host)
	await _governor(host)
	await _cover(host)
	await _back_while_loading(host)


# --- #2 #23 ---------------------------------------------------------------------------------------------------------------
func _presets() -> void:
	var cf := ConfigFile.new()
	TestLib.check(cf.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
	var android := 0
	for sec in cf.get_sections():
		if not sec.ends_with(".options"):
			continue
		var head := sec.trim_suffix(".options")
		if str(cf.get_value(head, "platform", "")) != "Android":
			continue
		android += 1
		TestLib.check(cf.get_value(sec, "permissions/vibrate", false) == true, "#2 %s asks for VIBRATE (without it the HAPTICS option does nothing on a phone)" % head)
		var others: Array[String] = []
		for k in cf.get_section_keys(sec):
			if k.begins_with("permissions/") and k != "permissions/vibrate":
				var v: Variant = cf.get_value(sec, k)
				if v is bool and v == true or (v is PackedStringArray and not (v as PackedStringArray).is_empty()):
					others.append(k)
		TestLib.check(others.is_empty(), "#23 %s asks for no other permission %s" % [head, str(others)])
	TestLib.check(android >= 1, "there is an Android preset (%d)" % android)
	TestLib.check(int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) == 4, "#23 the game is locked to landscape (sensor landscape)")


# --- #5 -------------------------------------------------------------------------------------------------------------------
func _hints() -> void:
	var labels := {}                    # action -> every word a button of that action can wear
	for b: Dictionary in TouchControls.BUTTONS:
		if not labels.has(b["action"]):
			labels[b["action"]] = []
		(labels[b["action"]] as Array).append(str(b["label"]))
	var bad: Array[String] = []
	var ids: Array[StringName] = []
	for h: Dictionary in FirstUse.HINTS:
		ids.append(h["id"])
		var show: StringName = h.get("show", &"")
		var touch := str(h["touch"])
		if show == &"":
			bad.append("%s: points at nothing" % h["id"])
			continue
		if [&"stick", &"minimap", &"pause"].has(show):
			continue
		var btn := str(h.get("btn", ""))
		var dyn: Variant = _script("res://scripts/ui/touch_controls.gd").get_script_constant_map().get("DYNAMIC_LABELS", [])
		if not labels.has(show):
			bad.append("%s: no touch button has the action %s" % [h["id"], show])
		elif btn == "" or not touch.contains(btn):
			bad.append("%s: '%s' does not name its button '%s'" % [h["id"], touch, btn])
		elif not (labels[show] as Array).has(btn) and not (dyn as Array).has(btn):
			bad.append("%s: no button of %s is labelled %s" % [h["id"], show, btn])
	TestLib.check(bad.is_empty(), "#5 every phone hint names a button that is on the touch layer %s" % str(bad))
	for want: StringName in [&"swing", &"zip", &"weapon", &"more"]:
		TestLib.check(ids.has(want), "#5 there is a first-use hint for %s" % want)
	var aim := ""
	for h: Dictionary in FirstUse.HINTS:
		if h["id"] == &"aim":
			aim = str(h["touch"])
	TestLib.check(not aim.contains("AIM BUTTON") and aim.contains("FIRE"), "#5 the aim hint no longer names an AIM button the street does not have ('%s')" % aim)


# --- #6 #22 ---------------------------------------------------------------------------------------------------------------
func _words() -> void:
	var want: Array[String] = []
	for b: Dictionary in TouchControls.BUTTONS:
		if not want.has(str(b["label"])):
			want.append(str(b["label"]))
	for w: String in ["GAS", "BRAKE", "SWING", "ZIP", "FLY", "LAND", "ABILITY", "HORN", "LET GO", "CLIMB", "BOOST", "ROCKET", "MISSILE", "BOMB", "SEND REPORT",
			"TOP SPEED AND PICK-UP", "MORE HIT POINTS", "STICKS TO THE ROAD", "DAMAGE AND AMMO", "PAINT", "WEAPON CRATE", "NEW WEAPON MOD", "EQUIP NOW", "EQUIPPED", "UNLOCKED",
			"CALL IN", "HELICOPTER", "PLANE", "POST FX", "CUTSCENES", "DAMAGE NUMBERS", "DIFFICULTY", "STORY CHATTER", "FPS DISPLAY", "ABOUT", "REGION", "WORLD",
			"BUILDING THE CITY", "WARMING UP", "HOLD FIRE: IT AIMS FOR YOU", "TAP THE MINIMAP FOR THE MAP", "GRAPHICS RAISED TO", "ZOOM %dX"]:
		if not want.has(w):
			want.append(w)
	for id: StringName in OptionsScreen.HINTS:
		want.append(str(OptionsScreen.HINTS[id]))
	for l in ["es", "hi"]:
		var miss: Array[String] = []
		for w in want:
			if w.strip_edges() != "" and not w.is_valid_int() and not Tr.has_tr(l, w):
				miss.append(w)
		TestLib.check(miss.is_empty(), "#6 #22 %s: every touch button, garage, result card, option hint and loading word has a translation (%d missing: %s)" % [l, miss.size(), str(miss.slice(0, 12))])
	var was := Tr.lang
	Tr.set_lang("es")
	var counted: Variant = _script("res://scripts/common/strings.gd").call(&"t_count", "FLARE 12") if _script("res://scripts/common/strings.gd").has_method(&"t_count") else null
	TestLib.check(str(counted) == "BENGALA 12", "#6 a button word with a count keeps its number in Spanish (%s)" % str(counted))
	TestLib.check(Tr.t("ZOOM 2X") == "ZOOM 2X" and Tr.t("GAS") == "GAS" and Tr.t("BRAKE") == "FRENO", "#6 BRAKE reads FRENO in Spanish (%s)" % Tr.t("BRAKE"))
	Tr.set_lang("hi")
	TestLib.check(Tr.t("BRAKE") != "BRAKE" and Tr.t("ZOOM 2X") != "ZOOM 2X", "#6 BRAKE and ZOOM 2X are Hindi in Hindi (%s, %s)" % [Tr.t("BRAKE"), Tr.t("ZOOM 2X")])
	Tr.set_lang(was)
	for f: String in ["res://scripts/ui/garage_screen.gd", "res://scripts/ui/result_card.gd", "res://scripts/ui/touch_controls.gd", "res://scripts/ui/call_in.gd", "res://scripts/ui/map_screen.gd"]:
		TestLib.check(_src(f).contains("Tr.t"), "#6 %s sends its text through Tr" % f.get_file())


# --- #7 -------------------------------------------------------------------------------------------------------------------
func _language() -> void:
	var us := _script("res://scripts/ui/ui_settings.gd")
	var path := "user://w137_no_such_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for l in ["es", "hi"]:
		us.set(&"locale_override", l)
		TestLib.check(UiSettings.new(path).language == l, "#7 a first launch on a phone set to '%s' starts in that language (%s)" % [l, UiSettings.new(path).language])
	us.set(&"locale_override", "fr")
	TestLib.check(UiSettings.new(path).language == "en", "#7 a language the game does not have falls back to English")
	us.set(&"locale_override", "es")
	var st := UiSettings.new(path)
	st.language = "en"
	st.save()
	TestLib.check(UiSettings.new(path).language == "en", "#7 a saved choice wins over the phone's language")
	us.set(&"locale_override", "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- #8 -------------------------------------------------------------------------------------------------------------------
func _text_size() -> void:
	var tr := _script("res://scripts/common/strings.gd")
	var font := UiUtil.font()
	var was := Tr.text_scale
	Tr.text_scale = 1.5
	var free: Variant = tr.call(&"menu_size", font, "BACK", 0.0, 20) if tr.has_method(&"menu_size") else null
	TestLib.check(free is int and int(free) == 30, "#8 TEXT SIZE 150 %%: an unbounded menu line of 20 px is 30 px (%s)" % str(free))
	var boxed: Variant = tr.call(&"menu_size", font, "A VERY LONG MENU LINE THAT CANNOT FIT", 60.0, 20) if tr.has_method(&"menu_size") else null
	TestLib.check(boxed is int and int(boxed) >= 25, "#8 TEXT SIZE 150 %%: a line in a box too small for it still grows to 125 %% (%s)" % str(boxed))
	Tr.text_scale = 1.0
	var plain: Variant = tr.call(&"menu_size", font, "BACK", 0.0, 20) if tr.has_method(&"menu_size") else null
	TestLib.check(plain is int and int(plain) == 20, "#8 TEXT SIZE 100 %% changes nothing (%s)" % str(plain))
	Tr.text_scale = was
	TestLib.check(_src("res://scripts/ui/hud.gd").contains("Tr.menu_size("), "#8 the menus draw their text with Tr.menu_size")


# --- #14 ------------------------------------------------------------------------------------------------------------------
func _option_hint() -> void:
	var hint := str(OptionsScreen.HINTS.get(&"opt_civ", "")).to_lower()
	TestLib.check(hint.contains("hurt") or hint.contains("harm"), "#14 the hint of the civilian option says bystanders can be hurt ('%s')" % hint)
	var name := str(OptionsScreen.TOGGLE_NAMES.get(&"opt_civ", ""))
	TestLib.check(name.contains("HARM"), "#14 the option is named for what it does ('%s')" % name)
	var sound: Array = OptionsScreen.TABS[2][2]
	var game: Array = OptionsScreen.TABS[4][2]
	TestLib.check(sound.has(&"opt_chatter") and not game.has(&"opt_chatter"), "#14 STORY CHATTER is on the SOUND tab")
	TestLib.check(game.has(&"opt_cine") and not sound.has(&"opt_cine"), "#14 CUTSCENES is on the GAME tab")


# --- #17 ------------------------------------------------------------------------------------------------------------------
func _small_text() -> void:
	var re := RegEx.create_from_string("int\\((\\d+)\\.0 \\* s\\)")
	var small: Array[String] = []
	for m in re.search_all(_src("res://scripts/story/story_view.gd")):
		if int(m.get_string(1)) < 15:
			small.append(m.get_string(0))
	TestLib.check(small.is_empty(), "#17 the story view draws no text under 15 px %s" % str(small))
	var hud := _script("res://scripts/ui/hud.gd")
	var st := float(_script("res://scripts/story/story_view.gd").get_script_constant_map().get("SMALL_TEXT", 0.0))
	TestLib.check(st >= 18.0, "#17 the heading, the speaker and the skip line of the story view are 18 px (%s)" % str(st))
	var fsz := float(hud.get_script_constant_map().get("FOOTER_SIZE", 0.0))
	TestLib.check(fsz >= 18.0, "#17 the footer line of the menus is 18 px (%s)" % str(fsz))
	var rows: Variant = hud.call(&"footer_rows", UiUtil.font(), "WASD MOVE    MOUSE LOOK    LMB FIRE    RMB AIM    SHIFT SPRINT    SPACE JUMP", 300.0, 18) if hud.has_method(&"footer_rows") else null
	TestLib.check(rows is Array or rows is PackedStringArray, "#17 a long footer wraps instead of shrinking")
	if rows is Array or rows is PackedStringArray:
		TestLib.check(rows.size() >= 2, "#17 a six part footer in 300 px takes more than one row (%d)" % rows.size())


# --- #18 ------------------------------------------------------------------------------------------------------------------
func _buses() -> void:
	for f: String in ["res://scripts/ships/ship.gd", "res://scripts/rail/rail_world.gd"]:
		var src := _src(f)
		var made := src.count("AudioStreamPlayer3D.new()") + src.count("AudioStreamPlayer.new()")
		var bussed := src.count(".bus = &\"SFX\"")
		TestLib.check(made >= 1 and bussed >= made, "#18 %s: every sound player it makes goes to the SFX bus (%d of %d)" % [f.get_file(), bussed, made])


# --- #19 ------------------------------------------------------------------------------------------------------------------
func _saves() -> void:
	var path := "user://w137_early_quit.cfg"
	var abs := ProjectSettings.globalize_path(path)
	DirAccess.remove_absolute(abs)
	var p := Progress.new()
	p.path = path
	p.autosave_enabled = false
	TestLib.check(not p.has_save(), "#19 no file: nothing to continue")
	p.save_file()
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("weapons", "unlocked", PackedStringArray(["carbine"]))         # a campaign nobody played: no credits, no sector, no upgrade, the first gun only
	cf.set_value("wallet", "credits", 0)
	cf.set_value("wallet", "reputation", 0)
	cf.set_value("campaign", "sector", 0)
	cf.set_value("meta", "started", false)
	for sec in ["upgrades", "checkpoint", "roam"]:
		if cf.has_section(sec):
			cf.erase_section(sec)
	cf.save(path)
	TestLib.check(not p.has_save(), "#19 a campaign that was never played is not a save to continue")
	cf.set_value("roam", "pos", Vector3(10, 0, 20))
	cf.save(path)
	TestLib.check(p.has_save(), "#19 a save with nothing but the place the hero stood: the title offers CONTINUE")
	cf.erase_section("roam")
	cf.save(path)
	TestLib.check(not p.has_save(), "#19 (and without it there is nothing to continue again)")
	cf.set_value("meta", "started", true)
	cf.save(path)
	TestLib.check(p.has_save(), "#19 a save marked as played: the title offers CONTINUE")
	# the game sets the mark itself: played, paused, left
	DirAccess.remove_absolute(abs)
	var q := Progress.new()
	q.path = path
	q.autosave_enabled = false
	q._on_state(&"paused")
	q.save_file()
	var cf2 := ConfigFile.new()
	cf2.load(path)
	TestLib.check(cf2.get_value("meta", "started", false) == true, "#19 a pause marks the campaign as played in the file")
	var r := Progress.new()
	r.path = path
	r.autosave_enabled = false
	r.load_file()
	TestLib.check(r.get(&"started") == true, "#19 the mark survives a load")
	r.new_campaign()
	r.save_file()
	var cf3 := ConfigFile.new()
	cf3.load(path)
	TestLib.check(cf3.get_value("meta", "started", true) == false, "#19 a new campaign clears the mark")
	DirAccess.remove_absolute(abs)
	DirAccess.remove_absolute(abs + ".bak")


# --- #9 -------------------------------------------------------------------------------------------------------------------
func _paused_time(host: Node) -> void:
	var was := Game.state
	var pt := _script("res://scripts/common/play_timer.gd")
	TestLib.check(pt != null, "#9 there is a play-time timer")
	var hits := [0]
	Game.state = &"play"
	if pt != null:
		pt.call(&"after", host.get_tree(), 0.2, func() -> void: hits[0] += 1)
	await TestLib.frames(host, 3)
	Game.state = &"paused"
	await TestLib.frames(host, 40)                          # well past 0.2 s of physics time
	TestLib.check(hits[0] == 0, "#9 a delayed blast does not go off behind the pause menu (%d)" % hits[0])
	Game.state = &"play"
	await TestLib.frames(host, 30)
	TestLib.check(hits[0] == 1, "#9 it goes off once the game runs again (%d)" % hits[0])
	for f: String in ["res://scripts/vehicles/vehicle_weapons.gd", "res://scripts/enemies/enemy_manager.gd", "res://scripts/quantum/snake_verbs.gd"]:
		TestLib.check(_src(f).contains("PlayTimer.after("), "#9 %s waits in play time" % f.get_file())
	# a rocket in flight
	var ar := AirRockets.new()
	host.add_child(ar)
	var mi := ar._mesh(&"rocket")
	ar._live.append({"pos": Vector3(0, 500, 0), "vel": Vector3(60, 0, 0), "life": 5.0, "def": {"speed": 60.0, "life": 5.0, "damage": 0.0, "radius": 1.0}, "shooter": null, "target": null, "mi": mi, "age": 0.0})
	Game.state = &"paused"
	for i in 30:
		ar._physics_process(1.0 / 60.0)
	var held := ar.live_count() == 1 and (ar._live[0]["pos"] as Vector3).is_equal_approx(Vector3(0, 500, 0))
	TestLib.check(held, "#9 a rocket hangs in the air while the game is paused")
	Game.state = &"play"
	for i in 6:
		ar._physics_process(1.0 / 60.0)
	TestLib.check(ar.live_count() == 1 and (ar._live[0]["pos"] as Vector3).x > 3.0, "#9 it flies on when the game runs again")
	ar._live.clear()
	ar.queue_free()
	Game.state = was
	await TestLib.frames(host, 2)


# --- #10 #16 --------------------------------------------------------------------------------------------------------------
func _governor(host: Node) -> void:
	var us := _script("res://scripts/ui/ui_settings.gd")
	var q0 := Game.tier_index()
	var cap0 := Engine.max_fps
	var res0 := RenderRes.user_mode
	Engine.max_fps = 0
	var aq := AutoQuality.new()
	host.add_child(aq)
	aq.enabled = true
	Game.set_tier_index(3)
	us.set(&"s_quality", 2)                                  # the player picked HIGH in OPTIONS
	for i in 120:
		aq.tick(20.0, 0.5)                                    # a full minute at 20 FPS
	TestLib.check(Game.tier_index() == 3 and aq.drops == 0 and aq.res_steps == 0, "#10 a tier the player picked is never lowered (tier %d, %d drops, %d resolution steps)" % [Game.tier_index(), aq.drops, aq.res_steps])
	us.set(&"s_quality", -1)                                 # AUTO
	for i in 120:
		aq.set(&"_since_drop", 100.0)                         # the gap between two steps is real time (_process): the test lets it pass
		aq.tick(20.0, 0.5)
		if aq.drops >= 1:
			break
	var low := Game.tier_index()
	TestLib.check(aq.drops >= 1 and low < 3, "#10 AUTO lowers the tier on a slow phone (tier %d, %d drops)" % [low, aq.drops])
	aq.set(&"_since_drop", 100.0)
	for i in 100:
		aq.tick(58.0, 0.5)                                    # 50 s with room to spare
	TestLib.check(int(aq.get(&"raises")) >= 1 and Game.tier_index() > low, "#10 AUTO gives a tier back when the frame rate has room (tier %d -> %d)" % [low, Game.tier_index()])
	var raised := Game.tier_index()
	for i in 100:
		aq.tick(58.0, 0.5)
	TestLib.check(Game.tier_index() <= 3 and Game.tier_index() >= raised, "#10 it never goes above the tier it started on (%d)" % Game.tier_index())
	# the first-launch notice
	var path := "user://w137_first_launch.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var aqs := _script("res://scripts/common/auto_quality.gd")
	var pending: Variant = aqs.call(&"first_launch_pending", path) if aqs.has_method(&"first_launch_pending") else null
	TestLib.check(pending == true, "#16 a first launch has the notice pending")
	aq.set(&"settings_path", path)
	aq.call(&"announce_first_launch")
	TestLib.check(aq.notice_left > 0.0, "#16 the notice is shown")
	pending = aqs.call(&"first_launch_pending", path) if aqs.has_method(&"first_launch_pending") else null
	TestLib.check(pending == false, "#16 the second launch does not show it again")
	TestLib.check(UiSettings.new(path).quality < 0, "#16 the mark does not pick a tier for the player (GRAPHICS stays AUTO)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	aq.queue_free()
	us.set(&"s_quality", -1)
	RenderRes.set_user(res0)
	Game.set_tier_index(q0)
	Engine.max_fps = cap0
	await TestLib.frames(host, 2)


# --- #21 ------------------------------------------------------------------------------------------------------------------
func _cover(host: Node) -> void:
	var ov := LoadingOverlay.new()
	host.add_child(ov)
	ov.set(&"hold", true)
	ov._process(16.0)
	TestLib.check(not ov.is_finishing(), "#21 the loading cover stays past 15 s while the build still holds it")
	ov._process(200.0)
	TestLib.check(ov.is_finishing(), "#21 it can never stay for ever (the hard limit)")
	ov.queue_free()
	var free := LoadingOverlay.new()
	host.add_child(free)
	free._process(16.0)
	TestLib.check(free.is_finishing(), "#21 a cover nobody holds still leaves after 15 s")
	free.queue_free()
	var main_src := _src("res://scripts/main.gd")
	TestLib.check(main_src.contains("overlay.hold = true") and main_src.contains("overlay.hold = false") and main_src.contains("overlay.progress"), "#21 main.gd holds the cover until the warm-up is done and reports progress")
	await TestLib.frames(host, 2)


# --- #15 ------------------------------------------------------------------------------------------------------------------
## BACK while the game loads (no HUD yet): the app must not close. This test has no main scene, which is exactly the state of the tree behind the LOADING cover.
func _back_while_loading(host: Node) -> void:
	var tree := host.get_tree()
	var q0 := tree.quit_on_go_back
	var old := tree.root.get_node_or_null("BackKey")
	TestLib.check(old == null and tree.get_first_node_in_group(&"hud") == null, "(no BACK key node and no HUD yet, as while loading)")
	tree.quit_on_go_back = true                              # the engine default: BACK closes the app
	BackKey.ensure(tree)
	TestLib.check(not tree.quit_on_go_back, "#15 the moment main.gd asks for the BACK key the engine no longer closes the app on BACK (not a frame later)")
	BackKey.ensure(tree)                                     # main.gd, then the HUD, in the same frame
	await TestLib.frames(host, 3)
	var made := tree.root.find_children("*", "BackKey", true, false)
	TestLib.check(made.size() == 1, "#15 asked twice in one frame there is still one BACK key node (%d)" % made.size())
	if made.size() >= 1:
		var answer: StringName = (made[0] as BackKey).go_back()
		TestLib.check(answer == &"loading" and BackKey.quits == 0, "#15 BACK behind the LOADING cover is swallowed ('%s')" % answer)
	for n: Node in made:
		n.queue_free()
	await TestLib.frames(host, 2)
	tree.quit_on_go_back = q0
