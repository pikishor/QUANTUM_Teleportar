extends RefCounted
## w133-critic ROAMING REVIEW PROBE (not a suite test). The real main scene as a phone (Game.force_touch, reward cards on, 1200x540), REAL fingers only (tests/w116_fingers.gd):
## city walk (stick + look swipes), city drive out to the outskirts (USE, GAS, stick), the airport apron on foot and a helicopter flight (UP, stick), the countryside by snake
## flight low and high and on foot. Watches at once: tests/identity_watch_w133.gd (kind / colour / look changes in view), tests/popin_lib.gd (geometry appearing / vanishing /
## swapping on screen) and, on top, every car / person / aircraft that APPEARS or VANISHES in view (frustum, not behind fog) with its distance: the gap between the two builders.
##   C_Q=0 C_SCALE=1.0 C_PHASES=cwalk,drive,apron,heli,clow,chigh,cfoot godot --headless --path . res://tests/runner.tscn -- --test=res://tests/dev_w133_critic.gd --timeout=2400
## C_SHOTS=<dir> in a rendering run saves a frame every 4 s and at each close appear / change.
## Set-up moves (teleport to a phase start, a car / helicopter set beside the hero) are set-up; every control is a finger.

const TIMEOUT_SECONDS := 2400
const Fingers := preload("res://tests/w116_fingers.gd")
const Watch := preload("res://tests/identity_watch_w133.gd")
const L := preload("res://tests/popin_lib.gd")
const CLOSE_M := 90.0                  ## an appear / vanish in view nearer than this is logged as a POP (people 45 m)

var host: Node
var tree: SceneTree
var fg
var w
var lib
var p: Player
var shots := ""
var _shot_t := 0.0
var _shot_n := 0
var phase := ""
var pops: Array[Dictionary] = []       ## {t, phase, cls, kind, rep, d}
var _cars_prev := {}                   ## track id -> [inview, pos, kind, rep]
var _air_prev := {}                    ## flight id -> [inview, pos, kind]
var _ppl_prev := {}
var _lines: Array[String] = []
var clock := 0.0
var _scan_k := 0
var _quiet := false


func _fog_clear(d: float) -> bool:
	lib.cam = w.cam
	return lib.clear_of_fog(d) >= L.MIN_CLEAR


func _vis(pos: Vector3) -> bool:
	return w.in_view(pos) and _fog_clear(w.cam.global_position.distance_to(pos))


func _pop(cls: String, kind: String, what: String, rep: String, pos: Vector3) -> void:
	if _quiet:
		return
	var d: float = w.cam.global_position.distance_to(pos)
	var lim := 45.0 if cls == "person" else CLOSE_M
	if d > lim:
		return
	if lib.occluded(pos + Vector3(0, 1.0, 0), 1.0, null):
		return
	pops.append({"t": snappedf(clock, 0.1), "phase": phase, "cls": cls, "kind": kind, "what": what, "rep": rep, "d": snappedf(d, 0.1), "at": pos.snapped(Vector3.ONE)})
	if shots != "":
		_shot_t = 99.0


