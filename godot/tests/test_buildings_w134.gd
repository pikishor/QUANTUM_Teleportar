extends RefCounted
## WAVE 134 BUILDINGS (owner round 8 item 4: "when inside a building I still just see one room ... allow to climb and do everything, treat it like a real building").
## The real main scene at the phone's 844x390, the phone HUD, REAL FINGERS only (left thumb on the stick, right thumb view swipes, FIRE: tests/w116_fingers.gd through
## tests/w120_reach_lib.gd), the phone-only layers on (CrateReveal._quiet = 0). Start points are set up by teleport; every move is a finger.
##   door     the glowing door of a walk-in tower is its street door: no USE prompt there, the stick walks him in (no fade, no room far away)   [old: a USE door into ONE room]
##   setback  an OFFSET building (a lower body with a narrower part on top) is walked into from its glowing door                            [old: USE room only]
##   floors   up its stairs by the stick to EVERY floor, each at the facade's floor line                                                     [old fails]
##   fight    on the floor its armed men hold (not the top floor): FIRE held by the finger kills one                                          [old: no one there]
##   roof     on up and out of the stair house onto the roof terrace, the upper part standing over it                                         [old fails]
##   climb    the ladder up the upper part by the stick, onto its roof (the view over the city)                                               [old fails]
##   down     off that roof onto the terrace, down every flight and out of the street door onto the sidewalk                                  [old fails]
## W134_OLD=1 = the wave 133 buildings (the buildings are picked with the new rules, then the switch goes off). Run: tools/test.sh tests/test_buildings_w134.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")


var L: Lib
var old := false
var worst_under := 0.0


func run(h: Node) -> void:
	old = OS.get_environment("W134_OLD") == "1"
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	var tf := TowerFloors.instance
	tf.set_w134(true)
	var blk := {}
	var sb := {}
	var bd := INF
	for tw in tf.towers:
		var d := TowerFloors.door_pos(tw).distance_to(Game.SPAWN)
		if not tw.has("h") and d < bd:
			bd = d
			blk = tw
	for tw in tf.towers:               # the setback building: a short offset one whose armed men hold a floor below its top floor
		var lot: CityLayout.Lot = tw["lot"]
		var lv := TowerFloors.levels_of(lot, TowerFloors.top_of(tw))
		var ff := TowerFloors.foe_floor_of(tw)
		if tw.has("h") and lv.size() <= 6 and ff >= 1 and ff < lv.size() - 2 and (sb.is_empty() or lot.index < (sb["lot"] as CityLayout.Lot).index):
			sb = tw
	TestLib.check(not blk.is_empty() and not sb.is_empty(), "a walk-in tower and a walk-in setback building found")
	if blk.is_empty() or sb.is_empty():
		await L.finish()
		return
	var door_b := _city_door(blk)
	var door_s := _city_door(sb)
	print("tower lot %d %s, setback lot %d %s %s top %.1f, foe floor %d" % [(blk["lot"] as CityLayout.Lot).index, blk["kind"], (sb["lot"] as CityLayout.Lot).index, sb["b"].cls, sb["kind"], TowerFloors.top_of(sb), TowerFloors.foe_floor_of(sb)])
	if old:
		tf.set_w134(false)             # the wave 133 rules from here on
		door_b = _city_door(blk)
		door_s = _city_door(sb)
	await _door(blk, door_b)
	await _setback(sb, door_s)
	tf.set_w134(true)
	await L.finish()


func _city_door(tw: Dictionary) -> Dictionary:
	for d: Dictionary in Game.world.doors:
		if int(d["id"]) == (tw["lot"] as CityLayout.Lot).index:
			return d.duplicate()
	return {}


## The levels of a building by the new rules (the old code has none for a setback building: the same numbers tell where to walk).
func _levels(tw: Dictionary) -> PackedFloat32Array:
	return TowerFloors.levels_of(tw["lot"], TowerFloors.top_of(tw))


