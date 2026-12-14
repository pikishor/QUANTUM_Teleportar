extends "res://tests/test_air_w126.gd"
## w141b-vehicle-arms: armed vehicles carry the amped loadouts by REAL touch: a gunship picks MINIGUN and QUANTUM (missile, bomb) with the ARMS chip and fires them from the AIM
## button; a tank picks MINIGUN and QUANTUM the same way. Checks marked [old fails] were verified to FAIL with air_arms.gd and tank_arms.gd reverted to origin/main (no env switch).
## Run: tools/test.sh tests/test_w141b_vehicle_arms.gd


func _cycle_to(prefix: String, chip := &"ammo_type") -> bool:
	for i in 8:
		if fg.button_label(&"aim").begins_with(prefix):
			return true
		await _tap(chip)
	return fg.button_label(&"aim").begins_with(prefix)


func _weapons() -> void:
	TestLib.check(AirArms.loadout(&"gunship").has(&"minigun") and AirArms.loadout(&"gunship").has(&"qmissile"), "[old fails] the gunship loadout has MINIGUN and QUANTUM")
	TestLib.check(TankArms.loadout(&"tank").has(&"mini") and TankArms.loadout(&"tank").has(&"qatgm"), "[old fails] the tank loadout has MINIGUN and QUANTUM")
	var rw := Airport.to_world(Vector3(Airport.RUNWAY_X, 0.0, -1000.0))
	var gs := _spawn(&"gunship", rw, Airport.heading_world(0.0))
	TestLib.check(gs != null and await _enter(gs), "a finger on ENTER boards the gunship")
	if p.vehicle != gs:
		return
	await _f(6)
	TestLib.check(await _cycle_to("MINIGUN"), "[old fails] ARMS picks the MINIGUN (%s)" % fg.button_label(&"aim"))
	var a0 := gs.weapons.arms.ammo.get(&"minigun", 0) as int
	fg.press(2, &"aim")
	await _until(func() -> bool: return int(gs.weapons.arms.ammo.get(&"minigun", 0)) < a0 - 10, 3.0)
	fg.up(2)
	TestLib.check(int(gs.weapons.arms.ammo.get(&"minigun", 0)) < a0 - 10, "[old fails] a finger held on MINIGUN fires a burst (%d -> %d)" % [a0, int(gs.weapons.arms.ammo.get(&"minigun", 0))])
	TestLib.check(await _cycle_to("QUANTUM"), "[old fails] ARMS picks the QUANTUM missile (%s)" % fg.button_label(&"aim"))
	var q0 := int(gs.weapons.arms.ammo.get(&"qmissile", 0))
	var b0 := int(BlastTable.by_id.get(&"ord_air_qmissile", 0))
	await _tap(&"aim")
	await _f(4)
	TestLib.check(int(gs.weapons.arms.ammo.get(&"qmissile", 0)) < q0, "[old fails] a finger on QUANTUM launches a missile (%d -> %d)" % [q0, int(gs.weapons.arms.ammo.get(&"qmissile", 0))])
	await _until(func() -> bool: return int(BlastTable.by_id.get(&"ord_air_qmissile", 0)) > b0, 8.0)
	TestLib.check(int(BlastTable.by_id.get(&"ord_air_qmissile", 0)) > b0, "[old fails] the quantum missile goes off through the amped BlastTable")
	await _tap(&"interact")
	await _until(func() -> bool: return p.vehicle == null, 3.0)
	vm._release(gs)
	vm._count_fixed()
	var tk := _spawn(&"tank", rw + Vector3(0, 0, 30.0), 0.0)
	TestLib.check(tk != null and await _enter(tk), "a finger on ENTER boards the tank")
	if p.vehicle != tk:
		return
	await _f(6)
	TestLib.check(await _cycle_to("MINIGUN", &"arms_next"), "[old fails] ARMS picks the tank MINIGUN (%s)" % fg.button_label(&"aim"))
	var m0 := int(tk.weapons.tarms.ammo.get(&"mini", 0))
	fg.press(2, &"aim")
	await _until(func() -> bool: return int(tk.weapons.tarms.ammo.get(&"mini", 0)) < m0 - 10, 3.0)
	fg.up(2)
	TestLib.check(int(tk.weapons.tarms.ammo.get(&"mini", 0)) < m0 - 10, "[old fails] the tank MINIGUN fires on a held AIM")
	for i in 8:
		if tk.weapons.tarms.current() == &"qatgm":
			break
		await _tap(&"arms_next")
	TestLib.check(tk.weapons.tarms.current() == &"qatgm" and fg.button_label(&"aim").split(" ")[0] in ["QUANTUM", "LOCK", "LOCKED"], "[old fails] ARMS picks the tank QUANTUM missile (%s)" % fg.button_label(&"aim"))
	var tq := int(tk.weapons.tarms.ammo.get(&"qatgm", 0))
	await _tap(&"aim")
	await _f(4)
	TestLib.check(int(tk.weapons.tarms.ammo.get(&"qatgm", 0)) < tq, "[old fails] a finger on QUANTUM fires the tank's quantum missile")
