extends "res://tests/test_tank_arms_w127.gd"
## w142-vehicle-fire (ground): every ground vehicle weapon button is pressed by a REAL finger (InputEventScreenTouch through tests/w116_fingers.gd, 844x390) and proved to fire, to
## hit a target and, where it carries a blast, to explode with the amped radius of wave 141 (BlastTable.RADIUS_AMP): tank FIRE / SHELL / COAX / SMOKE, apc FIRE / HMG, sport car FIRE.
## These are proofs of weapons that already existed (no old-code failure expected); the new-code checks that fail on origin/main are in test_w142_air_fire.gd and test_w142_water_shot.gd.
## Run: tools/test.sh tests/test_w142_vehicle_fire.gd
const Lib := preload("res://tests/w142_fire_lib.gd")


func _armour() -> void:
	pass


func _target(kind: StringName, v: Vehicle, dist: float) -> Vehicle:
	var t := _spawn(kind, v.global_position + v.forward() * dist, v.heading + PI * 0.5)
	if t != null:
		t.max_hp = 30000.0
		t.hp = t.max_hp
	return t


func _weapons() -> void:
	host.get_tree().root.size = Vector2i(844, 390)
	await _f(4)
	await _tank()
	await _apc_part()
	await _sport()


func _tank() -> void:
	var tk := _spawn(&"tank", _fp(0.0), hdg)
	TestLib.check(tk != null and await _enter(tk), "a finger on ENTER boards the tank")
	if p.vehicle != tk:
		return
	await _f(6)
	var tg := _target(&"tank", tk, 60.0)
	TestLib.check(tg != null, "a target tank stands 60 m ahead")
	if tg == null:
		return
	await _aim(tk, tg.global_position + Vector3(0.0, 1.2, 0.0))
	# SHELL: a finger cycles the shell of the blast table
	var s0 := BlastOps.shell_index
	await _tap(&"ammo_type")
	TestLib.check(BlastOps.shell_index != s0, "SHELL by finger changes the shell (%d -> %d)" % [s0, BlastOps.shell_index])
	TestLib.check(await _pick_shell(&"ord_tank_he"), "SHELL by finger picks the HE shell")
	# FIRE
	var hp0 := tg.hp
	var b0 := BlastTable.blasts
	TestLib.check(await _fire_main(tk), "FIRE by finger: the tank cannon fires")
	await _f(4)
	TestLib.check(tg.hp < hp0, "FIRE: the shell hits the target tank (hp %.0f -> %.0f)" % [hp0, tg.hp])
	TestLib.check(BlastTable.blasts > b0 and Lib.amped(7.0), "FIRE: the shell explodes with the amped blast (%s)" % Lib.line(b0))
	# COAX
	var a0 := tk.weapons.alt_hits
	var sh0 := tk.weapons.alt_shots
	await _hold(&"aim", 2.0, func() -> bool: return tk.weapons.alt_hits >= a0 + 5)
	TestLib.check(tk.weapons.alt_shots > sh0 and tk.weapons.alt_hits >= a0 + 5, "COAX by finger: the coaxial gun fires and hits (%d shots, %d hits)" % [tk.weapons.alt_shots - sh0, tk.weapons.alt_hits - a0])
	# SMOKE
	var sm0 := TankArms.smokes
	await _tap(&"flare")
	await _f(4)
	TestLib.check(TankArms.smokes > sm0, "SMOKE by finger: the launchers fire (%d)" % (TankArms.smokes - sm0))
	_drop(tg)
	await _leave()
	_drop(tk)


func _apc_part() -> void:
	var apc := _spawn(&"apc", _fp(-90.0), hdg)
	TestLib.check(apc != null and await _enter(apc), "a finger on ENTER boards the armoured carrier")
	if p.vehicle != apc:
		return
	await _f(6)
	var tg := _target(&"truck", apc, 50.0)
	if tg == null:
		TestLib.check(false, "a target truck stands 50 m ahead of the carrier")
		return
	await _aim(apc, tg.global_position + Vector3(0.0, 1.2, 0.0))
	var hp0 := tg.hp
	var h0 := apc.weapons.hits
	var s0: int = apc.weapons.shots
	await _hold(&"fire", 2.0, func() -> bool: return apc.weapons.hits >= h0 + 4)
	TestLib.check(apc.weapons.shots > s0 and apc.weapons.hits >= h0 + 4 and tg.hp < hp0, "apc FIRE by finger: the autocannon fires and hits (%d shots, %d hits, hp %.0f -> %.0f)" % [apc.weapons.shots - s0, apc.weapons.hits - h0, hp0, tg.hp])
	TestLib.check(await _pick_arm("HMG"), "ARMS by finger picks the roof HMG (%s)" % fg.button_label(&"aim"))
	var r0 := int(TankArms.hits_by.get(&"roof", 0))
	var rs0 := int(TankArms.shots_by.get(&"roof", 0))
	hp0 = tg.hp
	await _hold(&"aim", 2.0, func() -> bool: return int(TankArms.hits_by.get(&"roof", 0)) >= r0 + 4)
	TestLib.check(int(TankArms.shots_by.get(&"roof", 0)) > rs0 and int(TankArms.hits_by.get(&"roof", 0)) >= r0 + 4 and tg.hp < hp0, "apc HMG by finger: the roof gun fires and hits (%d hits, hp %.0f -> %.0f)" % [int(TankArms.hits_by.get(&"roof", 0)) - r0, hp0, tg.hp])
	_drop(tg)
	await _leave()
	_drop(apc)


func _sport() -> void:
	var sp := _spawn(&"sport", _fp(-40.0), hdg)
	TestLib.check(sp != null and await _enter(sp), "a finger on ENTER boards the sport car")
	if p.vehicle != sp:
		return
	await _f(6)
	TestLib.check(fg.button_label(&"fire") == "FIRE", "the sport car shows a FIRE button (%s)" % fg.button_label(&"fire"))
	var tg := _target(&"truck", sp, 40.0)
	if tg == null:
		TestLib.check(false, "a target truck stands 40 m ahead of the sport car")
		return
	await _aim(sp, tg.global_position + Vector3(0.0, 1.0, 0.0))
	var hp0 := tg.hp
	var h0 := sp.weapons.hits
	var s0: int = sp.weapons.shots
	await _hold(&"fire", 2.0, func() -> bool: return sp.weapons.hits >= h0 + 4)
	TestLib.check(sp.weapons.shots > s0 and sp.weapons.hits >= h0 + 4 and tg.hp < hp0, "sport FIRE by finger: the rail gun fires and hits (%d shots, %d hits, hp %.0f -> %.0f)" % [sp.weapons.shots - s0, sp.weapons.hits - h0, hp0, tg.hp])
	_drop(tg)
	await _leave()
	_drop(sp)
