extends RefCounted
## w149-freedom: buildings inside. The six new kinds, the dressing of every kind within the interior budgets, the skinned people who use the room, and the things to do there,
## done by the USE button with a REAL finger (tests/interior_bot.gd). Fails with W149R_OLD=1 (the wave 148 rooms).

const TIMEOUT_SECONDS := 140.0
const Bot := preload("res://tests/interior_bot.gd")
const NEW: Array[StringName] = [&"office", &"bank", &"police", &"arcade", &"garage", &"penthouse"]

var host: Node
var bot: Bot


func run(h: Node) -> void:
	host = h
	_data()
	bot = Bot.new()
	if not await bot.setup(host):
		TestLib.check(false, "the composed game and the touch layer are up")
		return
	_doors()
	await _bar()
	await _club()
	await _bank()
	await _lift_and_car()
	await bot.teardown()


func _data() -> void:
	var was := InteriorDress.off
	var thin: Array[String] = []
	var worst := [0, 0, 0]
	var types: Array[StringName] = []
	types.append_array(InteriorKinds.TYPES)
	types.append_array(InteriorCountry.TYPES)
	for t in types:
		var plan := InteriorGen.plan_for(t, 7)
		for q in 3:
			InteriorDress.off = was
			var dressed := InteriorMesher.build(plan, q)
			worst[q] = maxi(worst[q], int(dressed["tris"]))
			if q == 1:
				InteriorDress.off = true
				var bare := InteriorMesher.build(plan, q)
				if int(dressed["tris"]) - int(bare["tris"]) < 600:
					thin.append("%s +%d" % [t, int(dressed["tris"]) - int(bare["tris"])])
	InteriorDress.off = was
	TestLib.check(thin.is_empty(), "every kind carries the new ceiling, wall, floor, table and signature detail (MED, over 600 triangles more): thin %s" % str(thin))
	TestLib.check(worst[0] <= 40000 and worst[1] <= 60000 and worst[2] <= 120000, "the interior budgets hold on every kind: LOW %d / 40k, MED %d / 60k, HIGH %d / 120k" % [worst[0], worst[1], worst[2]])
	var ok := true
	for t in NEW:
		ok = ok and InteriorKinds.TYPES.has(t) and InteriorData.TYPES.has(t) and InteriorData.title(t) != "INTERIOR" and InteriorData.PLAN.has(t)
	TestLib.check(ok, "office, bank, station, arcade, garage and penthouse are interior kinds")


func _doors() -> void:
	var seen := {}
	for d in bot.ig.doors():
		seen[d["type"]] = int(seen.get(d["type"], 0)) + 1
	var missing: Array = []
	for t in NEW:
		if int(seen.get(t, 0)) < 5:
			missing.append(t)
	TestLib.check(missing.is_empty(), "the city has doors into every new place (at least 5 of each): %s" % str(NEW.map(func(t: StringName) -> int: return int(seen.get(t, 0)))))
	# w149 checker: the new rooms are behind USE doors only; the buildings that are walked into in place keep their trade (shops with a vendor had become plain houses, 3 street shops were gone)
	var lost := 0
	var walk := 0
	for d in Game.world.doors:
		if d.get("walk_in", false):
			walk += 1
			lost += int(not d.has("base") or d["type"] != d["base"])
	var plain := 0
	for tw: Dictionary in TowerFloors.instance.towers:
		var bt: StringName = Game.world.doors.filter(func(d: Dictionary) -> bool: return int(d["id"]) == (tw["lot"] as CityLayout.Lot).index).map(func(d: Dictionary) -> StringName: return d.get("base", &""))[0]
		plain += int(TowerFloors.SHOP_TYPES.has(bt) and InteriorData.has_vendor(bt) and not tw.has("vendor"))
	TestLib.check(walk > 100 and lost == 0 and plain == 0 and ShopFronts.instance.shops.size() >= 57, "every walk-in building keeps its trade and its vendor (%d walk-in doors, %d changed, %d shops without a vendor, %d street shops)" % [walk, lost, plain, ShopFronts.instance.shops.size()])


func _enter(t: StringName) -> bool:
	if InteriorGameplay.active:
		bot.ig.leave(true)
		await bot.frames(4)
	bot.ig.test_enter(t)
	await bot.frames(20)
	bot.p.invuln = 600.0
	return InteriorGameplay.active


func _spot(deed: StringName) -> Dictionary:
	var best := {}
	for s: Dictionary in bot.ig.deeds.spots:
		if s["deed"] == deed and not s["used"]:
			if best.is_empty() or bot.flat(bot.p.global_position, s["pos"]) < bot.flat(bot.p.global_position, best["pos"]):
				best = s
	return best


