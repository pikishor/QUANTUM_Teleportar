extends RefCounted
## w147-missions (score_w146 gap 3: "give those jobs their own verb or change to the place, not the same street fight"): each FOOT job has its own thing on the street
## (scripts/missions/job_twists.gd), used by walking onto it with the STICK on the real city as a phone (844x390), not in god mode (EASY).
##   D<type>0 the card by finger starts the job and its device stands in the street
##   D<type>1 [old fails] the stick walks the hero onto it and it does its own thing: core strike, relay upload, pulse shockwave, surge leap and slam, scan of the mark, armour siphon
## W147M_OLD=1: no device, every D check fails. Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w147_jobs_verbs.gd --timeout=800
##      C_SHOTS=<dir> C_FPS=7 xvfb-run ... (frames)

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const JOBS := {&"patrol": [&"core", "cores"], &"hack": [&"relay", "relays"], &"defend": [&"pylon", "pulses"], &"arena": [&"surge", "slams"], &"bounty": [&"uplink", "scans"], &"boss": [&"siphon", "siphons"]}


func run(h: Node) -> void:
	var w = await Lib.boot(h, "verb")
	TestLib.check(w != null, "D0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var tw: Node = (Game.missions as Missions).board.twists
	var pick := OS.get_environment("JOBS").split(",", false)
	if pick.is_empty():
		pick = PackedStringArray(["patrol", "hack", "defend", "arena", "bounty", "boss"])
	for name in pick:
		var t := StringName(name)
		var kind: StringName = JOBS[t][0]
		var count: String = JOBS[t][1]
		var ok: bool = await w.start(t, Vector3(14.0, 0.5, 120.0), name)
		if ok:
			await w.walk_first_reach()
		for i in 20:
			if not w.device(kind).is_empty():
				break
			await w.m.gs(0.2)
		var dev: Dictionary = w.device(kind)
		TestLib.check(ok and not dev.is_empty(), "D%s0 the card starts the job and its %s stands in the street" % [name, kind])
		var before := int(tw.get(count))
		var hurt0 := float(tw.hurt)
		var prog0: float = w.progress()
		var used := false
		var top := 0.0
		if not dev.is_empty():
			var y0: float = L.p.global_position.y
			used = await w.use_device(kind, count, before, name)
			if t == &"hack":
				TestLib.check(w.progress() - prog0 >= 0.2 or not (Game.missions as Missions).board.is_running(), "Dhack [old fails] the relay jumped the upload from %.2f to %.2f" % [prog0, w.progress()])
			for i in 30:
				await w.m.gs(0.1)
				top = maxf(top, L.p.global_position.y - y0)
				if i == 6:
					await w.shot("%s_used" % name)
		var hurt := float(tw.hurt) - hurt0
		var good := used
		if t in [&"patrol", &"defend", &"arena", &"bounty", &"boss"]:
			good = used and hurt > 0.0
		if t == &"arena":
			good = good and top >= 2.0
		TestLib.check(good, "D%s1 [old fails] the stick onto the %s: used %d time(s), %.0f hp off the Vael, hero rose %.1f m" % [name, kind, int(tw.get(count)) - before, hurt, top])
	w.close()
