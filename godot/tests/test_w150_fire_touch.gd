extends RefCounted
## WAVE 150 FIRE, checker pass. The real main scene at the phone's 844x390, real fingers. Fails with W150F_OLD=1 (nothing is recorded, no lamps break, nothing burns on).
##   repair   OPTIONS > GAME > REPAIR CITY by finger: one tap only asks, the second repairs; the same in the DEMO menu's TOOLS page
##   newgame  NEW GAME starts with an undamaged city
##   car      a hit at the front left corner breaks that lamp and no other, loosens that bumper; a hit in the flank springs that door; the burning car stays as a husk
##   walkers  people on the sidewalk go round a husk that lies there
##   street   a blast throws down the trees and lamp posts beside it; they stay down when he walks off, and after the record is read back; REPAIR CITY stands them up
##   blast    an explosion throws burning pieces that go on burning where they land; the fire has flames, smoke and a light
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const Dodge := preload("res://scripts/ambient/crowd_dodge.gd")

var L: Lib
var hud: Hud


func _tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = L.host.get_tree().root.get_final_transform() * pos
		e.pressed = down
		Input.parse_input_event(e)
		await L.f(2)


func _rect(id: StringName) -> Rect2:
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			return b["rect"]
	return Rect2()


func _press(id: StringName) -> bool:
	for i in 20:
		if _rect(id).size.x > 0.0:
			break
		await L.f(2)
	var r := _rect(id)
	if r.size.x <= 0.0:
		print("  no button ", id, " among ", hud.buttons.map(func(b: Dictionary) -> Variant: return b["id"]))
		return false
	await _tap(r.get_center())
	await L.f(4)
	return true


func _damage() -> void:
	DamageLedger.add(DamageLedger.C_CRATER, 9, Transform3D(Basis.from_scale(Vector3(4.0, 4.0, 1.0)).rotated(Vector3.RIGHT, -PI * 0.5), Game.SPAWN + Vector3(6.0, 0.05, 6.0)), Color(1, 1, 1, 0), 0.3)
	Breakables.current.break_prop(3)


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	hud = h.get_tree().get_first_node_in_group(&"hud") as Hud
	DamageLedger.forget()
	await _blast()
	await _street()
	await _car()
	await _walkers()
	await _repair_options()
	await _repair_demo()
	await _new_game()
	await L.finish()


func _blast() -> void:
	var at := Game.SPAWN + Vector3(0.0, 0.3, -12.0)
	await L.tp(Game.SPAWN, 0.0)
	var n0 := int(Breakables.current.get(&"hot_flung")) if Breakables.current.get(&"hot_flung") != null else 0
	BlastTable.apply(&"la_rocket", at, L.p)
	await L.f(3)
	var hot := (int(Breakables.current.get(&"hot_flung")) if Breakables.current.get(&"hot_flung") != null else 0) - n0
	TestLib.check(hot >= 2, "a rocket's blast throws burning pieces (%d)" % hot)
	var landed := 0
	for i in 60:
		await L.f(3)
		landed = maxi(landed, FireFx.shared().live() if FireFx.shared() != null else 0)
	TestLib.check(landed >= 2, "they go on burning where they come to rest (%d small fires)" % landed)


