extends "res://tests/test_air_w126.gd"
## w142-vehicle-fire (air): by REAL fingers at 844x390, the helicopter FIRE / ROCKET / FLARE, the p_cub light plane (it had no weapon button at all: FIRE, ROCKET, BOMB by ARMS, FLARE)
## and the quantum helicopter's QBOMB are pressed, and each is proved to fire, hit and (rockets, bombs) explode with the amped blast of the table.
## Run: tools/test.sh tests/test_w142_air_fire.gd
const Lib := preload("res://tests/w142_fire_lib.gd")


func default_parts() -> String:
	return "weapons"


func _hold(action: StringName, secs: float, cond: Callable) -> bool:
	if not fg.press(2, action):
		return false
	var ok := await _until(cond, secs)
	fg.up(2)
	await _f(2)
	return ok


func _pick(prefix: String, chip := &"ammo_type") -> bool:
	for i in 8:
		if fg.button_label(&"aim").begins_with(prefix):
			return true
		await _tap(chip)
	return fg.button_label(&"aim").begins_with(prefix)


## A parked tank (a wide, tall target: rockets leave the pylons a metre either side of the nose line) `dist` m ahead of aircraft `v` on the ground; the crosshair is held on it.
func _target(v: Vehicle, dist: float) -> Vehicle:
	var at := _ground_at(v.global_position + v.forward() * dist)
	var t := _spawn(&"tank", at, v.heading + PI * 0.5)
	if t != null:
		t.global_position.y = at.y
		t.max_hp = 30000.0
		t.hp = t.max_hp
		v.set_meta(&"aim_at", t.global_position + Vector3(0.0, 1.2, 0.0))
	return t


## The bot pilot holds `v` 25 m up and 100 m short of `t`, nose on it (a runway has lamps and fences at the height of a parked aircraft's guns), while a finger holds `action`
## until `cond` or `secs`: the shot comes from the air, as in the wave 126 checks.
func _hold_aloft(v: Vehicle, t: Vehicle, action: StringName, secs: float, cond: Callable) -> bool:
	var tp := t.global_position
	var fwd := Vector3(tp.x - v.global_position.x, 0.0, tp.z - v.global_position.z).normalized()
	var from := tp - fwd * 100.0 + Vector3(0.0, 25.0, 0.0)
	v.set_meta(&"aim_at", tp + Vector3(0.0, 1.2, 0.0))
	_place(v, from, tp, 30.0)
	await _f(2)
	if not fg.press(2, action):
		return false
	var t0 := Time.get_ticks_msec()
	while not cond.call() and float(Time.get_ticks_msec() - t0) < secs * 1000.0:
		_place(v, from, tp, 30.0)
		await host.get_tree().physics_frame
	fg.up(2)
	await _f(2)
	return cond.call()


func _out(v: Vehicle, t: Vehicle) -> void:
	v.remove_meta(&"aim_at")
	await _tap(&"interact")
	await _until(func() -> bool: return p.vehicle == null, 2.0)
	for o: Vehicle in [t, v]:
		if is_instance_valid(o):
			o.remove_meta(&"air_target")
			vm._release(o)
	vm._count_fixed()
	await _f(6)


