extends "res://tests/dev_w135_critic.gd"
## w136-critic ROAMING REVIEW PROBE (not a suite test). The real main scene as a phone (Game.force_touch, reward cards on, 844x390), REAL fingers only (tests/w116_fingers.gd).
## Set-up (start spots, spawning the foe or the parked vehicle) is by teleport / spawn; every move, aim, shot, ENTER, pedal and map tap is a finger.
## Adds to the wave 135 probe (its phases foes, look, veh, stairs ... still run by name):
##   walk    city streets by the stick, view swipes (frames)
##   drive   a sedan entered by finger, GAS + stick across the city for D_SEC s (frames every 5 s)
##   fly     snake flight by finger over the city, a mountain and a river at 150 and 400 m, at C_HOURS (default 9 and 18.3 h)
##   bank    a walk along the biggest river's bank by the stick (frames toward the water)
##   slope   a walk up the highest mountain's slope by the stick
##   map     the minimap tapped by a finger, ZOOM tapped by a finger three times, CLOSE by a finger (frames)
##   skiff   a skiff on the river, walked to, ENTER and GAS by finger
## Runner: xvfb-run godot --rendering-method mobile --resolution 844x390 res://tests/runner.tscn -- --test=res://tests/dev_w136_critic.gd --timeout=3000
## w143: the probe no longer forces 1200x540. Under an X screen smaller than that (xvfb -screen 0 844x390, as the wave 142 scorer ran it) the window stayed 844x390 while the
## viewport was forced to 1200x540: the HUD drew its buttons for one size and the fingers pressed for the other (score_w142 frames: FIRE, JUMP, SWING mid-screen), so ENTER missed
## (drive "not seated"), the minimap tap missed, FIRE and the view swipes landed on SWING / ZIP (em:brute, em:stalker barely hurt). Each frame and each phase now notes a size mismatch.
## w144 (score_w143 gap 2, tests/w144_play_lib.gd):
##   amp     the hero ENTERs a tank by finger, swipes onto a sedan up the avenue, FIRE by finger: his shell, his fire, the sedan he set alight (frames amp_tank_*); then on foot MORE and
##           ULT by finger (the quantum MEGA BLAST): his fire and a burning car (frames amp_ult_*)
##   job     three Mission Board jobs started by finger (PAUSE, MISSIONS, the card): the result card's STREAK line (frame job_card_1_streak) and the HUD's streak line while the third
##           job is played (frames job_play_*)
## w145 (score_w144 gap 2, tests/w145_mission_lib.gd):
##   mission two whole Mission Board jobs fought through by finger, nothing finished by set-up: KILL PATROL (walk to each patrol by the stick, FIRE held, the view swiped onto each
##           enemy), its result card and NEXT by finger, then the new FIRESTORM job on the streak (torch the fuel trucks, fight the guards, get clear, turn and watch the dump blow),
##           its card with STREAK x2 (frames m1_*, m2_*). Not in the default phase list (about 4 minutes of play): C_PHASES=mission
##   C_FPS=7: cap the frame rate (headless, the timing of the xvfb runs)
##   C_Q=0|1 C_PHASES=walk,drive,fly,bank,slope,map,foes,veh,skiff,stairs C_SHOTS=<dir> C_FOES=... C_VEH=...
## w146 (score_w145 gap 3, tests/w146_jobs_lib.gd):
##   jobs    three more board jobs played to their end by finger: HIJACK AND DELIVER driven by GAS / BRAKE / stick (frames d_*), HELI RESCUE flown by the stick and UP / DOWN from the
##           airport pad to the climbers and the hospital (frames a_*), FIRESTORM with its HURL verb (a finger holds GRAB on a fuel truck and throws it; frames f_*). C_PHASES=jobs

const PHONE := Vector2i(844, 390)
const Play := preload("res://tests/w144_play_lib.gd")
var play                                              ## w144: the amp / job phases (tests/w144_play_lib.gd), its results in play.r
const MissionPlay := preload("res://tests/w145_mission_lib.gd")
var mplay                                             ## w145: the mission phase (tests/w145_mission_lib.gd), its results in mplay.r
const JobsPlay := preload("res://tests/w146_jobs_lib.gd")
var jplay                                             ## w146: the jobs phase (tests/w146_jobs_lib.gd), its results in jplay.r
var peak := Vector3.ZERO
var river_i := -1
var river_at := 0


