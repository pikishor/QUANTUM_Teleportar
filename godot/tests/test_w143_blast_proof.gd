extends RefCounted
## WAVE 143 PROOF (score_w142 gap 1: "no frame shows a blast, flame, flash, shake or a burning vehicle"). The real main scene as a phone (844x390, touch HUD, Game.force_touch):
## a tank shell (ord_tank_he), an aircraft bomb (ord_bomb_dumb), a rocket (la_rocket) and a quantum bomb (ord_air_qbomb, the h_quantum QBOMB) go off 18 m in front of the hero, with a
## parked sedan 5 m beside each blast. For each blast the test reads, and (C_SHOTS set, under xvfb) saves a frame at 0, 1, 2, 3 and 4 s:
##   fireball  a pooled fireball slot is alive the frame after
##   flash     BlastFx.flashes_made went up (the screen whitened)
##   shake     FX.shake_amount > 0.2 the frame after
##   fire      the blast leaves its own burning field where it went off, a burning field is alive 2 s later and the fire SPREAD (BlastOps.fire_spread_n went up) within 4 s
##   car       the sedan beside it burns: a fuse lit or its damage state >= 2 with a flame tongue on it (BlastFx.flame_ons), or it blew up into a burning husk (CarFx wreck fire)
## Fail-first: on origin/main the quantum bomb leaves no fire at all (BlastTable.fire_of took only fire / plasma blasts, its note says "A QUANTUM FIREBALL THAT SPREADS FIRE"),
## and BlastFx.flame_ons does not exist (compile error).
## Run: tools/test.sh tests/test_w143_blast_proof.gd                       (checks only, headless)
##      C_Q=0|1 C_SHOTS=<dir> xvfb-run godot --rendering-method mobile ... res://tests/runner.tscn -- --test=res://tests/test_w143_blast_proof.gd   (checks + frames)

const TIMEOUT_SECONDS := 220
const Audit := preload("res://tests/touch_audit_lib.gd")
const BLASTS: Array[StringName] = [&"ord_tank_he", &"ord_bomb_dumb", &"la_rocket", &"ord_air_qbomb"]
const NAMES := {&"ord_tank_he": "tank_shell", &"ord_bomb_dumb": "bomb", &"la_rocket": "rocket", &"ord_air_qbomb": "quantum_bomb"}
var A: Audit
var _p: Player
var _shots := ""
var _tag := "LOW"
var _wanted: Array[Node] = []


