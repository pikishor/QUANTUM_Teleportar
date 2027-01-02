extends RefCounted
## w150: the ULTRA tier above HIGH: its own budget, chosen only by the player (the chip in OPTIONS > GRAPHICS, by finger), saved, and left by the game itself when it is too slow or too hot.
## Run: tools/test.sh tests/test_w150_ultra.gd (the last part boots the real game at 844x390 and presses with a real finger).

const TIMEOUT_SECONDS := 140

const TMP := "user://test_w150_ultra.cfg"


func run(host: Node) -> void:
	Sfx.muted = true
	var was := [Game.quality, Game.ultra, Game.low_plus, UiSettings.s_quality, Game.state]
	# --- the limits of the old tiers are what they were; ULTRA has its own
	TestLib.check(PerfProbe.BUDGETS == {0: {"draws": 100, "prims": 160000, "death_draws": 115}, 1: {"draws": 140, "prims": 280000, "death_draws": 150}, 2: {"draws": 160, "prims": 430000, "death_draws": 170}},
			"A1 LOW, MED and HIGH keep their limits")
	TestLib.check(int(PerfProbe.ULTRA_BUDGET["draws"]) == 300 and int(PerfProbe.ULTRA_BUDGET["prims"]) == 1200000, "A2 ULTRA: 300 draws, 1,200,000 triangles")
	var snap := {"total_draws": 250, "total_prims": 900000, "tex_mb": 100.0}
	TestLib.check(PerfProbe.violations(snap, 2).size() == 2 and PerfProbe.violations(snap, 2, {}, false, true).is_empty(), "A3 the same frame is over on HIGH and inside on ULTRA")
	# --- the switch
	Game.set_tier_index(3)
	TestLib.check(not Game.ultra and Game.tier_index() == 3 and not Ultra.on(), "B1 HIGH is not ULTRA")
	Game.set_tier_index(4)
	TestLib.check(Game.ultra and Game.quality == 2 and Game.tier_index() == 4 and Game.tier_label() == "ULTRA" and Ultra.on(), "B2 index 4: quality 2 with the flag")
	Game.set_quality(2)
	TestLib.check(not Game.ultra, "B3 a plain HIGH leaves ULTRA")
	Game.set_tier_index(4)
	Game.set_quality(0)
	TestLib.check(not Game.ultra and Game.tier_index() == 1, "B4 and so does LOW")
	# --- never by itself
	for chip: String in ["Adreno (TM) 830", "Apple M4 GPU", "Immortalis-G925"]:
		TestLib.check(GpuClass.index_for(chip, 16000.0) <= 3, "C1 AUTO never starts \"%s\" on ULTRA" % chip)
	# --- the chip, by finger, and the saved choice
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	var st := UiSettings.new(TMP)
	OptionsScreen.press(st, &"opt_tierset_4")
	TestLib.check(st.ultra and st.quality == 2 and Game.ultra, "D1 the ULTRA chip picks it")
	st.save()
	var back := UiSettings.new(TMP)
	TestLib.check(back.ultra and back.quality == 2, "D2 and it is saved")
	OptionsScreen.press(back, &"opt_tier")
	TestLib.check(back.quality == -1 and not back.ultra and not Game.ultra, "D3 the card cycles ULTRA -> AUTO")
	OptionsScreen.press(back, &"opt_tierset_3")
	TestLib.check(back.quality == 2 and not back.ultra and not Game.ultra, "D4 the HIGH chip is HIGH")
	# --- the game leaves it by itself
	var aq := AutoQuality.new()
	host.add_child(aq)
	Game.state = &"play"
	UiSettings.s_quality = 2
	Game.set_tier_index(4)
	aq.temp_override = 30.0
	for i in 20:
		aq.tick(55.0, 0.5)
	TestLib.check(Game.ultra, "E1 a fast, cool phone stays on ULTRA")
	for i in 20:
		aq.tick(22.0, 0.5)
	TestLib.check(not Game.ultra and Game.tier_index() == 3, "E2 under 30 FPS it steps down to HIGH although the tier was picked (%s)" % Game.tier_label())
	Game.set_tier_index(4)
	aq.temp_override = 48.0
	for i in 20:
		aq.tick(60.0, 0.5)
	TestLib.check(not Game.ultra and Game.tier_index() == 3, "E3 a phone at 48 C steps down to HIGH at any frame rate (%s)" % Game.tier_label())
	aq.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	Game.state = was[4]
	Game.set_quality(was[0], was[1])
	Game.set_low_plus(was[2])
	UiSettings.s_quality = was[3]
	await host.get_tree().process_frame
	await _finger(host)


## The real game as a phone (844x390), a real finger on OPTIONS > GRAPHICS > ULTRA.
func _finger(host: Node) -> void:
	var a = (load("res://tests/touch_audit_lib.gd") as GDScript).new()
	a.quiet = true
	if not await a.boot(host, "w150ultra"):
		TestLib.check(false, "F0 the game boots as a phone")
		return
	await a.goto(&"menu", ["options", "opt_tab_1"])
	var rects: Array[Rect2] = []
	a.hud._ensure_layout()
	for id: String in ["opt_tierauto", "opt_tierset_0", "opt_tierset_1", "opt_tierset_2", "opt_tierset_3", "opt_tierset_4"]:
		for b: Dictionary in a.hud.buttons:
			if String(b["id"]) == id:
				rects.append(b["rect"])
	var ok := rects.size() == 6
	for k in rects.size():
		ok = ok and rects[k].size.x >= 44.0 and rects[k].end.x <= a.vp().x - 4.0 and (k == 0 or rects[k].position.x >= rects[k - 1].end.x)
	TestLib.check(ok, "F1 six chips side by side at %s, each 44 px wide, all on the screen (%s)" % [str(a.vp()), str(rects.map(func(r: Rect2) -> int: return int(r.size.x)))])
	if rects.size() == 6:
		await a.tap(rects[5].get_center())
		TestLib.check(Game.ultra and Game.tier_index() == 4 and UiSettings.new(a.hud.settings.path).ultra, "F2 a finger on ULTRA switches the running game to it and saves it (%s)" % Game.tier_label())
		await a.tap(rects[3].get_center())
		TestLib.check(not Game.ultra and Game.tier_index() == 2, "F3 a finger on MED leaves it (%s)" % Game.tier_label())
	await a.to_root(&"menu")
	await a.shutdown()