## Walk to a spot by the move stick and read what USE offers there; a spot that the walk cannot quite reach is stood on.
func _go(deed: StringName, verb: String) -> bool:
	var s := _spot(deed)
	if s.is_empty():
		TestLib.check(false, "the room has a place to %s" % deed)
		return false
	if not await bot.walk_to(s["pos"], 0.7, 20.0):
		bot.p.teleport_to(s["pos"])
		await bot.frames(6)
	var label := await bot.use_label()
	TestLib.check(label == verb, "at the %s the USE button says %s ('%s', prompt '%s')" % [deed, verb, label, InteriorGameplay.prompt])
	return label == verb


func _finish() -> float:
	var m := (bot.ig.interior as Interior).actor_material()
	var f: Variant = m.get_shader_parameter(&"finish")
	return float(f) if f != null else 0.0


func _bar() -> void:
	if not await _enter(&"bar"):
		TestLib.check(false, "enter the bar")
		return
	var d := bot.ig.deeds
	var people := d.people
	TestLib.check(people != null and people.patrons.size() >= 5, "people use the bar (%d patrons)" % (people.patrons.size() if people != null else 0))
	if people == null:
		return
	var seated := 0
	for pt in people.patrons:
		if float(people.patron_pose(pt)["flags"]) > 3.5:
			seated += 1
	TestLib.check(seated >= 3, "they sit on its stools and couches (%d seated)" % seated)
	TestLib.check(people.drawn >= people.patrons.size() + 2 and people.multimesh.mesh.get_surface_count() == 1, "the shopkeeper, the civilians and the patrons are ONE draw of skinned people (%d drawn)" % people.drawn)
	var boxes := 0
	for c in bot.ig.actors.civilians:
		if c.active and (c.get("_body") as MeshInstance3D).visible:
			boxes += 1
	TestLib.check(boxes == 0, "no box person is drawn any more (%d)" % boxes)
	if await _go(&"sit", "SIT"):
		await bot.use()
		await bot.frames(20)
		TestLib.check(d.busy_with == &"sit" and bot.p.control_hold and not bot.p.body.room_pose.is_empty(), "USE sits the hero down")
		TestLib.check((await bot.use_label()) == "STAND", "seated, USE says STAND")
		var same := 0
		var hero_at: Vector3 = bot.p.body.room_pose.get("at", Vector3.ZERO)
		for pt in people.patrons:
			if not pt.has("away") and bot.flat(pt["pos"], hero_at) < 0.5:
				same += 1
		TestLib.check(same == 0, "nobody sits in the hero's lap (%d)" % same)
		var cam := bot.p.camera_rig.camera
		var seen := not cam.is_position_behind(hero_at + Vector3(0, 0.9, 0)) and Rect2(Vector2.ZERO, host.get_viewport().get_visible_rect().size).has_point(cam.unproject_position(hero_at + Vector3(0, 0.9, 0)))
		TestLib.check(seen, "the camera has the seated hero in the picture")
		await bot.use()
		await bot.frames(10)
		TestLib.check(d.busy_with == &"" and not bot.p.control_hold and bot.p.body.room_pose.is_empty(), "USE stands him up again")
	var cr := bot.prog.credits
	var heat := Game.heat
	if await _go(&"rob", "ROB"):
		await bot.use()
		await bot.frames(20)
		TestLib.check(bot.prog.credits >= cr + InteriorDeeds.ROB_CREDITS[0], "robbing the till pays (%d -> %d CR)" % [cr, bot.prog.credits])
		TestLib.check(Game.heat >= heat + 1.0, "and raises the heat (%.1f -> %.1f)" % [heat, Game.heat])
		TestLib.check(bot.ig.actors.vendor != null and bot.ig.actors.vendor.hands_up, "the shopkeeper puts his hands up")
		TestLib.check(people.scared_count() == people.patrons.size(), "every patron ducks or films (%d)" % people.scared_count())
		# the lens: somebody standing where the camera is is not drawn (a head would fill the screen)
		var eye := bot.p.camera_rig.camera.global_position
		people.patrons[0]["pos"] = Vector3(eye.x, bot.p.global_position.y, eye.z)
		people.patrons[0].erase("away")
		people.tick(0.0)
		var first := people.drawn - people.patrons.filter(func(pt: Dictionary) -> bool: return not pt.has("away")).size()
		var buf: PackedFloat32Array = people.get("_buf")
		var stride := buf.size() / InteriorPeople.CAP
		TestLib.check(is_zero_approx(buf[first * stride]) and is_zero_approx(buf[first * stride + 5]), "nobody is drawn against the lens")
		var before := bot.ig.actors.followers.size()
		var waited := 0.0
		while waited < 14.0 and bot.ig.actors.followers.size() == before:
			await bot.frames(20)
			waited += 20.0 / 60.0
		TestLib.check(bot.ig.actors.followers.size() > before, "the Authority comes in at the door (%d)" % bot.ig.actors.followers.size())
		for i in 12:
			await bot.frames(20)
		TestLib.check(Game.heat >= heat + 0.9, "the room he robbed is no hiding place while the alarm rings (heat %.1f after %d s more)" % [Game.heat, 4])


