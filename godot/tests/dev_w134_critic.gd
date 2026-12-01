extends RefCounted
## w134-critic ROAMING REVIEW PROBE (not a suite test). The real main scene as a phone (Game.force_touch, reward cards on), REAL fingers only (tests/w116_fingers.gd).
## Start points are set up by teleport; every move is a finger (stick, view swipes, FIRE, ENTER, GAS, JUMP, FLY).
##   bld     five different walk-in buildings: in through the glowing door, up EVERY floor by the stairs (a look round each floor), out onto the roof; a fight on an upper floor;
##           a car driven by finger at each street door (it must stay outside)
##   forest  a forest on foot, by car and low by snake flight (tests/veg_pop_lib.gd counts plant pops in view), C_FSECS s each
##   air     snake flight by finger climbing to 50 / 150 / 400 m over the city and over the forest (frames)
##   guns    the four energy weapons and 20 old guns on a trooper 10 m ahead: FIRE held by the finger, shots and seconds to drop him
##   C_Q=0 C_PHASES=bld,forest,air,guns C_SHOTS=<dir>  (frames need a rendering run: tools/critic_w134.sh)
const TIMEOUT_SECONDS := 3000
const Lib := preload("res://tests/w120_reach_lib.gd")
const B := preload("res://tests/test_buildings_w134.gd")
const V := preload("res://tests/veg_pop_lib.gd")

var L: Lib
var b
var tree: SceneTree
var shots := ""
var tag := "LOW"
var q := 0
var notes: Array[String] = []


func note(s: String) -> void:
	notes.append(s)
	print("CRITIC ", s)


func shot(name: String) -> void:
	if shots == "":
		return
	await L.f(3)
	var img := tree.root.get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.save_jpg("%s/critic_%s_%s.jpg" % [shots, tag, name], 0.8)


func run(h: Node) -> void:
	tree = h.get_tree()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	q = int(OS.get_environment("C_Q")) if OS.get_environment("C_Q") != "" else 0
	tag = ["LOW", "MED", "HIGH"][q]
	L = Lib.new()
	await L.start(h)
	Game.set_quality(q)
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(13.0)
	TestMode.set_weather("CLEAR")
	b = B.new()
	b.L = L
	var phases := (OS.get_environment("C_PHASES") if OS.get_environment("C_PHASES") != "" else "bld,forest,air,guns").split(",")
	var t0 := Time.get_ticks_msec()
	for ph in phases:
		var tp := Time.get_ticks_msec()
		match ph:
			"bld": await _buildings()
			"forest": await _forest()
			"air": await _air()
			"guns": await _guns()
		note("phase %s done in %.0f s wall" % [ph, (Time.get_ticks_msec() - tp) / 1000.0])
	note("all done in %.0f s wall" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("==== CRITIC SUMMARY %s ====" % tag)
	for s in notes:
		print("  ", s)
	await L.finish()


# ---------------------------------------------------------------------------------------------------------------------- buildings

func _pick() -> Array:
	var tf := TowerFloors.instance
	var want := [&"office", &"apartment", &"hotel", &"warehouse", &"shopflat", &"house"]
	var got := {}
	var out: Array = []
	var by_d := tf.towers.duplicate()
	by_d.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return TowerFloors.door_pos(a).length() < TowerFloors.door_pos(c).length())
	# one setback building with its armed men above the street floor
	for tw: Dictionary in by_d:
		if tw.has("h") and TowerFloors.foe_floor_of(tw) >= 2:
			out.append(tw)
			got[&"setback"] = true
			break
	for k in want:
		if out.size() >= 5:
			break
		for tw: Dictionary in by_d:
			if not tw.has("h") and tw["kind"] == k and not got.has(k):
				out.append(tw)
				got[k] = true
				break
	return out


