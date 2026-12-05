extends RefCounted
## w135-critic ROAMING REVIEW PROBE (not a suite test). The real main scene as a phone (Game.force_touch, reward cards on, 1200x540), REAL fingers only (tests/w116_fingers.gd).
## Set-up (start spots, spawning the foe or the parked vehicle) is by teleport / spawn; every move, aim, shot, ENTER and pedal is a finger.
##   foes    every EnemyManager type and every roster / alien species: spawned awake 16 m ahead, the hero aims by swiping and holds FIRE (carbine) up to C_FSEC s:
##           dropped?, seconds, hero hp lost, foe under the ground / in the air / never moved; a frame of each mid-fight (C_SHOTS)
##   look    the rebuilt roster bodies held still at 4, 15, 40 m (frames: a look change between distances)
##   veh     C_VEH kinds (default 12): walk to the parked vehicle by stick, ENTER by finger, GAS (and UP in the air) 6 s: frames, the model's meshes before / after
##   traffic near traffic and road traffic on: a street look from the kerb, from 30 m up, parked cars at 4 / 12 / 25 / 45 m
##   air     snake flight by finger to 150 and 400 m over the city at 8, 12.5 and 17.5 h
##   twin    the twin bore and the sawn-off: blasts and seconds on a trooper at 5 and 10 m
##   stairs  through the glowing door of two buildings and the stair door up to floor 1 (frames)
##   C_Q=0 C_PHASES=foes,look,veh,traffic,air,twin,stairs C_SHOTS=<dir>
const TIMEOUT_SECONDS := 3000
const Lib := preload("res://tests/w120_reach_lib.gd")
const B := preload("res://tests/test_buildings_w134.gd")

