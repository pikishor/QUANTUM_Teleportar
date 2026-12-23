extends RefCounted
## WAVE 147, the real cause of the forest pop-in flake (tests/test_popin_forest_w134.gd and _b: 13 to 40 plants popping while driving or flying, on a loaded machine
## and sometimes alone). A vegetation refill is 20 to 50 ms of thread work when it finds its cells in the cache; every cell it meets for the first time is scattered
## inside it. The refill that entered new land took 0.7 to 1.3 s on a quiet machine (VegetationWorld.lag_max_parts: all of it its own thread work) and 1.6 to 2.0 s
## on a loaded one: its plants were inside their bands when they landed. The worker now scatters the cells of the land ahead and beside AFTER a refill (the warm
## pass), so the next refill finds them made.
## The real main scene, the hero set down in the west forest (set-up). The refills are run by hand on this thread, so the counts do not depend on the machine:
##   V1 the warm pass after a refill makes cells (old: none) ...
##   V2 [old fails] ... and a refill 40 m further on and 25 m to the side, and one 60 m further on, make NO cell themselves (old: dozens each, the slow refill)
##   V3 a warmed cell is the cell the scatter gives for that place (the cache holds the same cells, only earlier)
##   V4 [old fails] live, on the worker thread: after a refill on new land the warm pass runs and comes to rest; settle() during it does not hang
##   V5 [old fails] a hero set 3 m aside in one frame (ENTER seats him) has no speed from it and the next refill does not reach sideways; a run of 8 m/s is still read as one
## W147V_OLD=1: no warm pass, the seat read as speed: V2, V4 and V5 fail.
## Run: tools/test.sh tests/test_w147_veg_warm.gd

const TIMEOUT_SECONDS := 120
const A := Vector3(-2460.0, 0.0, -1030.0)

var host: Node


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 30)
	Game.state = &"play"
	TestMode.god = true
	(Game.enemies as EnemyManager).clear()
	var p := Game.player as Player
	var at := Vector3(A.x, TerrainHeight.height_at(A.x, A.z) + 1.0, A.z)
	for i in 4:
		p.teleport_to(at)
		p.velocity = Vector3.ZERO
		await _f(8)
	var vw := VegetationWorld.instance
	TestLib.check(vw != null and vw.enabled, "set-up: the vegetation is on")
	if vw == null:
		return
	vw.settle(at)
	vw.enabled = false                                          # no refill of its own while the test runs them by hand ...
	vw._wait_idle()                                             # ... the worker idle and its warm pass stopped (settle starts one) ...
	vw._cells.clear()                                           # ... and the cache empty: every count below is this test's own
	var dir := Vector2(0.0, -1.0)
	var side := Vector2(1.0, 0.0)
	var c := Vector2(at.x, at.z)
	var tier: Dictionary = vw._job_tier()
	vw._job(c.x, c.y, tier, dir * 20.0)
	var first := vw.job_cells_last
	var t0 := Time.get_ticks_usec()
	var made: int = vw._warm_pass(100000)
	var warm_ms := float(Time.get_ticks_usec() - t0) * 0.001
	TestLib.check(made > 0 or not VegetationWorld.warm_on, "V1 the warm pass after a refill makes the cells of the land ahead and beside (%d cells in %.0f ms; the refill itself had made %d)" % [made, warm_ms, first])
	var b1 := c + dir * 40.0 + side * 25.0
	t0 = Time.get_ticks_usec()
	vw._job(b1.x, b1.y, tier, dir * 20.0)
	var n1 := vw.job_cells_last
	var ms1 := float(Time.get_ticks_usec() - t0) * 0.001
	var b2 := c + dir * 60.0
	t0 = Time.get_ticks_usec()
	vw._job(b2.x, b2.y, tier, dir * 20.0)
	var n2 := vw.job_cells_last
	var ms2 := float(Time.get_ticks_usec() - t0) * 0.001
	TestLib.check(n1 == 0 and n2 == 0, "V2 [old fails] the refill 40 m on and 25 m aside makes %d cells itself (%.0f ms), the one 60 m on %d (%.0f ms): 0 wanted, the warm pass made them" % [n1, ms1, n2, ms2])
	var same := 0
	var looked := 0
	for key: int in vw._cells.keys():
		if looked >= 6:
			break
		var arr: PackedFloat32Array = vw._cells[key]
		if arr.is_empty():
			continue
		looked += 1
		var fresh: PackedFloat32Array = VegScatter.cell(int(key) >> 40, ((int(key) >> 20) & 0xfffff) - 4096, (int(key) & 0xfffff) - 4096)
		if fresh == arr:
			same += 1
	TestLib.check(looked > 0 and same == looked, "V3 a cached cell is the cell the scatter gives for that place (%d of %d)" % [same, looked])
	# live: the worker thread
	vw.enabled = true
	var w0 := vw.cells_warmed
	var j0 := vw.jobs_done
	var far := Vector3(A.x + 420.0, 0.0, A.z + 380.0)
	far.y = TerrainHeight.height_at(far.x, far.z) + 1.0
	p.teleport_to(far)
	p.velocity = Vector3.ZERO
	var t_end := Time.get_ticks_msec() + 20000
	var ran := false
	while Time.get_ticks_msec() < t_end:
		p.teleport_to(far)
		p.velocity = Vector3.ZERO
		await _f(2)
		if vw.jobs_done > j0 and vw.cells_warmed > w0 and vw.warm_idle():
			ran = true
			break
	var t1 := Time.get_ticks_msec()
	vw.settle(far)
	TestLib.check(ran and Time.get_ticks_msec() - t1 < 5000, "V4 [old fails] live: after %d refill(s) on new land the worker's warm pass made %d cells and came to rest; settle() after it took %d ms" % [vw.jobs_done - j0,
		vw.cells_warmed - w0, Time.get_ticks_msec() - t1])
	# V5: by hand, one 60 Hz frame at a time
	vw.enabled = false
	vw._wait_idle()
	var q := p.global_position
	var dt := 1.0 / 60.0
	vw._seat_t = 0.0
	for i in 60:
		p.global_position = q
		vw._publish_eye(dt)
	vw.eye_alt = 0.0
	var still := vw._vel.length()
	q += Vector3(3.0, 0.0, 0.0)
	p.global_position = q
	vw._publish_eye(dt)
	var seat := vw._vel.length()
	for i in 60:
		q += Vector3(0.0, 0.0, -8.0 * dt)
		p.global_position = q
		vw._publish_eye(dt)
	var run_v := vw._vel
	TestLib.check(still < 0.5 and seat < 0.5 and run_v.distance_to(Vector2(0.0, -8.0)) < 0.5, "V5 [old fails] set 3 m aside in one frame the eye's speed is %.1f m/s (standing: %.1f; at most 0.5), and a run of 8 m/s is read as %.1f m/s" % [seat, still, run_v.length()])
	vw.enabled = true
	Sfx.muted = false
