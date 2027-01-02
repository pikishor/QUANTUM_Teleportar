extends RefCounted
## w149-play EACH CLASS OF VEHICLE HANDLES LIKE ITSELF. The real main scene as a phone (844x390), REAL fingers: ENTER, the stick, FIRE.
## (Set-up, not play: each vehicle is spawned beside the hero; two saloons stand in the tank's way; the helicopter and the plane are put in the air.)
##   H1 [old fails] TANK: stick forward: it rolls over both cars (pressed flat, no longer in the way), keeps going, and they blow up behind it
##   H2 [old fails] TANK: FIRE throws the hull back along its tracks
##   H3 [old fails] HELICOPTER: stick forward tips the nose down, stick back is a flare with the nose up
##   H4 [old fails] PLANE: stick aside: the model banks past 60 degrees
##   H5 [old fails] the bus sways more in a bend than the sports car
##   H6 [old fails] TANK: a street tree on the kerb does not stop it: the tree goes down, drawn and solid, and stands again when the hero is far away
## W149P_OLD=1: none. Frames: C_SHOTS=<dir> under xvfb, C_Q=0|1|2.   Run: tools/test.sh tests/test_w149_handling.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
const TREE_NEAR := Vector3(11.25, 0.0, 19.24)

var w: Variant
var L: Variant
var vm: VehicleManager


func run(h: Node) -> void:
	w = await Lib.boot(h, "w149han")
	TestLib.check(w != null, "H0 the phone HUD")
	if w == null:
		return
	var god_was: bool = TestMode.god
	TestMode.god = true
	L = w.pr.L
	vm = Game.vehicles as VehicleManager
	(Game.enemies as EnemyManager).patrol_groups().clear()
	await _tank()
	await _tree()
	await _heli()
	await _plane()
	_sway()
	TestMode.god = god_was
	w.close()


func _board(kind: StringName) -> Vehicle:
	(Game.enemies as EnemyManager).clear()
	Game.heat = 0.0
	var p := L.p as Player
	await L.tp(STREET + Vector3(0.0, 0.5, 0.0), 0.0)
	DemoMenu.spawn_vehicle(kind)
	var v: Vehicle = null
	for o: Vehicle in vm.list:
		if is_instance_valid(o) and o.kind == kind and (v == null or o.global_position.distance_to(p.global_position) < v.global_position.distance_to(p.global_position)):
			v = o
	if v == null or not await w.j._enter(v, 30.0):
		TestLib.check(false, "H ENTER by finger boards the %s" % kind)
		return null
	v.global_position = Vector3(STREET.x, v.global_position.y, STREET.z)
	v.heading = -PI * 0.5                                         # down the street (+x)
	v.vel = Vector3.ZERO
	v.speed = 0.0
	await L.f(20)
	return v


func _leave(v: Vehicle) -> void:
	L.fg.stick(Vector2.ZERO)
	L.fg.up_all()
	if is_instance_valid(v) and v.craft != null:
		v.craft.airborne = false
	vm.exit_vehicle()
	await L.f(10)
	if is_instance_valid(v):
		vm._release(v)


