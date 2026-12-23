extends RefCounted
## w137-vehicles (docs/sprint/audit_w137/vehicles.md), part B: the vehicle manager, the police and the physics of the hero's own vehicles, on the real main scene.
##  #1  test_w137_ride_kept       a helicopter he flew and left stays in the world when he walks 140 m away and the car cap fills with police cars [old fails: streamed away]
##  #2  test_w137_call_open_world CALL HOVER-BIKE on a hill of the open world comes (and stands on the ground there) [old fails: NEEDS OPEN STREET]
##  #6  test_w137_ram_height      a police car under a helicopter hovering 40 m up never rams it; a chase in the city follows the streets [old fails: rams through 40 m of air]
##  #7  test_w137_chase_seen      a chasing police car 15 m from him keeps him SEEN (no HIDDEN, the heat does not drain) [old fails: HIDDEN]
##  #8  test_w137_disguise_same_car  out of his car and back into the same car is no disguise [old fails: a disguise per tap]
##  #9  test_w137_cop_highway     a police car finds a road spot on the north highway; a spike strip there lies on the road [old fails: no spot outside the city grid]
##  #10 test_w137_heli_ditch      a helicopter that comes down on the sea ditches (never stands on an invisible floor over the water) [old fails: lands on the floor]
##  #16 test_w137_no_nudge_queue  GAS held against the back of a standing bus never triggers BACKING OUT [old fails]
##  #17 test_w137_heli_hits_bus   a helicopter 1 m up flying into a parked bus hits it [old fails: flies through]
##  #20 test_w137_city_ramp       a car drives up a raised ramp of the city [old fails: pinned to the street height]
##  #21 test_w137_boat_beach      a boat driven slowly onto a beach slows, scrapes, stops on the sand without a jump, and the hero steps out onto dry land [old fails: out into the water]
## W137V_OLD=1: the wave 136 code: every [old fails] check fails. Run: tools/test.sh tests/test_w137_vehicles_b.gd

const TIMEOUT_SECONDS := 300
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	vm = Game.vehicles as VehicleManager
	p = L.p
	for part: Callable in [_ride_kept, _call_open_world, _ram_height, _chase_route, _chase_seen, _disguise_same_car, _cop_highway, _heli_ditch, _no_nudge_queue, _heli_hits_bus, _city_ramp, _boat_beach]:
		_reset()
		await part.call()
		_leave_now()
		TestMode.god = true
	await L.finish()


# --- helpers ---------------------------------------------------------------------------------------------------------------

func _reset() -> void:
	Game.heat = 0.0
	if Wanted.current != null:
		Wanted.current.reset()
	Input.action_release(&"move_forward")
	Input.action_release(&"crouch")
	L.fg.up_all()


func _leave_now() -> void:
	Input.action_release(&"move_forward")
	if p.vehicle != null:
		vm.exit_vehicle()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	vm.ride = null
	vm._count_fixed()


func _spawn(kind: StringName, at: Vector3, h: float) -> Vehicle:
	vm._fixed_n += 1
	var v := vm.spawn_parked(kind, at, h)
	vm._count_fixed()
	return v


func _board(v: Vehicle) -> void:
	vm.enter(v)
	await L.f(4)


## A dry spot of the open world at least `min_h` m above the sea near (x, z) (a spiral search), or INF.
static func _dry(x: float, z: float, min_h: float) -> Vector3:
	for r in range(0, 600, 20):
		for k in 16:
			var a := TAU * float(k) / 16.0
			var q := Vector2(x, z) + Vector2(cos(a), sin(a)) * float(r)
			if TerrainHeight.depth_at(q.x, q.y) > 0.0 or WaterWorld.surface_y(q.x, q.y) != TerrainHeight.NO_WATER:
				continue
			var hgt := TerrainHeight.height_at(q.x, q.y)
			if hgt < min_h:
				continue
			var flat := absf(TerrainHeight.height_at(q.x + 3.0, q.y) - hgt) < 0.8 and absf(TerrainHeight.height_at(q.x, q.y + 3.0) - hgt) < 0.8
			if flat and Bridges.deck_y(q.x, q.y, hgt) == Bridges.NONE:
				return Vector3(q.x, hgt, q.y)
	return Vector3.INF


