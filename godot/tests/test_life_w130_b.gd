extends RefCounted
## WAVE 130 BUSES (w130-life, second file of tests/test_life_w130.gd). The real main scene, the phone HUD, REAL FINGERS (the right thumb follows the bus), reward cards on,
## Game.force_touch, 844 x 390. The hero stands on the far sidewalk between a bus and its stop (setup by teleport); the bus is put in its lane 40 m before a junction that lies
## 15-50 m before the stop.
##   bus   it keeps to its route over the junction and stands at the stop, eight runs out of eight. Two causes of the "bus-stop flake" of test_life_w123 / test_street_w124
##         ("stood 0.0 s ... speed now 11.0"): one bus in five turned away at the junction before its stop (TURN_CHANCE), and a bus pulled to the kerb 24 m early, over the
##         parked cars before the free bays, and the overlap net took it out of the ring.
## W130_OLD=1 (LifeW130.on = false): the check fails (by chance for the turn: 1 - 0.78^8 = 86 %, nearly always with the early pull-in).
## Run: tools/test.sh tests/test_life_w130_b.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func run(h: Node) -> void:
	LifeW130.on = OS.get_environment("W130_OLD") != "1"
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	await _bus()
	await L.finish()
	LifeW130.on = true


# --- bus -------------------------------------------------------------------------------------------------------------------

## Stops on roads along x with a junction 15-50 m before them in one direction: [stop, dir, junction x].
func _route_stops() -> Array:
	var out: Array = []
	for sp: Vector3 in StreetLife.bus_stops:
		var c := CityLayout.road_center(roundi((sp.z + CityLayout.HALF) / CityLayout.PITCH))
		if absf(absf(sp.z - c) - 11.8) > 0.2 or absf(sp.x) > CityLayout.HALF - 160.0 or absf(sp.z) > CityLayout.HALF - 160.0:
			continue
		for dir in [1, -1]:
			var line: float = c + VehicleSpecs.lane_offset(0, dir, CityLayout.LANE)
			if absf(line - sp.z) > StreetLife.BUS_SIDE:
				continue
			var k: int = floori((sp.x + CityLayout.HALF) / CityLayout.PITCH) if dir > 0 else ceili((sp.x + CityLayout.HALF) / CityLayout.PITCH)
			var jx: float = CityLayout.road_center(k)
			var gap: float = (sp.x - jx) * dir
			if gap > 15.0 and gap < 50.0 and k > 0 and k < CityLayout.N:
				out.append([sp, dir, jx, line])
	out.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_to(Game.SPAWN) < (b[0] as Vector3).distance_to(Game.SPAWN))
	return out