var L: Lib
var b
var tree: SceneTree
var shots := ""
var tag := "LOW"
var q := 0
var notes: Array[String] = []
var spot := Vector3(12.0, 0.5, 40.0)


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
	tree.root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(q)
	for n in tree.root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	_hour(13.0)
	TestMode.set_weather("CLEAR")
	b = B.new()
	b.L = L
	var phases := (OS.get_environment("C_PHASES") if OS.get_environment("C_PHASES") != "" else "foes,look,veh,traffic,air,twin,stairs").split(",")
	var t0 := Time.get_ticks_msec()
	for ph in phases:
		var tp := Time.get_ticks_msec()
		match ph:
			"foes": await _foes()
			"look": await _look()
			"veh": await _veh()
			"traffic": await _traffic()
			"air": await _air()
			"twin": await _twin()
			"stairs": await _stairs()
			"idle": await _idle()
			"marks": _marks()
			"exit": await _exit()
			"heli": await _heli()
		note("phase %s done in %.0f s wall" % [ph, (Time.get_ticks_msec() - tp) / 1000.0])
	note("all done in %.0f s wall" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("==== CRITIC SUMMARY %s ====" % tag)
	for s in notes:
		print("  ", s)
	await L.finish()


func _hour(hh: float) -> void:
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(hh)


## The right thumb turns the view onto `at` (a few short swipes, ~160 px per radian as the reach lib uses).
func aim(at: Vector3) -> void:
	for k in 4:
		var cam := L.p.camera_rig.camera
		var d := at - cam.global_position
		var want_yaw := atan2(-d.x, -d.z)
		var ey := wrapf(want_yaw - L.p.camera_rig.yaw, -PI, PI)
		var want_pitch := atan2(d.y, Vector2(d.x, d.z).length())
		var ep := want_pitch - L.p.camera_rig.pitch
		if absf(ey) < 0.03 and absf(ep) < 0.04:
			return
		L.fg.look(-ey * 160.0, -ep * 160.0, 3)
		await L.f(2)


func _center(n: Node3D) -> Vector3:
	if n.has_method(&"center"):
		return n.call(&"center")
	return n.global_position + Vector3(0, 1.0, 0)


func _alive(n) -> bool:
	return is_instance_valid(n) and not PlayerWeapon._is_dead(n)


# ---------------------------------------------------------------------------------------------------------------------- foes

func _foe_ids() -> Array:
	var ids: Array = []
	for t in EnemyTypes.TYPES:
		ids.append("em:" + String(t))
	for s in RosterSpecies.TABLE:
		ids.append(String(s))
	for s in FoeSpecies.TABLE:
		if not ids.has(String(s)):
			ids.append(String(s))
	for s in AlienSpecies.TABLE:
		if not ids.has(String(s)):
			ids.append(String(s))
	var only := OS.get_environment("C_FOES")
	if only != "":
		ids = Array(only.split(",", false))
	var from := int(OS.get_environment("C_FROM")) if OS.get_environment("C_FROM") != "" else 0
	return ids.slice(from)


func _spawn(sid: String, at: Vector3, aggro: bool) -> Node3D:
	if sid.begins_with("em:"):
		var e: Drone = (Game.enemies as EnemyManager).spawn(StringName(sid.substr(3)), at, aggro, false)
		return e
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(StringName(sid), at, 1, &"", 0.0, aggro)
	return made[0] if made.size() > 0 else null


func _clear() -> void:
	(Game.enemies as EnemyManager).clear()
	if AlienWorld.instance != null:
		AlienWorld.instance.clear_all()


func _foes() -> void:
	var w := AlienWorld.instance
	w.force_active = true
	w.ambient_enabled = false
	WeaponDefs.hero_mode = true
	var fsec := float(OS.get_environment("C_FSEC")) if OS.get_environment("C_FSEC") != "" else 12.0
	var stats := {"dropped": 0, "alive": 0, "nospawn": 0}
	for sid: String in _foe_ids():
		_clear()
		await L.tp(spot, 0.0)
		L.p.weapon.switch_to(&"carbine", true)
		TestMode.god = false
		L.p.max_hp = 100000.0
		L.p.hp = 100000.0
		Game.heat = 0.0
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		var at := L.p.global_position + fwd * 16.0
		var foe := _spawn(sid, at, true)
		if foe == null:
			note("foe %-22s NO SPAWN" % sid)
			stats["nospawn"] += 1
			continue
		await L.f(4)
		var hp0 := float(foe.get(&"hp"))
		var p0 := foe.global_position
		var moved := 0.0
		var under := 0.0
		var high := 0.0
		var t := 0.0
		var shot_taken := false
		# w139-damage: the hero's loss in any 2 s of GAME time (Player.hurt_clock), read every physics frame. The pass counter `t` below is not a clock: a pass is an aim
		# (up to 4 x 2 frames) and 0.15 s, and with slow frames (lavapipe) up to 8 physics steps run per frame, so one of its "2 s" was about 10 game seconds in wave 138.
		var drops: Array[Vector2] = []
		var st := {"last": L.p.hp}
		var watch := func() -> void:
			if L.p.hp < float(st["last"]) - 0.001:
				drops.append(Vector2(L.p.hurt_clock, float(st["last"]) - L.p.hp))
			st["last"] = L.p.hp
		L.host.get_tree().physics_frame.connect(watch)
		var g0 := L.p.hurt_clock
		L.fg.press(6, &"fire")
		while t < fsec and _alive(foe):
			await aim(_center(foe))
			await L.secs(0.15)
			t += 0.2
			if not is_instance_valid(foe):
				break
			var gp := foe.global_position
			moved = maxf(moved, gp.distance_to(p0))
			var g := TerrainHeight.height_at(gp.x, gp.z)
			under = maxf(under, g - gp.y)
			high = maxf(high, gp.y - g)
			if L.p.weapon.ammo <= 0:
				L.p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
			if not shot_taken and t > 0.35:
				shot_taken = true
				L.fg.up(6)
				await shot("foe_" + sid.replace(":", "_"))
				L.fg.press(6, &"fire")
		L.fg.up(6)
		L.host.get_tree().physics_frame.disconnect(watch)
		var worst := 0.0
		for i in drops.size():
			var sum := 0.0
			for j in range(i, drops.size()):
				if drops[j].x - drops[i].x > Player.HURT_WINDOW:
					break
				sum += drops[j].y
			worst = maxf(worst, sum)
		var dead := not _alive(foe)
		stats["dropped" if dead else "alive"] += 1
		var hpn := float(foe.get(&"hp")) if is_instance_valid(foe) else 0.0
		note("mem %.0f MB static, %d nodes" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		note("foe %-22s %s in %4.1f s (hp %.0f -> %.0f), hero lost %5.0f hp (worst %3.0f in 2 game s, %.1f game s), foe moved %4.1f m, under ground %.2f, above %.1f" % [sid, "DROPPED" if dead else "ALIVE  ", t, hp0, hpn, 100000.0 - L.p.hp, worst, L.p.hurt_clock - g0, moved, under, high])
		TestMode.god = true
		L.p.hp = L.p.max_hp
	note("foes: %s" % str(stats))
	_clear()


# ---------------------------------------------------------------------------------------------------------------------- look

func _look() -> void:
	var w := AlienWorld.instance
	w.force_active = true
	w.ambient_enabled = false
	var ids := ["hiveling,shield_bearer,jet_elite,veil_stalker,plate_brute", "beam_sniper,strider,crawler,wasp_drone,auto_turret", "mountain_titan,mech_colossus,air_gunship", "em:brute,em:stalker,em:walker,em:pouncer,em:mender,em:phasewright"]
	if OS.get_environment("C_LOOK") != "":
		ids = OS.get_environment("C_LOOK").split(";", false)
	for r in ids.size():
		var row: PackedStringArray = (ids[r] as String).split(",", false)
		for dist in [6.0, 15.0, 40.0]:
			_clear()
			await L.tp(spot, 0.0)
			var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
			var rt := Vector3(fwd.z, 0, -fwd.x)
			var foes: Array = []
			for i in row.size():
				var lat := (float(i) - float(row.size() - 1) * 0.5) * maxf(dist * 0.22, 2.4)
				var f := _spawn(row[i], L.p.global_position + fwd * dist + rt * lat, false)
				if f != null:
					foes.append([f, f.global_position])
			for k in 30:
				for e in foes:
					if is_instance_valid(e[0]):
						(e[0] as Node3D).global_position = e[1]
						(e[0] as Node3D).rotation.y = L.p.camera_rig.yaw
				await L.f(1)
			await shot("look_r%d_d%d" % [r, int(dist)])
	_clear()



# ---------------------------------------------------------------------------------------------------------------------- vehicles

var last_names: Array[String] = []


func _model_sig(v: Vehicle) -> String:
	last_names.clear()
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).is_visible_in_tree():
			last_names.append(String(mi.name))
	var n := 0
	var t := 0
	var meshes := {}
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.is_visible_in_tree() and m.mesh != null:
			n += 1
			meshes[m.mesh.get_rid().get_id()] = true
	for mm in v.find_children("*", "MultiMeshInstance3D", true, false):
		if (mm as Node3D).is_visible_in_tree():
			t += 1
	return "%d meshes (%d unique), %d multimesh" % [n, meshes.size(), t]


func _veh() -> void:
	var vm := Game.vehicles as VehicleManager
	var kinds := (OS.get_environment("C_VEH") if OS.get_environment("C_VEH") != "" else "sedan,sport,van,bike,quad,scooter,skiff,rover,tank,apc,heli,p_cub").split(",", false)
	for k in kinds:
		var kind := StringName(k)
		var cls := VehicleSpecs.cls_of(kind)
		var start := spot + Vector3(0, 0, 0)
		await L.tp(start, 0.0)
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		var at := start + fwd * (14.0 if cls in [&"heli", &"plane"] else 8.0)
		vm._fixed_n += 1
		var car := vm.spawn_parked(kind, at, L.p.camera_rig.yaw + PI * 0.5)
		vm._count_fixed()
		if car == null:
			note("veh %s: no spawn" % k)
			continue
		await L.f(20)
		await shot("veh_%s_0near" % k)
		var sig0 := _model_sig(car)
		var names0 := last_names.duplicate()
		var r: Dictionary = await L.walk(car.global_position, 12.0, 3.2)
		for i in 60:
			if L.fg.button_label(&"interact") == "ENTER":
				break
			await L.f(1)
		var lab := L.fg.button_label(&"interact")
		await L.press(&"interact")
		await L.f(30)
		if L.p.vehicle != car:
			note("veh %s: ENTER did not seat the hero (label '%s', walk reached %s dist %.1f, in %s)" % [k, lab, r["reached"], r["dist"], L.p.vehicle])
			vm._release(car)
			continue
		var sig1 := _model_sig(car)
		var gone: Array[String] = []
		for nm in names0:
			if not last_names.has(nm):
				gone.append(nm)
		note("veh %s: meshes hidden when seated: %s; shown: %s" % [k, gone, last_names.filter(func(x: String) -> bool: return not names0.has(x))])
		var vis: Array[String] = []
		for bb: Dictionary in TouchControls.BUTTONS:
			if L.fg.tc.button_visible(bb):
				vis.append(L.fg.tc._label_of(bb))
		var p0 := car.global_position
		var gas := L.fg.press(5, &"move_forward")
		var air := cls in [&"heli", &"plane"]
		if air and cls == &"heli":
			L.fg.press(7, &"jump")
		var t := 0.0
		var shot_n := 0
		while t < 7.0:
			await L.secs(0.25)
			t += 0.25
			if not gas:
				L.fg.stick(Vector2(0.3 if (t > 2.0 and t < 4.0) else 0.0, -1.0) if not (cls == &"plane" and t > 4.5) else Vector2(0, 0.8))     # no GAS on screen: the stick drives (tank) / is the throttle (plane), then pull up
			elif air and cls == &"plane" and t > 3.0:
				L.fg.stick(Vector2(0, 0.8))         # pull up
			elif t > 2.0 and t < 4.0:
				L.fg.stick(Vector2(0.5, 0))
			else:
				L.fg.stick(Vector2.ZERO)
			if t >= 2.0 * (shot_n + 1) and shot_n < 3:
				shot_n += 1
				await shot("veh_%s_%d" % [k, shot_n])
		L.fg.up_all()
		var sig2 := _model_sig(car)
		var g := TerrainHeight.height_at(car.global_position.x, car.global_position.z)
		note("veh %-8s (%s) ENTER ok, GAS on screen %s, moved %.0f m, y over ground %.1f, buttons [%s]; model parked %s | seated %s | driven %s" % [k, cls, gas, car.global_position.distance_to(p0), car.global_position.y - g, ", ".join(vis), sig0, sig1, sig2])
		await L.press(&"interact")
		await L.f(30)
		await shot("veh_%s_out" % k)
		vm._release(car)
		await L.f(3)


# ---------------------------------------------------------------------------------------------------------------------- traffic

func _traffic() -> void:
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = true
		NearTraffic.instance.count = 24
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	await L.tp(spot, 0.0)
	await L.secs(4.0)
	for s in 4:
		await shot("traffic_street_%d" % s)
		L.fg.look(280.0, 0.0, 5)
		await L.secs(1.5)
	# a parked car at several distances: walk away from it by the stick (backwards along the kerb)
	var pk := ParkedCars.instance
	var best := -1
	var bd := 1e9
	if pk != null:
		for i in pk._n:
			if pk.car_alive(i):
				var d := Lib.flat(pk.car_position(i), spot)
				if d < bd and d > 3.0:
					bd = d
					best = i
	note("traffic: parked cars alive %d, nearest to the spot %d at %.0f m" % [pk.alive_count() if pk != null else -1, best, bd])
	if best >= 0:
		var cp := pk.car_position(best)
		var side := Vector3(cos(pk.car_yaw(best)), 0, -sin(pk.car_yaw(best)))
		for dd in [4.0, 12.0, 25.0, 45.0, 70.0]:
			var from: Vector3 = cp + side * float(dd) + Vector3(0, 0.5, 0)
			await L.tp(from, Lib.yaw_to(from, cp))
			await L.secs(1.0)
			await shot("parked_%s_%d" % [pk.car_kind(best), int(dd)])
	# from above: a snake hop to 30 m
	if await _fly_from(spot, 0.0):
		await _climb_to(30.0, "traffic_30m", false)
		await _climb_to(80.0, "traffic_80m", false)
		L.fg.up_all()
	await L.tp(spot, 0.0)


# ---------------------------------------------------------------------------------------------------------------------- air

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


func _climb_to(alt: float, nm: String, side := true) -> void:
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
	note("air %s: climbed to %.0f m in %.0f s" % [nm, L.p.global_position.y - g2, t])
	L.fg.look(0.0, 60.0, 6)
	await L.f(10)
	await shot(nm)
	if side:
		L.fg.look(400.0, 0.0, 6)
		await L.f(10)
		await shot(nm + "_side")
	L.fg.look(0.0, -60.0, 6)


func _air() -> void:
	for hh in [8.0, 12.5, 17.5]:
		_hour(hh)
		if not await _fly_from(Vector3(40.0, 0.0, 60.0), 0.6):
			note("air: FLY did not take off")
			continue
		for alt in [150.0, 400.0]:
			await _climb_to(alt, "air_h%d_%d" % [int(hh * 10), int(alt)])
		L.fg.up_all()
	_hour(13.0)


# ---------------------------------------------------------------------------------------------------------------------- shotguns

func _twin() -> void:
	var em := Game.enemies as EnemyManager
	WeaponDefs.hero_mode = true
	for id: StringName in [&"g_twinbore", &"sawn", &"scatter"]:
		if not WeaponDefs.IDS.has(id):
			note("twin: no weapon %s" % id)
			continue
		for dist in [5.0, 10.0, 15.0]:
			em.clear()
			await L.tp(spot, 0.0)
			L.p.weapon.switch_to(id, true)
			L.p.weapon.ammo = int(WeaponDefs.def(id).get("mag", 2))
			await L.secs(0.6)
			var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
			var foe := em.spawn(&"operative", L.p.global_position + fwd * dist, false)
			if foe == null:
				continue
			await L.f(2)
			await aim(foe.center())
			var hp0 := foe.hp
			var s0 := L.p.weapon.shots_fired
			var t := 0.0
			L.fg.press(6, &"fire")
			var took := false
			while t < 8.0 and _alive(foe):
				await L.secs(0.05)
				t += 0.05
				if not took and t > 0.1 and dist == 10.0:
					took = true
					await shot("twin_%s_%d" % [id, int(dist)])
				if _alive(foe):
					await aim(foe.center())
			L.fg.up(6)
			note("twin %-11s at %2.0f m: %s in %.2f s, %d shots, foe hp %.0f -> %.0f, foe now %.1f m away" % [id, dist, "DROPPED" if not _alive(foe) else "ALIVE", t, L.p.weapon.shots_fired - s0, hp0, foe.hp if is_instance_valid(foe) else 0.0, foe.global_position.distance_to(L.p.global_position) if is_instance_valid(foe) else -1.0])
	em.clear()


# ---------------------------------------------------------------------------------------------------------------------- stairs

func _stairs() -> void:
	var tf := TowerFloors.instance
	tf.set_w134(true)
	var by_d := tf.towers.duplicate()
	by_d.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return TowerFloors.door_pos(a).length() < TowerFloors.door_pos(c).length())
	var done := 0
	for tw: Dictionary in by_d:
		if done >= 2:
			break
		var d: Dictionary = b._city_door(tw)
		if d.is_empty():
			continue
		done += 1
		var gpos: Vector3 = d["pos"]
		var pts: Array = b._path(tw, 2)
		var lv: PackedFloat32Array = b._levels(tw)
		await L.tp(gpos + (d["normal"] as Vector3) * 4.0, Lib.yaw_to(gpos + (d["normal"] as Vector3) * 4.0, gpos))
		await shot("stairs%d_door" % done)
		var ok: bool = await b._follow(pts.slice(0, 3), "in")
		await shot("stairs%d_lobby" % done)
		var ok1: bool = await b._follow(pts.slice(3, 8), "floor 1")
		await shot("stairs%d_f1" % done)
		var gp := L.p.global_position
		note("stairs %d (%s): in %s, floor 1 %s (hero y %.2f, floor %.2f), body visible %s" % [done, tw["kind"], ok, ok1, gp.y, lv[1] if lv.size() > 1 else -1.0, L.p.body.visible if L.p.body != null else "?"])
		L.fg.look(300.0, 0.0, 6)
		await L.f(8)
		await shot("stairs%d_f1_look" % done)


