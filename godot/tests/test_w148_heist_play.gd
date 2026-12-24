extends RefCounted
## w148-play: HEIST played from its card to its result by REAL fingers: scout the building, PULSE the junction box (blackout), ENTER an office, the way to the safe stands open (the blackout
## took the gates), CRACK, LEAVE, lose the hunt, NEXT on the result card. Not in god mode. The wave 147 game stopped here: the safe's own result card paused the game in the middle of the
## heist. W148C_OLD=1 (that card again): H1 fails.
## Run: tools/test.sh tests/test_w148_heist_play.gd      DOOR=lobby|checkpoint|club|bar picks the building near the start.
const TIMEOUT_SECONDS := 140
const Jobs := preload("res://tests/w147_jobs_lib.gd")
const Five := preload("res://tests/w148_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Jobs.boot(h, "heist")
	TestLib.check(w != null, "H0 the phone HUD")
	if w == null:
		return
	await Five.wise(w)
	if OS.get_environment("DOOR") == "":
		OS.set_environment("DOOR", "lobby")
	var tw = (Game.missions as Missions).board.twists
	var out: Dictionary = await Five.play_one(h, w, &"heist", 110.0)
	OS.set_environment("DOOR", "")
	var res: Dictionary = out["res"]
	TestLib.check(bool(out["done"]) and int(out["paid"]) > 0 and bool(out["card"]),
		"H1 [old fails] HEIST by finger to its result card: done %s in %.0f game s, steps %s, +%d credits, deaths %d, fails %s" %
		[out["done"], float(res.get("t", 0.0)), str(res.get("step_list", [])), out["paid"], int(res.get("deaths", 0)), str(res.get("fail_list", []))])
	TestLib.check(int(out["by_pulse"]) >= 1, "H2 the junction box went by a finger on PULSE (%d); %d gate(s) inside opened by the blackout" % [out["by_pulse"], tw.gates_out])
	w.close()