func _tank() -> void:
	var v: Vehicle = await _board(&"tank")
	if v == null:
		return
	var ahead := v.forward()
	for o: Vehicle in vm.list.duplicate():                         # set-up: a clear street but for the two saloons
		if is_instance_valid(o) and o != v and o != vm.starter:
			vm._release(o)
	var cars: Array[Vehicle] = []
	for d: float in [17.0, 27.0]:
		vm._fixed_n += 1
		cars.append(vm.spawn_parked(&"sedan", v.global_position + ahead * d, v.heading + PI * 0.5))
	await L.f(6)
	var from := v.global_position
	var hp0 := v.hp
	var flat := 0
	var seen := [false, false]
	var slow := INF                                                # the least speed after the first car
	var t0: float = w.m.clock
	L.fg.stick(Vector2(0.0, -1.0))
	while w.m.clock - t0 < 9.0 and v.global_position.distance_to(from) < 34.0:
		for c in cars:                                             # the two are not recycled for the street's own cars until the tank is close (LOW holds few)
			if c.active and v.global_position.distance_to(c.global_position) > 9.0:
				c.set_meta(&"hold", true)
			elif c.has_meta(&"hold"):
				c.remove_meta(&"hold")
		await L.f(1)
		for i in 2:
			if not seen[i] and is_instance_valid(cars[i]) and cars[i].has_meta(&"flat"):
				seen[i] = true
				flat += 1
				await L.f(9)
				await w.shot("tank_over_%d" % i)
		if seen[0]:
			slow = minf(slow, v.speed)
		elif not seen[0] and v.global_position.distance_to(from) > 13.0 and slow == INF:
			await w.shot("tank_at_car")                    # (the old game: it stands against it)
			slow = 98.0
	var ran := v.global_position.distance_to(from)
	for c in cars:
		print("H1 car: ", "gone" if not is_instance_valid(c) else "%s active %s flat %s dead %s wreck %s at %s (tank %s)" % [c.kind, c.active, c.has_meta(&"flat"), c.dead, c.wreck, c.global_position, v.global_position])
	await w.shot("tank_through")
	L.fg.stick(Vector2.ZERO)
	var blown := 0
	for c in cars:
		if not is_instance_valid(c) or c.dead or c.wreck:
			blown += 1
	TestLib.check(flat == 2 and ran >= 34.0 and slow > 3.0 and blown >= 1 and v.hp > hp0 * 0.6,
		"H1 [old fails] the tank rolls over the cars: %d of 2 flat, %d blown up, it ran %.0f m in %.1f s, never under %.1f m/s, hull %.0f of %.0f" % [flat, blown, ran, w.m.clock - t0, slow, v.hp, hp0])
	await w.m.gs(1.5)
	v.vel = Vector3.ZERO
	v.speed = 0.0
	await w.m.gs(1.2)                                                # the turret comes round to the crosshair
	var at := v.global_position
	var f := v.forward()
	var shots0: int = v.weapons.shots
	var back := 0.0
	if L.fg.press(6, &"fire"):
		await w.m.gs(0.15)
		L.fg.up(6)
		await w.shot("tank_recoil")
		for i in 60:
			await L.f(1)
			back = maxf(back, (at - v.global_position).dot(f))
	TestLib.check(v.weapons.shots > shots0 and back > 0.5, "H2 [old fails] FIRE throws the hull back %.2f m (%d shots)" % [back, v.weapons.shots - shots0])
	await _leave(v)


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, Game.L_WORLD)
	q.hit_from_inside = true
	return (L.p as Player).get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _tree() -> void:
	var sd := StreetDetail.instance
	var v: Vehicle = await _board(&"tank")
	if v == null:
		return
	var at := Vector3.INF
	var way := Vector3.BACK
	var spot := Vector2i.ZERO
	for k: int in sd.cells:                                        # the kerb tree 19 m from the start corner, with an open pavement behind it
		var arr: PackedFloat32Array = sd.cells[k]
		for o in range(0, arr.size(), 8):
			var t := Vector3(arr[o + 1], arr[o + 2], arr[o + 3])
			if int(arr[o]) == StreetDetail.TREE and t.distance_to(TREE_NEAR) < minf(at.distance_to(TREE_NEAR), 6.0):
				at = t
				spot = Vector2i(k, o)
	TestLib.check(at != Vector3.INF, "H6 a street tree stands on the kerb (%s)" % at)
	if at == Vector3.INF:
		await _leave(v)
		return
	for o: Vehicle in vm.list.duplicate():
		if is_instance_valid(o) and o != v and o != vm.starter:
			vm._release(o)
	v.global_position = Vector3(at.x, v.global_position.y, at.z) - way * 18.0
	v.heading = atan2(-way.x, -way.z)
	v.vel = Vector3.ZERO
	await L.f(20)
	var solid0 := not _clear(at + way.cross(Vector3.UP) + Vector3(0.0, 1.4, 0.0), at - way.cross(Vector3.UP) + Vector3(0.0, 1.4, 0.0))
	var from := v.global_position
	var t0: float = w.m.clock
	L.fg.stick(Vector2(0.0, -1.0))
	var shot := false
	var told := 0.0
	while w.m.clock - t0 < 14.0 and (v.global_position - from).dot(way) < 16.0:
		await L.f(1)
		if w.m.clock - t0 > told:
			told += 1.0
			print("H6 %.1f s at %s heading %.2f speed %.1f" % [w.m.clock - t0, v.global_position, v.heading, v.speed])
		if not shot and (v.global_position - from).dot(way) > 14.0:
			shot = true
			await w.shot("tree_hit")
	L.fg.stick(Vector2.ZERO)
	var ran := (v.global_position - from).dot(way)
	if ran < 16.0:                                                 # what stopped it
		var hit := v.move_and_collide(way * 0.6, true)
		print("H6 blocked: tank %s heading %.2f vel %s by %s at %s" % [v.global_position, v.heading, v.vel, "nothing" if hit == null else ("%s" % hit.get_collider()), Vector3.ZERO if hit == null else hit.get_position()])
	await w.shot("tree_down")
	var down: float = sd.cells[spot.x][spot.y + 2]
	await L.f(4)
	var lies: bool = sd.lying.has(spot)                            # w150-fire (owner: damage stays): it lies in the street; with the record off it sinks, as in wave 149
	TestLib.check(solid0 and ran >= 16.0 and (lies or down < -30.0), "H6 [old fails] the tank runs over the street tree: it stood solid %s, the tank ran %.1f m of 16 (the tree stood 18 m ahead), the tree lies down %s" % [solid0, ran, lies])
	await _leave(v)
	sd.update(Vector2(at.x + 300.0, at.z), true)
	TestLib.check(sd.lying.has(spot) or not DamageLedger.on, "H6 the tree still lies there once the view has been far away")
	DamageKeeper.repair_city()
	if DamageKeeper.current != null:
		DamageKeeper.current.refresh(at)
	TestLib.check(not sd.lying.has(spot) and absf(float(sd.cells[spot.x][spot.y + 2]) - at.y) < 0.01, "H6 the tree stands again after REPAIR CITY")
	sd.update(Vector2(at.x, at.z), true)