func _street() -> void:
	var pc = Game.world.prop_colliders()
	var lamp := Vector3.INF
	for xf: Transform3D in pc.instances_of("Lamps"):
		if lamp == Vector3.INF or Lib.flat(xf.origin, Game.SPAWN) < Lib.flat(lamp, Game.SPAWN):
			lamp = xf.origin
	var sd := StreetDetail.instance
	var tree := Vector3.INF
	for k: int in sd.cells:
		var arr: PackedFloat32Array = sd.cells[k]
		for o in range(0, arr.size(), 8):
			var at := Vector3(arr[o + 1], arr[o + 2], arr[o + 3])
			if int(arr[o]) == StreetDetail.TREE and (tree == Vector3.INF or Lib.flat(at, Game.SPAWN) < Lib.flat(tree, Game.SPAWN)):
				tree = at
	TestLib.check(lamp != Vector3.INF and tree != Vector3.INF, "a lamp post and a street tree near the start")
	for at: Vector3 in [lamp, tree]:
		await L.tp(at + Vector3(4.0, 0.3, 9.0), 0.0)
		BlastTable.apply(&"la_rocket", at + Vector3(0.9, 0.4, 0.5), L.p)
		await L.f(4)
	var has := func() -> Array:
		var d: Dictionary = DamageLedger.down
		return [d.has(Vector3i(roundi(lamp.x * 20.0), roundi(lamp.z * 20.0), 1)), d.has(Vector3i(roundi(tree.x * 20.0), roundi(tree.z * 20.0), 0))]
	TestLib.check(has.call() == [true, true], "the blast throws down the lamp post and the tree (%s)" % str(has.call()))
	pc.refill(lamp + Vector3(400.0, 0.0, 0.0))          # he is far away: the old rule stood them up again
	pc.refill(lamp)
	var id := -1
	for i: int in pc.down:
		if (pc._xf[i] as Transform3D).origin.distance_to(lamp) < 0.05:
			id = i
	TestLib.check(id >= 0, "the post is still down when he comes back")
	DamageLedger.disk = true
	DamageLedger.save_now()
	DamageLedger.forget()
	if pc.has_method(&"apply_ledger"):
		pc.apply_ledger()
		sd.apply_ledger()
	TestLib.check(not pc.down.has(id), "without the record it stands")
	DamageLedger.load_now()
	if pc.has_method(&"apply_ledger"):
		pc.apply_ledger()
		sd.apply_ledger()
	TestLib.check(pc.down.has(id) and (sd.get(&"lying") as Dictionary if sd.get(&"lying") != null else {}).size() >= 1, "saved and loaded: post and tree lie there again")
	DamageKeeper.repair_city()
	if DamageKeeper.current != null:
		DamageKeeper.current.refresh(lamp)
	TestLib.check(pc.down.is_empty() and (sd.get(&"lying") as Dictionary if sd.get(&"lying") != null else {}).is_empty(), "REPAIR CITY stands them up")
	DamageLedger.disk = false


func _car() -> void:
	var vm := Game.vehicles as VehicleManager
	var v := vm.spawn_parked(&"sedan", Game.SPAWN + Vector3(0.0, 0.2, 9.0), 0.0)
	if v == null:
		for o: Vehicle in vm.list:                    # the car cap is full: one of the street's cars (not its bus or bike)
			if o.visual != null and o.visual.v2 != null:
				v = o
		v.activate(Game.SPAWN + Vector3(0.0, 0.2, 9.0), 0.0)
	await L.f(10)
	var c2: CarV2 = v.visual.v2 if v.visual != null else null
	TestLib.check(c2 != null, "the parked sedan is a detailed car")
	if c2 == null:
		return
	c2.repair()
	var nose := 0.0
	for w in c2.wheel_centres:
		nose = maxf(nose, absf(w.z))
	c2.add_dent(Vector3(-0.75, 0.6, -nose - 0.6), Vector3(0.0, 0.0, 1.0), 0.3)
	var lamps: Variant = c2.get(&"lamps_out")
	TestLib.check(lamps is Vector4 and (lamps as Vector4) == Vector4(1, 0, 0, 0), "a hit at the front left corner breaks that lamp only (%s)" % str(lamps))
	TestLib.check(int(c2.get(&"hanging") if c2.get(&"hanging") != null else 0) == 1 << 1, "and the front bumper hangs")
	c2.add_dent(Vector3(0.9, 0.7, 0.0), Vector3(-1.0, 0.0, 0.0), 0.3)
	TestLib.check((int(c2.get(&"hanging") if c2.get(&"hanging") != null else 0) & (1 << 6)) != 0 and float(c2.paint_mat.get_shader_parameter(&"hang_mask") if c2.paint_mat.get_shader_parameter(&"hang_mask") != null else 0.0) > 1.0, "a hit in the right flank springs the right door, and the paint shader is told")
	var w0 := DamageLedger.wrecks.size()
	v.explode()
	await L.f(6)
	TestLib.check(DamageLedger.wrecks.size() == w0 + 1, "the burnt-out car is on record as a wreck that stays")


