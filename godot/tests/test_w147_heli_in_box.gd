extends RefCounted
## w147-missions (docs/HANDOFF.md Wave 146 open item: "heli set down with its hull inside a static box did not climb"). Reproduced on the REAL layout: a helicopter is set down with its
## hull inside real street boxes near the spawn and UP is held by a real finger. Old code: the climb speed is 11 m/s, a side contact every frame, the machine never moves.
##   H0 at least 3 real static boxes are found to set the helicopter down in
##   H1 [old fails] from every one of them UP by finger lifts it at least 8 m in 4 s
##   H2 the control: on the open street it climbs the same
## W147H_OLD=1: H1 fails.   Run: tools/test.sh tests/test_w147_heli_in_box.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
## The hero's tile: boxes of these sizes (m) are the ones that held the machine (a 1 m street prop, a 1.5 x 3.5 m stall, a 3 m shop panel), with the offset from their centre.
const CASES: Array = [[Vector3(1.0, 1.0, 1.0), Vector3(1.2, 0.0, 0.0)], [Vector3(1.5, 1.0, 3.5), Vector3(1.2, 0.0, 0.0)], [Vector3(3.0, 2.5, 0.5), Vector3(1.2, 0.0, 0.0)]]


static func _boxes(p: Player) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 3, 80)
	q.shape = box
	q.collision_mask = Game.L_WORLD
	q.transform = Transform3D(Basis.IDENTITY, Vector3(12, 2.0, 40))
	var out: Array = []
	for r in p.get_world_3d().direct_space_state.intersect_shape(q, 2000):
		var rid: RID = r["rid"]
		var si := int(r["shape"])
		var sr := PhysicsServer3D.body_get_shape(rid, si)
		if PhysicsServer3D.shape_get_type(sr) != PhysicsServer3D.SHAPE_BOX:
			continue
		var xf: Transform3D = (PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D) * PhysicsServer3D.body_get_shape_transform(rid, si)
		out.append([((PhysicsServer3D.shape_get_data(sr) as Vector3) * 2.0).snapped(Vector3.ONE * 0.5), xf.origin])
	return out


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var L := Lib.new()
	await L.start(h)
	var vm := Game.vehicles as VehicleManager
	await L.tp(Vector3(12.0, 0.5, 40.0), 0.0)
	await L.secs(2.0)
	var boxes := _boxes(L.p)
	var spots: Array = []
	for c: Array in CASES:
		for b: Array in boxes:
			if (b[0] as Vector3).is_equal_approx(c[0]):
				var at: Vector3 = b[1]
				spots.append(["box %s" % str(c[0]), Vector3(at.x, 0.05, at.z) + (c[1] as Vector3)])
				break
	TestLib.check(spots.size() >= 3, "H0 real street boxes to set the helicopter down in: %d of %d (%d boxes near the spawn)" % [spots.size(), CASES.size(), boxes.size()])
	spots.append(["open street", Vector3(12.0, 0.3, 54.0)])
	for s: Array in spots:
		await L.tp(Vector3(12.0, 0.5, 40.0), 0.0)
		vm._fixed_n += 1
		var heli := vm.spawn_parked(&"heli", Vector3(12.0, 0.3, 54.0), 0.0)
		vm._count_fixed()
		TestLib.check(heli != null, "a helicopter for %s" % s[0])
		if heli == null:
			continue
		await L.f(3)
		vm.enter(heli)                                       # set-up: the seat
		await L.f(20)
		heli.global_position = s[1]                          # set-up: set down there
		await L.f(10)
		var y0 := heli.global_position.y
		TestLib.check(L.fg.press(7, &"jump"), "%s: UP is on the screen" % s[0])
		await L.secs(4.0)
		L.fg.up_all()
		var rose := heli.global_position.y - y0
		TestLib.check(rose >= 8.0, "%s %s: UP by finger lifts the helicopter %.1f m in 4 s (want 8)" % ["H2 control" if s[0] == "open street" else "H1 [old fails]", s[0], rose])
		vm.exit_vehicle()
		await L.f(5)
		if is_instance_valid(heli):
			vm._release(heli)
	await L.finish()
