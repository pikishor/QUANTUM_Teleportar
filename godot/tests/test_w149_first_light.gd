extends RefCounted
## w149 (owner: "Ok" to a sunny start): a NEW GAME begins in late-afternoon sun under a clear sky and stays sunny for the first five minutes; then dusk, night and weather come as
## before. CONTINUE keeps the saved hour. W149F_OLD=1: 21:00 in the rain.

const SAVE := "user://test_w149_first_light.cfg"


func run(host: Node) -> void:
	Sfx.muted = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 30:
		await host.get_tree().process_frame
	var pr := Game.progress as Progress
	var dn := (Game.world as City).day_night
	var w := Game.atmosphere.get(&"weather") as Weather
	var was := [pr.path, pr.autosave_enabled]
	dn.set_hour(DayNight.START_HOUR)
	w.set_state(&"rain", true)
	pr._on_new_game()
	TestLib.check(absf(dn.hour - 21.0) < 0.01 and Weather.current == &"rain", "A1 tools and tests keep their hour and weather")
	pr.path = SAVE
	pr.autosave_enabled = true
	pr._on_new_game()
	TestLib.check(dn.hour > 14.0 and dn.hour < 16.9 and DayNight.night_now < 0.01, "B1 a new game starts on a sunny afternoon (%s)" % DayNight.clock_text(dn.hour))
	TestLib.check(Weather.current == &"clear", "B2 under a clear sky (%s)" % Weather.current)
	var state := Game.state
	Game.state = &"play"
	dn.set_process(false)
	w.set_process(false)
	var sunny := true
	for i in 290:                                         # 290 s of play
		dn._process_body(1.0)
		w._process(1.0)
		sunny = sunny and DaylightW149.amount(dn.night, DayNight.twilight(dn.hour), float(DayNight.OVERCAST[Weather.current])) > 0.95
	TestLib.check(sunny, "B3 the first 290 s of play stay in full sun (%s, %s)" % [DayNight.clock_text(dn.hour), Weather.current])
	TestLib.check(pr.save_file(), "B4 saved")
	var saved := dn.hour
	for i in 120:
		dn._process_body(1.0)
		w._process(1.0)
	TestLib.check(dn.night > 0.9, "C1 two minutes later it is night: the usual day goes on (%s)" % DayNight.clock_text(dn.hour))
	var changed := false
	for i in 200:
		w._process(1.0)
		changed = changed or Weather.current != &"clear"
	TestLib.check(changed, "C2 and the weather changes again")
	TestLib.check(pr.load_file() and absf(dn.hour - saved) < 0.05, "C3 CONTINUE keeps the saved hour (%s)" % DayNight.clock_text(dn.hour))
	pr._on_new_game()
	dn.set_hour(7.0)
	dn._process_body(10.0)
	TestLib.check(absf(dn.hour - 7.0 - 10.0 * 24.0 / DayNight.CYCLE) < 0.01, "C4 an hour set by hand runs at the normal speed")
	Game.state = state
	FirstLight.left = 0.0
	pr.path = was[0]
	pr.autosave_enabled = was[1]
	for f: String in [SAVE, SAVE + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	main.queue_free()
	await host.get_tree().process_frame
