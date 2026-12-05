extends RefCounted
## w137-world (audit docs/sprint/audit_w137/world.md, findings 8 and 14): a walk-in building remembers, and a shop building has its shopkeeper.
## The real main scene at the phone's 844x390, the phone HUD, REAL FINGERS (tests/w137_world_lib.gd): the stick walks, FIRE is held, BUY is tapped; start points by teleport.
##   14  every walk-in building whose door was a shop (bodega, bar, club, clinic, weapons, tech ...) has a shopkeeper on its street floor; in a SHOP AND FLATS and in a
##       tower lobby the stick walks to him, the context button reads BUY and a tap opens the trade window                                [old: no vendor at all]
##   8   a building with armed men on floor 1 and a pack on that floor: up by the stick, FIRE kills one. 60 m away the building closes: the men who were after him
##       stand on the street at its door (they vanished); back inside, the dead man is still dead and the floor gives no second pack   [old: all back, loot again]
## W137W_OLD=1 = the wave 136 buildings (this check fails).   Run: tools/test.sh tests/test_towers_w137_b.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w137_world_lib.gd")

var L: Lib
var tf: TowerFloors


func _levels(tw: Dictionary) -> PackedFloat32Array:
	return TowerFloors.levels_of(tw["lot"], TowerFloors.top_of(tw))


## Walk points from the street door to the landing of floor 1 and out onto the floor (tests/test_buildings_w134.gd `_path`).
func _path1(tw: Dictionary) -> Array[Vector3]:
	var lv := _levels(tw)
	var iv := TowerFloors.inner_v(tw)
	var du := TowerFloors.door_u(tw)
	var y0 := lv[0]
	var y1 := lv[1]
	return [TowerFloors.at(tw, du, iv - 1.0), TowerFloors.at(tw, du, TowerFloors.SHAFT_W + 0.9), TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 0.9),
		TowerFloors.at(tw, 0.8, TowerFloors.LANE + 0.3, y0), TowerFloors.at(tw, TowerFloors.LAND + 0.8, TowerFloors.SHAFT_W - TowerFloors.LANE * 0.5, y0 + 0.3),
		TowerFloors.at(tw, TowerFloors.LAND + TowerFloors.RUN + TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W - TowerFloors.LANE * 0.5, (y0 + y1) * 0.5),
		TowerFloors.at(tw, TowerFloors.LAND + TowerFloors.RUN + TowerFloors.LAND * 0.5, TowerFloors.LANE * 0.5, (y0 + y1) * 0.5),
		TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.LANE * 0.5, y1),
		TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.0, y1), TowerFloors.at(tw, TowerFloors.LAND * 0.5 + 1.2, TowerFloors.SHAFT_W + 1.4, y1)]


func _on_floor(y: float) -> Array:
	return (tf.people()["foes"] as Array).filter(func(d: Drone) -> bool: return absf(d.global_position.y - y) < 1.5)


func _front(tw: Dictionary) -> void:
	var front := TowerFloors.door_pos(tw, 3.0)
	await L.tp(front, Lib.yaw_to(front, TowerFloors.at(tw, TowerFloors.door_u(tw), TowerFloors.inner_v(tw) - 3.0)))


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	print("buildings: ", "NEW (w137-world)" if WorldW137.on else "OLD (W137W_OLD=1)")
	tf = TowerFloors.instance
	if tf.towers.is_empty():
		tf._collect()
	await _vendors()
	await _memory()
	await L.finish()