## Walk points from the street door to the landing of `level` (the frame's own numbers, the same as TowerFloors.route but straight in along the door's line first).
func _path(tw: Dictionary, level: int) -> Array[Vector3]:
	var lv := _levels(tw)
	var iv := TowerFloors.inner_v(tw)
	var du := TowerFloors.door_u(tw)
	var out: Array[Vector3] = [TowerFloors.at(tw, du, iv - 1.0), TowerFloors.at(tw, du, TowerFloors.SHAFT_W + 0.9), TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 0.9)]
	for k in level:
		var y0 := lv[k]
		var y1 := lv[k + 1]
		out.append(TowerFloors.at(tw, 0.8, TowerFloors.LANE + 0.3, y0))
		out.append(TowerFloors.at(tw, TowerFloors.LAND + 0.8, TowerFloors.SHAFT_W - TowerFloors.LANE * 0.5, y0 + 0.3))
		out.append(TowerFloors.at(tw, TowerFloors.LAND + TowerFloors.RUN + TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W - TowerFloors.LANE * 0.5, (y0 + y1) * 0.5))
		out.append(TowerFloors.at(tw, TowerFloors.LAND + TowerFloors.RUN + TowerFloors.LAND * 0.5, TowerFloors.LANE * 0.5, (y0 + y1) * 0.5))
		out.append(TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.LANE * 0.5, y1))
	return out


func _follow(pts: Array, what: String) -> bool:
	for i in pts.size():
		var q: Vector3 = pts[i]
		var r := await _step(q, 9.0)
		var gp := L.p.global_position
		worst_under = maxf(worst_under, q.y - 1.2 - gp.y if i > 1 else 0.0)
		if not r["reached"]:
			print("  %s: point %d %s not reached (hero %s, %.1f m short, block %s)" % [what, i, q, gp, r["dist"], r["block"]])
			return false
	return true


## The right thumb turns the view toward q (stick released).
func _face(q: Vector3) -> void:
	for i in 20:
		var err := wrapf(Lib.yaw_to(L.p.global_position, q) - L.p.camera_rig.yaw, -PI, PI)
		if absf(err) < 0.1:
			return
		L.fg.look(-err * 160.0, 0.0, 4)
		await L.f(3)


## One point by fingers: turn the view toward it first, then the left thumb pushes; never more than 25 degrees off.
func _step(q: Vector3, limit: float) -> Dictionary:
	var t := 0.0
	var pushing := false
	var still := 0.0
	var last := L.p.global_position
	while t < limit:
		var gp := L.p.global_position
		if Lib.flat(gp, q) < 0.45:
			L.fg.stick(Vector2.ZERO)
			return {"reached": true, "dist": 0.0, "block": []}
		var err := wrapf(Lib.yaw_to(gp, q) - L.p.camera_rig.yaw, -PI, PI)
		if absf(err) > 0.42 or (not pushing and absf(err) > 0.15):
			if pushing:
				L.fg.stick(Vector2.ZERO)
				pushing = false
			L.fg.look(-err * 160.0, 0.0, 4)
			await L.f(3)
			t += 0.1
			continue
		if not pushing:
			L.fg.stick(Vector2(0.0, -0.6))
			pushing = true
		await L.secs(0.1)
		t += 0.1
		if absf(err) > 0.2:
			L.fg.look(-err * 160.0, 0.0, 3)
		var mv := Lib.flat(L.p.global_position, last)
		last = L.p.global_position
		still = still + 0.1 if mv < 0.03 else 0.0
		if still > 1.5:
			break
	L.fg.stick(Vector2.ZERO)
	var col := L.p.get_last_slide_collision()
	if col != null and col.get_collider() is Node3D:
		var cn := col.get_collider() as Node3D
		print("  blocked by %s at %s (%s)" % [cn.get_path(), cn.global_position, cn.get_script().resource_path if cn.get_script() != null else cn.get_class()])
	return {"reached": false, "dist": Lib.flat(L.p.global_position, q), "block": [str((col.get_collider_shape() as Node).name) if col != null and col.get_collider_shape() is Node else "-"]}