func _diff() -> void:
	var now := {}
	for t: Dictionary in w._cars:
		now[int(t["id"])] = [_vis(t["pos"]), t["pos"], t["kind"], t["rep"]]
		if not _cars_prev.has(int(t["id"])) and bool(now[int(t["id"])][0]):
			_pop("car", t["kind"], "appear", t["rep"], t["pos"])
	for id in _cars_prev.keys():
		if not now.has(id) and bool(_cars_prev[id][0]):
			_pop("car", _cars_prev[id][2], "vanish", _cars_prev[id][3], _cars_prev[id][1])
	_cars_prev = now
	var nowa := {}
	var at := AirTraffic.instance
	if at != null and is_instance_valid(at):
		for f: AirTraffic.Flight in at.flights:
			var n: Node3D = null
			if f.vehicle != null and is_instance_valid(f.vehicle) and f.vehicle.is_visible_in_tree():
				n = f.vehicle
			elif f.node != null and is_instance_valid(f.node) and f.node.is_visible_in_tree():
				n = f.node
			if n == null:
				continue
			nowa[f.id] = [_vis(n.global_position), n.global_position, String(f.kind)]
			if not _air_prev.has(f.id) and bool(nowa[f.id][0]):
				_pop("air", String(f.kind), "appear", "flight", n.global_position)
	for id in _air_prev.keys():
		if not nowa.has(id) and bool(_air_prev[id][0]):
			_pop("air", _air_prev[id][2], "vanish", "flight", _air_prev[id][1])
	_air_prev = nowa
	var nowp := {}
	for i in w._people.keys():
		var pr: Dictionary = w._people[i]
		nowp[i] = [_vis(pr["pos"]), pr["pos"], pr["rep"]]
		if not _ppl_prev.has(i) and bool(nowp[i][0]):
			_pop("person", "-", "appear", pr["rep"], pr["pos"])
		elif _ppl_prev.has(i) and (_ppl_prev[i][1] as Vector3).distance_to(pr["pos"]) > 4.0 and bool(nowp[i][0]):
			_pop("person", "-", "jump-in", pr["rep"], pr["pos"])
	for i in _ppl_prev.keys():
		if not nowp.has(i) and bool(_ppl_prev[i][0]):
			_pop("person", "-", "vanish", _ppl_prev[i][2], _ppl_prev[i][1])
	_ppl_prev = nowp


func _secs(s: float, act := Callable(), scaled := true) -> void:
	if scaled:
		s *= float(OS.get_environment("C_SCALE")) if OS.get_environment("C_SCALE") != "" else 1.0
	var t0 := Time.get_ticks_msec()
	var last := t0
	var gt := 0.0
	while gt < s:
		await tree.process_frame
		var now := Time.get_ticks_msec()
		var dt := minf(float(now - last) / 1000.0, 0.1) * Engine.time_scale
		last = now
		gt += dt
		clock += dt
		var nc: int = w.changes.size()
		w.step(dt)
		if w.cam != null:
			_diff()
		_scan_k += 1
		if _scan_k % 3 == 0:
			lib.scan(clock)
		if w.changes.size() > nc and shots != "":
			_shot_t = 99.0
		if act.is_valid():
			act.call(gt)
		if shots != "":
			_shot_t += dt
			if _shot_t >= 4.0:
				_shot_t = 0.0
				await RenderingServer.frame_post_draw
				_shot_n += 1
				tree.root.get_texture().get_image().save_png("%s/%03d_%s_%05.1f.png" % [shots, _shot_n, phase, clock])


func _place(pos: Vector3, yaw: float) -> void:
	if p.vehicle != null:
		(Game.vehicles as VehicleManager).exit_vehicle()                       # set-up between phases (a flying helicopter cannot be left by USE)
		await _secs(0.5, Callable(), false)
	_quiet = true
	pos.y = TerrainHeight.height_at(pos.x, pos.z) + 1.0
	for i in 4:
		p.teleport_to(pos)
		p.velocity = Vector3.ZERO
		await _secs(0.2, Callable(), false)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.1)
	await _secs(3.0, Callable(), false)
	_quiet = false
	_cars_prev.clear()
	_air_prev.clear()
	_ppl_prev.clear()


func _mark(tag: String) -> void:
	phase = tag
	_lines.append("PHASE %s start t=%.0f changes=%d pops=%d geo=%d" % [tag, clock, w.changes.size(), pops.size(), lib.events.size()])


func _enter(v: Vehicle) -> bool:
	p.teleport_to(v.global_position + v.global_transform.basis.x * 2.6 + Vector3(0, 0.5, 0))
	await _secs(0.8, Callable(), false)
	for i in 60:
		if fg.button_label(&"interact") == "ENTER":
			break
		await _secs(0.05, Callable(), false)
	for i in 3:
		fg.press(6, &"interact")
		await _secs(0.15, Callable(), false)
		fg.up(6)
		await _secs(1.0, Callable(), false)
		if p.vehicle == v:
			return true
	return p.vehicle == v


