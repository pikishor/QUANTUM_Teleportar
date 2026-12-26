extends RefCounted
## w149-play, run by hand (not in the suite: one job takes 30 to 150 s): jobs never yet played by finger, from the card to the result by REAL fingers on the phone.
## JOBS=arena|bounty|boss|vehicle|air_rescue (HELI RESCUE)|heli_extract|firestorm (default arena), one per run is safest. M_LIMIT=game seconds. Frames: C_SHOTS=<dir> under xvfb, C_Q=0|1|2.
## Run: JOBS=boss tools/test.sh tests/dev_w149_play.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149p")
	TestLib.check(w != null, "J0 the phone HUD")
	if w == null:
		return
	var board := (Game.missions as Missions).board
	var L = w.pr.L
	var p := L.p as Player
	var pick := OS.get_environment("JOBS").split(",", false)
	if pick.is_empty():
		pick = PackedStringArray(["arena"])
	var limit := float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 260.0
	for name in pick:
		var t := StringName(name)
		var air := name.begins_with("heli") or name.begins_with("air_")
		var at := Vector3(14.0, 0.5, 120.0)
		board.world_offers = air
		if air:
			var site: Vector3 = AirMissions.site_of(t, Vector3.ZERO) if name.begins_with("air_") else WorldMissions.site_of(t, Vector3.ZERO)
			if site.is_finite():
				at = site + Vector3(-6.0, 0.0, -6.0)
				at.y = TerrainHeight.height_at(at.x, at.z) + 0.5
		if t == &"heli_extract":                                          # set-up: a car to take (the step to the zone counts only at the wheel)
			await L.tp(at, 0.0)
			var vm := Game.vehicles as VehicleManager
			vm._fixed_n += 1
			vm.spawn_parked(&"suv", at + Vector3(7.0, 0.0, 0.0), 0.0)
			vm._count_fixed()
		if t == &"firestorm":
			QuantumJobs.on = true
		if not await w.start(t, at, name):
			TestLib.check(false, "J %s: the card starts the job (offers %s)" % [name, str(board.offers.map(func(o: Dictionary) -> Variant: return o["type"]))])
			continue
		var c0 := (Game.progress as Progress).credits
		var pulses := Pulse.of_hero()
		var res: Dictionary
		if air:
			res = await w.fly(name, limit)
		else:
			res = await w.play(name, limit)
		var card: Dictionary = await w.payoff(name)
		for i in 4:
			await h.get_tree().create_timer(0.5, false).timeout
			await w.shot("%s_after_%d" % [name, i])
		TestLib.check(bool(res["done"]) and (Game.progress as Progress).credits > c0 and bool(card.get("open", false)),
			"J %s played to its end by finger: done %s in %.0f game s, steps %s, deaths %d, fails %s, +%d credits, hp %.0f" %
			[name, res["done"], float(res.get("t", 0.0)), str(res.get("step_list", [])), int(res.get("deaths", 0)), str(res.get("fail_list", [])), (Game.progress as Progress).credits - c0, p.hp])
	w.close()
