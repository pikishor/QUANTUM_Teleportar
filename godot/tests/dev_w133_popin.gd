extends RefCounted
## w133-popin ROAMING PROBE (not in the suite): the real main scene at 844x390, Game.force_touch, reward cards on, and the hero roams by REAL fingers only
## (InputEventScreenTouch / InputEventScreenDrag through Input.parse_input_event, tests/w116_fingers.gd): WALK (stick), DRIVE (ENTER, GAS, the stick steers along the road),
## FLY LOW / FLY HIGH (FLY chip, JUMP climbs, the stick flies on). tests/popin_lib.gd lists every object that appears, vanishes or swaps its mesh ON SCREEN within its
## visible range, with its family, distance and size.
##   W133_MODES=walk,drive,low,high W133_Q=0 W133_SECS=25 tools/test.sh tests/dev_w133_popin.gd
## (W133_SHOTS=<dir> in a rendering run (godot without --headless) also saves the frame before and after each pop with the spot marked.)

const TIMEOUT_SECONDS := 140
const L := preload("res://tests/popin_lib.gd")
const F := preload("res://tests/w116_fingers.gd")

var host: Node
var tree: SceneTree
var fg
var lib
var p: Player
var t0 := 0.0
var summary: Array[String] = []
var shots := ""
var strip := int(OS.get_environment("W133_STRIP"))      ## > 0: a rendering run saves every `strip`-th frame (no pop scan)
var _prev_img: Image
var _saved := 0


func _f(n: int) -> void:
	for i in n:
		await tree.physics_frame


func run(h: Node) -> void:
	host = h
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	var q := int(OS.get_environment("W133_Q")) if OS.get_environment("W133_Q") != "" else 0
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(10)
	var res := (OS.get_environment("W133_RES") if OS.get_environment("W133_RES") != "" else "844x390").split("x")
	tree.root.size = Vector2i(int(res[0]), int(res[1]))
	shots = OS.get_environment("W133_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	Game.set_quality(q)
	Game.state = &"play"
	CrateReveal._quiet = 0
	p = Game.player as Player
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	TestMode.set_weather("CLEAR")
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(12.0)
	fg = F.new(host)
	if fg.tc != null:
		fg.tc.controls_on = true
	lib = L.new(tree.root)
	var secs := float(OS.get_environment("W133_SECS")) if OS.get_environment("W133_SECS") != "" else 25.0
	var modes := (OS.get_environment("W133_MODES") if OS.get_environment("W133_MODES") != "" else "walk,drive,low,high").split(",")
	for m in modes:
		await call("_" + m, secs)
		fg.up_all()
		await _f(10)
	print("W133 SUMMARY q=%d" % q)
	for s in summary:
		print("  ", s)
	TestLib.check(true, "probe ran")


func _road(i: int) -> float:
	return CityLayout.road_center(i)


func _roam(tag: String, secs: float, drive: Callable) -> void:
	_saved = 0
	_prev_img = null
	lib.events.clear()
	lib.state.clear()
	lib.scans = 0
	var t := 0.0
	var start := p.global_position if p.vehicle == null else (p.vehicle as Node3D).global_position
	var k := 0
	while t < secs:
		drive.call(t)
		await _f(1)
		t += 1.0 / float(Engine.physics_ticks_per_second)
		k += 1
		if strip > 0:
			if k % strip == 0:
				await RenderingServer.frame_post_draw
				tree.root.get_texture().get_image().save_png("%s/%s_strip_%03d.png" % [shots, tag, k / strip])
			continue
		if k % 3 == 0:
			var n0: int = lib.events.size()
			lib.scan(t)
			if shots != "":
				await _shoot(tag, n0)
	var end := p.global_position
	var dist := Vector2(start.x, start.z).distance_to(Vector2(end.x, end.z))
	var cats: Dictionary = lib.by_cat()
	var line := "%s: %.0f s, %.0f m (%.1f m/s), height %.0f, pops %d (%.1f / min) %s" % [tag, secs, dist, dist / secs, end.y - TerrainHeight.height_at(end.x, end.z), lib.events.size(), lib.events.size() * 60.0 / secs, str(cats)]
	print("W133 ", line)
	summary.append(line)
	for e in lib.events:
		print("   POP ", L.fmt(e))


func _place(pos: Vector3, yaw: float) -> void:
	for i in 4:
		p.teleport_to(pos)
		p.velocity = Vector3.ZERO
		await _f(8)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.1)
	await _f(60)


# --- walk: north along a core road, the stick held forward
func _walk(secs: float, at := Vector3.INF, yaw := 0.0, tag := "walk") -> void:
	if at == Vector3.INF:
		at = Vector3(_road(12) + 7.0, 1.0, 300.0)       # yaw 0 looks -z
	at.y = TerrainHeight.height_at(at.x, at.z) + 1.0
	await _place(at, yaw)
	await _roam(tag, secs, func(_t: float) -> void:
		fg.stick(Vector2(0.0, -1.0)))
	fg.stick(Vector2.ZERO)


