extends RefCounted
## w137 integration (CI round 3): two near cars drift round the hero standing in the lane, one towards the middle of the road (w137 #13 / #14 drift), one towards the kerb, and the
## kerb one stops (behind a parked car on CI). The middle one's look down its OWN lane (w137 _lane_allow) found the kerb car LEVEL with it (a negative gap) and read it as "no room":
## it stood for good, and the kerb car could not pass the parked car with it beside it. The street at the spawn stood 40-70 s until the jam breaker (tests/test_slice_life.gd
## "a near car is driving by" failed on CI, both attempts). Its street census at that moment, 6 runs each: 40-50 of about 60 near cars standing and 0-5 driving within 50 m before
## the fix, 31-42 standing and 2-9 driving after it (the wave 136 traffic: 35-41 and 3-8).
## Now the drifted car looks on from beyond a car beside it, keeps its drift while that car is beside it, and merges back past it.
## Real main scene, the hero on foot in a lane, the two cars set up level with him. Run: tools/test.sh tests/test_w137_integration_lane.gd

const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	Sfx.muted = true
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	await TestLib.frames(host, 10)
	if Encounters.current != null:
		Encounters.current.enabled = false
	var p := Game.player as Player
	var nt := NearTraffic.instance
	TestLib.check(p != null and nt != null and nt.count > 2, "the main scene has the hero and the near traffic (%d slots)" % (nt.count if nt != null else -1))
	if p == null or nt == null or nt.count <= 2:
		return
	if ParkedCars.instance != null:                                    # set-up: the kerb car of the test stands by itself (cruise 0), no parked car is needed
		ParkedCars.instance.enabled = false
		ParkedCars.instance.reset()
	var line := VehicleSpecs.lane_offset(0, -1, CityLayout.LANE)
	var runs := 0
	var stood := 0
	var passed := 0
	var hits := 0
	for r in 3:
		var uh := -120.0 + float(r) * 2.0                                # the middle of a block (the junctions are at -160 and -80)
		p.teleport_to(Vector3(uh, 0.5, line))                          # the hero on foot in the middle of the lane
		p.camera_rig.yaw = PI * 0.5                                    # the camera behind him, looking down the lane the way the cars drive (a car that reaches the lens leaves the ring)
		p.camera_rig.snap()
		await TestLib.frames(host, 20)
		for i in nt.count:                                             # a clear stretch of the road: no other near car within 40 m
			if nt.car_alive(i) and absf(nt._pos[i].x - uh) < 40.0 and absf(nt._pos[i].y - line) < 12.0:
				nt._alive[i] = 0
				TrafficField.remove(TrafficField.NEAR, i)
		var a := -1
		var b := -1
		for i in nt.count:
			if not nt.car_alive(i) and nt._dying[i] <= 0.0:
				if a < 0:
					a = i
				elif b < 0:
					b = i
					break
		if b < 0:
			continue
		nt.place(a, 0, -1, line, uh + 1.0, 0, 7.0, 1, 0.0)              # a sedan beside the hero, drifted towards the middle of the road
		nt.place(b, 0, -1, line, uh - 1.5, 4, 0.0, 6, 0.0)              # a car standing beside him on the kerb side, 2.5 m further on: level with the sedan
		for k in [[a, -2.65], [b, 1.7]]:
			nt._shift[k[0]] = k[1]
			nt._shift_t[k[0]] = k[1]
		for w in 30:                                                   # the next traffic step puts both bodies where their drift says (place() leaves them on the lane line)
			await host.get_tree().process_frame
			if absf(nt._pos[a].y - line) > 2.0 and absf(nt._pos[b].y - line) > 1.2:
				break
		runs += 1
		var x0 := nt._pos[a].x
		var t := 0.0
		var hit := false
		while t < 5.0 and nt.car_alive(a) and nt.car_alive(b):
			await host.get_tree().physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			var fa := Vector2(-sin(nt._yaw[a]), -cos(nt._yaw[a]))
			var fb := Vector2(-sin(nt._yaw[b]), -cos(nt._yaw[b]))
			var d := TrafficField.obb_depth(nt._pos[a].x, nt._pos[a].y, fa.x, fa.y, NearTraffic.KIND_HALF[0], NearTraffic.KIND_HW[0],
					nt._pos[b].x, nt._pos[b].y, fb.x, fb.y, NearTraffic.KIND_HALF[4], NearTraffic.KIND_HW[4])
			if d > 0.05:
				hit = true
		var moved := x0 - nt._pos[a].x
		print("W137 lane run %d: the sedan moved %.1f m, shift %.2f, alive %d / %d, overlap %s" % [r, moved, nt._shift[a], nt._alive[a], nt._alive[b], hit])
		if moved < 3.0:
			stood += 1
		elif moved > 12.0:
			passed += 1
		if hit:
			hits += 1
	TestLib.check(runs >= 2, "the two cars were set up beside the hero (%d of 3)" % runs)
	TestLib.check(stood == 0 and passed == runs, "the drifted sedan drives on past the car beside it (%d of %d stood, %d drove 12 m)" % [stood, runs, passed])
	TestLib.check(hits == 0, "...and never slides into it (%d of %d overlapped)" % [hits, runs])
	main.queue_free()
	await TestLib.frames(host, 3)