## Awake foes 16 m ahead, the hero does NOT fire for C_ISEC s: does each one come at him / shoot him?
func _idle() -> void:
	var w := AlienWorld.instance
	w.force_active = true
	w.ambient_enabled = false
	var isec := float(OS.get_environment("C_ISEC")) if OS.get_environment("C_ISEC") != "" else 10.0
	for sid: String in _foe_ids():
		_clear()
		await L.tp(spot, 0.0)
		TestMode.god = false
		L.p.max_hp = 100000.0
		L.p.hp = 100000.0
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		var foe := _spawn(sid, L.p.global_position + fwd * 16.0, true)
		if foe == null:
			continue
		await L.f(2)
		var p0 := foe.global_position
		var closest := 99.0
		var moved := 0.0
		var t := 0.0
		var first_hit := -1.0
		while t < isec and is_instance_valid(foe):
			await L.secs(0.25)
			t += 0.25
			moved = maxf(moved, foe.global_position.distance_to(p0))
			closest = minf(closest, Lib.flat(foe.global_position, L.p.global_position))
			if first_hit < 0.0 and L.p.hp < 100000.0:
				first_hit = t
		var st := ""
		for k in [&"state", &"_state", &"mode", &"ai_state"]:
			if is_instance_valid(foe) and foe.get(k) != null:
				st += "%s=%s " % [k, foe.get(k)]
		note("idle %-16s moved %5.1f m, closest %5.1f m, hero lost %5.0f hp, first hit at %.2f s  %s" % [sid, moved, closest, 100000.0 - L.p.hp, first_hit, st])
		TestMode.god = true
	_clear()