# --- drive: a sport car east along a road from the core out of the city, GAS held, the stick keeps the heading
func _drive(secs: float) -> void:
	var vm := Game.vehicles as VehicleManager
	var z := _road(13) + CityLayout.LANE
	await _place(Vector3(200.0, 1.0, z + 6.0), -PI * 0.5)
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sport", Vector3(206.0, 0.5, z), -PI * 0.5)
	vm._count_fixed()
	await _f(10)
	if car == null:
		summary.append("drive: no car")
		return
	p.teleport_to(car.global_position + Vector3(0.0, 0.2, 3.5))
	await _f(20)
	for i in 180:
		if fg.button_label(&"interact") == "ENTER":
			break
		await _f(1)
	fg.press(6, &"interact")
	await _f(4)
	fg.up(6)
	await _f(20)
	if p.vehicle != car:
		summary.append("drive: not seated (%s)" % fg.button_label(&"interact"))
		return
	var gas_ok: bool = fg.press(5, &"move_forward")
	print("W133 drive seated, GAS on screen ", gas_ok, " at ", fg.button(&"move_forward"))
	await _roam("drive", secs, func(_t: float) -> void:
		var fwd := -car.global_transform.basis.z
		var want := Vector3(1.0, 0.0, 0.0)
		var err := fwd.signed_angle_to(want, Vector3.UP)
		var lat := (car.global_position.z - z)
		var steer := clampf(-err * 2.0 + lat * 0.06, -1.0, 1.0)
		fg.stick(Vector2(-steer, 0.0) if absf(steer) > 0.05 else Vector2(0.01, 0.0)))
	fg.up(5)
	fg.stick(Vector2.ZERO)
	fg.press(5, &"move_back")
	await _f(90)
	fg.up(5)
	for i in 3:
		if p.vehicle == null:
			break
		fg.press(6, &"interact")
		await _f(4)
		fg.up(6)
		await _f(30)


func _fly(tag: String, secs: float, alt: float, at := Vector3.INF, yaw := 0.0) -> void:
	if at == Vector3.INF:
		at = Vector3(_road(12), 1.0, 600.0)
	at.y = TerrainHeight.height_at(at.x, at.z) + 1.0
	await _place(at, yaw)
	WeaponDefs.hero_mode = true                        # set-up: the snake flight is open (as HERO MODE gives it)
	var fly_ok := false
	for k in 3:
		fg.press(1, &"jump")
		for i in 40:
			await _f(1)
			if fg.button(&"fly") != Vector2.INF:
				break
		fg.up(1)
		fly_ok = fg.press(2, &"fly")
		if fly_ok:
			break
		await _f(40)
	await _f(6)
	fg.up(2)
	await _f(20)
	print("W133 fly: FLY on screen ", fly_ok, " flying ", p.snake.mode)
	await _roam(tag, secs, func(_t: float) -> void:
		p.snake.energy = SnakePower.max_energy()
		var h := p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z)
		if h < alt and not fg.held.has(1):
			fg.press(1, &"jump")
		elif h >= alt and fg.held.has(1):
			fg.up(1)
		fg.stick(Vector2(0.0, -1.0)))
	fg.up(1)
	fg.stick(Vector2.ZERO)


func _low(secs: float) -> void:
	await _fly("fly_low", secs, 25.0)


func _high(secs: float) -> void:
	await _fly("fly_high", secs, 140.0)


# --- the country: a town east of the city (IRON HOLLOW 1470, -470), walked into, flown over low and high
func _cwalk(secs: float) -> void:
	await _walk(secs, Vector3(1250.0, 0.0, -470.0), -PI * 0.5, "country_walk")


func _clow(secs: float) -> void:
	await _fly("country_low", secs, 30.0, Vector3(1000.0, 0.0, -470.0), -PI * 0.5)


func _chigh(secs: float) -> void:
	await _fly("country_high", secs, 140.0, Vector3(900.0, 0.0, -1120.0), -PI * 0.5)


## The frame before and the frame of the pop side by side, every new pop marked with a red box (only in a rendering run with W133_SHOTS).
func _shoot(tag: String, n0: int) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	if lib.events.size() > n0 and _prev_img != null and _saved < 60:
		var w := img.get_width()
		var hgt := img.get_height()
		var pair := Image.create(w * 2, hgt, false, img.get_format())
		pair.blit_rect(_prev_img, Rect2i(0, 0, w, hgt), Vector2i.ZERO)
		pair.blit_rect(img, Rect2i(0, 0, w, hgt), Vector2i(w, 0))
		var names := []
		for i in range(n0, lib.events.size()):
			var e: Dictionary = lib.events[i]
			var cam := tree.root.get_viewport().get_camera_3d()
			var sp := cam.unproject_position(e["pos"]) * (float(w) / float(tree.root.get_visible_rect().size.x))
			var half := clampf(float(e["px"]) * hgt / 540.0, 6.0, 120.0)
			for off in [0, w]:
				var rc := Rect2i(int(sp.x - half) + off, int(sp.y - half), int(half * 2.0), int(half * 2.0))
				for edge in [Rect2i(rc.position.x, rc.position.y, rc.size.x, 2), Rect2i(rc.position.x, rc.end.y - 2, rc.size.x, 2), Rect2i(rc.position.x, rc.position.y, 2, rc.size.y), Rect2i(rc.end.x - 2, rc.position.y, 2, rc.size.y)]:
					pair.fill_rect(edge.intersection(Rect2i(0, 0, w * 2, hgt)), Color(1, 0, 0))
			names.append("%s_%s_%dm" % [e["kind"], e["cat"], int(e["d"])])
		var fn := "%s/%s_%03d_%05.1fs_%s.png" % [shots, tag, _saved, lib.events[n0]["t"], str(names[0])]
		pair.save_png(fn)
		_saved += 1
	_prev_img = img


func _ctown(secs: float) -> void:
	await _fly("country_town", secs, 30.0, Vector3(1210.0, 0.0, -470.0), -PI * 0.5)