## Open deep water (`depth` m or more) somewhere in the world: [point, the sea surface] or [].
static func _sea(depth: float) -> Array:
	for r in range(1300, 4300, 150):
		for k in 24:
			var a := TAU * float(k) / 24.0
			var q := Vector2(cos(a), sin(a)) * float(r)
			if FloodZone.contains(q.x, q.y, 20.0):
				continue
			if TerrainHeight.depth_at(q.x, q.y) >= depth:
				var w := WaterWorld.surface_y(q.x, q.y)
				if w != TerrainHeight.NO_WATER:
					return [Vector3(q.x, w, q.y), w]
	return []


# --- #1 -------------------------------------------------------------------------------------------------------------------------

func _ride_kept() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var heli := _spawn(&"heli", spot + Vector3(0.0, 0.0, -16.0), 0.0)
	TestLib.check(heli != null, "[#1] a helicopter parks in the street")
	if heli == null:
		return
	await _board(heli)
	TestLib.check(p.vehicle == heli, "[#1] the hero sits in the helicopter")
	vm.exit_vehicle()
	await L.f(10)
	await L.tp(Vector3(3.0, 0.5, 40.0 + 140.0), 0.0)
	await L.secs(3.0)
	Game.heat = 3.0
	var cops := 0
	for k in 8:
		if vm.spawn_cop() != null:
			cops += 1
		await L.f(2)
	for k in 6:
		vm._fixed_n += 1
		var filler := vm.spawn_parked(&"sedan", Vector3(3.0, 0.5, 200.0 + 9.0 * float(k)), 0.0)
		vm._count_fixed()
		if filler == null:
			break
	await L.secs(2.0)
	Game.heat = 0.0
	var kept := is_instance_valid(heli) and heli.active and vm.list.has(heli)
	TestLib.check(kept, "test_w137_ride_kept [#1]: the helicopter he left stays in the world 140 m away with the car cap full (%d police cars, %d cars, cap %d) [old fails]" % [cops, vm.list.size(), vm.cap()])
	TestLib.check(kept and heli.global_position.distance_to(spot + Vector3(0.0, 0.0, -16.0)) < 6.0, "[#1] ... where he left it")


# --- #2 -------------------------------------------------------------------------------------------------------------------------

func _call_open_world() -> void:
	var at := _dry(1500.0, 0.0, 4.0)
	TestLib.check(at.is_finite(), "[#2] a dry hillside of the open world near (1500, 0) (%s)" % [at])
	if not at.is_finite():
		return
	await L.tp(at + Vector3(0.0, 1.0, 0.0), 0.0)
	await L.secs(1.0)
	vm._bike_ready = 0.0
	var bike := vm.summon_hoverbike()
	TestLib.check(bike != null, "test_w137_call_open_world [#2]: CALL HOVER-BIKE on a hill %.1f m above the sea brings the bike (hero %.1f m above his ground) [old fails]" % [at.y, p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z)])
	if bike == null:
		return
	await L.f(20)
	var g := TerrainHeight.drive_height_at(bike.global_position.x, bike.global_position.z, bike.global_position.y)
	var off := bike.global_position.y - bike.base_y - g
	TestLib.check(absf(off) < 1.0, "[#2] the bike stands on the ground there (%.2f m off the ground)" % off)


# --- #6 -------------------------------------------------------------------------------------------------------------------------

