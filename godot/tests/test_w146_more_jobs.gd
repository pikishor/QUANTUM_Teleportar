extends RefCounted
## WAVE 146 MORE JOBS PLAYED BY FINGER (score_w145 gap 3: "only 2 of the 17 job kinds were played ... play more of the 17 job kinds through by finger (a driving job, an air
## job), give FIRESTORM a verb of its own"). The critic probe's phase `jobs` (tests/w146_jobs_lib.gd) as a pass / fail test: the real main scene as a phone (844x390), REAL fingers
## for PAUSE, MISSIONS, the card, the stick, ENTER, GAS, BRAKE, UP, DOWN, GRAB, every view swipe, FIRE, NEXT. NOTHING finished by set-up; the hero is not in god mode (EASY).
##   J1 a finger starts HIJACK AND DELIVER off the board
##   J2 it is DRIVEN through: ENTER by finger, both steps done by play, at least 120 m driven by GAS / BRAKE / stick
##   J3 its payoff: the result card opens by itself with the job's outcome and credits are paid
##   J4 a finger starts HELI RESCUE off the board at the airport
##   J5 it is FLOWN through: ENTER by finger, its four steps done by play (fly to the climbers, land and hold, fly to the hospital, land), at least 300 m flown, two landings
##   J6 its payoff: the result card with HELI RESCUE's pay
##   J7 [old fails] FIRESTORM is played with its own verb: GRAB on screen near a fuel truck, a finger holds it and hurls the truck, the hurled truck lights the line
##   J8 FIRESTORM is then fought through to its end (3 steps, the dump blows) and paid
##   J9 no step failed more than the board allows, the hero did not die more than once
## J_PARTS=drive,air,fire picks parts (the checks of a part not run are skipped). W146F_OLD=1: J7 fails (no HURL).
## Fail-first: before wave 146 tests/w146_jobs_lib.gd and the probe phase did not exist, and no driving or air board job was played to its end by finger.
## Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w146_more_jobs.gd --timeout=900   (headless: game time 3x, Lib.fast; tools/test.sh caps at 150 s)
##      C_SHOTS=<dir> C_FPS=7 xvfb-run -a -s "-screen 0 844x390x24" godot --rendering-method mobile --resolution 844x390 --path . res://tests/runner.tscn -- --test=res://tests/test_w146_more_jobs.gd --timeout=3000

const TIMEOUT_SECONDS := 900
const Probe := preload("res://tests/dev_w136_critic.gd")


var parts_default := "drive,air"          ## w150: FIRESTORM is played in test_w146_more_jobs_b.gd (the three together ran into the 140 s limit)


func run(h: Node) -> void:
	if OS.get_environment("J_PARTS") == "":
		OS.set_environment("J_PARTS", parts_default)
	if OS.get_environment("C_PHASES") == "":
		OS.set_environment("C_PHASES", "jobs")
	if OS.get_environment("W146F_OLD") == "1":
		HeroVerbs.fuel_hurl = false
	var probe = Probe.new()
	await probe.run(h)
	var r: Dictionary = probe.jplay.r if probe.jplay != null else {}
	var parts := OS.get_environment("J_PARTS").split(",", false)
	if parts.is_empty() or parts.has("drive"):
		var k1: Dictionary = r.get("d_card", {})
		TestLib.check(bool(r.get("d_started", false)), "J1 PAUSE, MISSIONS and the HIJACK AND DELIVER card by finger start the job (%s)" % str(r.get("d_offers", [])))
		TestLib.check(bool(r.get("d_done", false)) and bool(r.get("d_entered", false)) and int(r.get("d_steps", 0)) == 2 and float(r.get("d_driven", 0.0)) >= 120.0,
			"J2 HIJACK DRIVEN through by finger: done %s, ENTER %s, %d of 2 steps by play, %.0f m driven (top %.0f m/s), %.0f game s, fails %s" % [r.get("d_done", false), r.get("d_entered", false),
				int(r.get("d_steps", 0)), float(r.get("d_driven", 0.0)), float(r.get("d_top", 0.0)), float(r.get("d_t", 0.0)), str(r.get("d_fail_list", []))])
		TestLib.check(bool(k1.get("open", false)) and str(k1.get("outcome", "")) == str(MissionBoard.OUTCOMES[&"hijack"]) and int(r.get("d_paid", 0)) > 0,
			"J3 HIJACK's payoff: the card opens by itself ('%s'), %d credits" % [str(k1.get("outcome", "")), int(r.get("d_paid", 0))])
	if parts.is_empty() or parts.has("air"):
		var k2: Dictionary = r.get("a_card", {})
		TestLib.check(bool(r.get("a_airport", false)) and bool(r.get("a_started", false)), "J4 the HELI RESCUE card by finger starts the job at the airport (%s)" % str(r.get("a_offers", [])))
		TestLib.check(bool(r.get("a_done", false)) and bool(r.get("a_entered", false)) and int(r.get("a_steps", 0)) == 4 and float(r.get("a_flown", 0.0)) >= 300.0 and int(r.get("a_landings", 0)) >= 2,
			"J5 HELI RESCUE FLOWN through by finger: done %s, ENTER %s (%s), %d of 4 steps by play, %.0f m flown, top %.0f m up, %d landings, %.0f game s, fails %s" % [r.get("a_done", false),
				r.get("a_entered", false), str(r.get("a_heli", "")), int(r.get("a_steps", 0)), float(r.get("a_flown", 0.0)), float(r.get("a_top_agl", 0.0)), int(r.get("a_landings", 0)),
				float(r.get("a_t", 0.0)), str(r.get("a_fail_list", []))])
		TestLib.check(bool(k2.get("open", false)) and int(r.get("a_paid", 0)) > 0, "J6 HELI RESCUE's payoff: the card opens by itself, %d credits" % int(r.get("a_paid", 0)))
	if parts.is_empty() or parts.has("fire"):
		TestLib.check(bool(r.get("f_grab_seen", false)) and int(r.get("f_hurled", 0)) == 1 and int(r.get("f_hurl_lit", 0)) >= 2,
			"J7 [old fails] FIRESTORM's own verb by finger: GRAB on screen %s, hurled %d, %d fuel trucks alight after the throw" % [r.get("f_grab_seen", false), int(r.get("f_hurled", 0)), int(r.get("f_hurl_lit", 0))])
		TestLib.check(bool(r.get("f_done", false)) and int(r.get("f_steps", 0)) == 3 and int(r.get("f_paid", 0)) > 0,
			"J8 FIRESTORM then fought through: done %s, %d of 3 steps by play, %d shots, %d dropped, paid %d" % [r.get("f_done", false), int(r.get("f_steps", 0)), int(r.get("f_shots", 0)), int(r.get("f_kills", 0)), int(r.get("f_paid", 0))])
	var fails := int(r.get("d_fails", 0)) + int(r.get("a_fails", 0)) + int(r.get("f_fails", 0))
	var deaths := int(r.get("f_deaths", 0))
	TestLib.check(fails <= 3 and deaths <= 1, "J9 a fair run on EASY, no god mode: step fails %d, deaths %d, hp at the end %.0f" % [fails, deaths, float(r.get("hp_end", 0.0))])
	HeroVerbs.fuel_hurl = true