func run(h: Node) -> void:
	A = Audit.new()
	var ok := await A.boot(h, "w143bp")
	TestLib.check(ok, "the phone scene boots")
	if not ok:
		await A.shutdown()
		return
	var q := int(OS.get_environment("C_Q")) if OS.get_environment("C_Q") != "" else 0
	Game.set_quality(q)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	_tag = ["LOW", "MED", "HIGH"][clampi(q, 0, 2)]
	_shots = OS.get_environment("C_SHOTS")
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
	TestLib.check(h.get_tree().root.size == Vector2i(844, 390), "the window is the 844x390 phone (%s)" % str(h.get_tree().root.size))
	Sfx.muted = true
	_p = Game.player as Player
	TestMode.god = true
	_p.max_hp = 1.0e6
	_p.hp = 1.0e6
	Game.state = &"play"
	(Game.enemies as EnemyManager).clear()
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	if AlienWorld.instance != null:
		AlienWorld.instance.ambient_enabled = false
	_wanted = h.get_tree().root.find_children("*", "Wanted", true, false)
	for w: Node in _wanted:                          # a clear view of each blast: no patrol, roadblock or hunter drone answers the blasts (the heat they raise) in front of the camera
		w.set_process(false)
		w.set_physics_process(false)
	AirArms.ensure_blast(&"ord_air_qbomb")
	await A.frames(4)
	var fwd := -Game.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var spot := _p.global_position + fwd * 18.0
	spot.y = BlastFx.ground_y(spot + Vector3(0.0, 3.0, 0.0))
	var vm := Game.vehicles as VehicleManager
	var ops := BlastOps.shared(h.get_tree())
	var fx := BlastFx.shared()
	TestLib.check(vm != null and ops != null and fx != null, "vehicles, blast ops and blast fx are there")
	if vm == null or ops == null or fx == null:
		await A.shutdown()
		return
	var rows: Array[String] = []
	for id: StringName in BLASTS:
		_clear(ops)
		for v: Vehicle in vm.list.duplicate():           # set-up: no parked or passing car between the camera and the blast (only the test's own sedan stands there)
			if is_instance_valid(v) and v != _p.vehicle and (v.global_position.distance_to(spot) < 30.0 or v.global_position.distance_to(_p.global_position) < 12.0):
				vm._release(v)
		vm._clear_wrecks()
		await A.frames(3)
		vm._fixed_n += 1
		var car := vm.spawn_parked(&"sedan", spot + side * 5.0, atan2(-fwd.x, -fwd.z) + PI * 0.5)
		vm._count_fixed()
		await A.frames(3)
		var e := BlastTable.entry(id)
		var r := float(e["radius"]) * BlastTable.radius_amp(e)
		FX.shake_amount = 0.0
		var f0 := fx.flashes_made
		var fo0 := fx.flame_ons
		var sp0 := ops.fire_spread_n
		BlastTable.apply(id, spot, _p, {"by_hero": true})
		await A.frames(1)
		var shake := FX.shake_amount
		var s: Variant = _latest_slot()
		var ball := s != null and float(s.fire_size) > 0.0
		var flash := fx.flashes_made > f0
		var own_fire := false                            # the blast's OWN burning field, at its point (the sedan's explosion 5 m away lights one of its own)
		for z: Dictionary in ops._zones:
			if StringName(z["kind"]) == &"fire" and int(z.get("gen", 0)) == 0 and (z["pos"] as Vector3).distance_to(spot) < 0.5:
				own_fire = true
		await _shot(id, 0)
		var fires_2s := 0
		var burning := false
		var husk := false
		for sec in range(1, 5):
			await A.tree.create_timer(1.0, false).timeout              # one second of game time
			Game.heat = 0.0
			if sec == 2:
				fires_2s = ops.fire_count()
			if is_instance_valid(car) and (car.fuse >= 0.0 or car.dmg_state >= 2 or car.dead):
				burning = true
			if is_instance_valid(car) and car.dead and car.wreck:
				husk = true
			await _shot(id, sec)
		var spread := ops.fire_spread_n - sp0
		var tongues := fx.flame_ons - fo0
		var row := "%s: r %.1f fireball %s (%.1f m) flash %s shake %.2f own fire %s fires@2s %d spread +%d car burning %s husk %s flame tongues +%d" % [NAMES[id], r, ball, float(s.fire_size) if s != null else 0.0,
				flash, shake, own_fire, fires_2s, spread, burning, husk, tongues]
		rows.append(row)
		print("  w143 proof ", _tag, " ", row)
		TestLib.check(ball, "%s: a pooled fireball goes up (%s)" % [NAMES[id], row])
		TestLib.check(flash, "%s: the screen flashes" % NAMES[id])
		TestLib.check(shake >= 0.2, "%s: the camera shakes (%.2f)" % [NAMES[id], shake])
		TestLib.check(own_fire, "%s: the blast itself leaves a burning field where it went off [old fails for the quantum bomb]" % NAMES[id])
		TestLib.check(fires_2s >= 1, "%s: a burning field is alive 2 s later (%d) [old fails for the quantum bomb]" % [NAMES[id], fires_2s])
		TestLib.check(spread >= 1, "%s: the fire spreads to the ground next to it (+%d)" % [NAMES[id], spread])
		TestLib.check(burning and (tongues >= 1 or husk), "%s: the sedan 5 m away burns (%s): a flame tongue on it in the fire (+%d) or blown up into a burning husk (%s)" % [NAMES[id], burning, tongues, husk])
		if is_instance_valid(car) and not car.dead:
			vm._release(car)
		vm._clear_wrecks()                                  # the husk does not stand in the next blast's frames
	_clear(ops)
	for w: Node in _wanted:
		w.set_process(true)
		w.set_physics_process(true)
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = true
	await A.shutdown()


func _shot(id: StringName, sec: int) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	var img := A.root.get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.save_jpg("%s/%s_%s_%ds.jpg" % [_shots, _tag, NAMES[id], sec], 0.82)


func _clear(ops: BlastOps) -> void:
	Game.heat = 0.0
	(Game.enemies as EnemyManager).clear()
	if AlienWorld.instance != null:
		AlienWorld.instance.clear_all()
	if NearTraffic.instance != null:
		NearTraffic.instance.reset()
	if RoadTraffic.instance != null:
		RoadTraffic.instance.reset()
	for w: Node in _wanted:
		if w.has_method(&"reset"):
			w.call(&"reset")
	ops.reset()
	BlastFx.shared().reset()
	if FX.explosions != null:
		FX.explosions.call(&"clear")
	FX.shake_amount = 0.0


func _latest_slot() -> Variant:
	var pool: Node = FX.explosions
	if pool == null:
		return null
	var best: Variant = null
	for s: Variant in pool.get(&"slots"):
		if s.active and (best == null or s.serial > best.serial):
			best = s
	return best
