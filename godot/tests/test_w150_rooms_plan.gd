extends RefCounted
## WAVE 150 ROOMS, checker pass (owner: "going in a building I still see just a box"): what was one open hall with a few pieces of furniture is a laid-out floor now. Real main scene, 844x390, the
## left thumb on the stick. Fails on the wave 149 code and with W150P_OLD=1.
##   plan     an upper floor of an office, a hotel and a flat house has at least 6 doorways and no open area wider than a hall; two buildings of one kind differ
##   walk     from the stairs by the stick through a doorway into a room and on through it to the window room behind
##   lounge   on the street floor two steps up onto the raised lounge
##   people   the building's people are the street's skinned people, some sitting, and nobody sits inside a wall; the hero cannot walk through them
##   thread   on a screen the floor's mesh is made on a worker thread: changing floor costs the game no long frame
##   gallery  the bank hall has a stair the thumb walks up to the gallery
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	var tf := TowerFloors.instance
	tf.towers.clear()
	tf._collect()
	for kind: StringName in [&"office", &"hotel", &"apartment"]:
		_plan(tf, kind)
	await _walk(tf)
	await _lounge(tf)
	await _gallery(h)
	await _thread(tf)
	await L.finish()


func _of(tf: TowerFloors, kind: StringName, deep: bool, skip := 0) -> Dictionary:
	for tw in tf.towers:
		if tw["kind"] == kind and not tw.has("h") and (TowerFloors.inner_v(tw) > 20.0) == deep and TowerFloors.inner_u(tw) > 20.0:
			if skip == 0:
				return tw
			skip -= 1
	return {}


## The widest free square (m) on a floor, sampled: what the eye sees as "one big box".
func _widest(tf: TowerFloors, tw: Dictionary, k: int) -> float:
	var iu := TowerFloors.inner_u(tw)
	var iv := TowerFloors.inner_v(tw)
	var y := tf._levels[k] + 1.2
	var solid: Array = [Rect2(0.0, 0.0, TowerFloors.LIFT_BAY.end.x, TowerFloors.SHAFT_W + 0.35)]
	for b: Array in tf._room_boxes(k):
		if b[6] and float(b[2]) < y and float(b[5]) > y:
			solid.append(Rect2(b[0], b[1], float(b[3]) - float(b[0]), float(b[4]) - float(b[1])))
	var best := 0.0
	var u := 1.0
	while u < iu:
		var v := 1.0
		while v < iv:
			var d := minf(minf(u, iu - u), minf(v, iv - v))
			for r: Rect2 in solid:
				var q := Vector2(clampf(u, r.position.x, r.end.x), clampf(v, r.position.y, r.end.y))
				d = minf(d, maxf(absf(q.x - u), absf(q.y - v)))
			best = maxf(best, d * 2.0)
			v += 0.5
		u += 0.5
	return best


func _sig(boxes: Array) -> String:
	var s := ""
	for b: Array in boxes:
		s += "%s%.1f," % [b[9], float(b[0])]
	return s


func _plan(tf: TowerFloors, kind: StringName) -> void:
	var sigs := {}
	for deep in [true, false]:
		for n in 2:
			var tw := _of(tf, kind, deep, n)
			if tw.is_empty():
				continue
			tf.open(tw)
			var doors := 0
			for b: Array in tf._room_boxes(1):
				if b[9] == &"door" or (b[9] == &"wall" and absf(float(b[2]) - tf._levels[1] - 2.2) < 0.02):
					doors += 1
			var w := _widest(tf, tw, 1)
			TestLib.check(doors >= 6 and w < 7.0, "%s lot %d floor 1: %d doorways, the widest open square is %.1f m [old: one hall, 3 to 5 doorways, 9 m and more]" % [kind, (tw["lot"] as CityLayout.Lot).index, doors, w])
			sigs[_sig(tf._room_boxes(1))] = true
			tf.close()
	TestLib.check(sigs.size() >= 4, "%s: four buildings, %d different floors" % [kind, sigs.size()])


func _walk(tf: TowerFloors) -> void:
	var tw := _of(tf, &"apartment", false)
	var iu := TowerFloors.inner_u(tw)
	var iv := TowerFloors.inner_v(tw)
	await L.tp(TowerFloors.door_pos(tw, 3.0), 0.0)
	tf.open(tw)
	var y: float = tf._levels[1] + 0.05
	var n := clampi(int(iu / 6.5), 2, 5)
	var g := iu / n * 1.5
	var st := TowerFloors.at(tw, 1.6, TowerFloors.SHAFT_W + 1.5, y)
	await L.tp(st, Lib.yaw_to(st, TowerFloors.at(tw, g, 4.1)))
	await L.secs(0.6)
	var ok := true
	for q: Vector2 in [Vector2(g, 4.1), Vector2(g, 6.6), Vector2(g, iv - 5.6)]:
		var r := await L.walk(TowerFloors.at(tw, q.x, q.y, y), 7.0, 1.05, 0.7)
		ok = ok and r["reached"]
		if not r["reached"]:
			print("  stopped at ", TowerFloors.uv_of(tw, L.p.global_position), " on the way to ", q, " by ", r["block"])
	TestLib.check(ok, "by the stick from the stairs along the hall, through a doorway into the flat and on into its window room")
	var crowd := tf.get_node_or_null(^"TowerCrowd") as InteriorPeople
	TestLib.check(crowd != null and crowd.visible and crowd.patrons.size() >= 3 and crowd.actors.size() == TowerFloors.ACTOR_MAX, "the floor's people are the street's people, %d of them use the rooms" % (crowd.patrons.size() if crowd != null else 0))
	var bad := 0
	if crowd != null:
		for p in crowd.patrons:
			var uv := TowerFloors.uv_of(tw, p["pos"])
			for b: Array in tf._room_boxes(1):
				if b[9] == &"wall" and b[6] and float(b[2]) < y + 1.0 and Rect2(b[0], b[1], float(b[3]) - float(b[0]), float(b[4]) - float(b[1])).has_point(uv):
					bad += 1
	TestLib.check(crowd != null and bad == 0, "nobody sits inside a wall (%d)" % bad)
	# nobody is walked through
	var a := (tf.people()["actors"] as Array)[1] as Node3D
	var at := a.global_position
	var t: Vector3 = tw["t"]
	await L.tp(at - t * 1.6 + Vector3(0.0, 0.05, 0.0), Lib.yaw_to(at - t * 1.6, at))
	L.fg.stick(Vector2(0.0, -1.0))
	await L.secs(0.7)
	L.fg.stick(Vector2.ZERO)
	var near := Lib.flat(L.p.global_position, a.global_position)
	TestLib.check(near > 0.42, "walking at a person he stops or slides round, never inside (%.2f m between them)" % near)
	tf.close()