func _ram_height() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var heli := _spawn(&"heli", spot + Vector3(0.0, 0.0, -20.0), 0.0)
	var cop := _spawn(&"interceptor", spot + Vector3(0.0, 0.0, 30.0), 0.0)
	TestLib.check(heli != null and cop != null, "[#6] a helicopter and a police car for the check")
	if heli == null or cop == null:
		return
	await _board(heli)
	TestMode.god = false
	Game.heat = 3.0
	cop.patrol = true
	cop.cop = true
	cop.chasing = true
	cop.tactic = &"ram"
	var hp0 := heli.hp
	var close := 0.0
	var fast_close := 0.0
	for i in 60 * 6:
		var cf := cop.forward()
		heli.global_position = Vector3(cop.global_position.x + cf.x * 1.0, 40.0, cop.global_position.z + cf.z * 1.0)      # setup: the helicopter hangs 40 m over the road just in front of the chaser
		heli.vel = Vector3.ZERO
		heli.craft.airborne = true
		heli.craft.vy = 0.0
		if Wanted.current != null:
			Wanted.current._dispatch_t = 99.0
		await L.host.get_tree().physics_frame
		var fd := Vector2(heli.global_position.x - cop.global_position.x, heli.global_position.z - cop.global_position.z).length()
		if fd < 3.4:
			close += 1.0 / 60.0
			if absf(cop.speed) > 6.0:
				fast_close += 1.0 / 60.0
	TestMode.god = true
	Game.heat = 0.0
	TestLib.check(fast_close > 0.5, "[#6] the police car drove under the helicopter at speed for %.1f s (within 3.4 m flat for %.1f s)" % [fast_close, close])
	TestLib.check(cop.ram_hits == 0 and heli.hp >= hp0, "test_w137_ram_height [#6]: the police car never rams a helicopter 40 m above it (%d rams, hp %.0f -> %.0f) [old fails]" % [cop.ram_hits, hp0, heli.hp])


## #6, second half: a chaser whose straight line to the hero runs through a block drives the streets round it.
func _chase_route() -> void:
	var rc9 := CityLayout.road_center(9)
	var rc10 := CityLayout.road_center(10)
	var hero := Vector3(rc9 + 3.0, 0.5, rc9 + 40.0)
	var start := Vector3(rc10 - 12.0, 0.5, rc9 - 3.0)
	await L.tp(hero, 0.0)
	await L.secs(0.5)
	var cop := _spawn(&"interceptor", start, PI * 0.5)
	TestLib.check(cop != null, "[#6] a police car two streets away for the routing check")
	if cop == null:
		return
	var q := PhysicsRayQueryParameters3D.create(start + Vector3(0.0, 1.2, 0.0), p.global_position + Vector3(0.0, 1.2, 0.0), Game.L_WORLD)
	q.exclude = [cop.get_rid()]
	var blocked := not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	Game.heat = 3.0
	cop.patrol = true
	cop.cop = true
	cop.chasing = true
	cop.tactic = &"ram"
	var best := INF
	for i in 60 * 22:
		if Wanted.current != null:
			Wanted.current._dispatch_t = 99.0
		await L.host.get_tree().physics_frame
		best = minf(best, L.flat(cop.global_position, p.global_position))
		if best < 10.0:
			break
	Game.heat = 0.0
	TestLib.check(blocked, "[#6] the straight line from the chaser to the hero runs through the block (the routing case)")
	TestLib.check(cop.routed > 0, "test_w137_ram_height [#6]: the chaser follows the street grid round the block (%d routed steps) [old fails]" % cop.routed)
	TestLib.check(best < 10.0, "[#6] ... and reaches the hero within 22 s (closest %.1f m)" % best)


# --- #7 -------------------------------------------------------------------------------------------------------------------------

func _chase_seen() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var cop := _spawn(&"interceptor", spot + Vector3(0.0, 0.0, 15.0), 0.0)
	TestLib.check(cop != null, "[#7] a police car 15 m away")
	if cop == null:
		return
	Game.heat = 3.0
	cop.patrol = true
	cop.cop = true
	cop.chasing = true
	cop.tactic = &"ram"
	var em := Game.enemies as EnemyManager
	var hidden := 0.0
	for i in 60 * 6:
		if Wanted.current != null:
			Wanted.current._dispatch_t = 99.0
		if em != null:
			em.clear()
		if L.flat(cop.global_position, p.global_position) > 15.0:
			pass
		await L.host.get_tree().physics_frame
		if Wanted.current != null and Wanted.current.hide_mode != &"":
			hidden += 1.0 / 60.0
	var heat := Game.heat
	Game.heat = 0.0
	TestLib.check(hidden == 0.0 and heat >= 2.99, "test_w137_chase_seen [#7]: with a police car chasing him he is never HIDDEN (%.1f s hidden) and the heat holds (%.2f of 3) [old fails]" % [hidden, heat])