func _weapons() -> void:
	host.get_tree().root.size = Vector2i(844, 390)
	await _f(4)
	var rw := Airport.to_world(Vector3(Airport.RUNWAY_X, 0.0, -1000.0))
	var hd := Airport.heading_world(0.0)
	# --- helicopter
	var he := _spawn(&"heli", rw, hd)
	TestLib.check(he != null and await _enter(he), "a finger on ENTER boards the helicopter")
	if p.vehicle == he:
		await _f(6)
		var tg := _target(he, 60.0)
		var hp0 := tg.hp
		var s0: int = he.weapons.shots
		await _hold_aloft(he, tg, &"fire", 3.0, func() -> bool: return he.weapons.hits >= 4)
		TestLib.check(he.weapons.shots > s0 and he.weapons.hits >= 4 and tg.hp < hp0, "heli FIRE by finger: the minigun fires and hits (%d shots, %d hits, hp %.0f -> %.0f)" % [he.weapons.shots - s0, he.weapons.hits, hp0, tg.hp])
		TestLib.check(await _pick("ROCKET"), "the heli arm button reads ROCKET (%s)" % fg.button_label(&"aim"))
		hp0 = tg.hp
		var b0 := BlastTable.blasts
		var r0 := int(BlastTable.by_id.get(&"ord_air_rocket", 0))
		await _hold_aloft(he, tg, &"aim", 3.0, func() -> bool: return he.weapons.alt_shots >= 2)
		await _until(func() -> bool: return tg.hp < hp0 - 40.0 and int(BlastTable.by_id.get(&"ord_air_rocket", 0)) > r0, 6.0)
		TestLib.check(tg.hp < hp0 - 40.0 and BlastTable.blasts > b0, "heli ROCKET by finger: the pod fires, hits and explodes (hp %.0f -> %.0f, %s, blast %.1f m from the car)" % [hp0, tg.hp, Lib.line(b0), AirRockets.instance.last_blast.distance_to(tg.global_position)])
		TestLib.check(Lib.amped(), "the heli rocket blast is amped (%s)" % Lib.line(b0))
		var f0 := AirArms.flares_fired
		TestLib.check(fg.button_label(&"flare").begins_with("FLARE"), "the heli shows FLARE (%s)" % fg.button_label(&"flare"))
		await _tap(&"flare")
		TestLib.check(AirArms.flares_fired > f0, "heli FLARE by finger: flares go out (%d)" % (AirArms.flares_fired - f0))
		await _out(he, tg)
	# --- the p_cub light plane: guns, rockets, bombs by touch
	var cub := _spawn(&"p_cub", rw + Airport.FRAME.basis * Vector3(40.0, 0.0, 0.0), hd)
	TestLib.check(cub != null and await _enter(cub), "a finger on ENTER boards the p_cub")
	if p.vehicle != cub:
		return
	await _f(6)
	var ca := _arms(cub)
	TestLib.check(ca != null and fg.button_label(&"fire") == "FIRE", "[old fails] the p_cub has a FIRE button (%s)" % fg.button_label(&"fire"))
	TestLib.check(fg.button(&"aim") != Vector2.INF, "[old fails] the p_cub has an arm button (%s)" % fg.button_label(&"aim"))
	var tg2 := _target(cub, 60.0)
	var hp2 := tg2.hp
	var s2: int = cub.weapons.shots
	await _hold_aloft(cub, tg2, &"fire", 3.0, func() -> bool: return cub.weapons.hits >= 4)
	TestLib.check(cub.weapons.shots > s2 and cub.weapons.hits >= 4 and tg2.hp < hp2, "[old fails] p_cub FIRE by finger: the wing guns fire and hit (%d shots, %d hits, hp %.0f -> %.0f)" % [cub.weapons.shots - s2, cub.weapons.hits, hp2, tg2.hp])
	TestLib.check(await _pick("ROCKET"), "[old fails] ARMS reaches the p_cub's ROCKET (%s)" % fg.button_label(&"aim"))
	hp2 = tg2.hp
	var b2 := BlastTable.blasts
	await _hold_aloft(cub, tg2, &"aim", 3.0, func() -> bool: return cub.weapons.alt_shots >= 1)
	await _until(func() -> bool: return tg2.hp < hp2 - 40.0, 6.0)
	TestLib.check(tg2.hp < hp2 - 40.0 and BlastTable.blasts > b2 and Lib.amped(), "[old fails] p_cub ROCKET by finger: fires, hits, explodes amped (hp %.0f -> %.0f, %s, blast %.1f m from the car)" % [hp2, tg2.hp, Lib.line(b2), AirRockets.instance.last_blast.distance_to(tg2.global_position)])
	TestLib.check(await _pick("BOMB"), "[old fails] ARMS reaches the p_cub's BOMB (%s)" % fg.button_label(&"aim"))
	var drop_at := _ground_at(cub.global_position + cub.forward() * 250.0)
	var tg3 := _spawn(&"sedan", drop_at, 0.0)
	if tg3 != null:
		tg3.global_position.y = drop_at.y
		tg3.max_hp = 30000.0
		tg3.hp = 30000.0
	cub.remove_meta(&"aim_at")
	var hp3 := tg3.hp if tg3 != null else 0.0
	var bb := BlastTable.blasts
	var released := await _release_over(cub, ca, &"bomb", drop_at, 90.0, 40.0)
	await _until(func() -> bool: return tg3 == null or tg3.hp < hp3 - 40.0, 8.0)
	TestLib.check(released and tg3 != null and tg3.hp < hp3 - 40.0 and BlastTable.blasts > bb and Lib.amped(), "[old fails] p_cub BOMB by finger: falls, hits, explodes amped (hp %.0f -> %.0f, %s)" % [hp3, tg3.hp if tg3 != null else 0.0, Lib.line(bb)])
	await _out(cub, tg2)
	if is_instance_valid(tg3):
		tg3.remove_meta(&"air_target")
		vm._release(tg3)
		vm._count_fixed()
	# --- QBOMB on the quantum helicopter
	var hq := _spawn(&"h_quantum", rw + Airport.FRAME.basis * Vector3(-40.0, 0.0, 0.0), hd)
	TestLib.check(hq != null and await _enter(hq), "a finger on ENTER boards the quantum helicopter")
	if p.vehicle != hq:
		return
	await _f(6)
	var qa := _arms(hq)
	TestLib.check(await _pick("QBOMB"), "ARMS reaches QBOMB (%s)" % fg.button_label(&"aim"))
	var q_at := _ground_at(hq.global_position + hq.forward() * 250.0)
	var tg4 := _spawn(&"sedan", q_at, 0.0)
	if tg4 != null:
		tg4.global_position.y = q_at.y
		tg4.max_hp = 30000.0
		tg4.hp = 30000.0
	var hp4 := tg4.hp if tg4 != null else 0.0
	var n0 := int(qa.ammo.get(&"qbomb", 0))
	var qb := BlastTable.blasts
	var q0 := int(BlastTable.by_id.get(&"ord_air_qbomb", 0))
	var rel := await _release_over(hq, qa, &"qbomb", q_at, 90.0, 40.0)
	await _until(func() -> bool: return int(BlastTable.by_id.get(&"ord_air_qbomb", 0)) > q0, 8.0)
	TestLib.check(rel and int(qa.ammo.get(&"qbomb", 0)) < n0, "QBOMB by finger: a quantum bomb leaves the belly (%d -> %d)" % [n0, int(qa.ammo.get(&"qbomb", 0))])
	TestLib.check(int(BlastTable.by_id.get(&"ord_air_qbomb", 0)) > q0 and Lib.entry_amped(&"ord_air_qbomb"), "QBOMB goes off through the table with the amped radius (%.1f m x %.1f, %s)" % [float(BlastTable.entry(&"ord_air_qbomb").get("radius", 0.0)), BlastTable.radius_amp(BlastTable.entry(&"ord_air_qbomb")), Lib.line(qb)])
	TestLib.check(tg4 != null and tg4.hp < hp4 - 100.0, "QBOMB hits the car under it (hp %.0f -> %.0f)" % [hp4, tg4.hp if tg4 != null else 0.0])
	await _out(hq, tg4)
