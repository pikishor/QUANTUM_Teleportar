extends RefCounted
## w148-play THE SECOND WEAPON VERB AND THE ENEMY THAT FORCES IT (score_w146: "no new weapon or enemy behaviour; still the shoot-and-run loop"). The real main scene as a phone
## (844x390), REAL touch events only (tests/touch_audit_lib.gd).
##   P1 a frame at rest has no PULSE disc (the owner's circles); with a warded Vael near, the disc is there
##   P2 [old fails] FIRE held on a warded trooper for 4 s: the ward takes it, his health is untouched
##   P3 [old fails] a finger on PULSE: his ward is down, he is stopped and thrown; then FIRE hurts him
##   P4 a warded trooper takes no cover and walks in (from 22 m he is under 12 m within 6 s)
##   P5 the wanted response wards every third plain trooper from heat 2, never more than the tier's cap
##   P6 a helicopter: PULSE (in MORE) reads WARP and jumps the craft 80 m or more ahead
##   P7 [old fails] a blind walker backs off no more: one step inside and one outside his 22 m stand-off move the same way (the "a hunter stood stuck" fault; W148S_OLD=1)
## W148P_OLD=1 (no pulse, no wards): P2 to P6 fail. Frames: C_SHOTS=<dir> under xvfb (w148_pulse_*.jpg), C_Q=0|1|2.
## Run: tools/test.sh tests/test_w148_pulse.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
var a
var p: Player
var em: EnemyManager
var shots := ""