# --- #8 -------------------------------------------------------------------------------------------------------------------------

func _disguise_same_car() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var car := _spawn(&"sedan", spot + Vector3(3.0, 0.0, -6.0), 0.0)
	TestLib.check(car != null, "[#8] a car")
	if car == null:
		return
	await _board(car)
	await L.f(10)
	Game.heat = 2.0
	var w := Wanted.current
	if w == null:
		TestLib.check(false, "[#8] the WANTED system runs")
		return
	w._dispatch_t = 99.0
	await L.secs(1.0)
	var worst := 0.0
	for k in 2:
		vm.exit_vehicle()
		for i in 20:
			w._dispatch_t = 99.0
			await L.host.get_tree().physics_frame
			worst = maxf(worst, w._disguise_t)
		vm.enter(car)
		for i in 20:
			w._dispatch_t = 99.0
			await L.host.get_tree().physics_frame
			worst = maxf(worst, w._disguise_t)
	Game.heat = 0.0
	TestLib.check(worst == 0.0, "test_w137_disguise_same_car [#8]: out of his car and back into the SAME car twice is no disguise (disguise timer %.1f s) [old fails]" % worst)


# --- #9 -------------------------------------------------------------------------------------------------------------------------

func _cop_highway() -> void:
	RoadLanes.ensure()
	var sm := RoadLanes.sample(0, 520.0)
	var tg := Vector2(sm[2], sm[3])
	var lane := Vector2(sm[0], sm[1]) + Vector2(-tg.y, tg.x) * 3.0
	var at := Vector3(lane.x, float(sm[4]) + 0.5, lane.y)
	await L.tp(at, atan2(-tg.x, -tg.y))
	var car := _spawn(&"sedan", at, atan2(-tg.x, -tg.y))
	TestLib.check(car != null, "[#9] a car on the north highway (%s)" % [at.snapped(Vector3.ONE)])
	if car == null:
		return
	await _board(car)
	Game.heat = 5.0
	var got: Vehicle = null
	var tries := 0
	for k in 10:
		tries += 1
		if Wanted.current != null:
			Wanted.current._dispatch_t = 99.0
		got = vm.spawn_cop()
		if got != null:
			break
		await L.f(2)
	var outside := absf(at.x) > CityLayout.HALF or absf(at.z) > CityLayout.HALF
	TestLib.check(outside, "[#9] the highway spot is outside the city grid")
	TestLib.check(got != null, "test_w137_cop_highway [#9]: a police car finds a road spot on the north highway at five stars (%d tries) [old fails]" % tries)
	if got != null:
		var rn := RoadLanes.nearest(got.global_position.x, got.global_position.z)
		TestLib.check(float(rn[2]) < 8.0, "[#9] ... on the road (%.1f m from a lane line)" % float(rn[2]))
	var strip := vm.lay_spikes_ahead()
	if strip != null:
		var rs := RoadLanes.nearest(strip.global_position.x, strip.global_position.z)
		var ry: float = RoadLanes.sample(int(rs[0]), float(rs[1]))[4]
		TestLib.check(absf(strip.global_position.y - ry) < 0.8, "[#9] a spike strip laid there lies on the road (%.2f m off its height) [old fails]" % (strip.global_position.y - ry))
	else:
		TestLib.check(false, "[#9] a spike strip is laid ahead of the car on the highway")
	Game.heat = 0.0


# --- #10 ------------------------------------------------------------------------------------------------------------------------

