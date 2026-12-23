extends RefCounted
## w147-missions (score_w146 gap 3: "play at least 10 of the 17 job kinds with frames"): the FOOT board jobs played to their end by REAL fingers on the real city as a phone (844x390),
## not in god mode (EASY). With the five car jobs of tests/test_w147_jobs_drive.gd and HELI RESCUE / FIRESTORM (tests/test_w146_more_jobs.gd) this is the proof of play per kind.
##   K<type>   the card by finger starts it, the stick and FIRE play it to its end, the result card pays and NEXT closes it
## JOBS=patrol,hack,... picks the jobs (default below). Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w147_jobs_foot.gd --timeout=800

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "foot")
	TestLib.check(w != null, "K0 the phone HUD")
	if w == null:
		return
	var pick := OS.get_environment("JOBS").split(",", false)
	if pick.is_empty():
		pick = PackedStringArray(["patrol", "hack", "defend"])      # arena, bounty, boss: _b (six did not fit the 140 s of one file with room)
	var prog := Game.progress as Progress
	for name in pick:
		var t := StringName(name)
		var c0 := prog.credits
		var ok: bool = await w.start(t, Vector3(14.0, 0.5, 120.0), name)
		TestLib.check(ok, "K%s PAUSE, MISSIONS and its card by finger start the job" % name)
		if not ok:
			continue
		var res: Dictionary = await w.play(name, float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 240.0)
		var card: Dictionary = await w.payoff(name)
		TestLib.check(bool(res["done"]) and prog.credits > c0 and bool(card.get("open", false)) and bool(card.get("next", false)),
			"K%s played to its end by finger: done %s in %.0f game s, steps %s, %.0f m walked, deaths %d, fails %s, +%d credits" % [name, res["done"], res["t"], str(res["step_list"]), res["walked"], res["deaths"], str(res["fail_list"]), prog.credits - c0])
	w.close()