## Every live window / breach / crack mark: are its four corners on the wall it was put on? (rays along -normal from 0.4 m in front)
func _marks() -> void:
	var m = FX.marks
	var space := L.p.get_world_3d().direct_space_state
	var bad := 0
	var n_all := 0
	for i in m.MAX:
		if m._on[i] != 1 or not (m._kind[i] in [7, 8, 3, 4, 10]):
			continue
		var xf: Transform3D = m._mm.get_instance_transform(i)
		var nrm := xf.basis.z.normalized()
		if absf(nrm.y) > 0.5:
			continue
		n_all += 1
		var miss := 0
		var what := ""
		for c in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45), Vector2.ZERO]:
			var p: Vector3 = xf.origin + xf.basis.x * c.x + xf.basis.y * c.y
			var q := PhysicsRayQueryParameters3D.create(p + nrm * 0.4, p - nrm * 0.3, Game.L_WORLD)
			var h := space.intersect_ray(q)
			if h.is_empty():
				miss += 1
			elif what == "":
				what = (h["collider"] as Node).name
		if miss > 0:
			bad += 1
		note("mark kind %d at %s size %.1fx%.1f normal %s: %d of 5 points off the wall (%s)" % [m._kind[i], xf.origin.snapped(Vector3.ONE * 0.1), xf.basis.x.length(), xf.basis.y.length(), nrm.snapped(Vector3.ONE * 0.01), miss, what])
	note("marks: %d wall marks, %d hang off their wall" % [n_all, bad])


