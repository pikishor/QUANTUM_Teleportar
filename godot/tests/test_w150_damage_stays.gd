extends RefCounted
## w150-fire: damage stays. Damage the real game (a wall, the street, a window, bullet marks, props, a car), leave, save, load in a fresh scene and find it all still there; then REPAIR CITY.
## Also: the record is bounded and never drops a whole class. Fail-first: W150F_OLD=1. Run: tools/test.sh tests/test_w150_damage_stays.gd

const AT := Vector3(0.0, 0.0, 0.0)


func _main(host: Node) -> Node:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 4)
	Game.state = &"play"
	await TestLib.frames(host, 4)
	return main


func run(host: Node) -> void:
	var was_disk := DamageLedger.disk
	DamageLedger.disk = true
	ProfileFiles.remove([DamageLedger.SAVE] as Array[String])
	DamageLedger.forget()
	var main: Node = await _main(host)
	var b := Breakables.current
	var p: Node3D = Game.player
	p.set_physics_process(false)
	p.global_position = Vector3(0.0, 60.0, 0.0)
	var pole := -1
	var crate := -1
	for i in Breakables.COUNT:
		if Breakables.KINDS[b.kind_of[i]]["name"] == "pole" and pole < 0:
			pole = i
		if Breakables.KINDS[b.kind_of[i]]["name"] == "crate" and crate < 0:
			crate = i
	b.break_prop(pole)
	b.break_prop(crate)
	FX.marks.breach(AT + Vector3(4.0, 2.0, 4.0), Vector3.BACK, 3.0)
	FX.marks.window_broken(AT + Vector3(8.0, 6.0, 4.0), Vector3.BACK)
	FX.marks.crater(AT + Vector3(-4.0, 0.0, 2.0), 4.0)
	FX.marks.scorch(AT + Vector3(0.0, 0.0, -5.0), Vector3.UP, 5.0, Color(1.0, 0.5, 0.2))
	(p.get(&"decals") as ImpactDecals).add(AT + Vector3(1.0, 1.0, 4.0), Vector3.BACK, 0.2, &"metal")
	var mgr := Game.vehicles as VehicleManager
	var car: Vehicle = mgr.spawn_parked(&"sedan", AT + Vector3(10.0, 0.0, -8.0), 0.7)
	TestLib.check(car != null, "a car to wreck")
	if car != null:
		car.explode()
	await TestLib.frames(host, 5)
	TestLib.check(DamageLedger.count_class(DamageLedger.C_BREACH) >= 1 and DamageLedger.count_class(DamageLedger.C_WINDOW) >= 1 and DamageLedger.count_class(DamageLedger.C_CRATER) >= 1, "the wall, the window and the street are on the record")
	TestLib.check(DamageLedger.count_class(DamageLedger.C_SCORCH) >= 1 and DamageLedger.count_class(DamageLedger.C_BULLET) >= 1, "scorch and bullet mark are on the record")
	TestLib.check(DamageLedger.wrecks.size() >= 1, "the wreck is on the record")
	TestLib.check(b.respawn_at[pole] > PlayerUtil.now() + 100000.0, "a broken pole has no respawn time")
	# --- a respawn (death) does not mend the city
	Game.do_respawn()
	await TestLib.frames(host, 5)
	TestLib.check(b.broken[pole] == 1 and b.broken[crate] == 1, "after a respawn the broken props are still broken")
	var keeper := DamageKeeper.current
	TestLib.check(keeper != null, "the keeper is in the main scene")
	# --- leave the game, load again
	keeper.flush()
	TestLib.check(FileAccess.file_exists(DamageLedger.SAVE), "the record is saved")
	main.queue_free()
	await TestLib.frames(host, 4)
	DamageLedger.forget()
	FX.marks.clear()
	TestLib.check(DamageLedger.total == 0, "memory forgotten")
	main = await _main(host)
	keeper = DamageKeeper.current
	keeper.restore()
	await TestLib.frames(host, 4)
	b = Breakables.current
	TestLib.check(b.broken[pole] == 1 and b.broken[crate] == 1 and b.bodies[pole].collision_layer == 0, "loaded: the props are still broken")
	keeper.refresh(AT + Vector3(0.0, 3.0, 12.0))
	TestLib.check(keeper.drawn_marks >= 5, "loaded: the marks are drawn (%d)" % keeper.drawn_marks)
	TestLib.check(keeper.drawn_rubble > 0, "loaded: rubble lies under the breach (%d)" % keeper.drawn_rubble)
	TestLib.check(keeper.husks.size() >= 1, "loaded: the wreck is there (%d)" % keeper.husks.size())
	# --- cheap: any number of wrecks is one draw call, on LOW with the rubble in it
	DamageLedger.add_wreck(AT + Vector3(6.0, 0.0, 5.0), 0.4, &"van")
	var q := Game.quality
	for tier in [2, 0]:
		Game.quality = tier
		keeper.refresh(AT + Vector3(0.0, 3.0, 12.0))
		var drawn := 0
		for h in keeper.husks:
			drawn += int((h as MeshInstance3D).layers != 0)
		TestLib.check(keeper.husks.size() >= 2 and keeper.drawn_rubble > 0 and drawn == 0 and keeper.draws() <= (3 if tier > 0 else 2), "tier %d: %d wrecks, rubble and marks in %d draw calls" % [tier, keeper.husks.size(), keeper.draws()])
	Game.quality = q
	# --- bounded, and a class is never dropped
	for i in 600:
		DamageLedger.add(DamageLedger.C_BULLET, 11, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3(200.0 + float(i % 40), 1.0 + float(i / 40), 200.0)), Color.BLACK, 0.5)
	DamageLedger.add(DamageLedger.C_BREACH, 8, Transform3D(Basis.from_scale(Vector3.ONE * 2.0), Vector3(200.0, 2.0, 201.0)), Color.WHITE, 0.5)
	for i in 300:
		DamageLedger.add(DamageLedger.C_SCORCH, 2, Transform3D(Basis.from_scale(Vector3.ONE * 3.0), Vector3(192.0 + float(i % 20) * 3.0, 0.0, 192.0 + float(i / 20) * 3.0)), Color.WHITE, 0.5)
	var cell: Array = DamageLedger.cells[DamageLedger.cell_of(Vector3(200.0, 1.0, 200.0))]
	var kinds := {}
	for m: Dictionary in cell:
		kinds[m["c"]] = true
	TestLib.check(cell.size() <= DamageLedger.MAX_CELL and kinds.has(DamageLedger.C_BREACH) and kinds.has(DamageLedger.C_SCORCH), "a full cell stays bounded (%d) and keeps every class" % cell.size())
	# --- a helicopter that blew up: no black lid where its rotor turned
	while mgr_list(Game.vehicles).size() >= (Game.vehicles as VehicleManager).cap():
		(Game.vehicles as VehicleManager)._release((Game.vehicles as VehicleManager).list[0])
	var heli: Vehicle = (Game.vehicles as VehicleManager).spawn_parked(&"heli", AT + Vector3(-14.0, 0.0, -14.0), 0.0)
	TestLib.check(heli != null, "a helicopter to wreck")
	if heli != null:
		for d in heli.visual.model.find_children("*Disc*", "MeshInstance3D", true, false):
			(d as MeshInstance3D).visible = true               # as in flight
		heli.char_body(true)
		var lids := 0
		for d: MeshInstance3D in heli.visual.model.find_children("*", "MeshInstance3D", true, false):
			lids += int(d.visible and String(d.name).contains("Disc"))
			for s in (d.mesh.get_surface_count() if d.mesh != null and d.visible else 0):
				var m := d.mesh.surface_get_material(s)
				if m != null and m.resource_name == "Blur" and d.get_active_material(s) == DamageKeeper.husk_material():
					lids += 1
		TestLib.check(lids == 0, "its rotor's blur is gone, not painted black (%d)" % lids)
	# --- repair
	DamageKeeper.repair_city()
	await TestLib.frames(host, 3)
	TestLib.check(DamageLedger.total == 0 and DamageLedger.wrecks.is_empty() and b.broken_count == 0 and keeper.drawn_marks == 0 and keeper.husks.is_empty(), "REPAIR CITY: everything stands again")
	TestLib.check(not FileAccess.file_exists(DamageLedger.SAVE), "...and the saved record is gone")
	main.queue_free()
	ProfileFiles.remove([DamageLedger.SAVE] as Array[String])
	DamageLedger.disk = was_disk
	DamageLedger.forget()


func mgr_list(m: Variant) -> Array:
	return (m as VehicleManager).list
