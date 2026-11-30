extends RefCounted
## WAVE 133 OWNER ROUND 8 item 1: "cars keep on changing in between the colors and type and models ... suddenly a car should not become something else", "same with plane etc".
## The real main scene as a phone (touch forced, reward cards on, 1200x540 = phone aspect, MED), REAL fingers (tests/w116_fingers.gd: InputEventScreenTouch / Drag in window
## coordinates). tests/identity_watch_w133.gd follows everything DRAWN (near-car MultiMeshes LO / HI, real vehicles, air traffic models, crowd people, citizen actors) and counts every
## thing in view (frustum + 400 m) whose kind, colour or look changes. Checks:
##  CARS   USE by a finger gets the hero into a car, GAS + the stick drive it down the market avenue past street cars of every kind in the other lane (set-up: they are put there):
##         the car hand-overs happen (near car -> real car) and NOT ONE car in view changes kind or colour; the kerb car of a bay is the same kind at noon and at midnight.
##  PEOPLE the stick walks the hero along the sidewalks: no person in view changes look; a stall / bench never takes a person the hero sees.
##  AIR    at the airport (set-up: the hero stands at the gates), a pad helicopter ends its lap in front of him: it stays the same kind until a finger swipe turns the view away;
##         walking up to the grounded aircraft turns each into a real one in the SAME livery; a pooled model only goes to a flight of its own livery.
## Run: tools/test.sh tests/test_identity_w133.gd        (W133_OLD=1: the old game: the checks fail)

const TIMEOUT_SECONDS := 140
const Fingers := preload("res://tests/w116_fingers.gd")
const Watch := preload("res://tests/identity_watch_w133.gd")
var host: Node
var fg: Fingers
var w: Watch


func _secs(s: float, act := Callable()) -> void:
	var t0 := Time.get_ticks_msec()
	var last := t0
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await host.get_tree().process_frame
		var now := Time.get_ticks_msec()
		w.step(float(now - last) / 1000.0 * Engine.time_scale)
		last = now
		if act.is_valid():
			act.call(float(now - t0) / 1000.0)


func _use() -> bool:
	var ok := fg.press(4, &"interact")
	await _secs(0.25)
	fg.up(4)
	await _secs(0.8)
	return ok


func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	host.get_tree().root.size = Vector2i(1200, 540)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	Game.set_quality(1)
	await TestLib.frames(host, 20)
	if Encounters.current != null:
		Encounters.current.enabled = false
	fg = Fingers.new(host)
	w = Watch.new(host.get_tree())
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	var nt := NearTraffic.instance
	TestLib.check(p != null and vm != null and nt != null and fg.tc != null, "the main scene has the hero, the vehicles, the near traffic and the touch controls")
	if p == null or vm == null or nt == null:
		return
	await _cars(p, vm, nt)
	await _people(p)
	await _air(p, vm)
	fg.up_all()
	Engine.time_scale = 1.0


# --- cars ------------------------------------------------------------------------------------------------------------------------