## Drive a parked vehicle by finger into the building wall beside the spot, EXIT by finger: where does the hero stand (behind the wall? in a lift?).
func _exit() -> void:
	var vm := Game.vehicles as VehicleManager
	var kinds := (OS.get_environment("C_VEH") if OS.get_environment("C_VEH") != "" else "bike,scooter,quad,sedan").split(",", false)
	var space := L.p.get_world_3d().direct_space_state
	for k in kinds:
		for turn in [PI * 0.5, -PI * 0.5]:
			await L.tp(spot, 0.0)
			var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
			var at := spot + fwd * 8.0
			vm._fixed_n += 1
			var car := vm.spawn_parked(StringName(k), at, L.p.camera_rig.yaw + turn)
			vm._count_fixed()
			if car == null:
				continue
			await L.f(10)
			await L.walk(car.global_position, 12.0, 3.2)
			for i in 60:
				if L.fg.button_label(&"interact") == "ENTER":
					break
				await L.f(1)
			await L.press(&"interact")
			await L.f(30)
			if L.p.vehicle != car:
				note("exit %s: not seated" % k)
				vm._release(car)
				continue
			L.fg.press(5, &"move_forward")
			await L.secs(4.0)
			L.fg.up(5)
			await L.secs(1.0)
			var cp := car.global_position
			await L.press(&"interact")
			await L.f(20)
			var hp := L.p.global_position
			var q := PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.9, 0), hp + Vector3(0, 0.9, 0), Game.L_WORLD)
			var h := space.intersect_ray(q)
			var city := Game.world as City
			note("exit %-8s turn %+.1f: car at %s, hero at %s (%.1f m), wall between: %s, tower inside %s, open lot %d, inside building %s, lift label '%s'" % [k, turn, cp.snapped(Vector3.ONE * 0.1), hp.snapped(Vector3.ONE * 0.1), Lib.flat(cp, hp), (h["collider"] as Node).name if not h.is_empty() else "-", TowerFloors.inside(hp), TowerFloors.open_lot, city.is_inside_building(hp + Vector3(0, 1, 0)) if city != null else false, L.fg.button_label(&"interact")])
			await shot("exit_%s_%d" % [k, int(turn * 10)])
			vm._release(car)
			await L.f(3)