func _lounge(tf: TowerFloors) -> void:
	var tw := _of(tf, &"hotel", true)
	if tw.is_empty() or TowerFloors.door_u(tw) < 7.5:
		for t in tf.towers:
			if t["kind"] in [&"hotel", &"office"] and TowerFloors.door_u(t) > 8.0 and not t.has("h"):
				tw = t
				break
	var iv := TowerFloors.inner_v(tw)
	var w := clampf(TowerFloors.door_u(tw) - 4.3, 0.0, 6.5)
	await L.tp(TowerFloors.door_pos(tw, 3.0), 0.0)
	tf.open(tw)
	var st := TowerFloors.at(tw, w + 1.8, iv - 2.6, 0.05)
	var up := TowerFloors.at(tw, w - 0.5, iv - 2.6, 0.0)
	await L.tp(st, Lib.yaw_to(st, up))
	await L.secs(0.4)
	await L.walk(up, 4.0, 0.5, 0.6)
	var y := L.p.global_position.y
	TestLib.check(y > 0.28 and y < 0.5 and Lib.flat(L.p.global_position, up) < 0.9, "two steps up onto the lobby's raised lounge (feet at %.2f m)" % y)
	tf.close()


func _gallery(h: Node) -> void:
	var have := 0
	var it: Node3D = null
	for s in 12:
		var plan := InteriorGen.plan_for(&"bank", 100 + s)
		var g: Variant = plan.get(&"galleries")
		if g is Array and not (g as Array).is_empty():
			have += 1
			if it == null:
				it = InteriorGen.build(&"bank", 100 + s, Vector3(900, 600, 900), 0)
	TestLib.check(have >= 7, "%d of 12 bank halls have a stair up to a gallery" % have)
	if it == null:
		return
	h.add_child(it)
	var g: Dictionary = (it.get(&"plan") as InteriorPlan).get(&"galleries")[0]
	var o := it.global_position
	var x := float(g["x"]) + float(g["side"]) * 0.55
	var z0: float = g["z0"]
	var dir := signf(float(g["z1"]) - z0)
	var foot := o + Vector3(x, 0.05, z0 - dir * 0.55)
	var top := o + Vector3(x, 2.85, float(g["z1"]) + dir * 0.9)
	L.p.teleport_to(foot)
	await L.secs(0.3)
	L.p.teleport_to(foot)
	L.p.yaw = Lib.yaw_to(foot, top)
	L.p.camera_rig.reset_view(L.p.yaw, -0.1)
	await L.secs(0.2)
	await L.walk(top, 7.0, 0.5, 0.8)
	TestLib.check(absf(L.p.global_position.y - o.y - 2.85) < 0.25, "the thumb walks up the stair onto the gallery (feet %.2f m over the hall's floor)" % (L.p.global_position.y - o.y))
	it.queue_free()
	await L.f(2)


func _thread(tf: TowerFloors) -> void:
	TestLib.check(&"threaded" in tf, "the floor's mesh can be made on a worker thread")
	if not (&"threaded" in tf):
		return
	var was: bool = tf.get(&"threaded")
	tf.set(&"threaded", true)
	var tw := _of(tf, &"office", true)
	await L.tp(TowerFloors.door_pos(tw, 3.0), 0.0)
	tf.close()
	var t0 := Time.get_ticks_usec()
	tf.open(tw)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	for i in 900:
		await L.f(1)
		if tf._mesh != null and tf._mesh.mesh != null:
			break
	var n := (tf._mesh.mesh as ArrayMesh).surface_get_array_len(0) if tf._mesh != null and tf._mesh.mesh != null else 0
	t0 = Time.get_ticks_usec()
	tf._build_mesh()
	var again := (Time.get_ticks_usec() - t0) / 1000.0
	print("  open %.0f ms, rebuild call %.1f ms, %d vertices" % [ms, again, n])
	TestLib.check(n > 50000 and again < 60.0, "the floor arrives from the worker (%d vertices) and asking for a new one holds the game %.1f ms" % [n, again])
	tf.close()
	for i in 600:
		await L.f(1)
		if (tf.get(&"_job") as Dictionary).is_empty():
			break
	TestLib.check((tf.get(&"_job") as Dictionary).is_empty(), "a job of a building left behind is thrown away")
	tf.set(&"threaded", was)