func _cars(p: Player, vm: VehicleManager, nt: NearTraffic) -> void:
	var x0 := -226.0
	var car := vm.spawn_parked(&"sport", Vector3(x0, 0.0, 0.6), VehicleSpecs.heading_for(0, 1))     # set-up: a car on the middle of the avenue (the lanes either side queue at the lights)
	p.teleport_to(car.global_position + Vector3(0.0, 0.5, -2.6))
	await _secs(0.6)
	var used: bool = await _use()
	var in_car: bool = used and p.get(&"vehicle") == car
	TestLib.check(in_car, "USE by a finger: the hero sits in the car")
	# set-up: street cars of every kind in the other lane ahead, in paints the old hand-over changed (dark patrol, red van, white delivery, grey sedan, midnight compact, pickup, bus ...)
	var combos := [[3, 0], [11, 1], [6, 0], [9, 0], [0, 5], [1, 7], [8, 2], [5, 7], [4, 1], [7, 1], [2, 5], [10, 3]]
	var us := [-214.0, -207.0, -200.0, -193.0, -186.0, -179.0, -141.0, -134.0, -127.0, -120.0, -113.0, -106.0]
	var line := VehicleSpecs.lane_offset(0, -1, CityLayout.LANE)
	var slot := 0
	for k in combos.size():
		while slot < nt.count and nt.car_alive(slot):
			slot += 1
		if slot >= nt.count:
			break                                                                    # a full ring (never take over a car that is driving: that would be a change the test made)
		var kind: int = combos[k][0]
		if not TrafficField.clear(us[k], line, -1.0, 0.0, NearTraffic.KIND_HALF[kind], NearTraffic.KIND_HW[kind], 1.0):
			continue                                                                 # a car stands there already: never two cars in one spot
		nt.place(slot, 0, -1, line, us[k], kind, 7.0, combos[k][1], 0.6)
		slot += 1
	var promoted0 := nt.promoted
	var gas := fg.press(5, &"move_forward")
	await _secs(21.0, func(t: float) -> void:
		if OS.get_environment("W133_DEBUG") == "1" and fmod(t, 2.0) < 0.03:
			print("t %.1f car x %.1f z %.1f v %.1f" % [t, car.global_position.x, car.global_position.z, car.speed]))
	fg.up_all()
	await _secs(0.5)
	if OS.get_environment("W133_DEBUG") == "1":
		print(w.report("cars"))
	var hand := int(w.swaps.get("mm->real", 0)) + int(w.swaps.get("mm_hi->real", 0))
	TestLib.check(gas and car.global_position.x > x0 + 70.0, "GAS held by a finger drives the car down the avenue (%.0f m)" % (car.global_position.x - x0))
	TestLib.check(hand >= 3 and nt.promoted - promoted0 >= 4, "street cars were handed over to real cars on the way (%d hand-overs seen, %d promoted)" % [hand, nt.promoted - promoted0])
	TestLib.check(w.count("car") == 0, "not one car in view changed kind or colour (%d seen in view; %d changes)%s" % [int(w.tracked.get("car", 0)), w.count("car"), _first(w, "car")])
	if p.get(&"vehicle") != null:
		await _use()
	# the kerb car of a bay: the same kind at noon and at midnight (a cell is made again when the hero comes back at another hour)
	var pc := ParkedCars.instance
	var n0 := DayNight.night_now
	DayNight.night_now = 0.0
	pc.set_tier(pc.quality, 1.0)
	pc.step(0.5, p.global_position)
	var day := _kerb(pc)
	DayNight.night_now = 1.0
	pc.set_tier(pc.quality, 1.0)
	pc.step(0.5, p.global_position)
	var night := _kerb(pc)
	DayNight.night_now = n0
	var same := 0
	var other := 0
	for key: Vector2i in day:
		if night.has(key):
			if night[key] == day[key]:
				same += 1
			else:
				other += 1
	TestLib.check(same > 10 and other == 0, "a kerb bay holds the same kind of car at noon and at midnight (%d same, %d changed)" % [same, other])


static func _kerb(pc: ParkedCars) -> Dictionary:
	var out := {}
	for i in pc._n:
		if pc.car_alive(i) and pc._alive[i] == 1:
			var q := pc.car_position(i)
			out[Vector2i(roundi(q.x), roundi(q.z))] = "%s/%d" % [pc.car_kind(i), pc._paint[i]]
	return out


static func _first(wa: Watch, cls: String) -> String:
	for c in wa.changes:
		if c["cls"] == cls:
			return ": first %s -> %s at %.0f m" % [c["from"], c["to"], c["d"]]
	return ""


# --- people ------------------------------------------------------------------------------------------------------------------------

func _people(p: Player) -> void:
	p.teleport_to(Vector3(-200.0, 0.5, -11.3))                                        # set-up: the hero on the avenue's sidewalk
	await _secs(1.0)
	var c0 := w.count("person")
	await _secs(14.0, func(t: float) -> void:
		fg.stick(Vector2(0.0, -1.0))
		if fmod(t, 4.5) < 0.04 and t > 1.0:
			fg.look(260.0, 0.0, 5))
	fg.stick(Vector2.ZERO)
	await _secs(0.3)
	var ca := host.get_tree().root.find_child("CitizenActors", true, false)
	TestLib.check(w.count("person") - c0 == 0, "not one person in view changed look while he walked (%d people seen in view, %d actors drawn, %d changes)%s" % [int(w.tracked.get("person", 0)),
			ca.active_count() if ca != null else -1, w.count("person") - c0, _first(w, "person")])
	# a stall or a bench takes a person nobody sees: set-up, the hero's view on the person the old rule took (the farthest from him)
	var city := host.get_tree().root.find_child("Ambient", true, false)
	var crowd: RefCounted = city.get(&"crowd") if city != null else null
	if crowd == null:
		TestLib.check(false, "the crowd is there")
		return
	var cam0 := Game.camera
	var fw := -cam0.global_transform.basis.z
	fw.y = 0.0
	var center := cam0.global_position - fw.normalized() * 400.0                  # the farthest person from a point far behind the camera stands ahead of it
	var far_i := -1
	var far_d := -1.0
	for i in int(crowd.get(&"count")):
		if crowd.get(&"_pin")[i] != 0 or crowd.get(&"_hide")[i] != 0 or not crowd.is_alive(i):
			continue
		var d: float = (crowd.person_position(i) - center).length()
		if d > far_d:
			far_d = d
			far_i = i
	if far_i < 0:
		TestLib.check(false, "people walk around the hero")
		return
	var cam := Game.camera
	var tgt_seen: bool = cam != null and cam.is_position_in_frustum(crowd.person_position(far_i) + Vector3(0, 1, 0))
	var got: int = crowd.claim_slot(center)
	var got_seen: bool = got >= 0 and cam.is_position_in_frustum(crowd.person_position(got) + Vector3(0, 1, 0)) and cam.global_position.distance_to(crowd.person_position(got)) < 400.0
	TestLib.check(tgt_seen and not got_seen, "a stall / bench claims nobody the hero sees (the farthest person %d is in view: %s; claimed %d, seen: %s)" % [far_i, str(tgt_seen), got, str(got_seen)])