func _buildings() -> void:
	var tf := TowerFloors.instance
	tf.set_w134(true)
	var kinds := {}
	for tw: Dictionary in tf.towers:
		var k := String(tw["kind"]) + ("+setback" if tw.has("h") else "")
		kinds[k] = int(kinds.get(k, 0)) + 1
	note("walk-in buildings by kind: %s" % str(kinds))
	var list := _pick()
	var fought := false
	for i in list.size():
		var tw: Dictionary = list[i]
		var lot: CityLayout.Lot = tw["lot"]
		var lv: PackedFloat32Array = b._levels(tw)
		var top := lv.size() - 1
		var d: Dictionary = b._city_door(tw)
		var nm := "b%d_%s%s" % [i, tw["kind"], "_sb" if tw.has("h") else ""]
		note("%s: lot %d cls %s, %d floors + roof %.1f m, foe floor %d, door %s" % [nm, lot.index, tw["b"].cls, top - 1, TowerFloors.top_of(tw), TowerFloors.foe_floor_of(tw), d.get("pos", "NONE")])
		if d.is_empty():
			note("  %s: NO glowing door in Game.world.doors" % nm)
			continue
		var gpos: Vector3 = d["pos"]
		var ig := InteriorGameplay.instance
		if not ig.nearest_door(gpos).is_empty():
			note("  %s: a USE prompt is still at its glowing door" % nm)
		await L.tp(gpos + (d["normal"] as Vector3) * 4.0, Lib.yaw_to(gpos + (d["normal"] as Vector3) * 4.0, gpos))
		await shot(nm + "_door")
		note("  %s: interact label at the door: '%s'" % [nm, L.fg.button_label(&"interact")])
		var pts: Array = b._path(tw, top)
		var ok: bool = await b._follow(pts.slice(0, 3), "in")
		var gp := L.p.global_position
		note("  %s: walked in %s (open lot %d, inside %s, fading %s)" % [nm, ok, TowerFloors.open_lot, TowerFloors.inside(gp), ig.is_fading()])
		if not ok:
			await shot(nm + "_stuck_in")
			continue
		await shot(nm + "_lobby")
		var ff := TowerFloors.foe_floor_of(tw)
		var reached := 0
		for k in range(1, top):
			ok = await b._follow(pts.slice(3 + 5 * (k - 1), 3 + 5 * k), "floor %d" % k)
			gp = L.p.global_position
			if not ok and _near_foes(14.0).size() > 0:
				await shot(nm + "_stairs_foe_f%d" % k)
				await _fight_near(nm + " stairs to floor %d" % k)
				ok = await b._follow(pts.slice(3 + 5 * (k - 1), 3 + 5 * k), "floor %d again" % k)
				gp = L.p.global_position
			if not ok or absf(gp.y - lv[k]) > 0.6:
				note("  %s: STUCK on the way to floor %d (hero %s, floor at %.2f) by %s" % [nm, k, gp, lv[k], _blocker()])
				await _trace(pts.slice(3 + 5 * (k - 1), 3 + 5 * k))
				await shot(nm + "_stuck_f%d" % k)
				break
			reached = k
			# a look onto the floor through its stair door
			if k == 1 or k == top - 1 or k == ff:
				await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.4, lv[k]), 5.0)
				for s in 3:
					L.fg.look(220.0, 0.0, 6)
					await L.f(6)
					await shot("%s_f%d_%d" % [nm, k, s])
				var fo: Array = b._on_floor(lv[k])
				if k == ff and not fought:
					note("  %s: floor %d holds %d armed men" % [nm, k, fo.size()])
					var hp0 := L.p.hp
					TestMode.god = false
					L.p.max_hp = 5000.0
					L.p.hp = 5000.0
					await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5 + 1.2, TowerFloors.SHAFT_W + 1.4, lv[k]), 5.0)
					await _fight_near(nm + " floor %d" % k)
					note("  %s: fight on floor %d: hero lost %.0f hp, foes left %d" % [nm, k, 5000.0 - L.p.hp, b._on_floor(lv[k]).size()])
					TestMode.god = true
					fought = true
					await shot(nm + "_fight")
				await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 0.9, lv[k]), 5.0)
				ok = await b._follow([pts[2 + 5 * (k - 1) + 5]], "back to the stairs")
		note("  %s: reached floor %d of %d" % [nm, reached, top - 1])
		if reached < top - 1:
			continue
		ok = await b._follow(pts.slice(3 + 5 * (top - 1), 3 + 5 * top), "roof stairs")
		var H := TowerFloors.top_of(tw)
		var r: Dictionary = await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.4, H), 6.0)
		gp = L.p.global_position
		note("  %s: roof %s (hero y %.2f, roof %.1f)" % [nm, "REACHED" if ok and r["reached"] and absf(gp.y - H) < 0.5 else "NOT reached", gp.y, H])
		await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5 + 4.0, TowerFloors.SHAFT_W + 6.0, H), 5.0)
		for s in 2:
			L.fg.look(300.0, 0.0, 6)
			await L.f(6)
			await shot("%s_roof_%d" % [nm, s])
	await _cars(list)