func _bus() -> void:
	var nt := NearTraffic.instance
	nt.enabled = true
	nt.set_tier(nt.quality, 1.0)
	var routes := _route_stops()
	TestLib.check(routes.size() >= 2, "bus stops just past a junction (%d)" % routes.size())
	if routes.is_empty():
		return
	var ok := 0
	var fails: Array[String] = []
	var runs := 8
	for n in runs:
		var r: Array = routes[n % mini(routes.size(), 4)]
		var sp: Vector3 = r[0]
		var dir: int = r[1]
		var jx: float = r[2]
		var line: float = r[3]
		var u0 := jx - dir * 40.0
		var c := CityLayout.road_center(roundi((sp.z + CityLayout.HALF) / CityLayout.PITCH))
		var watch := Vector3((u0 + sp.x) * 0.5 + dir * 10.0, 0.2, c - signf(sp.z - c) * 11.3)        # the far sidewalk, between the bus and its stop
		await L.tp(watch, Lib.yaw_to(watch, Vector3(u0, 0.0, line)))
		await L.secs(0.3)
		nt.reset()
		for back in [0.0, 8.0, 16.0, 24.0, -8.0]:                 # (setup) a clear spot of the lane: a real car may stand where the bus is put
			if TrafficField.clear(u0 - dir * back, line, float(dir), 0.0, NearTraffic.KIND_HALF[NearTraffic.BUS_KIND] + 1.0, 1.4, 0.2):
				u0 -= dir * back
				break
		nt.place(0, 0, dir, line, u0, NearTraffic.BUS_KIND, 11.0, 1)
		var stood := 0.0
		var t := 0.0
		var turned := false
		var jb := nt.jam_breaks
		var ok0 := nt.overlap_kills
		while t < 70.0:
			await L.secs(0.25)
			t += 0.25
			if not nt.car_alive(0) or nt.car_kind(0) != &"bus":
				break
			var bp := nt.car_position(0)
			if OS.get_environment("W130_DBG") == "1" and nt.car_speed(0) < 6.0:
				var fy := Vector2(-sin(nt._yaw[0]), -cos(nt._yaw[0]))
				var kk := TrafficField.first_overlap(nt._pos[0].x, nt._pos[0].y, fy.x, fy.y, NearTraffic.KIND_HALF[8], NearTraffic.KIND_HW[8], -0.12, TrafficField.NEAR, 0)
				if int(t * 4.0) % 8 == 0:
					var ah := nt._pos[0] + fy * 8.0
					var ka := TrafficField.first_overlap(ah.x, ah.y, fy.x, fy.y, 3.5, 1.2, 0.0, TrafficField.NEAR, 0)
					print("    DBG ahead src %d idx %d" % [ka / 1000 if ka >= 0 else -1, ka % 1000 if ka >= 0 else -1])
					if ka >= 0 and ka / 1000 == TrafficField.NEAR:
						var j := ka % 1000
						print("    DBG lead %d kind %s at %s speed %.1f why light %.1f box %.1f car %.1f ped %.1f tmode %d jam %.1f wait %.1f shift %.2f" % [j, nt.car_kind(j), nt.car_position(j).snapped(Vector3.ONE * 0.1), nt.car_speed(j), nt._why[j * 4], nt._why[j * 4 + 1], nt._why[j * 4 + 2], nt._why[j * 4 + 3], nt._tmode[j], nt._jam[j], nt._wait[j], nt._shift[j]])
					if ka >= 0 and ka / 1000 == TrafficField.REAL:
						for v in Game.vehicles.list:
							if Lib.flat(v.global_position, Vector3(ah.x, 0, ah.y)) < 6.0:
								print("    DBG real vehicle %s kind %s at %s speed %.1f fixed %s driver %s" % [v.name, v.get("kind"), v.global_position.snapped(Vector3.ONE * 0.1), v.speed, v.get_meta(&"fixed_place", false), v.get("driver")])
					print("    DBG t %.1f bus at %s speed %.1f why light %.1f box %.1f car %.1f ped %.1f allow %.1f bus_t %.1f near %d" % [t, bp.snapped(Vector3.ONE * 0.1), nt.car_speed(0), nt._why[0], nt._why[1], nt._why[2], nt._why[3], nt._allow[0], nt._bus_t[0], nt._bus_near[0]])
				if kk >= 0:
					print("    DBG overlap at %s speed %.1f with field %d idx %d shift %.2f" % [bp, nt.car_speed(0), kk / 1000, kk % 1000, nt._shift[0]])
			var err := wrapf(Lib.yaw_to(L.p.global_position, bp) - L.p.camera_rig.yaw, -PI, PI)
			if absf(err) > 0.4:
				L.fg.look(-err * 120.0, 0.0, 2)                    # the right thumb follows the bus
			if absf(bp.z - line) > 4.0:
				turned = true
				break
			if nt.car_speed(0) < 0.3 and absf(bp.x - sp.x) < 4.0:
				stood += 0.25
				if stood >= 3.0:
					break
		if stood >= 3.0:
			ok += 1
		else:
			fails.append("run %d stop (%d, %d) dir %d: %s, stood %.1f s" % [n, int(sp.x), int(sp.z), dir, "turned away at the junction" if turned else (("gone (jam %d, overlap %d)" % [nt.jam_breaks - jb, nt.overlap_kills - ok0]) if not nt.car_alive(0) or nt.car_kind(0) != &"bus" else "speed %.1f at x %.0f" % [nt.car_speed(0), nt.car_position(0).x]), stood])
	print("  bus: %d of %d runs stood at the stop past the junction; %s" % [ok, runs, fails])
	TestLib.check(ok == runs, "[old fails] a bus with its stop just past a junction keeps to its route and stands at the stop, %d of %d runs: %s" % [ok, runs, fails])
	nt.enabled = false
	nt.count = 0
	nt.reset()
