extends RefCounted
## w148-play, run by hand (not in the suite: one job takes 90 to 140 s of real time, too long for CI): the five foot jobs played from the card to the result by REAL fingers, each
## lock worked by the PULSE disc. JOBS=rescue|escort|demolition|stealth|heist (default rescue). Heist is NOT proven: the player stalls at the safe inside (cause not found).
## W147M_OLD=1: no locks. Run: JOBS=escort tools/test.sh tests/dev_w148_play.gd      frames: C_SHOTS=<dir> under xvfb. The suite's proof of the locks is tests/test_w148_locks.gd.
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
