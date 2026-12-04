extends RefCounted
## w137 integration (CI round 2): a near car the overlap net takes out where the camera sees it dissolves on the spot with no hull (w137 #13). The car it overlapped rolled on
## THROUGH it and stood where it had been when the dither was through: on screen a delivery van turned into a compact (tests/test_identity_w133.gd failed on CI, both attempts:
## "delivery (0.70 0.72 0.75) [mm_hi] -> compact (0.68 0.40 0.26)" at 15 m). Now the lane behind a dissolving car waits until it is gone, then drives on.
## Real main scene; the two cars are set up in one lane, overlapping, with the hero on foot in front of them. Run: tools/test.sh tests/test_w137_integration_fade.gd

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
	var line := VehicleSpecs.lane_offset(0, -1, CityLayout.LANE)
	var runs := 0
	var through := 0
	var waited_on := 0
	var drove_on := 0
	for r in 3:
		var u0 := -150.0 + float(r) * 3.0
		p.teleport_to(Vector3(u0 - 12.0, 0.5, line - 6.5))             # on the pavement, 12 m in front of the cars: the leading one is nearer to him, it is the one the net takes
		await TestLib.frames(host, 20)
		for i in nt.count:                                             # a clear stretch of the lane: no other near car within 40 m
			if nt.car_alive(i) and absf(nt._pos[i].x - u0) < 40.0 and absf(nt._pos[i].y - line) < 6.0:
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
		nt.place(a, 0, -1, line, u0, 11, 7.0, 1, 0.4)                  # a delivery van rolling at 2.8 m/s
		nt.place(b, 0, -1, line, u0 + 4.2, 1, 7.0, 6, 0.6)             # a compact behind it at 4.2 m/s, its nose inside the van (4.2 m between the centres, 4.8 m of hulls)
		await host.get_tree().physics_frame
		TestLib.check(nt._seen(a), "run %d: the camera sees the van (the net dissolves it, w137 #13)" % r)
		nt._start_fade(a)                                              # the overlap net's verdict on the van (the one nearer to the hero), as on CI
		var spot := nt._pos[a]
		var t := 0.0
		while t < 2.0 and nt._dying[a] > 0.0 and nt.car_alive(b):
			await host.get_tree().physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		if not nt.car_alive(b):
			continue
		runs += 1
		var gap := absf(nt._pos[b].x - spot.x)                         # where the compact stands when the van's dither is through
		if gap < KIND_GAP:
			through += 1
		else:
			waited_on += 1
		var x0 := nt._pos[b].x
		var t2 := 0.0
		while t2 < 3.0 and nt.car_alive(b):
			await host.get_tree().physics_frame
			t2 += 1.0 / Engine.physics_ticks_per_second
		if nt.car_alive(b) and nt._pos[b].x < x0 - 3.0:
			drove_on += 1
	TestLib.check(runs >= 2, "the van dissolved in view and the compact stayed (%d of 3 set-ups)" % runs)
	TestLib.check(through == 0 and waited_on == runs, "the compact waits behind the dissolving van: it is not standing where the van was when the van is gone (%d of %d drove into it)" % [through, runs])
	TestLib.check(drove_on == runs, "...and drives on once the van is gone (%d of %d)" % [drove_on, runs])
	main.queue_free()
	await TestLib.frames(host, 3)


const KIND_GAP := 2.0                                                  ## m: closer than this to the van's spot = the compact stands in the van's place (the identity watcher's gate is up to 3.2 m)
