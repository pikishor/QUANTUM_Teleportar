extends RefCounted
## w147-missions (score_w146 gap 3: "story chapter 2 (BORROWED WHEELS) still not finished by finger"): the second story mission played from its card to its outro by REAL fingers on the
## real city as a phone (844x390), not in god mode (EASY). Set-up (not play): a new game, LANDFALL marked done, so the STORY card offers mission 2.
##   C1 PAUSE, MISSIONS and the STORY card by finger start BORROWED WHEELS
##   C2 step 1 by play: the hero walks to the car, ENTER, drives it into the ring at Rivet's garage
##   C3 step 2 by play: the Authority cars are lost at the wheel
##   C4 the mission ends: paid, the result card opens and NEXT closes it, the story moves on to mission 3
## Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w147_chapter2.gd --timeout=600
##      C_SHOTS=<dir> C_FPS=7 xvfb-run ... (frames)

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "ch2")
	TestLib.check(w != null, "C0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var board := (Game.missions as Missions).board
	var prog := Game.progress as Progress
	board.set_story_acts(true)
	prog.story_finish("landfall")
	await L.tp(Vector3(11.0, 0.5, 120.0), 0.0)
	var c0 := prog.credits
	var started: bool = await w.m.start_job("board_story", "ch2_board")
	TestLib.check(started and board.story.running_id == "borrowed_wheels", "C1 PAUSE, MISSIONS and the STORY card by finger start BORROWED WHEELS (running '%s')" % board.story.running_id)
	if started:
		if Game.state != &"play":
			Game.state = &"play"
		var res: Dictionary = await w.play("ch2", float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 240.0)
		var sl: Array = res["step_list"]
		TestLib.check(sl.has("0 reach") and bool(res["entered"]) and float(res["driven"]) >= 120.0, "C2 step 1 by play: ENTER %s, %.0f m driven to Rivet's garage, steps %s, fails %s" % [res["entered"], res["driven"], str(sl), str(res["fail_list"])])
		TestLib.check(sl.has("1 escape"), "C3 step 2 by play: the Authority cars lost (%s, %.0f game s, deaths %d)" % [str(sl), res["t"], res["deaths"]])
		var card: Dictionary = await w.payoff("ch2")
		TestLib.check(bool(res["done"]) and prog.credits > c0 and bool(card.get("open", false)) and bool(card.get("next", false)) and board.story.index() == 2,
			"C4 BORROWED WHEELS finished: done %s, +%d credits, card %s, story at mission %d (want 3 of 12)" % [res["done"], prog.credits - c0, card.get("open", false), board.story.index() + 1])
	board.set_story_acts(false)
	w.close()