## A helicopter climbing by finger (UP held) beside a tower: is it on screen?
func _heli() -> void:
	var vm := Game.vehicles as VehicleManager
	for turn in [PI * 0.5, -PI * 0.5, 0.0]:
		await L.tp(spot, 0.0)
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		vm._fixed_n += 1
		var car := vm.spawn_parked(&"heli", spot + fwd * 14.0, L.p.camera_rig.yaw + turn)
		vm._count_fixed()
		await L.f(10)
		await L.walk(car.global_position, 12.0, 3.5)
		for i in 60:
			if L.fg.button_label(&"interact") == "ENTER":
				break
			await L.f(1)
		await L.press(&"interact")
		await L.f(30)
		if L.p.vehicle != car:
			note("heli: not seated")
			vm._release(car)
			continue
		L.fg.press(7, &"jump")
		var t := 0.0
		while t < 6.0:
			await L.secs(0.5)
			t += 0.5
			var cam := L.p.get_viewport().get_camera_3d()
			var c := car.global_position + Vector3(0, 1.0, 0)
			var on := cam.is_position_in_frustum(c)
			var sp := cam.unproject_position(c) if not cam.is_position_behind(c) else Vector2(-1, -1)
			var rel := cam.global_position - car.global_position
			if absf(t - 3.0) < 0.01:
				await shot("heli_climb_%d" % int(turn * 10))
			note("heli turn %+.1f t %.1f: alt %.0f, cam rel %s (dist %.1f), heli on screen %s at %s, cam pitch %.2f" % [turn, t, car.global_position.y, rel.snapped(Vector3.ONE * 0.1), rel.length(), on, sp.snapped(Vector2.ONE), cam.global_rotation.x])
		L.fg.up_all()
		await L.press(&"interact")
		await L.f(10)
		if is_instance_valid(car):
			vm._release(car)