func _vendors() -> void:
	var ig := InteriorGameplay.instance
	var shops := 0
	var kept := 0
	var bad := 0
	var flat := {}
	var lobby := {}
	for tw in tf.towers:
		var lot: CityLayout.Lot = tw["lot"]
		var d := L.city_door(lot.index)
		if d.is_empty() or not d.get("tower", false) or not TowerFloors.SHOP_TYPES.has(d["type"]) or not InteriorData.has_vendor(d["type"]):
			continue
		shops += 1
		if tw.has("vendor"):
			kept += 1
			var k := TowerFloors.keeper_uv(tw)
			var reach := Lib.flat(TowerFloors.keeper_pos(tw), TowerFloors.buy_pos(tw))
			if k.x < 0.4 or k.x > TowerFloors.inner_u(tw) - 0.4 or k.y < TowerFloors.SHAFT_W + 1.0 or k.y > TowerFloors.inner_v(tw) - 0.4 or reach > TowerFloors.REACH_BUY - 0.2:
				bad += 1
		var near := TowerFloors.door_pos(tw).distance_to(Game.SPAWN)
		if tw["kind"] == &"shopflat" and (flat.is_empty() or near < TowerFloors.door_pos(flat).distance_to(Game.SPAWN)):
			flat = tw
		if tw["kind"] != &"shopflat" and not tw.has("h") and (lobby.is_empty() or near < TowerFloors.door_pos(lobby).distance_to(Game.SPAWN)):
			lobby = tw
	TestLib.check(shops > 100 and kept == shops and bad == 0, "every walk-in building whose door was a shop has a shopkeeper's spot on its street floor: %d of %d (%d misplaced) [old: 0]" % [kept, shops, bad])
	for tw: Dictionary in [flat, lobby]:
		if tw.is_empty():
			TestLib.check(false, "a shop building to walk into was found")
			continue
		var lot: CityLayout.Lot = tw["lot"]
		var what := "%s lot %d (%s)" % [tw["kind"], lot.index, L.city_door(lot.index)["type"]]
		await _front(tw)
		var ok := await L.follow([TowerFloors.at(tw, TowerFloors.door_u(tw), TowerFloors.inner_v(tw) - 1.0), TowerFloors.buy_pos(tw) if tw.has("vendor") or TowerFloors.vendor_on else TowerFloors.at(tw, TowerFloors.door_u(tw) + 2.0, TowerFloors.inner_v(tw) - 3.0)], 8.0)
		await L.secs(0.5)
		var keeper := 0
		for c: InteriorCivilian in tf.people()["actors"]:
			if c.role == &"vendor":
				keeper += 1
		TestLib.check(ok and TowerFloors.inside(L.p.global_position) and keeper == 1, "%s: by the stick to the counter, a shopkeeper stands there (%d) [old: none]" % [what, keeper])
		TestLib.check(L.fg.button_label(&"interact") == "BUY", "%s: the context button reads BUY (it reads '%s')" % [what, L.fg.button_label(&"interact")])
		await L.tap(&"interact")
		await L.f(6)
		TestLib.check(is_instance_valid(ig.vendor_screen) and ig.vendor_screen.is_open and ig.vendor_screen.type == L.city_door(lot.index)["type"], "%s: a tap on BUY opens its trade window [old: nothing]" % what)
		if is_instance_valid(ig.vendor_screen) and ig.vendor_screen.is_open:
			ig.vendor_screen.close()
		await L.f(4)
		Game.state = &"play"