func _heli_ditch() -> void:
	var sea := _sea(6.0)
	TestLib.check(not sea.is_empty(), "[#10] open sea 6 m deep somewhere in the world")
	if sea.is_empty():
		return
	var at: Vector3 = sea[0]
	var wy: float = sea[1]
	var heli := _spawn(&"heli", Vector3(3.0, 0.5, 20.0), 0.0)
	TestLib.check(heli != null, "[#10] a helicopter")
	if heli == null:
		return
	await _board(heli)
	await L.place(at + Vector3(0.0, 20.0, 6.0), 0.0)
	heli.global_position = at + Vector3(0.0, 14.0, 0.0)               # setup: over the sea, 14 m up
	heli.craft.airborne = true
	heli.craft.spool = 1.0
	heli.craft.vy = 0.0
	heli.vel = Vector3.ZERO
	var floor_t := 0.0
	var lowest := INF
	for i in 60 * 12:
		if p.vehicle == heli:
			heli.craft.down_in = 1.0
		await L.host.get_tree().physics_frame
		if not heli.active:
			break
		lowest = minf(lowest, heli.global_position.y - wy)
		if not heli.craft.airborne and heli.global_position.y > wy + 0.5:
			floor_t += 1.0 / 60.0
	heli.craft.down_in = 0.0
	TestLib.check(floor_t == 0.0, "test_w137_heli_ditch [#10]: the helicopter never stands on a floor over the sea (%.1f s landed above the water, lowest %.1f m over it) [old fails]" % [floor_t, lowest])
	TestLib.check(heli.sunk and p.vehicle == null, "[#10] it ditches: it sinks and the hero is out in the water (sunk %s, in it %s)" % [heli.sunk, p.vehicle == heli])
	await L.tp(Vector3(3.0, 0.5, 40.0), 0.0)


# --- #16 ------------------------------------------------------------------------------------------------------------------------

func _no_nudge_queue() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var bus := _spawn(&"bus", spot + Vector3(2.0, 0.0, -24.0), 0.0)
	var car := _spawn(&"sedan", spot + Vector3(2.0, 0.0, -12.0), 0.0)
	TestLib.check(bus != null and car != null, "[#16] a standing bus and a car behind it")
	if bus == null or car == null:
		return
	await _board(car)
	Input.action_press(&"move_forward")
	var touch := 0.0
	for i in 60 * 5:
		await L.host.get_tree().physics_frame
		if car.edge_distance(bus.global_position) < 0.0 or TrafficField.obb_depth(car.global_position.x, car.global_position.z, car.forward().x, car.forward().z, float(car.spec["len"]) * 0.5 + 0.3, float(car.spec["wid"]) * 0.5,
				bus.global_position.x, bus.global_position.z, bus.forward().x, bus.forward().z, float(bus.spec["len"]) * 0.5, float(bus.spec["wid"]) * 0.5) > 0.0:
			touch += 1.0 / 60.0
	Input.action_release(&"move_forward")
	TestLib.check(touch > 2.0, "[#16] the car pushed against the bus's back with GAS held for %.1f s" % touch)
	TestLib.check(car.wedge_count == 0, "test_w137_no_nudge_queue [#16]: GAS held against a standing bus never backs the car out by itself (%d BACKING OUT) [old fails]" % car.wedge_count)


# --- #17 ------------------------------------------------------------------------------------------------------------------------