# --- air ------------------------------------------------------------------------------------------------------------------------

func _air(p: Player, vm: VehicleManager) -> void:
	var at := AirTraffic.instance
	TestLib.check(at != null and is_instance_valid(at) and at.roster_on, "the airport has its air traffic")
	if at == null or not is_instance_valid(at):
		return
	var heli: AirTraffic.Flight = null
	for f: AirTraffic.Flight in at.flights:
		if f.heli and not f.cross and f.kinds.size() > 1:
			heli = f
			break
	if heli == null:
		TestLib.check(false, "a pad helicopter flies a list of kinds")
		return
	# set-up: the pad helicopter is back on its pad at the end of a lap, the hero stands 60 m off and faces it
	var pad: Vector3 = Airport.to_world(heli.stand)
	heli.vehicle = null
	heli.gone = 0.0
	at._start_at(heli, &"parked")
	heli.hold = 30.0
	var off := Vector3(42.0, 0.0, 42.0)
	p.teleport_to(pad + off + Vector3(0, 1.0, 0))
	await _secs(1.0)
	for i in 24:                                                                       # a finger swipes the view round onto the pad
		if Game.camera.is_position_in_frustum(pad + Vector3(0, 2, 0)) and (-Game.camera.global_transform.basis.z).dot((pad - Game.camera.global_position).normalized()) > 0.8:
			break
		fg.look(160.0, 0.0, 4)
		await _secs(0.25)
	var a0 := w.count("air")
	var k0 := heli.kind
	var laps0 := heli.laps
	heli.idx = heli.route.size()                                                      # set-up: its lap ends now
	heli.hold = 0.0
	await _secs(2.0)
	var seen: bool = Game.camera.is_position_in_frustum(pad + Vector3(0, 2, 0))
	TestLib.check(seen and heli.laps > laps0 and heli.kind == k0 and w.count("air") == a0, "the pad helicopter ended its lap in front of the hero and stayed a %s (%s; seen %s, laps %d, %d air changes)%s" % [k0, heli.kind, str(seen), heli.laps, w.count("air") - a0, _first(w, "air")])
	# a finger swipe turns the view away: now it may become the next of its list
	for i in 14:
		fg.look(420.0, 0.0, 6)
		await _secs(0.4)
		if heli.kind != k0:
			break
	await _secs(1.0)
	var away: bool = not Game.camera.is_position_in_frustum(pad + Vector3(0, 2, 0))
	TestLib.check(away and heli.kind != k0, "the view swiped away by a finger: the next helicopter of its list stands there (%s -> %s, out of view %s)" % [k0, heli.kind, str(away)])
	# the grounded flights become real aircraft in their own livery when the hero walks up (set-up: he stands beside each)
	var checked := 0
	var same := 0
	for f: AirTraffic.Flight in at.flights:
		if checked >= 4 or f.cross or f.airborne or f.vehicle != null or f.gone > 0.0:
			continue
		var fw := Airport.to_world(f.pos)
		if absf(f.pos.y) > 2.0:
			continue
		f.cooldown = 0.0
		p.teleport_to(fw + Vector3(14.0, 1.0, 14.0))
		var ok := false
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 3000:
			await _secs(0.1)
			if f.vehicle != null and is_instance_valid(f.vehicle):
				ok = true
				break
		if not ok:
			continue
		checked += 1
		var pal: Array = VehicleSpecs.PALETTES.get(f.kind, [Color(0.86, 0.87, 0.9)])
		var want: Color = pal[f.paint % pal.size()]
		var got := Watch._vehicle_colour(f.vehicle)
		if Watch.same_col(want, got) and f.vehicle.kind == f.kind:
			same += 1
	TestLib.check(checked >= 2 and same == checked, "walking up to a grounded aircraft turns it into a real one in the SAME livery (%d of %d)" % [same, checked])
	TestLib.check(w.count("air") == a0, "no aircraft in view changed kind or livery (%d changes)%s" % [w.count("air") - a0, _first(w, "air")])
	# the model pool: a model goes back to the pool and only comes out again for a flight of the same livery
	var kind: StringName = heli.kind
	var pal2: Array = VehicleSpecs.PALETTES.get(kind, [0, 1])
	var n1 := at._take_node(kind, 0)
	var fake := AirTraffic.Flight.new()
	fake.kind = kind
	fake.node = n1
	at._drop_node(fake)
	var n2 := at._take_node(kind, 1 % maxi(pal2.size(), 2))
	TestLib.check(n1 != null and n2 != n1, "a pooled %s model in livery 0 is not handed to a flight in livery 1" % kind)
	if n2 != null and n2 != n1:
		n2.queue_free()
