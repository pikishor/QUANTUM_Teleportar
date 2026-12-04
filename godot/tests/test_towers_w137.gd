extends RefCounted
## w137-world (audit docs/sprint/audit_w137/world.md, findings 1 and 4): the walk-in buildings of the OUTER districts can be walked into.
## 876 of the 972 walk-in buildings stood in the outer districts, where a lot's solid box is in the streamed collider chunk of its block (CityChunks): TowerFloors only
## switched the core's own boxes off, so the box stayed in the doorway (blocked 2 m in) while the lot's USE door had been taken away: no way in at all.
## The real main scene at the phone's 844x390, the phone HUD, REAL FINGERS (tests/w137_world_lib.gd): start points by teleport, every move the left thumb on the stick.
##   in       one "block" building in each outer district (north, south, east, west) and one setback building: 3 m in front of the glowing door, the stick walks him in
##   out      and back out onto the sidewalk
##   solid    60 m away the building is solid again (a ray through the doorway hits it)
##   census   at least half of the city's doors lead into a building that can really be entered (it was 96 of 2130: 4.5 %)
## W137W_OLD=1 = the wave 136 buildings (this check fails).   Run: tools/test.sh tests/test_towers_w137.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w137_world_lib.gd")

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	print("outer buildings: ", "NEW (w137-world)" if WorldW137.on else "OLD (W137W_OLD=1)")
	var tf := TowerFloors.instance
	if tf.towers.is_empty():
		tf._collect()
	var city := Game.world as City
	var chunks = city.collision_chunks()

	# --- census: a door counts when its building is a walk-in one AND its box can be taken out of the doorway
	var can := 0
	var outer_n := 0
	for tw in tf.towers:
		var lot: CityLayout.Lot = tw["lot"]
		var d := L.city_door(lot.index)
		if d.is_empty() or not d.get("tower", false):
			continue
		var core := city.collision_body.get_node_or_null("Building%d_0" % lot.index) != null
		if core or (TowerFloors.outer_fix and chunks.has_method(&"lot_boxes") and chunks.lot_boxes(lot.index) > 0):
			can += 1
			outer_n += 0 if core else 1
	var share := float(can) / maxf(1.0, float(city.doors.size()))
	TestLib.check(share >= 0.5, "at least half of the city's doors lead into a building that can be walked into: %d of %d (%.1f %%), %d of them in the outer districts" % [can, city.doors.size(), share * 100.0, outer_n])

	# --- one block building per outer district, one outer setback building
	var picks: Array[Dictionary] = []
	var names: Array[String] = []
	for side in 4:
		var best := {}
		var bd := INF
		for tw in tf.towers:
			var lot: CityLayout.Lot = tw["lot"]
			if tw.has("h") or CityLayout.is_core_block(lot.block_i, lot.block_j) or tw["b"].cls != &"block":
				continue
			var c := Vector2(lot.cx, lot.cz)
			var want: Vector2 = [Vector2(0, -620), Vector2(0, 620), Vector2(620, 0), Vector2(-620, 0)][side]
			if c.distance_to(want) < bd:
				bd = c.distance_to(want)
				best = tw
		if not best.is_empty():
			picks.append(best)
			names.append(["north", "south", "east", "west"][side])
	for tw in tf.towers:
		var lot: CityLayout.Lot = tw["lot"]
		if tw.has("h") and not CityLayout.is_core_block(lot.block_i, lot.block_j):
			picks.append(tw)
			names.append("setback %s" % tw["b"].cls)
			break
	TestLib.check(picks.size() == 5, "a block building in each outer district and an outer setback building are walk-in buildings (%d of 5) [old: no outer setback building]" % picks.size())

	for i in picks.size():
		var tw := picks[i]
		var lot: CityLayout.Lot = tw["lot"]
		var front := TowerFloors.door_pos(tw, 3.0)
		var into := TowerFloors.at(tw, TowerFloors.door_u(tw), TowerFloors.inner_v(tw) - 3.0)
		await L.tp(front, Lib.yaw_to(front, into))
		var r := await L.step(into, 8.0)
		var gp := L.p.global_position
		TestLib.check(r["reached"] and TowerFloors.open_lot == lot.index and TowerFloors.inside(gp) and not InteriorGameplay.active,
			"%s (lot %d, %s, %s): the stick walks him in through the street door (hero %s, short %.1f m, blocked by %s)" % [names[i], lot.index, tw["b"].cls, tw["kind"], gp, r["dist"], r["block"]])
		r = await L.step(front, 8.0)
		TestLib.check(r["reached"] and not TowerFloors.inside(L.p.global_position), "%s: and back out onto the sidewalk" % names[i])
		# 60 m away along the street: the building closes, its box is back in the doorway
		var away := front + (tw["t"] as Vector3) * 0.0 + (tw["n"] as Vector3) * 6.0
		away += Vector3((tw["n"] as Vector3).z, 0.0, -(tw["n"] as Vector3).x) * 60.0
		L.p.global_position = Vector3(away.x, 0.3, away.z)
		await L.secs(0.8)
		var from := TowerFloors.door_pos(tw, 2.0) + Vector3(0.0, 1.0, 0.0)
		var to := TowerFloors.at(tw, TowerFloors.door_u(tw), TowerFloors.inner_v(tw) - 4.0, 1.0)
		var hit := L.p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Game.L_WORLD))
		TestLib.check(TowerFloors.open_lot != lot.index and not hit.is_empty(), "%s: 60 m away it is a solid building again (open lot %d, ray %s)" % [names[i], TowerFloors.open_lot, "hit" if not hit.is_empty() else "passed through"])
	await L.finish()