func _heli_hits_bus() -> void:
	var spot := Vector3(3.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var bus := _spawn(&"bus", spot + Vector3(0.0, 0.0, -40.0), PI * 0.5)
	var heli := _spawn(&"heli", spot + Vector3(0.0, 0.0, 6.0), 0.0)
	TestLib.check(bus != null and heli != null, "[#17] a parked bus and a helicopter")
	if bus == null or heli == null:
		return
	# w147: the bus is the test's own target, 40 m from the hero, an ordinary car to the streaming (_spawn lends a slot for the spawn only: _count_fixed takes it back).
	# With the pool over its cap, VehicleManager._trim_to_cap (every stream pass) recycles the FARTHEST car nothing keeps: this bus, before or just after the
	# helicopter reached it (HANDOFF wave 139: "the bus is pooled about 0.4 s after the hit", 4 of 21 runs; whether the pool is over the cap here depends on what the
	# stream spawned during the parts before). A mission holds its target; so does this set-up now (as the street race test does since wave 146 CI round 5).
	# W147_B17_OLD=1: the bus is not held. The pool is printed so a failure names it.
	if OS.get_environment("W147_B17_OLD") != "1":
		bus.set_meta(&"hold", true)
	print("  #17 pool: %d vehicles, cap %d, bus held %s, over the cap %s" % [vm.list.size(), vm.cap(), bus.has_meta(&"hold"), vm.list.size() > vm.cap()])
	await _board(heli)
	var hp0 := heli.hp
	var bus_hp0 := bus.hp
	var y := bus.global_position.y - bus.base_y + 1.0
	heli.global_position = Vector3(bus.global_position.x, y, bus.global_position.z + 24.0)
	heli.heading = 0.0
	heli.rotation.y = 0.0
	heli.craft.airborne = true
	heli.craft.spool = 1.0
	heli.craft.vy = 0.0
	heli.vel = heli.forward() * 12.0
	heli.speed = 12.0
	var passed := false
	var closest := INF
	Input.action_press(&"move_forward")                                 # the pilot pushes on
	for i in 60 * 4:
		heli.global_position.y = y                                        # setup: the pilot holds 1 m over the street
		heli.craft.vy = 0.0
		await L.host.get_tree().physics_frame
		closest = minf(closest, heli.global_position.z - bus.global_position.z)
		if heli.global_position.z < bus.global_position.z - 4.0:
			passed = true
	Input.action_release(&"move_forward")
	TestLib.check(is_instance_valid(bus) and (vm.list.has(bus) or bus.dead or bus.wreck), "[#17] set-up: the streaming did not recycle the bus during the flight (in the pool %s, wrecked %s; %d vehicles, cap %d)" % [vm.list.has(bus),
		bus.dead or bus.wreck, vm.list.size(), vm.cap()])
	if bus.has_meta(&"hold"):
		bus.remove_meta(&"hold")
	TestLib.check(closest < 9.0, "[#17] the helicopter flew up to the bus (%.1f m from its centre line at the closest)" % closest)
	TestLib.check(not passed and (heli.hp < hp0 or bus.hp < bus_hp0), "test_w137_heli_hits_bus [#17]: a helicopter 1 m up flying into a parked bus hits it (went through %s, heli hp %.0f -> %.0f, bus %.0f -> %.0f) [old fails]" % [passed, hp0, heli.hp, bus_hp0, bus.hp])


# --- #20 ------------------------------------------------------------------------------------------------------------------------

func _city_ramp() -> void:
	var spot := Vector3(3.0, 0.5, 60.0)
	await L.tp(spot + Vector3(-8.0, 0.0, 0.0), 0.0)
	var ramp := StaticBody3D.new()                                       # a raised plaza of the city: a 16 m ramp up to 1.6 m, then a flat top
	ramp.collision_layer = Game.L_WORLD
	ramp.collision_mask = 0
	ramp.add_to_group(&"drivable")
	var ang := atan2(1.6, 16.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(7.0, 0.6, 16.2)
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0.0, 0.8 - 0.3 * cos(ang), -8.0))
	ramp.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(7.0, 1.6, 14.0)
	cs2.shape = bs2
	cs2.position = Vector3(0.0, 0.8, -23.0)
	ramp.add_child(cs2)
	L.host.add_child(ramp)
	ramp.global_position = Vector3(spot.x, 0.0, spot.z - 10.0)
	var box := AABB(Vector3(spot.x - 3.5, 0.0, spot.z - 10.0 - 30.0), Vector3(7.0, 1.6, 30.0))
	Vehicle.register_drivable(box)
	var car := _spawn(&"sedan", spot + Vector3(0.0, 0.0, 2.0), 0.0)
	TestLib.check(car != null, "[#20] a car at the foot of a raised ramp")
	if car == null:
		Vehicle.unregister_drivable(box)
		ramp.queue_free()
		return
	await _board(car)
	var y0 := car.global_position.y
	var top := -INF
	Input.action_press(&"move_forward", 0.55)
	for i in 60 * 5:
		await L.host.get_tree().physics_frame
		top = maxf(top, car.global_position.y)
		if car.global_position.z < spot.z - 40.0:
			break
	Input.action_release(&"move_forward")
	TestLib.check(top > car.base_y + 0.5, "test_w137_city_ramp [#20]: the car drives up the raised ramp (highest %.2f m, street %.2f m) [old fails]" % [top, y0])
	vm.exit_vehicle()
	await L.f(4)
	Vehicle.unregister_drivable(box)
	ramp.queue_free()


# --- #21 ------------------------------------------------------------------------------------------------------------------------