func _heli() -> void:
	var v: Vehicle = await _board(&"heli")
	if v == null:
		return
	vm._fixed_n += 1
	v.global_position = Vector3(STREET.x - 120.0, 70.0, STREET.z)
	v.craft.airborne = true
	v.craft.spool = 1.0
	await L.f(20)
	L.fg.stick(Vector2(0.0, -1.0))
	await w.m.gs(1.3)
	var dip := v.visual.model.rotation.x
	await w.shot("heli_dip")
	await w.m.gs(1.2)
	L.fg.stick(Vector2(0.0, 1.0))
	await w.m.gs(0.9)
	var flare := v.visual.model.rotation.x
	await w.shot("heli_flare")
	TestLib.check(dip < -0.30 and flare > 0.14, "H3 [old fails] the helicopter's nose: %.0f degrees under throttle, %+.0f in the flare" % [rad_to_deg(dip), rad_to_deg(flare)])
	await _leave(v)


func _plane() -> void:
	var v: Vehicle = await _board(&"plane")
	if v == null:
		return
	vm._fixed_n += 1
	v.global_position = Vector3(-300.0, 190.0, 0.0)
	v.craft.airborne = true
	v.craft.spool = 1.0
	v.craft.lever = 1.0
	v.speed = 50.0
	v.vel = v.forward() * 50.0
	await L.f(20)
	L.fg.stick(Vector2(1.0, -0.4))
	await w.m.gs(1.6)
	var bank := absf(v.visual.model.rotation.z)
	await w.shot("plane_bank")
	TestLib.check(rad_to_deg(bank) > 60.0, "H4 [old fails] the plane banks %.0f degrees" % rad_to_deg(bank))
	await _leave(v)


func _sway() -> void:
	var lean := {}
	for kind: StringName in [&"sport", &"bus"]:
		vm._fixed_n += 1
		var c := vm.spawn_parked(kind, STREET + Vector3(-60.0, 0.0, 0.0), 0.0)
		c.driver_is_player = true
		c.lat_acc = 6.0
		c.long_acc = 0.0
		c.speed = 0.0
		for i in 90:
			c._sync_body(1.0 / 60.0, 0.0)
		lean[kind] = absf(float(c.body_motion()["roll"]))
		c.driver_is_player = false
		vm._release(c)
	TestLib.check(float(lean[&"bus"]) > float(lean[&"sport"]) * 1.5, "H5 [old fails] in the same bend the bus leans %.1f degrees, the sports car %.1f" % [rad_to_deg(lean[&"bus"]), rad_to_deg(lean[&"sport"])])