func _door(tw: Dictionary, d: Dictionary) -> void:
	var gpos: Vector3 = d["pos"]
	var ig := InteriorGameplay.instance
	TestLib.check(Lib.flat(gpos, TowerFloors.door_pos(tw, 1.3)) < 0.6 and ig.nearest_door(gpos).is_empty(), "the tower's glowing door %s is its street door %s: no USE prompt there [old: a USE door into one room]" % [gpos, TowerFloors.door_pos(tw, 1.3)])
	var into: Vector3 = gpos - (d["normal"] as Vector3) * 5.0       # straight in through the glowing door
	await L.tp(gpos, Lib.yaw_to(gpos, into))
	await _step(into, 6.0)
	var gp := L.p.global_position
	TestLib.check(TowerFloors.open_lot == (tw["lot"] as CityLayout.Lot).index and TowerFloors.inside(gp) and not InteriorGameplay.active and not ig.is_fading(), "by the stick through the glowing door into the tower itself: no fade, no room far away (hero %s) [old fails: the facade]" % gp)


func _setback(tw: Dictionary, d: Dictionary) -> void:
	var tf := TowerFloors.instance
	var lot: CityLayout.Lot = tw["lot"]
	var lv := _levels(tw)
	var top := lv.size() - 1
	var H := TowerFloors.top_of(tw)
	var ff := TowerFloors.foe_floor_of(tw)
	var gpos: Vector3 = d["pos"]
	var pts := _path(tw, top)
	await L.tp(gpos, Lib.yaw_to(gpos, pts[0]))
	var ok := await _follow(pts.slice(0, 3), "in")
	var gp := L.p.global_position
	TestLib.check(ok and TowerFloors.open_lot == lot.index and TowerFloors.inside(gp) and absf(gp.y) < 0.5, "into the %s building (lot %d) from its glowing door by the stick, to the stairs (hero %s) [old: USE room only]" % [tw["b"].cls, lot.index, gp])
	# every floor by the stairs
	for k in range(1, top):
		ok = ok and await _follow(pts.slice(3 + 5 * (k - 1), 3 + 5 * k), "floor %d" % k)
		gp = L.p.global_position
		TestLib.check(ok and absf(gp.y - lv[k]) < 0.6 and tf.floor_of(gp.y) == k, "up the stairs by the stick to floor %d of %d (hero y %.2f, floor at %.2f) [old fails]" % [k, top - 1, gp.y, lv[k]])
		if k == ff:
			await _fight(tw, k)
			ok = await _follow([TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 0.9, lv[k]), pts[2 + 5 * (k - 1) + 5]], "back to the stairs")
	TestLib.check(worst_under < 0.3, "never under a floor on the way up (worst %.2f m)" % worst_under)
	# the roof terrace
	ok = ok and await _follow(pts.slice(3 + 5 * (top - 1), 3 + 5 * top), "roof stairs")
	var out := TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.4, H)
	var r := await _step(out, 6.0)
	gp = L.p.global_position
	var above: float = Game.world.ground_height(gp.x, gp.z, gp.y + 0.5)
	TestLib.check(ok and r["reached"] and absf(gp.y - H) < 0.5 and not TowerFloors.inside(gp) and absf(above - H) < 0.3, "up the last flight and out of the stair house door onto the roof terrace at %.1f m (hero y %.2f) [old fails]" % [H, gp.y])
	# the ladder up the upper part
	var z := {}
	for zz: Dictionary in tf._zones:
		if z.is_empty() or float(zz["top_y"]) > float(z["top_y"]):
			z = zz
	var climbed := false
	var y1 := 0.0
	if not z.is_empty():
		var base: Vector3 = z["base"]
		var o: Vector3 = z["out"]
		y1 = float(z["top_y"])
		await _step(base + o * 1.3, 8.0)
		await _face(base - o * 2.0)
		L.fg.stick(Vector2(0.0, -0.8))
		var t := 0.0
		while t < 12.0 and L.p.global_position.y < y1 - 0.2:
			await L.secs(0.25)
			t += 0.25
		await L.secs(1.0)
		L.fg.stick(Vector2.ZERO)
		await L.secs(0.5)
		gp = L.p.global_position
		climbed = absf(gp.y - y1) < 0.5 and y1 > H + 3.0
	TestLib.check(climbed, "up the ladder by the stick onto the upper part's roof at %.1f m (hero y %.2f) [old fails]" % [y1, L.p.global_position.y])
	# down: off that roof onto the terrace, then every flight down and out
	var down_ladder := false
	if climbed:
		var o: Vector3 = z["out"]
		await _face((z["base"] as Vector3) + o * 3.0)
		L.fg.stick(Vector2(0.0, -0.8))                # toward the ladder's top: he takes it downward, the stick held on
		var t := 0.0
		var min_y := 1.0e9
		while t < 10.0:
			await L.secs(0.25)
			t += 0.25
			if L.p.traversal.kind == Traversal.Kind.CLIMB and L.p.traversal._down:
				down_ladder = true
			min_y = minf(min_y, L.p.global_position.y)
			if down_ladder and L.p.traversal.kind == Traversal.Kind.NONE and absf(L.p.global_position.y - H) < 0.3:
				break
		L.fg.stick(Vector2.ZERO)
		await L.secs(0.5)
		gp = L.p.global_position
		down_ladder = down_ladder and absf(gp.y - H) < 0.4 and min_y > H - 0.4
	TestLib.check(down_ladder, "back down the same ladder by the stick onto the terrace (hero y %.2f) [old fails]" % L.p.global_position.y)
	var down: Array = [TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.4, H)]
	var stairs := pts.slice(3, pts.size())
	stairs.reverse()
	down.append_array(stairs)
	down.append(pts[2])
	down.append(pts[1])
	down.append(pts[0])
	ok = await _follow(down, "down")
	r = await _step(TowerFloors.door_pos(tw, 3.0), 8.0)
	gp = L.p.global_position
	TestLib.check(ok and r["reached"] and absf(gp.y) < 0.4 and not TowerFloors.inside(gp), "down every flight to the street floor and out of the street door onto the sidewalk (hero %s) [old fails]" % gp)


