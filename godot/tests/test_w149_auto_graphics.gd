extends RefCounted
## w149 (owner: "Yes, strong phones should start on High automatically"): GRAPHICS AUTO starts a phone on the tier of its graphics chip and memory. W149G_OLD=1: every phone LOW.

const TMP := "user://test_w149_auto_graphics.cfg"


func run(host: Node) -> void:
	Sfx.muted = true
	var names := ["LOW+", "LOW", "MED", "HIGH"]
	for c: Array in [["Adreno (TM) 740", 3], ["Adreno (TM) 750", 3], ["Adreno (TM) 830", 3], ["Mali-G715-Immortalis MC11", 3], ["Mali-G710", 3], ["Samsung Xclipse 940", 3], ["Apple A17 GPU", 3],
			["Adreno (TM) 660", 2], ["Adreno (TM) 720", 2], ["Mali-G78", 2], ["Mali-G615 MC2", 2], ["Apple A13 GPU", 2],
			["Adreno (TM) 710", 1], ["Adreno (TM) 630", 1], ["Mali-G68", 1], ["Some New Chip 9000", 1], ["", 1],
			["Mali-G52 MC2", 0], ["Mali-G57", 0], ["Adreno (TM) 619", 0], ["PowerVR GE8320", 0], ["llvmpipe (LLVM 17)", 0]]:
		var got := GpuClass.index_for(c[0], 7400.0)
		TestLib.check(got == c[1], "A1 \"%s\" with 8 GB starts on %s (%s)" % [c[0], names[c[1]], names[got]])
	TestLib.check(GpuClass.index_for("Adreno (TM) 740", 3700.0) == 2 and GpuClass.index_for("Adreno (TM) 740", 2800.0) == 1, "A2 a strong chip with 4 GB starts on MED, with 3 GB on LOW")
	TestLib.check(GpuClass.index_for("Adreno (TM) 740", 0.0) == 3, "A3 memory that the system does not tell limits nothing")
	TestLib.check(GpuClass.index_for("Adreno (TM) 740", 7400.0, true) == 1, "A4 the fallback renderer starts on LOW at most")

	TestLib.check(GpuClass.index_for("Apple A15 GPU", 3700.0) == 3, "A5 an iPhone 13 (4 GB) starts on HIGH: the memory limits are for Android")

	# the real start, as main.gd composes it
	var was := [Game.autostart, Game.force_touch, Game.quality, Game.low_plus, UiSettings.s_quality]
	Game.autostart = false
	Game.force_touch = true
	UiSettings.s_quality = -1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	GpuClass.ram_override = 7400.0
	for c: Array in [["Adreno (TM) 740", 3], ["Mali-G78", 2], ["Mali-G68", 1], ["Mali-G52", 0]]:
		GpuClass.adapter_override = c[0]
		Game.set_tier_index(1)
		TestLib.check(AutoQuality.auto_tier_index() == c[1], "B1 OPTIONS > GRAPHICS > AUTO on \"%s\" is %s" % [c[0], names[c[1]]])
		TestLib.check(PerfOverlay.recommended_tier() == maxi(int(c[1]) - 1, 0), "B2 the first-launch notice names the tier the phone runs on (%s)" % c[0])
		if UiSettings.new().quality < 0:             # AutoQuality reads the default settings file at its start: only without a saved choice there
			var aq := AutoQuality.new()
			host.add_child(aq)
			TestLib.check(Game.tier_index() == c[1], "B3 a phone with \"%s\" starts on %s (%s)" % [c[0], names[c[1]], Game.tier_label()])
			if c[1] == 3:                              # a wrong guess mends itself: at 20 FPS HIGH steps down, all the way when it has to
				Game.state = &"play"
				for i in 400:
					aq._since_drop = 99.0
					aq.tick(20.0, 0.5)
				TestLib.check(Game.tier_index() == 0, "B4 a strong chip that cannot hold 30 FPS is stepped down (%s)" % Game.tier_label())
			aq.free()
	GpuClass.adapter_override = "Adreno (TM) 740"
	var st := UiSettings.new(TMP)
	st.quality = 0
	st.save()
	TestLib.check(not AutoQuality.wants_low_default(TMP), "B5 the player's own choice wins on a strong phone")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	GpuClass.adapter_override = ""
	GpuClass.ram_override = -1.0
	RenderRes.gov_mode = -1
	Game.autostart = was[0]
	Game.force_touch = was[1]
	Game.set_quality(was[2])
	Game.set_low_plus(was[3])
	UiSettings.s_quality = was[4]
	await host.get_tree().process_frame