func shot(name: String) -> void:
	if shots == "":
		return
	await L.f(3)
	var img := tree.root.get_texture().get_image()
	if img == null or img.is_empty():
		return
	if img.get_size() != PHONE:
		note("FRAME SIZE %s is not the %s phone (%s)" % [img.get_size(), PHONE, name])
	img.save_jpg("%s/c136_%s_%s.jpg" % [shots, tag, name], 0.8)


func run(h: Node) -> void:
	tree = h.get_tree()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	q = int(OS.get_environment("C_Q")) if OS.get_environment("C_Q") != "" else 0
	tag = ["LOW", "MED", "HIGH"][q]
	tree.root.size = PHONE                            # w143: the phone frame (was 1200x540: scored frames were not phone size, and under a small X screen the HUD and the fingers disagreed)
	await _size_settle(h)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(q)
	if OS.get_environment("C_FPS") != "":
		Engine.max_fps = int(OS.get_environment("C_FPS"))      # w139: C_FPS=7 headless runs the game at about the frame rate of lavapipe under xvfb (8 physics steps a frame)
	for n in tree.root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	_hour(13.0)
	TestMode.set_weather("CLEAR")
	b = B.new()
	b.L = L
	_find_places()
	var phases := (OS.get_environment("C_PHASES") if OS.get_environment("C_PHASES") != "" else "walk,drive,fly,bank,slope,map,foes,veh,skiff,stairs,amp,job").split(",")
	var t0 := Time.get_ticks_msec()
	var g0 := Time.get_ticks_msec()
	for ph in phases:
		var tp := Time.get_ticks_msec()
		match ph:
			"walk": await _walk()
			"drive": await _drive()
			"fly": await _fly()
			"bank": await _bank()
			"slope": await _slope()
			"map": await _map()
			"skiff": await _skiff()
			"foes": await _foes()
			"look": await _look()
			"veh": await _veh()
			"stairs": await _stairs()
			"air": await _air()
			"amp": await _amp()                        # w144: the hero's own tank shell and ULT set a car alight (tests/w144_play_lib.gd)
			"job": await _job()                        # w144: three board jobs by finger, the streak on the card and on the HUD during play
			"mission": await _mission()                # w145: two whole board jobs FOUGHT THROUGH by finger (KILL PATROL, then the new FIRESTORM on the streak)
			"jobs": await _jobs()                      # w146: a DRIVING job (HIJACK), an AIR job (HELI RESCUE) and FIRESTORM with its HURL verb, all by finger
		note("phase %s done in %.0f s wall; mem static %.0f MB, video %.0f MB, textures %.0f MB, buffers %.0f MB, objects %d, nodes %d, orphans %d" % [ph, (Time.get_ticks_msec() - tp) / 1000.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	note("all done in %.0f s wall" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("==== CRITIC136 SUMMARY %s ====" % tag)
	for s in notes:
		print("  ", s)
	await L.finish()


## w143: wait until the window, the root viewport and the touch HUD agree on the phone size (the HUD lays its buttons out on the visible rect; the fingers aim by it).
func _size_settle(h: Node) -> void:
	for i in 30:
		if DisplayServer.window_get_size() == PHONE and tree.root.size == PHONE:
			break
		DisplayServer.window_set_size(PHONE)
		await h.get_tree().process_frame
	print("w143 probe size: window %s, root %s" % [DisplayServer.window_get_size(), tree.root.size])


## w143: the HUD and the fingers agree (the probe's fingers read button centres from the HUD and send window positions through root.get_final_transform()).
func _size_ok(what: String) -> bool:
	var ok := DisplayServer.window_get_size() == tree.root.size
	if not ok:
		note("%s: SIZE MISMATCH window %s, root %s (the fingers miss the HUD)" % [what, DisplayServer.window_get_size(), tree.root.size])
	return ok


func _foes() -> void:
	_size_ok("foes")
	AlienWorld.instance.enabled = true
	await super._foes()


## w145: C_PART="from:to" runs a slice of the foe list (HIGH on lavapipe needs more than the 3200 s of one run for all 79: tools/w145_wide_checks.sh runs it in parts).
func _foe_ids() -> Array:
	var ids: Array = super._foe_ids()
	var part := OS.get_environment("C_PART")        # (C_FOES is the wave 135 probe's list of names, C_FROM its start index)
	if part == "" or not part.contains(":"):
		return ids
	var a := clampi(int(part.get_slice(":", 0)), 0, ids.size())
	var b := clampi(int(part.get_slice(":", 1)), a, ids.size())
	note("foes slice %d:%d of %d" % [a, b, ids.size()])
	return ids.slice(a, b)


func _find_places() -> void:
	if AlienWorld.instance != null:
		AlienWorld.instance.enabled = false            # no lair boss on the mountain flight / walks (the foes phase turns it back on)
	var best := -1e9
	for x in range(-3000, 3001, 60):
		for z in range(-3000, 3001, 60):
			if absf(x) < 700 and absf(z) < 700:
				continue
			var hh := TerrainHeight.height_at(x, z)
			if hh > best:
				best = hh
				peak = Vector3(x, hh, z)
	var bw := 0.0
	for i in WaterLayout.paths.size():
		var hw: PackedFloat32Array = WaterLayout.paths[i]["hw"]
		var mid := hw.size() / 2
		if hw.size() > 4 and hw[mid] > bw:
			bw = hw[mid]
			river_i = i
			river_at = mid
	note("places: peak %s, river %d (%s) at point %d half width %.1f" % [peak.snapped(Vector3.ONE), river_i, WaterLayout.paths[river_i]["name"] if river_i >= 0 else "-", river_at, bw])


func _ground(x: float, z: float) -> float:
	return maxf(TerrainHeight.height_at(x, z), 0.0)


# ---------------------------------------------------------------------------------------------------------------------- walk / drive

func _walk() -> void:
	await L.tp(spot, 0.0)
	await shot("walk_0")
	var fwd := Vector3(-sin(L.p.yaw), 0, -cos(L.p.yaw))
	var r: Dictionary = await L.walk(spot + fwd * 45.0, 15.0, 3.0)
	note("walk street: reached %s, dist left %.1f, blocks %d" % [r["reached"], r["dist"], (r["block"] as Array).size()])
	await shot("walk_1")
	for k in 3:
		L.fg.look(300.0, -20.0 if k == 1 else 0.0, 6)
		await L.secs(0.6)
		await shot("walk_look%d" % k)
	await L.walk(L.p.global_position + Vector3(30, 0, 0), 10.0, 3.0)
	await shot("walk_2")


func _enter(car: Vehicle) -> bool:
	await L.walk(car.global_position, 12.0, 3.2)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await L.press(&"interact")
	await L.f(30)
	return L.p.vehicle == car


func _drive() -> void:
	var vm := Game.vehicles as VehicleManager
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = true
		NearTraffic.instance.count = 24
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	Game.heat = 0.0
	var dspot := Vector3(11.0, 0.5, 300.0)                 # the kerb of the north-south avenue x = 0: the car stands in its lane (x = 5) and drives north through the core
	await L.tp(dspot, 0.0)
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sedan", Vector3(5.0, 0.3, 294.0), 0.0)
	vm._count_fixed()
	await L.f(10)
	_size_ok("drive")
	if car == null or not await _enter(car):
		note("drive: not seated (label '%s', state %s, playing %s, in %s, car at %.1f m)" % [L.fg.button_label(&"interact"), Game.state, Game.is_playing(), L.p.vehicle,
			L.p.global_position.distance_to(car.global_position) if car != null else -1.0])
		return
	var dsec := float(OS.get_environment("D_SEC")) if OS.get_environment("D_SEC") != "" else 40.0
	var gas := L.fg.press(5, &"move_forward")
	var t := 0.0
	var n := 0
	var p0 := car.global_position
	var top := 0.0
	var stuck := 0.0
	while t < dsec:
		await L.secs(0.25)
		t += 0.25
		if not is_instance_valid(car):
			note("drive: the sedan was destroyed at %.1f s" % t)
			L.fg.up_all()
			return
		top = maxf(top, car.vel.length())                      # w145: Vehicle.vel is the car's world velocity (CharacterBody3D.velocity is never written by a vehicle: the probe read 0, thought the car stuck every 2 s and backed off)
		if car.vel.length() < 1.0 and t > 3.0:
			stuck += 0.25
			if stuck > 2.0:                   # blocked: back off and turn by the stick
				L.fg.up(5)
				L.fg.stick(Vector2(0.8, 0.9))
				await L.secs(1.5)
				L.fg.stick(Vector2.ZERO)
				L.fg.press(5, &"move_forward")
				stuck = 0.0
		else:
			stuck = 0.0
		if t >= 5.0 * (n + 1):
			n += 1
			await shot("drive_%02d" % n)
	L.fg.up_all()
	note("drive sedan: GAS %s, %.0f s, moved %.0f m (straight), top %.0f m/s, now at %s" % [gas, dsec, Lib.flat(car.global_position, p0), top, car.global_position.snapped(Vector3.ONE)])
	await L.press(&"interact")
	await L.f(20)
	vm._release(car)
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false


# ---------------------------------------------------------------------------------------------------------------------- fly

func _fly_places() -> Array:
	var out: Array = [["city", Vector3(40.0, 0.0, 60.0), 0.6]]
	var toward := -Vector3(peak.x, 0, peak.z).normalized()
	var base := peak + toward * 500.0
	for k in 40:                                        # a take-off spot that is not a steep slope (a sliding hero cannot take off)
		var b2 := peak + toward * (500.0 + 25.0 * k)
		if TerrainHeight.slope_at(b2.x, b2.z) < 0.2 and TerrainHeight.height_at(b2.x, b2.z) > 2.0:
			base = b2
			break
	out.append(["mount", base, Lib.yaw_to(base, peak)])
	if river_i >= 0:
		var rp: Dictionary = WaterLayout.paths[river_i]
		var pos: Vector2 = (rp["pos"] as PackedVector2Array)[river_at]
		var dir: Vector2 = (rp["dir"] as PackedVector2Array)[river_at]
		var side := Vector2(-dir.y, dir.x)
		var at: Vector2 = pos + side * ((rp["hw"] as PackedFloat32Array)[river_at] + 10.0)
		out.append(["river", Vector3(at.x, 0, at.y), atan2(-dir.x, -dir.y)])
	return out


func _fly() -> void:
	var hours: Array = []
	for s in (OS.get_environment("C_HOURS") if OS.get_environment("C_HOURS") != "" else "9,18.3").split(","):
		hours.append(float(s))
	for hh in hours:
		_hour(hh)
		for pl in _fly_places():
			if OS.get_environment("C_PLACES") != "" and not OS.get_environment("C_PLACES").split(",").has(String(pl[0])):
				continue
			if not await _fly_from(pl[1], pl[2]):
				note("fly %s: FLY did not take off" % pl[0])
				continue
			for alt in [150.0, 400.0]:
				await _climb_to(alt, "fly_%s_h%d_%d" % [pl[0], int(hh * 10), int(alt)])
			# cruise forward 6 s by the stick at 400 m (pop / streaming)
			L.fg.up(1)
			L.fg.stick(Vector2(0, -1))
			for k in 2:
				await L.secs(3.0)
				L.p.snake.energy = SnakePower.max_energy()
				await shot("fly_%s_h%d_cruise%d" % [pl[0], int(hh * 10), k])
			L.fg.up_all()
			note("fly %s %.1f h done: mem static %.0f MB, video %.0f MB, nodes %d" % [pl[0], hh, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	_hour(13.0)


# ---------------------------------------------------------------------------------------------------------------------- ground walks

func _bank() -> void:
	if river_i < 0:
		return
	var rp: Dictionary = WaterLayout.paths[river_i]
	var pts: PackedVector2Array = rp["pos"]
	var hw: PackedFloat32Array = rp["hw"]
	for side_s in [1.0, -1.0]:
		var i0 := river_at
		var dir: Vector2 = (rp["dir"] as PackedVector2Array)[i0]
		var side: Vector2 = Vector2(-dir.y, dir.x) * side_s
		var a: Vector2 = pts[i0] + side * (hw[i0] + 2.5)
		var start := Vector3(a.x, _ground(a.x, a.y) + 0.5, a.y)
		var i1 := mini(i0 + 4, pts.size() - 1)
		var dir1: Vector2 = (rp["dir"] as PackedVector2Array)[i1]
		var b1: Vector2 = pts[i1] + Vector2(-dir1.y, dir1.x) * side_s * (hw[i1] + 2.5)
		var goal := Vector3(b1.x, 0, b1.y)
		await L.tp(start, Lib.yaw_to(start, goal))
		await shot("bank%d_0" % int(side_s))
		L.fg.look(-side_s * 110.0, 25.0, 5)        # turn toward the water
		await L.f(6)
		await shot("bank%d_water" % int(side_s))
		var r: Dictionary = await L.walk(goal, 14.0, 3.0, 0.6)
		var gp := L.p.global_position
		note("bank side %+.0f: reached %s (dist %.1f), swam %s, blocks %d, worst gap %.2f, water surface %.2f vs feet %.2f" % [side_s, r["reached"], r["dist"], r["swam"], (r["block"] as Array).size(), r["worst_gap"], WaterLayout.surface_at(gp.x, gp.z), gp.y])
		L.fg.look(-side_s * 200.0, 0.0, 5)
		await L.f(6)
		await shot("bank%d_1" % int(side_s))


func _slope() -> void:
	var toward := -Vector3(peak.x, 0, peak.z).normalized()
	for d in [700.0, 300.0]:
		var at: Vector3 = peak + toward * d
		at.y = _ground(at.x, at.z) + 0.5
		await L.tp(at, Lib.yaw_to(at, peak))
		await shot("slope_%d_0" % int(d))
		var r: Dictionary = await L.walk(peak, 20.0, 5.0)
		var gp := L.p.global_position
		note("slope from %.0f m: climbed %.1f m, reached %s, blocks %d, slope here %.2f, fell %s" % [d, r["climbed"], r["reached"], (r["block"] as Array).size(), TerrainHeight.slope_at(gp.x, gp.z), r["fell"]])
		await shot("slope_%d_1" % int(d))
		L.fg.look(500.0, 30.0, 6)
		await L.f(8)
		await shot("slope_%d_back" % int(d))


# ---------------------------------------------------------------------------------------------------------------------- map

func _tap(pos: Vector2) -> void:
	L.fg.down(4, pos)
	await L.f(2)
	L.fg.up(4)
	await L.f(4)


func _map() -> void:
	await L.tp(Vector3(14.0, 0.5, 120.0), 0.0)
	var ms := tree.root.find_child("MapScreen", true, false) as MapScreen
	_size_ok("map")
	await _tap(L.fg.tc._minimap_rect().get_center())
	await L.f(10)
	note("map: a finger on the minimap opened it: %s" % MapScreen.up)
	if not MapScreen.up:
		return
	await shot("map_0")
	for k in 3:
		var zb := ms.find_child("Zoom", true, false) as Button
		if zb == null:
			break
		await _tap(zb.get_global_rect().get_center())
		await L.f(10)
		note("map: ZOOM by finger -> zoom %.2f" % ms.zoom_f)
		await shot("map_z%d" % (k + 1))
	var cls := ms.find_child("Close", true, false) as Button
	await _tap(cls.get_global_rect().get_center())
	await L.f(6)
	note("map: CLOSE by finger closed it: %s" % (not MapScreen.up))


# ---------------------------------------------------------------------------------------------------------------------- skiff on the river

func _skiff() -> void:
	if river_i < 0:
		return
	var vm := Game.vehicles as VehicleManager
	var rp: Dictionary = WaterLayout.paths[river_i]
	var pos: Vector2 = (rp["pos"] as PackedVector2Array)[river_at]
	var dir: Vector2 = (rp["dir"] as PackedVector2Array)[river_at]
	var side := Vector2(-dir.y, dir.x)
	var hw: float = (rp["hw"] as PackedFloat32Array)[river_at]
	var bank := pos + side * (hw + 3.0)
	var start := Vector3(bank.x, _ground(bank.x, bank.y) + 0.5, bank.y)
	var boat_at := pos + side * maxf(hw - 3.0, 0.0)
	var bpos := Vector3(boat_at.x, WaterLayout.surface_at(boat_at.x, boat_at.y) + 0.3, boat_at.y)
	await L.tp(start, Lib.yaw_to(start, bpos))
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"skiff", bpos, atan2(-dir.x, -dir.y))
	vm._count_fixed()
	await L.f(20)
	await shot("skiff_0")
	if car == null or not await _enter(car):
		note("skiff: not seated (label '%s')" % L.fg.button_label(&"interact"))
		if car != null:
			vm._release(car)
		return
	var gas := L.fg.press(5, &"move_forward")
	var p0 := car.global_position
	for k in 3:
		await L.secs(2.5)
		await shot("skiff_%d" % (k + 1))
	L.fg.up_all()
	note("skiff on the river: GAS %s, moved %.0f m, y %.2f, water %.2f" % [gas, Lib.flat(car.global_position, p0), car.global_position.y, WaterLayout.surface_at(car.global_position.x, car.global_position.z)])
	await L.press(&"interact")
	await L.f(20)
	vm._release(car)


# ---------------------------------------------------------------------------------------------------------------------- w144: prove it in play

func _amp() -> void:
	_size_ok("amp")
	if play == null:
		play = Play.new(self)
	await play.amp()


func _job() -> void:
	_size_ok("job")
	if play == null:
		play = Play.new(self)
	await play.job()


# ---------------------------------------------------------------------------------------------------------------------- w145: a mission fought through

func _jobs() -> void:
	_size_ok("jobs")
	if jplay == null:
		jplay = JobsPlay.new(self)
	await jplay.jobs()


func _mission() -> void:
	_size_ok("mission")
	if mplay == null:
		mplay = MissionPlay.new(self)
	await mplay.mission()