func _club() -> void:
	Game.heat = 0.0
	if not await _enter(&"club"):
		TestLib.check(false, "enter the club")
		return
	var people := bot.ig.deeds.people
	var dancing := 0
	for pt in people.patrons:
		if pt["mode"] == &"dance":
			dancing += 1
	TestLib.check(dancing >= 3, "the club floor has dancers (%d)" % dancing)
	var s := _spot(&"dance")
	bot.p.teleport_to(s.get("pos", bot.p.global_position))
	await bot.frames(8)
	TestLib.check((await bot.use_label()) == "DANCE", "on the floor USE says DANCE ('%s')" % InteriorGameplay.prompt)
	await bot.use()
	await bot.frames(20)
	var y0 := bot.p.body.global_transform
	await bot.frames(17)
	TestLib.check(bot.ig.deeds.busy_with == &"dance" and not y0.is_equal_approx(bot.p.body.global_transform), "USE makes the hero dance")
	await bot.use()
	TestLib.check(bot.ig.deeds.busy_with == &"", "USE stops him")


func _bank() -> void:
	Game.heat = 0.0
	if not await _enter(&"bank"):
		TestLib.check(false, "enter the bank")
		return
	TestLib.check(InteriorGameplay.status_line.contains("CRACK THE VAULT"), "the plate names what the bank offers ('%s') [NOTHING TO DO HERE before]" % InteriorGameplay.status_line)
	TestLib.check(_finish() == 1.0, "the bank's walls are marble, not the concrete every room had (%.0f)" % _finish())
	TestLib.check(bot.ig.actors.guards.all(func(g: Drone) -> bool: return g.friendly), "the bank's guards leave a clean visitor alone")
	var cr := bot.prog.credits
	if await _go(&"vault", "CRACK"):
		var spot := _spot(&"vault")
		await bot.use()
		await bot.frames(20)
		TestLib.check(bot.prog.credits == cr and Game.heat >= 2.0 and InteriorGameplay.prompt.begins_with("CRACKING"), "the vault takes time while the alarm rings (+%d CR, heat %.1f, '%s') [instant before]" % [bot.prog.credits - cr, Game.heat, InteriorGameplay.prompt])
		var at := bot.p.global_position
		bot.p.teleport_to(bot.ig.interior.get("door_pos"))
		await bot.frames(10)
		TestLib.check(bot.ig.deeds.crack.is_empty() and bot.prog.credits == cr and not spot["used"], "walking off breaks it off, unpaid, and it can be started again")
		bot.p.teleport_to(at)
		await bot.frames(8)
		await bot.use()
		for i in 40:
			if spot["used"]:
				break
			bot.p.teleport_to(at)
			await bot.frames(15)
		TestLib.check(spot["used"] and bot.prog.credits >= cr + InteriorDeeds.VAULT_CREDITS[0], "held to the end, the vault pays big (+%d CR)" % [bot.prog.credits - cr])
		TestLib.check(bot.ig.actors.guards.all(func(g: Drone) -> bool: return not g.friendly), "the guards draw on a robber")


func _lift_and_car() -> void:
	Game.heat = 0.0
	if not await _enter(&"lobby"):
		TestLib.check(false, "enter the lobby")
		return
	if await _go(&"lift_up", "LIFT"):
		await bot.use()
		await bot.frames(20)
		TestLib.check(InteriorGameplay.active and bot.ig.interior.get("type") == &"penthouse", "the lift takes him up to the penthouse (%s)" % str(bot.ig.interior.get("type") if bot.ig.interior != null else "street"))
		if await _go(&"lift_down", "LIFT"):
			await bot.use()
			await bot.frames(20)
			TestLib.check(InteriorGameplay.active and bot.ig.interior.get("type") == &"lobby", "and down again")
	if await _enter(&"garage"):
		if await _go(&"car", "TAKE"):
			await bot.use()
			await bot.frames(10)
			var n: int = Game.vehicles.list.filter(func(v: Vehicle) -> bool: return v.kind == &"muscle" and v.has_meta(&"called")).size()
			bot.ig.leave(true)
			await bot.frames(20)
			var n2: int = Game.vehicles.list.filter(func(v: Vehicle) -> bool: return v.kind == &"muscle" and v.has_meta(&"called")).size()
			TestLib.check(n2 == n + 1, "the car taken in the garage waits at the kerb outside (%d -> %d)" % [n, n2])