func _walkers() -> void:
	# a wreck on a sidewalk line: 11.3 m from a road's middle
	var road := roundi((Game.SPAWN.z + CityLayout.HALF) / CityLayout.PITCH)
	var cz := -CityLayout.HALF + road * CityLayout.PITCH + 11.6
	var at := Vector3(Game.SPAWN.x + 14.0, 0.0, cz)
	var clear := INF
	Dodge.build(Game.world)
	for k in 60:                                              # a spot with no kiosk near
		at.x = Game.SPAWN.x + 4.0 + 0.5 * k
		if absf(Dodge.want(0, cz - 0.3, cz - 0.3, at.x, 1.0)) < 0.01 and absf(Dodge.want(0, cz - 0.3, cz - 0.3, at.x - 2.0, 1.0)) < 0.01:
			clear = at.x
			break
	TestLib.check(clear < INF, "a free piece of sidewalk")
	DamageLedger.add_wreck(at, PI * 0.5, &"sedan")
	if DamageKeeper.current != null:
		DamageKeeper.current.refresh(at + Vector3(0.0, 2.0, 0.0))
	var w := Dodge.want(0, cz - 0.3, cz - 0.3, at.x, 1.0)
	TestLib.check(absf(w) > 0.5, "a walker on that sidewalk steps %.1f m aside for the husk" % absf(w))


func _open_options() -> bool:
	Game.state = &"paused"
	await L.f(4)
	return await _press(&"options") and await _press(&"opt_tab_4")


func _repair_options() -> void:
	_damage()
	var ok := await _open_options()
	TestLib.check(ok, "OPTIONS > GAME opens by finger from the pause screen")
	var before := DamageLedger.total + DamageLedger.wrecks.size()
	var r := _rect(&"opt_repair")
	TestLib.check(r.size.y >= 40.0 and Rect2(Vector2.ZERO, h_size()).encloses(r), "REPAIR CITY is on the phone's screen, a finger high (%s)" % r)
	for b: Dictionary in hud.buttons:
		if b["id"] != &"opt_repair" and (b["rect"] as Rect2).intersects(r.grow(-1.0)):
			TestLib.check(false, "REPAIR CITY lies under %s" % b["id"])
	await _press(&"opt_repair")
	TestLib.check(before > 0 and DamageLedger.total + DamageLedger.wrecks.size() == before, "one tap repairs nothing (%d on record)" % before)
	await _press(&"opt_repair")
	TestLib.check(before > 0 and DamageLedger.total == 0 and DamageLedger.wrecks.is_empty() and Breakables.current.broken[3] == 0, "the second tap repairs the city")
	await _press(&"options_back")
	Game.state = &"play"
	await L.f(4)


func h_size() -> Vector2:
	return L.host.get_tree().root.get_visible_rect().size


func _repair_demo() -> void:
	_damage()
	var was := DemoMode.active
	DemoMode.active = true
	var dp := L.host.get_tree().get_first_node_in_group(&"demo_panel") as DemoPanel
	dp.open()
	await L.f(3)
	dp.layout()
	var i := DemoPanel.TABS.find("TOOLS")
	await _tap(dp.call(&"_tab_rects")[i].get_center())
	await L.f(3)
	var n0 := DamageLedger.total
	for k in 2:
		var it := {}
		for q: Dictionary in dp.items:
			if String(q.get("label", "")).begins_with("REPAIR CITY"):
				it = q
		if it.is_empty():
			break
		var top := float(dp.call(&"_top"))
		var rr: Rect2 = it["rect"]
		if k == 0:
			dp.scroll = clampf(rr.position.y - 60.0, 0.0, float(dp.call(&"_max_scroll")))
			await L.f(3)
		await _tap(Vector2(rr.get_center().x, rr.get_center().y + top - dp.scroll))
		await L.f(3)
		if k == 0:
			TestLib.check(n0 > 0 and DamageLedger.total == n0, "DEMO > TOOLS: one tap repairs nothing")
	TestLib.check(n0 > 0 and DamageLedger.total == 0, "DEMO > TOOLS: REPAIR CITY tapped twice repairs the city (%d -> %d)" % [n0, DamageLedger.total])
	dp.close()
	DemoMode.active = was
	await L.f(2)


func _new_game() -> void:
	DamageLedger.disk = true
	_damage()
	DamageLedger.save_now()
	var saved := FileAccess.file_exists("user://damage.cfg")
	ProfileFiles.wipe_side()
	Game.new_game.emit()
	await L.f(6)
	TestLib.check(saved and DamageLedger.total == 0 and not FileAccess.file_exists("user://damage.cfg") and Breakables.current.broken[3] == 0, "NEW GAME starts with a whole city (saved before: %s, marks %d)" % [saved, DamageLedger.total])
	DamageLedger.disk = false
