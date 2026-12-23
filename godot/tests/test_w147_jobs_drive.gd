extends RefCounted
## w147-missions (score_w146 gap 3: "play at least 10 of the 17 job kinds with frames, driving and air jobs first, and give each job kind a verb or a change in place"). Board jobs
## PLAYED BY FINGER to their end on the real city as a phone (844x390), not in god mode (EASY): PAUSE, MISSIONS, the card, the stick, ENTER, GAS, BRAKE, FIRE, NEXT.
## Set-up (not play): a new game, the street cleared, the start spot, which three jobs the board offers.
##   K<type>   the card by finger starts it, every step is done by play, the result card pays and NEXT closes it
##   T<type>   [old fails] the job's own thing: courier through quantum gates, hijack through the respray bay (the car repainted), chase PIT RAM, convoy CORE CHAIN, the armoured cars' quantum charge
## JOBS=courier,hijack,... picks the jobs (default: the five car jobs). W147M_OLD=1: the T checks fail.
## Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w147_jobs_drive.gd --timeout=800
##      C_SHOTS=<dir> C_FPS=7 xvfb-run ... (frames)

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const STARTS := {&"courier": Vector3(11.0, 0.5, 120.0), &"hijack": Vector3(11.0, 0.5, 300.0), &"chase": Vector3(11.0, 0.5, 120.0), &"convoy": Vector3(11.0, 0.5, 200.0)}


func run(h: Node) -> void:
	var w = await Lib.boot(h, "drv")
	TestLib.check(w != null, "K0 the phone HUD")
	if w == null:
		return
	var pick := OS.get_environment("JOBS").split(",", false)
	if pick.is_empty():
		pick = PackedStringArray(["courier", "hijack"])        # chase: _b, convoy and vehicle: _c (all five did not fit the 140 s of one file)
	var board := (Game.missions as Missions).board
	var prog := Game.progress as Progress
	for name in pick:
		var t := StringName(name)
		var tw: Node = board.twists
		var before := {"passed": tw.passed, "sprays": tw.sprays, "rams": tw.rams, "chains": tw.chains, "charges": tw.charges}
		var c0 := prog.credits
		var ok: bool = await w.start(t, STARTS.get(t, Vector3(11.0, 0.5, 120.0)), name)
		TestLib.check(ok, "K%s PAUSE, MISSIONS and its card by finger start the job" % name)
		if not ok:
			continue
		var res: Dictionary = await w.play(name, float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 240.0)
		var card: Dictionary = await w.payoff(name)
		TestLib.check(bool(res["done"]) and prog.credits > c0 and bool(card.get("open", false)) and bool(card.get("next", false)),
			"K%s played to its end by finger: done %s in %.0f game s, steps %s, %.0f m driven, fails %s, +%d credits, card %s" % [name, res["done"], res["t"], str(res["step_list"]), res["driven"], str(res["fail_list"]), prog.credits - c0, card.get("open", false)])
		match t:
			&"courier":
				TestLib.check(tw.passed - before["passed"] >= 2, "T courier [old fails] %d quantum gates gone through (want 2 or more of 4)" % (tw.passed - before["passed"]))
			&"hijack":
				TestLib.check(tw.sprays - before["sprays"] >= 1 and tw.last_paint != Color.BLACK, "T hijack [old fails] the respray bay driven through %d time(s), the car repainted %s" % [tw.sprays - before["sprays"], tw.last_paint])
			&"chase":
				TestLib.check(tw.rams - before["rams"] >= 1, "T chase [old fails] PIT RAM %d time(s) by the wheel" % (tw.rams - before["rams"]))
			&"vehicle":
				TestLib.check(tw.charges - before["charges"] >= 1, "T vehicle [old fails] %d quantum charge(s) sprung under the armoured cars" % (tw.charges - before["charges"]))
			&"convoy":
				TestLib.check(tw.chains - before["chains"] >= 1, "T convoy [old fails] CORE CHAIN %d core(s), PIT RAM %d" % [tw.chains - before["chains"], tw.rams - before["rams"]])
	w.close()