## A straight run from deep water up a gentle beach: [deep start, unit direction to the shore, the shore point] or [].
static func _beach() -> Array:
	for r in range(1300, 4300, 100):
		for k in 32:
			var a := TAU * float(k) / 32.0
			var q := Vector2(cos(a), sin(a)) * float(r)
			if FloodZone.contains(q.x, q.y, 40.0) or TerrainHeight.depth_at(q.x, q.y) < 3.0:
				continue
			var w := WaterWorld.surface_y(q.x, q.y)
			if w == TerrainHeight.NO_WATER:
				continue
			for m in 16:
				var b := TAU * float(m) / 16.0
				var d := Vector2(cos(b), sin(b))
				var shore := -1.0
				var ok := true
				var last := INF
				for s in range(2, 140, 2):
					var pt := q + d * float(s)
					var dep := TerrainHeight.depth_at(pt.x, pt.y)
					if dep > last + 0.4:
						ok = false                                        # a reef or a hole on the way
						break
					last = dep
					if dep <= 0.0:
						shore = float(s)
						break
				if not ok or shore < 30.0:
					continue
				var sp := q + d * shore
				var land := q + d * (shore + 6.0)
				if TerrainHeight.depth_at(land.x, land.y) > 0.0 or TerrainHeight.height_at(land.x, land.y) - w > 1.8:
					continue                                                # a cliff, not a beach
				var start := q + d * (shore - 28.0)
				if TerrainHeight.depth_at(start.x, start.y) < 2.0:
					continue
				return [Vector3(start.x, w, start.y), Vector3(d.x, 0.0, d.y), Vector3(sp.x, w, sp.y)]
	return []


func _boat_beach() -> void:
	var b := _beach()
	TestLib.check(not b.is_empty(), "[#21] a gentle beach somewhere on the coast")
	if b.is_empty():
		return
	var start: Vector3 = b[0]
	var dir: Vector3 = b[1]
	var boat := _spawn(&"boat", Vector3(3.0, 0.5, 20.0), 0.0)
	TestLib.check(boat != null, "[#21] a speedboat")
	if boat == null:
		return
	await _board(boat)
	var hd := atan2(-dir.x, -dir.z)
	await L.place(start + Vector3(0.0, 2.0, 0.0) - dir * 6.0, hd)
	boat.global_position = start
	boat.heading = hd
	boat.rotation.y = hd
	VehicleCraft.place_boat(boat)
	boat.vel = Vector3.ZERO
	boat.speed = 0.0
	await L.f(10)
	var g0 := boat.craft.groundings
	var jump := 0.0
	var prev := boat.global_position
	var min_depth := INF
	Input.action_press(&"move_forward", 0.45)
	for i in 60 * 16:
		await L.host.get_tree().physics_frame
		var now := boat.global_position
		jump = maxf(jump, Vector2(now.x - prev.x, now.z - prev.z).length())
		prev = now
		min_depth = minf(min_depth, TerrainHeight.depth_at(now.x, now.z))
	Input.action_release(&"move_forward")
	await L.secs(1.0)
	TestLib.check(jump < 2.0, "[#21] the boat never jumps on the way up the beach (largest step %.2f m in a frame)" % jump)
	TestLib.check(min_depth < float(boat.spec.get("draft", 0.35)) + VehicleCraft.MIN_DEPTH - 0.2, "[#21] it runs on into the shallows (%.2f m of water at the least) [old fails]" % min_depth)
	TestLib.check(boat.craft.groundings > g0, "[#21] the keel scrapes in the shallows (%d scrapes)" % (boat.craft.groundings - g0))
	vm.exit_vehicle()
	await L.secs(1.5)
	var hp := p.global_position
	var dry := TerrainHeight.depth_at(hp.x, hp.z) <= 0.0 and not p.swim.active
	TestLib.check(dry, "test_w137_boat_beach [#21]: out of the boat on the beach the hero stands on dry land (water %.2f m deep there, swimming %s) [old fails]" % [TerrainHeight.depth_at(hp.x, hp.z), p.swim.active])
	await L.tp(Vector3(3.0, 0.5, 40.0), 0.0)
