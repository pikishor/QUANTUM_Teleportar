extends RefCounted
## V1 of tests/test_w148_warp.gd on its own (a whole AIR RACE flown by finger with the WARP disc), so that neither file comes near its time limit. W148P_OLD=1: fails (no warp).
const TIMEOUT_SECONDS := 140
const Jobs := preload("res://tests/w147_jobs_lib.gd")
const Warp := preload("res://tests/test_w148_warp.gd")


func run(h: Node) -> void:
	var w = await Jobs.boot(h, "race")
	TestLib.check(w != null, "V0 the phone HUD")
	if w == null:
		return
	await Warp.new()._race(h, w)
	w.close()