func _shot(name: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = a.root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w148_pulse_%s.jpg" % [shots, name], 0.9)


func _wait(s: float) -> void:
	await a.host.get_tree().create_timer(s, false).timeout


func _trooper(at: Vector3, ward: bool) -> Drone:
	var d := em.spawn(&"operative", at, true, true)
	if d != null and ward and Pulse.on:
		d.give_ward()
	return d


## Set-up of the aim: the hero and the camera put on the target (the crosshair over its chest), as a look drag would.
func _face(at: Vector3) -> void:
	var to := at - p.global_position
	p.yaw = PlayerUtil.yaw_of(Vector3(to.x, 0.0, to.z).normalized())
	var cam := Game.camera
	var aim := at + Vector3(0.0, 1.1, 0.0) - cam.global_position
	p.camera_rig.reset_view(atan2(-aim.x, -aim.z), atan2(aim.y, Vector2(aim.x, aim.z).length()))


func run(h: Node) -> void:
	a = Audit.new()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var ok: bool = await a.boot(h, "w148pulse")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	var board := (Game.missions as Missions).board
	board.auto_open = false
	board.first_pending = false
	Game.set_quality(int(OS.get_environment("C_Q")) if OS.get_environment("C_Q") != "" else 0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	if Encounters.current != null:
		Encounters.current.enabled = false
	if AlienWorld.instance != null:
		AlienWorld.instance.ambient_enabled = false
		AlienWorld.instance.clear_all()
	var god_was: bool = TestMode.god
	TestMode.god = true
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	em.patrol_groups().clear()
	em.clear()
	Game.heat = 0.0
	p.teleport_to(STREET + Vector3(0, 0.5, 0))
	p.camera_rig.reset_view(-PI * 0.5, -0.05)
	await a.pframes(40)
	TestLib.check(a.hud_button("pulse").is_empty(), "P1 a frame at rest has no PULSE disc")
	await _walker()
	await _ward()
	await _wanted()
	await _warp()
	TestMode.god = god_was
	em.clear()
	await a.shutdown()


func _ward() -> void:
	em.clear()
	var fwd := Vector3(1.0, 0.0, 0.0)
	var d := _trooper(p.global_position + fwd * 22.0, true)
	TestLib.check(d != null, "a warded trooper to fight")
	if d == null:
		return
	_face(d.global_position)
	var d0 := 22.0
	var t0 := 0.0
	while t0 < 6.0 and Vector2(d.global_position.x - p.global_position.x, d.global_position.z - p.global_position.z).length() > 11.0:
		await _wait(0.25)
		t0 += 0.25
	var dn := Vector2(d.global_position.x - p.global_position.x, d.global_position.z - p.global_position.z).length()
	TestLib.check(dn < 12.0, "P4 the warded trooper walks in on the hero: %.0f m -> %.1f m in %.1f s" % [d0, dn, t0])
	await a.pframes(20)
	TestLib.check(not a.hud_button("pulse").is_empty(), "P1 [old fails] with a warded Vael near the PULSE disc is on screen")
	_face(d.global_position)
	await a.pframes(6)
	await _shot("0_ward")
	var hp0 := d.hp
	var ward0 := d.ward_hp
	var fire: Dictionary = a.hud_button("fire")
	if fire.is_empty():
		TestLib.check(false, "FIRE is on screen")
		return
	a.finger_down(a.centre_of(fire), 1)
	var held := 0.0
	var s0 := p.weapon.shots_fired
	while held < 4.0 and not d.dead:
		await _wait(0.2)
		held += 0.2
		_face(d.global_position)
	a.finger_up(1)
	TestLib.check(ward0 > 0.0 and d.ward_hp < ward0 and is_equal_approx(d.hp, hp0),
		"P2 [old fails] %.0f s of FIRE: the ward took it (%.0f -> %.0f), his health is untouched (%.0f -> %.0f)" % [held, ward0, d.ward_hp, hp0, d.hp])
	if d.ward_hp <= 0.0:
		d.give_ward()
	await a.pframes(10)
	_face(d.global_position)
	await a.pframes(4)
	var at0 := d.global_position
	var pu := Pulse.of_hero()
	var tapped: bool = await a.tap_hud("pulse", 4)
	await _shot("1_cast")
	await a.pframes(6)
	TestLib.check(tapped and pu != null and pu.wards_broken == 1 and d.ward_hp <= 0.0 and d.is_disabled() and d.hp < hp0,
		"P3 [old fails] a finger on PULSE: ward down, stopped, hurt (casts %d, wards %d, hp %.0f -> %.0f)" % [pu.casts if pu != null else 0, pu.wards_broken if pu != null else 0, hp0, d.hp])
	await a.pframes(20)
	TestLib.check(d.global_position.distance_to(at0) > 0.8, "P3 [old fails] and thrown (%.1f m)" % d.global_position.distance_to(at0))
	await _shot("2_down")
	var hp1 := d.hp
	a.finger_down(a.centre_of(fire), 1)
	held = 0.0
	while held < 4.0 and not d.dead and d.hp >= hp1:
		await _wait(0.2)
		held += 0.2
		_face(d.global_position)
	a.finger_up(1)
	TestLib.check(d.dead or d.hp < hp1, "P3 with the ward down FIRE hurts him (%.0f -> %.0f)" % [hp1, d.hp])


func _wanted() -> void:
	em.clear()
	var warded := 0
	var made := 0
	for i in 12:
		var d := em.spawn(&"operative", p.global_position + Vector3(60.0 + i * 3.0, 0.0, 0.0), false, true)
		if d == null:
			em.clear()
			continue
		made += 1
		if em.maybe_ward(d, 2.5):
			warded += 1
		if em.warded_count() > EnemyManager.WARD_CAPS[clampi(Game.quality, 0, 2)]:
			warded = 999
		if made % 4 == 0:
			em.clear()
	var low := em.spawn(&"operative", p.global_position + Vector3(60.0, 0.0, 9.0), false, true)
	TestLib.check(warded >= 3 and warded < 999 and not em.maybe_ward(low, 1.0), "P5 [old fails] the wanted response wards some troopers from heat 2, never below it (%d of %d)" % [warded, made])
	em.clear()


func _warp() -> void:
	p.teleport_to(STREET + Vector3(0, 0.5, 0))
	await a.pframes(20)
	var vm := Game.vehicles as VehicleManager
	DemoMenu.spawn_vehicle(&"gunship")
	var v: Vehicle = null
	for o: Vehicle in vm.list:
		if is_instance_valid(o) and o.kind == &"gunship" and (v == null or o.global_position.distance_to(p.global_position) < v.global_position.distance_to(p.global_position)):
			v = o
	if v == null:
		TestLib.check(false, "P6 a helicopter to fly")
		return
	p.global_position = v.global_position + v.global_transform.basis.x * 3.8 + Vector3(0, 0.3, 0)
	await a.until(func() -> bool: return not a.hud_button("interact").is_empty(), 200)
	await a.tap_hud("interact", 6)
	await a.until(func() -> bool: return p.vehicle != null, 120)
	if p.vehicle != v:
		TestLib.check(false, "P6 ENTER boards the helicopter")
		return
	var up: Dictionary = a.hud_button("jump")
	a.finger_down(a.centre_of(up), 1)
	var t := 0.0
	while t < 20.0 and v.global_position.y < 110.0:
		await _wait(0.25)
		t += 0.25
	a.finger_up(1)
	await a.pframes(20)
	if a.hud_button("pulse").is_empty():
		await a.tap_hud("more", 4)
		await a.pframes(4)
	var b: Dictionary = a.hud_button("pulse")
	TestLib.check(not b.is_empty() and str(b.get("label", "")).begins_with("WARP"), "P6 [old fails] in the helicopter the disc in MORE reads WARP (%s)" % str(b.get("label", "none")))
	var from := v.global_position
	await _shot("3_air")
	if not b.is_empty():
		await a.tap_hud("pulse", 4)
		await _wait(0.25)
		await _shot("4_warp")
		await _wait(0.6)
	var moved := Vector2(v.global_position.x - from.x, v.global_position.z - from.z).length()
	TestLib.check(moved > 80.0, "P6 [old fails] WARP jumped the craft %.0f m in under a second" % moved)
	vm.exit_vehicle()
	await a.pframes(10)


## P7 the blind walker's stand-off: the move he chooses one step inside and one step outside 22 m, with no sight of the hero.
func _walker() -> void:
	em.clear()
	var d := em.spawn(&"walker", p.global_position + Vector3(30.0, 0.0, 0.0), true, true) as Specialist
	if d == null:
		TestLib.check(false, "P7 a walker to look at")
		return
	d.los = false
	var dirs: Array[float] = []
	for dist: float in [21.9, 22.1]:
		d._mx = 0.0
		d._mz = 0.0
		d._speed = 0.0
		d._no_los = 0.0
		d._move_walker(0.016, 1.0, 0.0, dist, 2.4)
		dirs.append(d._mx)
	TestLib.check(dirs[0] > 0.0 and dirs[1] > 0.0, "P7 [old fails] a blind walker moves the same way inside and outside 22 m (x %.1f / %.1f): no more stepping to and fro on one spot" % [dirs[0], dirs[1]])
	em.clear()
