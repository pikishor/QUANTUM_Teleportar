extends RefCounted
## w147-missions: AIR jobs of the big world PLAYED BY FINGER (beside HELI RESCUE, tests/test_w146_more_jobs.gd): AIR RACE (the helicopter through nine gates of a canyon, then the pad)
## and HELI EXTRACTION (hold the landing zone on foot, fly out, land). The real game as a phone (844x390), not in god mode (EASY).
##   A<type>0 the card by finger starts it at its site   A<type>1 every step done by play, paid, the result card
## JOBS=air_race,heli_extract picks. Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w147_jobs_air.gd --timeout=800

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "air")
	TestLib.check(w != null, "A0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var pick := OS.get_environment("JOBS").split(",", false)
	if pick.is_empty():
		pick = PackedStringArray(["air_race"])        # heli_extract: _b
	var prog := Game.progress as Progress
	var board := (Game.missions as Missions).board
	board.world_offers = true
	for name in pick:
		var t := StringName(name)
		var site := WorldMissions.site_of(t, Vector3.ZERO)
		TestLib.check(site.is_finite(), "A%s the world has a site" % name)
		if not site.is_finite():
			continue
		var at := site + Vector3(-6.0, 0.0, -6.0)                      # set-up: the start spot at the job's site
		at.y = TerrainHeight.height_at(at.x, at.z) + 0.5
		var vm := Game.vehicles as VehicleManager
		if t == &"heli_extract":                                       # set-up: a car to take (the step to the zone counts only at the wheel)
			await L.tp(at, 0.0)
			vm._fixed_n += 1
			vm.spawn_parked(&"suv", at + Vector3(7.0, 0.0, 0.0), 0.0)
			vm._count_fixed()
		var c0 := prog.credits
		var ok: bool = await w.start(t, at, name)
		TestLib.check(ok, "A%s0 PAUSE, MISSIONS and its card by finger start the job at its site" % name)
		if not ok:
			continue
		var res: Dictionary = await w.fly(name, float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 360.0)
		var card: Dictionary = await w.payoff(name)
		TestLib.check(bool(res["done"]) and bool(res["entered"]) and prog.credits > c0 and bool(card.get("open", false)),
			"A%s1 flown by finger: done %s in %.0f game s, steps %s, %.0f m flown, %d landings, fails %s, +%d credits" % [name, res["done"], res["t"], str(res["step_list"]), res["flown"], res["landings"], str(res["fail_list"]), prog.credits - c0])
	board.world_offers = false
	w.close()
