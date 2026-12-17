extends "res://tests/dev_w136_critic.gd"
## WAVE 144 PROVE IT IN PLAY (score_w143 gap 2). The critic probe's phases `amp` and `job` (tests/w144_play_lib.gd) as a pass / fail test: the real main scene as a phone (844x390),
## REAL fingers for every ENTER, aim, FIRE, MORE, ULT, PAUSE, card and NEXT. With C_SHOTS=<dir> under xvfb (rendered) the same run saves the frames a scorer looks at:
##   c136_<Q>_amp_tank_aim / amp_tank_0s..4s   the hero's own tank shell, its blast, his fire, the sedan he set alight
##   c136_<Q>_amp_ult_pre / amp_ult_0s..4s     the hero's ULT (a quantum MEGA BLAST) by finger: his fire and the burning car
##   c136_<Q>_job_card_1_streak                the second job in a row: the result card with "STREAK x2  NEXT JOB +20% PAY"
##   c136_<Q>_job_play_0 / job_play_1          the third job IN PLAY: the HUD mission line with "STREAK x2  THIS JOB +20% PAY"
##   P1 a finger on ENTER seats the hero in the tank; P2 FIRE by finger fires the tank's own shell and it blasts (amped radius); P3 the sedan it hits burns (lit, or a burning husk) and
##   the hero's own fire burns there; P4 MORE + ULT by finger cast a quantum ultimate that burns the sedan beside him and leaves his own fire;
##   P5 the tank shot and the ULT are heard: the SFX bus is recorded during each (peak dB, energy);
##   J1 three jobs start by finger; J2 the second result card carries the STREAK line; J3 [old fails] the HUD shows the streak line during the third job (Hud.streak_line() is w144).
## Run: tools/test.sh tests/test_w144_prove_play.gd   (headless: checks only)
##      C_SHOTS=<dir> xvfb-run -s "-screen 0 844x390x24" godot --rendering-method mobile --resolution 844x390 res://tests/runner.tscn -- --test=res://tests/test_w144_prove_play.gd --timeout=1500


func run(h: Node) -> void:
	if OS.get_environment("C_PHASES") == "":
		OS.set_environment("C_PHASES", "amp,job")
	await super.run(h)
	var r: Dictionary = play.r if play != null else {}
	TestLib.check(bool(r.get("tank_seated", false)), "P1 a finger on ENTER seats the hero in the tank")
	TestLib.check(int(r.get("tank_shells", 0)) >= 1 and int(r.get("tank_blasts", 0)) >= 1 and str(r.get("tank_blast_id", "")).begins_with("ord_tank") and float(r.get("tank_blast_r", 0.0)) >= 10.0,
		"P2 FIRE by finger fires the tank's shell and it blasts amped (%d shells, %d blasts, %s r %.1f, aim %.1f deg)" % [int(r.get("tank_shells", 0)), int(r.get("tank_blasts", 0)), str(r.get("tank_blast_id", "")), float(r.get("tank_blast_r", 0.0)), float(r.get("tank_aim_deg", -1.0))])
	TestLib.check(bool(r.get("tank_car_hit", false)) and bool(r.get("tank_car_burning", false)) and int(r.get("tank_own_fires", 0)) >= 1,
		"P3 the sedan the hero shot burns (hit %s, alight %s, husk %s) in his own fire (%d fields)" % [r.get("tank_car_hit", false), r.get("tank_car_burning", false), r.get("tank_car_husk", false), int(r.get("tank_own_fires", 0))])
	TestLib.check(bool(r.get("ult_cast", false)) and str(r.get("ult_element", "")) == "quantum" and bool(r.get("ult_car_burning", false)) and int(r.get("ult_own_fires", 0)) >= 1,
		"P4 MORE + %s by finger: %s (%s) cast %s, the sedan burns %s (husk %s), his own fires %d" % [str(r.get("ult_label", "")), str(r.get("ult_id", "")), str(r.get("ult_element", "")), r.get("ult_cast", false), r.get("ult_car_burning", false), r.get("ult_car_husk", false), int(r.get("ult_own_fires", 0))])
	TestLib.check(int(r.get("job_rounds", 0)) == 3, "J1 three board jobs start by finger (%d)" % int(r.get("job_rounds", 0)))
	TestLib.check(str(r.get("job_card_streak_1", "")).contains("STREAK x2"), "J2 the second result card in a row carries the streak: '%s'" % str(r.get("job_card_streak_1", "")))
	TestLib.check(str(r.get("job_play_line", "")).contains("STREAK x2") and str(r.get("job_play_line_after", "")).contains("STREAK x2") and bool(r.get("job_play_running", false)),
		"J3 [old fails] during the third job the HUD carries the streak line: '%s' (after a walk '%s')" % [str(r.get("job_play_line", "")), str(r.get("job_play_line_after", ""))])
	var at: Dictionary = r.get("audio_tank_shell", {})
	var au: Dictionary = r.get("audio_ult", {})
	TestLib.check(float(at.get("peak_db", -200.0)) > -40.0 and float(au.get("peak_db", -200.0)) > -40.0,
		"P5 the hero's tank shot and ULT are HEARD in play, recorded off the SFX bus (shell %.1f dB / energy %.3f, ULT %.1f dB / energy %.3f)" % [float(at.get("peak_db", -200.0)), float(at.get("energy", 0.0)), float(au.get("peak_db", -200.0)), float(au.get("energy", 0.0))])