func _near_foes(r: float) -> Array:
	var out: Array = []
	for d in TowerFloors.instance.people()["foes"]:
		if (d as Node3D).global_position.distance_to(L.p.global_position) < r:
			out.append(d)
	out.sort_custom(func(a, c) -> bool: return (a as Node3D).global_position.distance_to(L.p.global_position) < (c as Node3D).global_position.distance_to(L.p.global_position))
	return out


## FIRE held by the finger at the nearest armed man (the right thumb turns the view to him, yaw and pitch) for up to 12 s: who hits whom.
func _fight_near(what: String) -> void:
	TestMode.god = false
	L.p.max_hp = 5000.0
	L.p.hp = 5000.0
	var foes := _near_foes(16.0)
	var n0 := foes.size()
	var hp0 := {}
	for d in foes:
		hp0[d] = (d as Drone).hp
	var s0 := L.p.weapon.shots_fired
	var t := 0.0
	var hits := {}
	var space := L.p.get_world_3d().direct_space_state
	L.fg.press(6, &"fire")
	while t < 12.0:
		var live := _near_foes(16.0)
		if live.is_empty():
			break
		var tg: Drone = live[0]
		var cam := L.p.camera_rig.camera
		var to := tg.center() - cam.global_position
		var want_yaw := atan2(-to.x, -to.z)
		var err := wrapf(want_yaw - L.p.camera_rig.yaw, -PI, PI)
		var want_p := atan2(to.y, Vector2(to.x, to.z).length())
		var perr := want_p - L.p.camera_rig.pitch if "pitch" in L.p.camera_rig else 0.0
		if absf(err) > 0.04 or absf(perr) > 0.05:
			L.fg.look(-err * 160.0, -perr * 160.0, 3)
		await L.secs(0.2)
		t += 0.2
		var ar: Array = L.p.weapon._aim_ray(0.0)
		var qy := PhysicsRayQueryParameters3D.create(ar[0], (ar[0] as Vector3) + (ar[1] as Vector3) * 30.0, PlayerWeapon.MASK_SHOT)
		qy.exclude = [L.p.get_rid()]
		var hit := space.intersect_ray(qy)
		var hn := "nothing"
		if not hit.is_empty() and hit["collider"] is Node:
			hn = String((hit["collider"] as Node).name)
		hits[hn] = int(hits.get(hn, 0)) + 1
	L.fg.up(6)
	var dmg := 0.0
	var down := 0
	for d in hp0:
		if not is_instance_valid(d) or PlayerWeapon._is_dead(d) or not (d as Drone).active:
			down += 1
		else:
			dmg += float(hp0[d]) - (d as Drone).hp
	note("  FIGHT %s: %d foes near, %d down, %.0f damage to the living, %d shots, hero lost %.0f hp in %.1f s; crosshair ray hit %s" % [what, n0, down, dmg, L.p.weapon.shots_fired - s0, 5000.0 - L.p.hp, t, str(hits)])
	TestMode.god = true
	L.p.hp = L.p.max_hp


## Diagnosis of a stuck walk: the stick held toward the next unreached point for 3 s, printed every 0.25 s.
func _trace(pts: Array) -> void:
	var q: Vector3 = pts[0]
	for c in pts:
		if Lib.flat(L.p.global_position, c) > 0.45:
			q = c
			break
	var err := wrapf(Lib.yaw_to(L.p.global_position, q) - L.p.camera_rig.yaw, -PI, PI)
	L.fg.look(-err * 160.0, 0.0, 4)
	await L.f(4)
	L.fg.stick(Vector2(0.0, -0.6))
	for i in 12:
		await L.secs(0.25)
		var col := L.p.get_last_slide_collision()
		var cn := "-"
		if col != null:
			cn = "%s n%s at %s" % [(col.get_collider() as Node).name if col.get_collider() is Node else "?", col.get_normal().snapped(Vector3.ONE * 0.01), col.get_position().snapped(Vector3.ONE * 0.01)]
		print("   TRACE to %s: hero %s vel %s floor %s fwd_in %.2f trav %s cover %s crouch %s yaw_err %.2f col %s" % [q.snapped(Vector3.ONE * 0.01), L.p.global_position.snapped(Vector3.ONE * 0.01), L.p.velocity.snapped(Vector3.ONE * 0.01), L.p.is_on_floor(), Input.get_action_strength(&"move_forward"), L.p.traversal.kind, L.p.cover.in_cover if "cover" in L.p else "?", L.p.cover.crouching if "cover" in L.p else "?", wrapf(Lib.yaw_to(L.p.global_position, q) - L.p.camera_rig.yaw, -PI, PI), cn])
	L.fg.stick(Vector2.ZERO)


