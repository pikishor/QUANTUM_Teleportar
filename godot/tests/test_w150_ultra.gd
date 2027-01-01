extends RefCounted
## w150: the ULTRA tier above HIGH: its own budget, chosen only by the player (the chip in OPTIONS > GRAPHICS, by finger), saved, and left by the game itself when it is too slow or too hot.
## Run at phone size: --resolution 844x390 (the chip check needs the real layout; square windows are resized here).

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
	var vp := Vector2(844.0, 390.0)
	var s := UiUtil.ui_scale(vp)
	var last := OptionsScreen.auto_chip_rect(vp.x * 0.5, s)
	var all_ok := last.size.y >= 1.0
	var win := host.get_window().size
	if win.x == 844:
		for i in 5:
			var r := OptionsScreen.chip_rect(i, vp.x * 0.5, s)
			all_ok = all_ok and r.size.x >= 44.0 and r.position.x >= last.end.x and r.end.x <= vp.x - 8.0
			last = r
		TestLib.check(all_ok, "D5 six chips side by side at 844x390, each 44 px wide, all on the screen (the last ends at %.0f)" % last.end.x)
	else:
		print("NOTE: D5 needs --resolution 844x390 (window %s)" % win)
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
