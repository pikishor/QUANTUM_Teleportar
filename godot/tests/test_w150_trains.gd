extends RefCounted
## w150: the modelled trains and stations (TrainArt, TrainShow, StationShow): every car type on every tier inside its collision box and its triangle range, text, wheels, glass; in the REAL scene:
## doors shut on the move and open at a platform, passengers near the hero, the far stand-in, stations with a crowd, boards and a clock; seats, roofs and door gaps are where they were.
## Run: tools/test.sh tests/test_w150_trains.gd      (W150T_OLD=1: the old box cars: fails)

const TIMEOUT_SECONDS := 70.0
const MAX_TRIS := [4600, 12500, 17000, 20000]
var _host: Node


func run(host: Node) -> void:
	_host = host
	Sfx.muted = true
	TestLib.check(TrainShow.on and StationShow.on, "the modelled trains and stations are on")
	var worst := [0, 0, 0, 0]
	var boxes := true
	var far_ok := true
	for kind: StringName in TrainKit.CONSISTS:
		var types: Array = TrainKit.CONSISTS[kind]
		for i in types.size():
			var ty: StringName = types[i]
			for q in 4:
				var a := TrainArt.car(ty, kind, i, q)
				worst[q] = maxi(worst[q], int(a["tris"]))
				var bb := (a["mesh"] as Mesh).get_aabb()
				if bb.size.x > 3.6 or bb.position.y < -0.06 or bb.size.z > TrainKit.car_len(ty) + 2.2 or bb.size.z < TrainKit.car_len(ty) - 0.6:
					boxes = false
					print("  box: %s %s q%d %s" % [ty, kind, q, bb])
			var f := TrainArt.car(ty, kind, i, -1)
			if int(f["tris"]) >= 1400:
				print("  far: %s %d" % [ty, f["tris"]])
			for q2 in 4:
				if int(TrainArt.car(ty, kind, i, q2)["tris"]) > MAX_TRIS[q2]:
					print("  heavy: %s q%d %d" % [ty, q2, TrainArt.car(ty, kind, i, q2)["tris"]])
			far_ok = far_ok and int(f["tris"]) < 1400 and int(f["tris"]) > 40
	print("TRIS worst car LOW %d MED %d HIGH %d ULTRA %d" % worst)
	TestLib.check(boxes, "every car fills its collision box and no more")
	TestLib.check(worst[0] <= MAX_TRIS[0] and worst[1] <= MAX_TRIS[1] and worst[2] <= MAX_TRIS[2] and worst[3] <= MAX_TRIS[3], "a car costs at most %s triangles on LOW / MED / HIGH / ULTRA" % str(MAX_TRIS))
	TestLib.check(worst[2] > 5000, "a HIGH car has more than 5,000 triangles of detail (%d); the old one had about 700" % worst[2])
	TestLib.check(far_ok, "the far stand-in of every car stays under 1,400 triangles")
	TestLib.check(TrainArt.car(&"coach", &"express", 1, 2)["mesh"].get_surface_count() == 2 and TrainArt.car(&"maglev_cab", &"maglev", 0, 2)["mesh"].get_surface_count() == 2, "coaches and cabs have see-through windows")
	TestLib.check((TrainArt.car(&"coach", &"express", 1, 2)["leafs"] as Array).size() == 8, "a coach has eight door leaves")
	var spec: Dictionary = TrainKit.car(&"coach", &"express")["spec"]
	TestLib.check((spec["doors"] as Array).size() == 2 and (spec["seats"] as Array).size() >= 20 and is_equal_approx(float(spec["roof_y"]), TrainKit.ROOF_Y), "the coach the hero rides is the same: 2 door gaps, %d seats, the roof" % (spec["seats"] as Array).size())
	# --- the real scene
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(20)
	var rw := RailWorld.instance
	TestLib.check(rw != null and rw.stations.size() >= 10, "the railway has %d modelled stations" % (rw.stations.size() if rw != null else 0))
	if rw == null:
		return
	var p := Game.player as Player
	var t := rw.train(&"maglev")
	# a platform with the train in it
	var at := -1.0
	for k in 3000:
		var s: Dictionary = t.sched.at(float(k), t.phase)
		if int(s["stop"]) == 2 and float(s["dwell_left"]) > 8.0:
			at = float(k)
			break
	TestLib.check(at >= 0.0, "a maglev stops at the third station")
	rw.set_clock(at)
	var st: Dictionary = (t.route["stations"] as Array)[int(t.state["stop"])]
	var sn: StationShow = null
	for x in rw.stations:
		if x.st["name"] == st["name"]:
			sn = x
	rw.ensure_near(sn.global_position)
	p.teleport_to(sn.global_transform * Vector3(5.6, RailNet.PLATFORM_Y + 0.4, 10.0))
	TestMode.god = true
	for k in 90:
		rw.clock = at
		await _f(1)
	TestLib.check(sn.built and sn.tris > 3000, "the station round the hero is built (%d triangles)" % sn.tris)
	TestLib.check(sn.people_n >= 8 or not InteriorPeople.available(), "travellers wait there (%d)" % sn.people_n)
	TestLib.check(t.show.doors_open > 0.99, "the doors of the standing train are open (%.2f)" % t.show.doors_open)
	TestLib.check(t.show._leaves != null and t.show._leaves.multimesh.instance_count >= 16, "sliding leaves on every passenger car")
	TestLib.check((t.cars[0]["mesh"] as MeshInstance3D).visible == false and t.show._mesh.size() == t.cars.size() and t.show._far.size() == t.cars.size(), "every car shows its modelled mesh and has a far stand-in")
	# aboard: passengers, then the train leaves and the doors shut before it moves
	p.teleport_to((t.cars[1]["root"] as Node3D).global_transform * Vector3(0.0, TrainKit.FLOOR + 0.2, 0.0))
	for k in 20:
		rw.clock = at
		await _f(1)
	TestLib.check(t.show._people != null and t.show._people.patrons.size() >= 5 or not InteriorPeople.available(), "passengers sit and stand in the hero's car (%d)" % (t.show._people.patrons.size() if t.show._people != null else 0))
	var leave := at
	while int(t.sched.at(leave, t.phase)["stop"]) >= 0:
		leave += 0.5
	rw.set_clock(leave - 2.2)
	var open_moving := 0.0
	var moved := false
	for k in 1200:
		await _f(1)
		if t.speed() > 1.5:
			moved = true
			open_moving = maxf(open_moving, t.show.doors_open)
			if t.speed() > 6.0:
				break
	TestLib.check(moved and open_moving < 0.01, "the doors are shut when it moves (open %.2f)" % open_moving)
	TestLib.check(not rw.car_under(p.global_position).is_empty(), "the hero rides along")
	main.queue_free()
	await _f(3)


func _f(n: int) -> void:
	for i in n:
		await _host.get_tree().process_frame