## What the hero last bumped into, and the open building's people.
func _blocker() -> String:
	var col := L.p.get_last_slide_collision()
	var what := "-"
	if col != null and col.get_collider() is Node:
		var n := col.get_collider() as Node
		what = "%s (%s) at %s" % [n.get_path(), n.get_class(), (n as Node3D).global_position if n is Node3D else "?"]
	var pp: Dictionary = TowerFloors.instance.people()
	var fo := []
	for d in pp["foes"]:
		fo.append(str((d as Node3D).global_position.snapped(Vector3.ONE * 0.1)))
	var ac := []
	for c in pp["actors"]:
		ac.append(str((c as Node3D).global_position.snapped(Vector3.ONE * 0.1)))
	return "%s; foes %s; actors %s; uv %s" % [what, fo, ac, TowerFloors.uv_of(TowerFloors.instance._cur, L.p.global_position) if not TowerFloors.instance._cur.is_empty() else "-"]


## A car at each street door, driven straight at it by finger (ENTER, GAS held, the stick): it must stay outside the building.
func _cars(list: Array) -> void:
	var vm := Game.vehicles as VehicleManager
	for i in list.size():
		var tw: Dictionary = list[i]
		var d: Dictionary = b._city_door(tw)
		if d.is_empty():
			continue
		var n: Vector3 = d["normal"]
		var gpos: Vector3 = d["pos"]
		var at := gpos + n * 14.0
		at.y = gpos.y + 0.6
		await L.tp(at + Vector3(n.z, 0, -n.x) * 3.0, 0.0)
		vm._fixed_n += 1
		var car := vm.spawn_parked(&"sport", at, Lib.yaw_to(at, gpos))
		vm._count_fixed()
		await L.f(10)
		if car == null:
			continue
		for k in 60:
			if L.fg.button_label(&"interact") == "ENTER":
				break
			await L.f(1)
		await L.press(&"interact")
		await L.f(20)
		if L.p.vehicle != car:
			note("car %d: ENTER did not seat the hero (%s)" % [i, L.fg.button_label(&"interact")])
			continue
		L.fg.press(5, &"move_forward")
		var worst := -99.0
		var t := 0.0
		while t < 5.0:
			await L.secs(0.1)
			t += 0.1
			var fwd := -car.global_transform.basis.z
			var err := Vector3(fwd.x, 0, fwd.z).signed_angle_to(Vector3(gpos.x - car.global_position.x, 0, gpos.z - car.global_position.z), Vector3.UP)
			L.fg.stick(Vector2(clampf(-err * 2.0, -1, 1), 0.0) if absf(err) > 0.05 else Vector2(0.01, 0))
			var into := (gpos - car.global_position).dot(n) * -1.0      # how far past the door line (positive = inside)
			worst = maxf(worst, -(car.global_position - gpos).dot(n))
			if t > 1.0 and absf(t - 2.5) < 0.05:
				await shot("car%d" % i)
		L.fg.up(5)
		L.fg.stick(Vector2.ZERO)
		note("car %d at lot %d: deepest past the door line %.2f m (inside %s, open lot %d)" % [i, (tw["lot"] as CityLayout.Lot).index, worst, TowerFloors.inside(car.global_position), TowerFloors.open_lot])
		await shot("car%d_end" % i)
		await L.press(&"interact")
		await L.f(30)
		vm._release(car)
		await L.f(3)


# ---------------------------------------------------------------------------------------------------------------------- forest

func _forest() -> void:
	var R := preload("res://tests/dev_w134_critic_forest.gd").new()
	R.host = L.host
	R.tree = tree
	R.fg = L.fg
	R.p = L.p
	R.vlib = V.new(tree.root)
	R.tier_level = q
	var secs := float(OS.get_environment("C_FSECS")) if OS.get_environment("C_FSECS") != "" else 40.0
	R.SECS = secs
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = true
	var w: int = await R._walk()
	await shot("forest_foot")
	var dr: int = await R._drive()
	await shot("forest_car")
	var fl: int = await R._fly()
	await shot("forest_fly")
	note("forest pops (12 s each in the builder's runs; here the same paths): foot %d, car %d, low flight %d" % [w, dr, fl])
	L.fg.up_all()


# ---------------------------------------------------------------------------------------------------------------------- air

