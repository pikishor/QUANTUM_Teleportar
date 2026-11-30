extends RefCounted
## w134-buildings probe (not a check): which lots are walk-in (TowerFloors towers, ShopFronts shops) and which still have a USE door into a one-room interior.
const TIMEOUT_SECONDS := 140


func run(h: Node) -> void:
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await TestLib.frames(h, 10)
	var tf := TowerFloors.instance
	tf.nearest(Game.SPAWN)
	var tlots := {}
	var bykind := {}
	var bycls := {}
	for tw in tf.towers:
		tlots[(tw["lot"] as CityLayout.Lot).index] = tw["kind"]
		bykind[tw["kind"]] = int(bykind.get(tw["kind"], 0)) + 1
		bycls[tw["b"].cls] = int(bycls.get(tw["b"].cls, 0)) + 1
	var why := {"core": 0, "small": 0, "levels": 0, "shop": 0, "upper": 0, "ok": 0}
	var cb: Node = Game.world.collision_body
	var shops := {}
	for d in Game.world.doors:
		if d.get("walk_in", false) and not d.get("tower", false):
			shops[int(d["id"])] = true
	for b in Game.world.building_data:
		if not TowerFloors.SETBACK.has(b.cls):
			continue
		var lot: CityLayout.Lot = b.lot
		if cb.get_node_or_null("Building%d_1" % lot.index) == null:
			why["core"] += 1
			continue
		if minf(lot.w, lot.d) < TowerFloors.SHAFT_L + TowerFloors.LIFT_BAY.size.x + 1.5:
			why["small"] += 1
			continue
		if shops.has(lot.index):
			why["shop"] += 1
			continue
		var top0: float = (TowerFloors.BM.CLASSES[b.cls][0] as Array)[5] * lot.h
		if not TowerFloors._levels_ok(TowerFloors.levels_of(lot, top0)):
			why["levels"] += 1
			continue
		if tlots.has(lot.index):
			why["ok"] += 1
		else:
			why["upper"] += 1
	print("CENSUS setback filter %s diag %s" % [why, TowerFloors.diag])
	for b in Game.world.building_data:
		if b.cls == &"offset" and not tlots.has(b.lot.index) and cb.get_node_or_null("Building%d_1" % b.lot.index) != null:
			var tw0 := {"lot": b.lot, "b": b, "n": Vector3.BACK, "t": Vector3.RIGHT}
			print("CENSUS offset lot %d %.0fx%.0f upper %s" % [b.lot.index, b.lot.w, b.lot.d, TowerFloors.upper_rects(tw0)])
			break
	for tw in tf.towers:
		if tw.has("h"):
			var l: CityLayout.Lot = tw["lot"]
			print("CENSUS SB lot %d cls %s kind %s h %.1f top %.1f nlev %d foe %d dist %.0f rects %s" % [l.index, tw["b"].cls, tw["kind"], l.h, TowerFloors.top_of(tw), TowerFloors.levels_of(l, TowerFloors.top_of(tw)).size(), TowerFloors.foe_floor_of(tw), TowerFloors.door_pos(tw).distance_to(Game.SPAWN), TowerFloors.upper_rects(tw)])
	for kk in [&"warehouse", &"shopflat", &"office", &"apartment", &"hotel", &"house"]:
		var tw2: Dictionary = tf.nearest(Game.SPAWN, 0.0, kk)
		var l2: CityLayout.Lot = tw2["lot"]
		print("CENSUS K %s lot %d h %.1f nlev %d foe %d dist %.0f" % [kk, l2.index, l2.h, TowerFloors.levels_of(l2).size(), TowerFloors.foe_floor_of(tw2), TowerFloors.door_pos(tw2).distance_to(Game.SPAWN)])
	print("CENSUS walk-in by kind %s by class %s" % [bykind, bycls])
	for c in [&"offset", &"stepped", &"tiered", &"landmark", &"podium"]:
		var best := {}
		var bd := INF
		for tw in tf.towers:
			if tw["b"].cls == c:
				var d := TowerFloors.door_pos(tw).distance_to(Game.SPAWN)
				if d < bd:
					bd = d
					best = tw
		if not best.is_empty():
			var l: CityLayout.Lot = best["lot"]
			print("CENSUS nearest %s: lot %d %s h %.1f top %.1f levels %s door %s dist %.0f foe floor %d" % [c, l.index, best["kind"], l.h, TowerFloors.top_of(best), TowerFloors.levels_of(l, TowerFloors.top_of(best)), TowerFloors.door_pos(best), bd, TowerFloors.foe_floor_of(best)])
	var cls := {}
	var hs := {}
	for b in Game.world.building_data:
		var lot: CityLayout.Lot = b.lot
		var k := "%s" % b.cls
		cls[k] = int(cls.get(k, 0)) + 1
		var hb := "%s h%d" % [k, int(lot.h / 12.0) * 12]
		hs[hb] = int(hs.get(hb, 0)) + 1
	print("CENSUS lots %d classes %s" % [Game.world.building_data.size(), cls])
	print("CENSUS heights %s" % [hs])
	var walk := 0
	var use_tower := 0
	var use_only := 0
	var types := {}
	var use_types := {}
	for d in Game.world.doors:
		if d.get("walk_in", false) and not d.get("tower", false):
			walk += 1
			continue
		if tlots.has(int(d["id"])):
			use_tower += 1
			types[d["type"]] = int(types.get(d["type"], 0)) + 1
		else:
			use_only += 1
			use_types[d["type"]] = int(use_types.get(d["type"], 0)) + 1
	print("CENSUS towers %d  doors %d  walk-in shops %d  USE door on a walk-in tower %d %s  USE-only %d %s" % [tf.towers.size(), Game.world.doors.size(), walk, use_tower, types, use_only, use_types])
	var dd: Dictionary = InteriorGameplay.instance.nearest_door(Game.SPAWN, 400.0)
	print("CENSUS nearest door to spawn %s" % [dd])
	TestLib.check(true, "census")
