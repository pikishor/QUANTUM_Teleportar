extends RefCounted
## w148-play (w147 open item: "rescue, escort, heist, stealth, demolition are not played by finger and have no new verb"): board jobs played from the card to the result by REAL
## fingers on the real city as a phone, not in god mode (EASY), each with its own lock on the street (scripts/missions/job_twists.gd) opened by a finger on PULSE.
##   J<type>   the card starts it, the job's lock stands, PULSE opens it (by_pulse 1 or more), the job ends done and pays
## JOBS=rescue,escort,... picks the jobs. This file: rescue. _b: escort. _c: demolition. _d: stealth. HEIST is not proven to its end by this player: tests/dev_w148_heist.gd.
## W147M_OLD=1 (no locks): every J check fails. Run: tools/test.sh tests/test_w148_jobs.gd      frames: C_SHOTS=<dir> under xvfb
const TIMEOUT_SECONDS := 140
const Jobs := preload("res://tests/w147_jobs_lib.gd")
const Five := preload("res://tests/w148_jobs_lib.gd")


func run(h: Node) -> void:
	await play(h, ["rescue"])


static func play(h: Node, def: Array) -> void:
	var w = await Jobs.boot(h, "w148")
	TestLib.check(w != null, "J0 the phone HUD")
	if w == null:
		return
	await Five.wise(w)
	var pick := OS.get_environment("JOBS").split(",", false)
	if pick.is_empty():
		pick = PackedStringArray(def)
	for name in pick:
		var out: Dictionary = await Five.play_one(h, w, StringName(name), float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 240.0)
		var res: Dictionary = out["res"]
		TestLib.check(bool(out["done"]) and int(out["paid"]) > 0 and bool(out["card"]) and bool(out["lock_seen"]) and int(out["by_pulse"]) >= 1,
			"J%s played to its end by finger: done %s in %.0f game s, steps %s, lock seen %s, PULSE disc %s, taps %d, opened by it %d, +%d credits, deaths %d, fails %s" %
			[name, out["done"], float(res.get("t", 0.0)), str(res.get("step_list", [])), out["lock_seen"], out["disc"], out["pulse_taps"], out["by_pulse"], out["paid"], int(res.get("deaths", 0)), str(res.get("fail_list", []))])
	w.close()
