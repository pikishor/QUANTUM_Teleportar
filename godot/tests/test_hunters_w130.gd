extends RefCounted
## w130-hunters, plan line 130 "ENEMIES THAT FIND YOU", part A: THE OPEN WORLD. Real scene, real fingers (tests/hunters_w130_lib.gd): out in the hills, far from any road, the hero is wanted at
## level 1, 2, 3, 4 and 5 in turn and runs off with the left thumb to hide; the wanted hunters must find him (an enemy has him in its sight) within FIND_S game seconds at every level, none of
## them may appear where the camera sees it, and none may stand stuck. Every check marked [old fails] fails with W130H_OLD=1 (the old code: the hunters only spawned on the city's road grid,
## so out there nobody ever came).
## Run: tools/test.sh tests/test_hunters_w130.gd
const Lib := preload("res://tests/hunters_w130_lib.gd")
const TIMEOUT_SECONDS := 140
const FIND_S := 25.0

var L: Lib


func run(h: Node) -> void:
	L = Lib.new()
	await L.setup(h)
	var spot := L.open_spot()
	TestLib.check(spot.is_finite(), "an open-world spot far from roads (%s)" % spot)
	if not spot.is_finite():
		await L.teardown()
		return
	var times := []
	for lv in range(1, 6):
		var at := spot + Vector3(float(lv - 1) * 130.0, 0.0, 0.0)
		at.y = TerrainHeight.height_at(at.x, at.z)
		await L.place(at, float(lv) * 1.1)
		Game.heat = float(lv) - 0.2                     # the crime happened here
		await L.wait(1.0)
		await L.walk(4.0)                               # he runs off to hide
		var t0 := L.t
		var found := await L.until(func() -> bool: return L.seers() > 0, FIND_S)
		times.append("L%d %s" % [lv, ("%.1f s" % (L.t - t0)) if found else "never"])
		TestLib.check(found, "[old fails] level %d in the open world: a hunter finds the hidden hero within %.0f s (%s, %d enemies alive)" % [lv, FIND_S, times[-1], L.hunters_alive()])
	print("open world find times: ", times, "  spawns ", L.spawns)
	TestLib.check(L.spawns >= 5, "[old fails] the hunters came out to the hills (%d appeared)" % L.spawns)
	TestLib.check(L.spawns >= 5 and L.in_view.is_empty(), "[old fails] no hunter appeared in view (%d of %d: %s)" % [L.in_view.size(), L.spawns, L.in_view.slice(0, 4)])
	TestLib.check(L.spawns >= 5 and L.stuck.is_empty(), "[old fails] no hunter stood stuck (%s)" % [L.stuck.slice(0, 4)])
	await L.teardown()
