extends RefCounted
## w141 QUANTUM WEAPONS (docs/design/quantum_amped.md): the weakest hero gun hits hard, enemies have more health, blasts reach wide, fire spreads and is capped.
## Run: tools/test.sh tests/test_quantum_weapons_w141.gd


func run(host: Node) -> void:
	TestLib.check(not WeaponPowerW134.off(), "amp is on (W134W_OLD unset)")
	var weakest := 1.0e9
	for id: StringName in WeaponDefs.DEFS:
		var d: Dictionary = WeaponDefs.DEFS[id]
		if d.has("bid") or int(d.get("pellets", 1)) > 1 or String(d.get("kind", "")) == "melee" or not d.has("damage") or float(d.get("interval", 1.0)) < 0.3:
			continue
		weakest = minf(weakest, float(d["damage"]))
	TestLib.check(weakest >= WeaponPowerW134.ROUND_FLOOR - 0.01, "the weakest single-round hero gun does %.1f per round (>= 50, beyond other shooters' best)" % weakest)
	TestLib.check(PlayerWeapon.DAMAGE >= 14.0 * 3.5, "carbine round is amped: %.1f" % PlayerWeapon.DAMAGE)
	TestLib.check(Difficulty.mult("hp", Difficulty.NORMAL) >= WeaponPowerW134.ENEMY_HP_K - 0.01, "enemy health mult scaled up: %.2f" % Difficulty.mult("hp", Difficulty.NORMAL))
	var e := BlastTable.entry(&"gr_frag")
	TestLib.check(BlastTable.radius_amp(e) == BlastTable.RADIUS_AMP, "a damaging blast is %.1fx wider" % BlastTable.RADIUS_AMP)
	TestLib.check(BlastTable.radius_amp(BlastTable.entry(&"gr_fog")) == 1.0, "a smoke can stays its size")
	var f := BlastTable.fire_of(e, 9.0)
	TestLib.check(not f.is_empty() and float(f["radius"]) > 0.0, "a frag blast leaves a fire field")
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 3)
	var ops := BlastOps.shared(host.get_tree())
	TestLib.check(ops != null, "blast ops present")
	if ops == null:
		return
	var at := Vector3(0, 1.0, 0)
	for i in 12:
		ops.fire_field(at + Vector3(i * 30, 0, 0), 4.0, 8.0, 10.0, null)
	TestLib.check(ops.fire_count() <= BlastOps.MAX_FIRES, "fires are capped at %d (got %d)" % [BlastOps.MAX_FIRES, ops.fire_count()])
	ops.clear_all() if ops.has_method(&"clear_all") else null
	ops.fire_field(at, 4.0, 10.0, 10.0, null)
	var before := ops.fire_spread_n
	for i in 600:
		ops._step_zones(0.1)
		if ops.fire_spread_n > before:
			break
	TestLib.check(ops.fire_spread_n > before, "a burning field spreads to the ground next to it")