## The floor the armed men hold: out of the stair door, face them, FIRE held by a finger until one falls.
func _fight(tw: Dictionary, k: int) -> void:
	var lv := _levels(tw)
	var tf := TowerFloors.instance
	await _step(TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.0, lv[k]), 5.0)
	await _step(TowerFloors.at(tw, TowerFloors.LAND * 0.5 + 1.2, TowerFloors.SHAFT_W + 1.4, lv[k]), 5.0)
	await L.secs(0.6)
	var foes: Array = _on_floor(lv[k])
	var killed := false
	var n0 := foes.size()
	if n0 > 0:
		var target: Drone = foes[0]
		var t := 0.0
		var firing := false
		while t < 14.0 and not killed:
			var live: Array = _on_floor(lv[k])
			if live.size() < n0:
				killed = true
				break
			if not live.has(target) and not live.is_empty():
				target = live[0]
			if not firing:
				await _face(target.global_position)
				firing = L.fg.press(6, &"fire")
			await L.secs(0.25)
			t += 0.25
			if int(t * 4.0) % 8 == 0:
				print("  fight t %.1f firing %s hero %s yaw err %.2f target %s hp %.0f ammo %s" % [t, firing, L.p.global_position, wrapf(Lib.yaw_to(L.p.global_position, target.global_position) - L.p.camera_rig.yaw, -PI, PI), target.global_position, target.hp, L.p.get(&"weapon")])
			var err := wrapf(Lib.yaw_to(L.p.global_position, target.global_position) - L.p.camera_rig.yaw, -PI, PI)
			if absf(err) > 0.3:
				L.fg.look(-err * 160.0, 0.0, 3)
		L.fg.up(6)
	TestLib.check(n0 >= 2 and killed and tf.foe_floor == k, "floor %d (not the top) is held by %d armed men: FIRE held by the finger kills one (%s) [old: nobody there]" % [k, n0, "killed" if killed else "none down"])


## The building's armed men standing on the floor at height y.
func _on_floor(y: float) -> Array:
	return (TowerFloors.instance.people()["foes"] as Array).filter(func(d: Drone) -> bool: return absf(d.global_position.y - y) < 1.5)