func _memory() -> void:
	var mgr := Game.enemies as EnemyManager
	var pick := {}
	for tw in tf.towers:
		var lot: CityLayout.Lot = tw["lot"]
		if TowerFloors.foe_floor_of(tw) != 1 or TowerFloors._h01(lot.index * 31 + 1, 136) >= TowerFloors.LOOT_CHANCE or tw["kind"] == &"warehouse":
			continue
		if pick.is_empty() or TowerFloors.door_pos(tw).distance_to(Game.SPAWN) < TowerFloors.door_pos(pick).distance_to(Game.SPAWN):
			pick = tw
	TestLib.check(not pick.is_empty(), "a building with armed men and a pack on floor 1 found")
	if pick.is_empty():
		return
	var tw := pick
	var lot: CityLayout.Lot = tw["lot"]
	var lv := _levels(tw)
	print("memory: lot %d %s %s" % [lot.index, tw["b"].cls, tw["kind"]])
	# setup: the street is this building's alone. A city event is put to rest (as test_life_w123 and test_interior_gameplay do): a street event lined its two strikers up
	# 80 m down this street as the hero walked to the door, and they came after him to the door (CI 47546557228: "1 men ... (2 there)" on both attempts, reproduced locally
	# under CPU load, also with the wave 138 code)
	var ce: Node = load("res://scripts/world/city_events.gd").get(&"current")
	if is_instance_valid(ce):
		ce.set_process(false)
		ce.call(&"reset")
	mgr.clear()
	await _front(tw)
	var drops0 := TowerFloors.loot_drops
	var ok := await L.follow(_path1(tw), 9.0)
	await L.secs(0.6)
	var foes := _on_floor(lv[1])
	var n0 := foes.size()
	var drops1 := TowerFloors.loot_drops
	TestLib.check(ok and n0 >= 2 and drops1 > drops0, "up the stairs by the stick to floor 1: %d armed men, the floor's pack dropped (%d)" % [n0, drops1 - drops0])
	# FIRE held by the finger until one falls
	var killed := false
	if n0 > 0:
		var target: Drone = foes[0]
		var t := 0.0
		var firing := false
		while t < 14.0 and not killed:
			for d: Drone in foes:
				if not is_instance_valid(d) or d.dead:
					killed = true                      # one of the men of this floor is DEAD (a man who only walked off the floor is no kill)
			if killed:
				break
			var live := _on_floor(lv[1])
			var here: Vector3 = L.p.global_position
			for d: Drone in live:                      # the nearest of them (the first of the list could stand behind a room wall for the whole fight)
				if not live.has(target) or Lib.flat(d.global_position, here) < Lib.flat(target.global_position, here) - 1.0:
					target = d
			var err := wrapf(Lib.yaw_to(here, target.global_position) - L.p.camera_rig.yaw, -PI, PI)
			if not firing or absf(err) > 0.12:
				await L.face(target.global_position)   # the right thumb, while FIRE stays held
			if not firing:
				firing = L.fg.press(6, &"fire")
			await L.secs(0.25)
			t += 0.25
		if not killed:
			print("  no kill in %.0f s: FIRE on screen %s, hero hp %.0f state %s ammo %s, target hp %.0f at %.1f m (dy %.1f), yaw error %.2f" % [t, firing, L.p.hp, Game.state, str(L.p.get(&"ammo")), target.hp, Lib.flat(target.global_position, L.p.global_position), target.global_position.y - L.p.global_position.y, wrapf(Lib.yaw_to(L.p.global_position, target.global_position) - L.p.camera_rig.yaw, -PI, PI)])
		L.fg.up(6)
	TestLib.check(killed, "FIRE held by the finger kills one of them")
	await L.secs(0.5)
	var after := 0
	for d: Drone in _on_floor(lv[1]):
		if d.aware:
			after += 1
	# setup: nobody but the building's own men is on the street when he walks off. The fight brought outsiders: the backup a wounded man radios for (38-75 m out, it comes
	# at the hero) and the hunters of the wanted level the kill raised (a hound stood 11 m from the door); they go back to the pool and the heat is cleared, so the door
	# count below sees only the men the building hands off
	var own := tf.people()["foes"] as Array
	for e in mgr.list.duplicate():
		if e.active and not e.dead and not own.has(e):
			mgr.release(e)
	Game.heat = 0.0
	# 60 m away along the street: the building closes
	var n: Vector3 = tw["n"]
	var away := TowerFloors.door_pos(tw, 6.0) + Vector3(n.z, 0.0, -n.x) * 60.0
	L.p.global_position = Vector3(away.x, 0.3, away.z)
	await L.secs(0.8)
	var street := 0
	for e in mgr.list:
		if e.active and not e.dead and e.global_position.y < 3.0 and Lib.flat(e.global_position, TowerFloors.door_pos(tw, 2.0)) < 12.0:
			street += 1
	TestLib.check(TowerFloors.open_lot != lot.index and after >= 1 and street == after, "60 m away the building is closed and the %d men who were after him stand at its street door (%d there) [old: vanished]" % [after, street])
	# back in and up again
	mgr.clear()                                        # setup: the street is cleared for the walk back
	await _front(tw)
	ok = await L.follow(_path1(tw), 9.0)
	await L.secs(0.8)
	var n1 := _on_floor(lv[1]).size()
	TestLib.check(ok and tf.floor_of(L.p.global_position.y) == 1 and n1 <= n0 - 1 - after, "back on floor 1 the dead man is still dead and those who left are gone: %d men there, %d before [old: all %d again]" % [n1, n0, n0])
	TestLib.check(TowerFloors.loot_drops == drops1, "and the floor gives no second pack (%d drops, %d before) [old: one more each visit]" % [TowerFloors.loot_drops, drops1])
