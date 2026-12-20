extends RefCounted
## WAVE 145 MISSIONS PLAYED BY TOUCH (score_w144 gap 2: "the job was not fought through ... same job types for 9 waves"). The critic probe's phase `mission`
## (tests/w145_mission_lib.gd) as a pass / fail test: the real main scene as a phone (844x390), REAL fingers for PAUSE, MISSIONS, the card, the stick, every view swipe, FIRE, NEXT.
## Two whole board jobs in a row, NOTHING finished by set-up (the runner's steps complete by play; the hero is not in god mode):
##   M1 a finger starts KILL PATROL off the board;  M2 it is fought through: both steps done by play, the patrols dropped by the hero's own shots, metres walked by the stick;
##   M3 the payoff: the result card opens by itself with the job's outcome and the credits are paid;  M4 NEXT by finger brings the board back;
##   M5 [old fails] the new kind of job, FIRESTORM, is on the board and a finger starts it;  M6 [old fails] it is fought through: the fuel trucks torched by his shots, its three
##   steps done by play;  M7 [old fails] the dump blows once, with the hero clear of it, as a quantum blast;  M8 the streak: the HUD carries it during the job, the second card
##   says STREAK x2 and the job paid its offer plus the streak's 10 %;  M9 no death was needed and no step failed more than the board allows.
## Fail-first: on origin/main (e28a7645) QuantumJobs / FirestormSteps do not exist (the lib does not compile: every check fails), and no test played a job to its end by finger.
## With C_SHOTS=<dir> under xvfb (rendered) the same run saves the frames a scorer looks at (c136_<Q>_m1_*, c136_<Q>_m2_*).
## Run: tools/test.sh tests/test_w145_mission_touch.gd   (headless: checks only; game time runs 3x, Lib.fast, so the two jobs fit the suite's 140 s)
##      C_SHOTS=<dir> C_FPS=7 xvfb-run -a -s "-screen 0 844x390x24" godot --rendering-method mobile --resolution 844x390 --path . res://tests/runner.tscn -- --test=res://tests/test_w145_mission_touch.gd --timeout=2400


const TIMEOUT_SECONDS := 140          ## (the probe's own constant is not seen by the runner through `extends`: the test holds the probe instead)
const Probe := preload("res://tests/dev_w136_critic.gd")


func run(h: Node) -> void:
	if OS.get_environment("C_PHASES") == "":
		OS.set_environment("C_PHASES", "mission")
	var probe = Probe.new()
	await probe.run(h)
	var r: Dictionary = probe.mplay.r if probe.mplay != null else {}
	var k1: Dictionary = r.get("m1_card", {})
	var k2: Dictionary = r.get("m2_card", {})
	TestLib.check(bool(r.get("m1_started", false)), "M1 PAUSE, MISSIONS and the KILL PATROL card by finger start the job")
	TestLib.check(bool(r.get("m1_done", false)) and int(r.get("m1_steps", 0)) == 2 and int(r.get("m1_kills", 0)) >= 2 and int(r.get("m1_shots", 0)) >= 10 and float(r.get("m1_walked", 0.0)) >= 60.0,
		"M2 KILL PATROL fought through by finger: done %s, %d of 2 steps by play, %d enemies dropped (the game's kill count; %d step enemies met), %d shots, %.0f m by the stick, %.0f game s" % [r.get("m1_done", false), int(r.get("m1_steps", 0)),
			int(r.get("m1_kills", 0)), int(r.get("m1_foes_seen", 0)), int(r.get("m1_shots", 0)), float(r.get("m1_walked", 0.0)), float(r.get("m1_t", 0.0))])
	TestLib.check(bool(k1.get("open", false)) and str(k1.get("outcome", "")) == str(MissionBoard.OUTCOMES[&"patrol"]) and int(r.get("m1_paid", 0)) > 0,
		"M3 the payoff: the result card opens by itself with the outcome ('%s') and %d credits are paid" % [str(k1.get("outcome", "")), int(r.get("m1_paid", 0))])
	TestLib.check(bool(r.get("m1_next", false)), "M4 NEXT by finger closes the card")
	TestLib.check(bool(r.get("m2_offered", false)) and bool(r.get("m2_started", false)), "M5 [old fails] FIRESTORM, the new kind of job, is on the board and its card starts it by finger (%s)" % str(r.get("offer_types", [])))
	TestLib.check(bool(r.get("m2_done", false)) and int(r.get("m2_steps", 0)) == 3 and int(r.get("m2_trucks", 0)) >= 3 and int(r.get("m2_shots", 0)) >= 10 and int(r.get("m2_kills", 0)) >= 1 and float(r.get("m2_heat", 9.0)) <= 1.0,
		"M6 [old fails] FIRESTORM fought through by finger: done %s, %d of 3 steps by play, %d fuel trucks torched, %d enemies dropped (%d guards met), %d shots, %.0f m by the stick, %.0f game s, wanted heat %+.2f" % [r.get("m2_done", false),
			int(r.get("m2_steps", 0)), int(r.get("m2_trucks", 0)), int(r.get("m2_kills", 0)), int(r.get("m2_foes_seen", 0)), int(r.get("m2_shots", 0)), float(r.get("m2_walked", 0.0)), float(r.get("m2_t", 0.0)), float(r.get("m2_heat", 0.0))])
	TestLib.check(int(r.get("m2_detonations", 0)) == 1 and float(r.get("m2_hero_at_blast", 0.0)) >= 40.0 and bool(r.get("m2_blast_seen", false)),
		"M7 [old fails] the dump blows once, the hero clear of it (%.0f m) and turned to watch" % float(r.get("m2_hero_at_blast", 0.0)))
	var want := int(r.get("m2_offer_reward", 0)) + int(round(float(int(r.get("m2_offer_reward", 0))) * 0.1))
	TestLib.check(str(r.get("m2_hud_streak", "")).contains("STREAK") and str(k2.get("streak", "")).contains("STREAK x2") and str(k2.get("outcome", "")).contains("FUEL DUMP")
		and int((r.get("m2_result", {}) as Dictionary).get("reward", 0)) == want and int(r.get("streak", 0)) == 2,
		"M8 the streak: on the HUD during the job ('%s'), on the second card ('%s'), and FIRESTORM paid %d = its offer %d + 10 %%; outcome '%s'" % [str(r.get("m2_hud_streak", "")), str(k2.get("streak", "")),
			int((r.get("m2_result", {}) as Dictionary).get("reward", 0)), int(r.get("m2_offer_reward", 0)), str(k2.get("outcome", ""))])
	TestLib.check(int(r.get("m1_deaths", 0)) + int(r.get("m2_deaths", 0)) <= 1 and int(r.get("m1_fails", 0)) + int(r.get("m2_fails", 0)) <= 2,
		"M9 a fair fight on EASY, no god mode: deaths %d, step fails %d, hp lost %.0f + %.0f, hp at the end %.0f" % [int(r.get("m1_deaths", 0)) + int(r.get("m2_deaths", 0)), int(r.get("m1_fails", 0)) + int(r.get("m2_fails", 0)),
			float(r.get("m1_hp_lost", 0.0)), float(r.get("m2_hp_lost", 0.0)), float(r.get("hp_end", 0.0))])