func _leave() -> void:
	fg.up_all()
	for i in 3:
		if p.vehicle == null:
			return
		fg.press(6, &"interact")
		await _secs(0.15)
		fg.up(6)
		await _secs(1.2)


func run(h: Node) -> void:
	host = h
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	tree.root.size = Vector2i(1200, 540)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	var q := int(OS.get_environment("C_Q")) if OS.get_environment("C_Q") != "" else 0
	Game.set_quality(q)
	await TestLib.frames(host, 30)
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	if OS.get_environment("C_NOON") != "" and Game.world is City and (Game.world as City).day_night != null:
		(Game.world as City).day_night.frozen = true
		(Game.world as City).day_night.set_hour(12.0)
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	p = Game.player as Player
	fg = Fingers.new(host)
	if fg.tc != null:
		fg.tc.controls_on = true
	w = Watch.new(tree)
	lib = L.new(tree.root)
	var vm := Game.vehicles as VehicleManager
	var phases := (OS.get_environment("C_PHASES") if OS.get_environment("C_PHASES") != "" else "cwalk,drive,apron,heli,clow,chigh,cfoot").split(",")
	for ph in phases:
		_mark(ph)
		match ph:
			"cwalk":                                                        # the market / core streets on foot, look swipes left and right
				await _place(Vector3(CityLayout.road_center(12) + 7.0, 0, 300.0), 0.0)
				await _secs(120.0, func(t: float) -> void:
					fg.stick(Vector2(0.0, -1.0))
					if fmod(t, 7.0) < 0.04 and t > 1.0:
						fg.look(260.0 if int(t / 7.0) % 2 == 0 else -300.0, 0.0, 6))
			"drive":                                                        # a car east along road 13 from the core out past the city edge, GAS held
				var z := CityLayout.road_center(13) + CityLayout.LANE
				await _place(Vector3(200.0, 0, z + 6.0), -PI * 0.5)
				vm._fixed_n += 1
				var car := vm.spawn_parked(&"sedan", Vector3(206.0, 0.5, z), -PI * 0.5)
				vm._count_fixed()
				await _secs(0.5)
				if car == null or not await _enter(car):
					_lines.append("drive: not seated")
					continue
				fg.press(5, &"move_forward")
				await _secs(170.0, func(_t: float) -> void:
					if not is_instance_valid(car):
						return
					var fwd := -car.global_transform.basis.z
					var err := fwd.signed_angle_to(Vector3(1, 0, 0), Vector3.UP)
					var steer := clampf(-err * 2.0 + (car.global_position.z - z) * 0.06, -1.0, 1.0)
					fg.stick(Vector2(-steer, 0.0) if absf(steer) > 0.05 else Vector2(0.01, 0.0)))
				_lines.append("drive ended at %s" % str(car.global_position.snapped(Vector3.ONE)) if is_instance_valid(car) else "drive: car gone")
				await _leave()
			"apron":                                                        # the airport gates on foot, the view swept around
				var at := AirTraffic.instance
				if at == null:
					_lines.append("apron: no air traffic")
					continue
				var st: Vector3 = Airport.to_world(at.flights[0].stand)
				await _place(st + Vector3(50, 0, 40), 0.0)
				await _secs(90.0, func(t: float) -> void:
					fg.stick(Vector2(0.0, -0.5) if fmod(t, 20.0) < 8.0 else Vector2.ZERO)
					if fmod(t, 5.0) < 0.04:
						fg.look(300.0, 0.0, 6))
			"heli":                                                         # a helicopter from the apron, UP then the stick forward over the airport and out
				var heli := vm.spawn_parked(&"heli", p.global_position + Vector3(8, 0, 0), 0.0)
				await _secs(0.5)
				if heli == null or not await _enter(heli):
					_lines.append("heli: not seated")
					continue
				fg.press(1, &"jump")
				await _secs(6.0)
				fg.up(1)
				await _secs(140.0, func(t: float) -> void:
					var hh := p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z)
					if hh < 40.0 and not fg.held.has(1):
						fg.press(1, &"jump")
					elif hh > 70.0 and fg.held.has(1):
						fg.up(1)
					fg.stick(Vector2(0.45 if fmod(t, 30.0) > 22.0 else 0.0, -0.8)))
				fg.up_all()
				_lines.append("heli ended at %s" % str(p.global_position.snapped(Vector3.ONE)))
				await _leave()
			"clow", "chigh":                                                # snake flight over the countryside east of the city
				await _place(Vector3(1000.0, 0, -470.0) if ph == "clow" else Vector3(900.0, 0, -1120.0), -PI * 0.5)
				WeaponDefs.hero_mode = true
				for k in 3:
					fg.press(1, &"jump")
					await _secs(0.7)
					fg.up(1)
					if fg.press(2, &"fly"):
						await _secs(0.2)
						fg.up(2)
						break
					await _secs(0.8)
				var alt := 30.0 if ph == "clow" else 140.0
				await _secs(110.0, func(t: float) -> void:
					p.snake.energy = SnakePower.max_energy()
					var hh := p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z)
					if hh < alt and not fg.held.has(1):
						fg.press(1, &"jump")
					elif hh >= alt and fg.held.has(1):
						fg.up(1)
					fg.stick(Vector2(0.3 if fmod(t, 25.0) > 20.0 else 0.0, -1.0)))
				fg.up_all()
				_lines.append("%s ended at %s mode %s" % [ph, str(p.global_position.snapped(Vector3.ONE)), str(p.snake.mode)])
			"cfoot":                                                        # a country town on foot
				await _place(Vector3(1250.0, 0, -470.0), -PI * 0.5)
				await _secs(80.0, func(t: float) -> void:
					fg.stick(Vector2(0.0, -1.0))
					if fmod(t, 9.0) < 0.04 and t > 1.0:
						fg.look(-280.0, 0.0, 6))
		fg.up_all()
	print("W133C q=%d total %.0f s" % [q, clock])
	for s in _lines:
		print("W133C ", s)
	print(w.report("W133C Q%d" % q, 60))
	var by := {}
	for e: Dictionary in pops:
		var k := "%s %s %s/%s" % [e["phase"], e["cls"], e["what"], e["rep"]]
		by[k] = int(by.get(k, 0)) + 1
	print("W133C POPS (appear / vanish in view, cars and aircraft < %d m, people < 45 m) %d: %s" % [CLOSE_M, pops.size(), str(by)])
	var hist := {}
	for e: Dictionary in pops:
		var hk := "%s %s/%s %02d-%02d m" % [e["cls"], e["what"], e["rep"], int(e["d"] / 10.0) * 10, int(e["d"] / 10.0) * 10 + 10]
		hist[hk] = int(hist.get(hk, 0)) + 1
	var hks := hist.keys()
	hks.sort()
	for hk in hks:
		print("W133C HIST %s: %d" % [hk, hist[hk]])
	print("W133C RATE pops in view %.1f / min" % (pops.size() * 60.0 / maxf(clock, 1.0)))
	var n := 0
	for e: Dictionary in pops:
		if n < 80:
			print("W133C   POP t=%.1f %s %s %s %s %s d=%.1f at %s" % [e["t"], e["phase"], e["cls"], e["kind"], e["what"], e["rep"], e["d"], str(e["at"])])
		n += 1
	print("W133C GEO pops %d by cat %s" % [lib.events.size(), str(lib.by_cat())])
	n = 0
	for e in lib.events:
		if n < 80:
			print("W133C   GEO ", L.fmt(e))
		n += 1
	fg.up_all()
	TestLib.check(true, "probe ran")