func _climb_to(alt: float, nm: String) -> void:
	var t := 0.0
	L.fg.press(1, &"jump")
	while t < 60.0:
		await L.secs(0.1)
		t += 0.1
		L.p.snake.energy = SnakePower.max_energy()
		var g := maxf(TerrainHeight.height_at(L.p.global_position.x, L.p.global_position.z), 0.0)
		if L.p.global_position.y - g >= alt:
			break
	L.fg.up(1)
	var g2 := maxf(TerrainHeight.height_at(L.p.global_position.x, L.p.global_position.z), 0.0)
	note("air %s: climbed to %.0f m over the ground in %.0f s" % [nm, L.p.global_position.y - g2, t])
	L.fg.look(0.0, 60.0, 6)
	await L.f(10)
	await shot(nm)
	L.fg.look(400.0, 0.0, 6)
	await L.f(10)
	await shot(nm + "_side")
	L.fg.look(0.0, -60.0, 6)


func _fly_from(at: Vector3, yaw: float) -> bool:
	at.y = maxf(TerrainHeight.height_at(at.x, at.z), 0.0) + 1.0
	await L.tp(at, yaw)
	WeaponDefs.hero_mode = true
	var ok := false
	for k in 3:
		L.fg.press(1, &"jump")
		for i in 40:
			await L.f(1)
			if L.fg.button(&"fly") != Vector2.INF:
				break
		L.fg.up(1)
		ok = L.fg.press(2, &"fly")
		if ok:
			break
		await L.f(40)
	await L.f(6)
	L.fg.up(2)
	return ok


func _air() -> void:
	for site in [["city", Vector3(40.0, 0.0, 60.0), 0.6], ["forest", Vector3(-2400.0, 0.0, -490.0), 1.9]]:
		if not await _fly_from(site[1], site[2]):
			note("air %s: FLY did not take off" % site[0])
			continue
		for alt in [50.0, 150.0, 400.0]:
			await _climb_to(alt, "air_%s_%d" % [site[0], int(alt)])
		L.fg.up_all()


# ---------------------------------------------------------------------------------------------------------------------- guns

func _guns() -> void:
	var em := Game.enemies as EnemyManager
	var ids: Array[StringName] = [&"w_solar", &"w_hex", &"w_fang", &"w_zenith"]
	var olds: Array = []
	for id: StringName in WeaponDefs.IDS:
		if not ids.has(id) and String(WeaponDefs.def(id).get("kind", "")) in ["hit", "melee", "proj", "lance", "spread"]:
			olds.append(id)
	seed(134)
	olds.shuffle()
	ids.append_array(olds.slice(0, 20))
	await L.tp(Vector3(12.0, 0.5, 40.0), 0.0)
	var space := L.p.get_world_3d().direct_space_state
	for id in ids:
		em.clear()
		Game.heat = 0.0
		L.p.weapon.switch_to(id, true)            # set-up: the gun in hand (the demo armoury is checked by test_energy_weapons_w134)
		L.p.weapon.ammo = int(WeaponDefs.def(id).get("mag", 30))
		await L.secs(0.6)
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		var dist := 3.0 if WeaponDefs.def(id).get("kind", "") == "melee" else 10.0
		if id == &"w_fang":
			dist = 6.0
		var foe := em.spawn(&"operative", L.p.global_position + fwd * dist, false)
		if foe == null:
			continue
		foe.set_physics_process(false)
		await L.f(2)
		L.p.camera_rig.aim_at(foe.center())
		await L.f(2)
		var hp0 := foe.hp
		var s0 := L.p.weapon.shots_fired
		var t := 0.0
		var charge := WeaponDefs.def(id).has("min_charge")
		L.fg.press(6, &"fire")
		while t < 10.0 and not PlayerWeapon._is_dead(foe):
			await L.secs(0.05)
			t += 0.05
			if charge and L.p.weapon.charge >= 0.99:
				L.fg.up(6)
				await L.f(3)
				L.fg.press(6, &"fire")
			if is_instance_valid(foe) and not PlayerWeapon._is_dead(foe):
				L.p.camera_rig.aim_at(foe.center())
		L.fg.up(6)
		var dead := not is_instance_valid(foe) or PlayerWeapon._is_dead(foe)
		note("gun %-12s %-7s dmg %5.1f: %s in %.2f s, %d shots (hp %.0f -> %.0f)" % [id, WeaponDefs.class_of(id), float(WeaponDefs.def(id).get("damage", 0)), "DROPPED" if dead else "ALIVE", t, L.p.weapon.shots_fired - s0, hp0, foe.hp if is_instance_valid(foe) else 0.0])
		if id in [&"w_solar", &"w_hex", &"w_fang", &"w_zenith"]:
			await shot("gun_" + String(id))
	em.clear()
