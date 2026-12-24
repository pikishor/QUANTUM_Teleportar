extends RefCounted
## w149-play COMBAT: the Vael work together and a kill is seen. The real main scene as a phone (844x390); the boss dome is opened by a REAL finger on the PULSE disc.
##   K1 [old fails] a kill bursts the body into shards over a shock ring and throws it 1 m or more
##   L1 [old fails] SHIELD LINK: of three troopers in a fight the far one ties the other two; a tied body takes a fifth of a blow
##   L2 [old fails] drop the one with the mast: the link breaks and the mates take the whole blow again
##   C1 [old fails] CALL DROP: left alone the caller brings a drop ship that puts two more troopers on the street
##   C2 [old fails] hit him while he signals: the call dies, no ship comes
##   D1 [old fails] BOSS DOME: the elite's health stops at 55 % whatever the blow, the dome rises and gunfire does nothing
##   D2 [old fails] a finger on PULSE close by: the dome is down and he can be hurt again
## W149P_OLD=1 (no spectacle, no squad, no dome): every check above fails.   Frames: C_SHOTS=<dir> under xvfb (w149_combat_*.jpg), C_Q=0|1|2.
## Run: tools/test.sh tests/test_w149_combat.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
var a
var p: Player
var em: EnemyManager
var sq: SquadTactics
var shots := ""


func _shot(name: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = a.root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w149_combat_%s.jpg" % [shots, name], 0.9)


func _wait(s: float) -> void:
	await a.host.get_tree().create_timer(s, false).timeout


## A trooper who holds his spot (set-up: the checks are about the link and the call, not about where he walks).
func _trooper(at: Vector3) -> Drone:
	var d := em.spawn(&"operative", at, true, true)
	if d != null:
		d.max_hp = 4000.0
		d.hp = 4000.0
	return d


func _fresh() -> void:
	em.clear()
	Game.heat = 0.0
	p.hp = p.max_hp
	p.teleport_to(STREET + Vector3(0, 0.5, 0))
	p.camera_rig.reset_view(-PI * 0.5, -0.05)
	await a.pframes(10)


func run(h: Node) -> void:
	a = Audit.new()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var ok: bool = await a.boot(h, "w149combat")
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
	sq = em.squad
	TestLib.check(sq != null, "the squad node stands")
	await a.pframes(30)
	await _kill()
	SquadTactics.force = true
	await _link()
	await _call()
	await _dome()
	SquadTactics.force = false
	TestMode.god = god_was
	await a.shutdown()


func _kill() -> void:
	await _fresh()
	var d := _trooper(STREET + Vector3(9, 0, 0))
	await a.pframes(20)
	var n0: int = Spectacle.shatters
	var from := d.global_position
	d.damage(99999.0, true)
	for i in 4:
		await a.pframes(3)
		await _shot("kill_%d" % i)
	await a.pframes(30)
	var thrown := Vector2(d.global_position.x - from.x, d.global_position.z - from.z).length()
	TestLib.check(Spectacle.shatters - n0 == 1 and thrown >= 1.0, "K1 [old fails] the body burst into shards (%d) and was thrown %.1f m" % [Spectacle.shatters - n0, thrown])


func _link() -> void:
	await _fresh()
	var a1 := _trooper(STREET + Vector3(10, 0, -3))
	var a2 := _trooper(STREET + Vector3(10, 0, 3))
	var far := _trooper(STREET + Vector3(16, 0, 0))
	sq.set("_link_cool", 0.0)
	for i in 90:
		await a.pframes(1)
		if sq.warden != null and sq.mates.size() == 2:
			break
	var w: Drone = sq.warden
	TestLib.check(w != null and sq.mates.size() == 2, "L1a [old fails] one of the three raised the link and tied %d mates (links %d)" % [sq.mates.size(), sq.links])
	if w == null or sq.mates.is_empty():
		TestLib.check(false, "L1 [old fails] a tied body takes a fifth of a blow")
		TestLib.check(false, "L2 [old fails] the link breaks with the warden")
		return
	p.camera_rig.reset_view(-PI * 0.5, -0.02)
	await a.pframes(8)
	await _shot("link")
	var m: Drone = sq.mates[0]
	var before := m.hp
	m.damage(100.0)
	var took := before - m.hp
	TestLib.check(took > 1.0 and took < 30.0, "L1 [old fails] a tied body took %.0f of 100" % took)
	w.damage(999999.0, true)
	for i in 60:
		await a.pframes(1)
		if sq.warden == null:
			break
	before = m.hp
	m.damage(100.0)
	TestLib.check(before - m.hp > 90.0 and sq.breaks >= 1, "L2 [old fails] the warden down: the link broke (%d) and the mate took %.0f of 100" % [sq.breaks, before - m.hp])
	var _u := [a1, a2, far]


func _call() -> void:
	await _fresh()
	sq.set("_link_cool", 999.0)
	sq.set("_call_cool", 999.0)
	var d := _trooper(STREET + Vector3(14, 0, 0))
	await a.pframes(20)
	sq.call_help(d)
	await _wait(1.0)
	p.camera_rig.reset_view(-PI * 0.5, 0.15)
	await a.pframes(6)
	await _shot("call")
	var n0: int = sq.dropped.size()
	var t := 0.0
	while t < 9.0 and sq.dropped.size() == n0:
		await _wait(0.25)
		t += 0.25
		if sq.ship_up() and t > 5.0:
			await _shot("ship")
	await _wait(0.2)
	await _shot("ship_landed")
	TestLib.check(sq.dropped.size() - n0 == 2, "C1 [old fails] the call brought a drop ship with %d troopers after %.1f s" % [sq.dropped.size() - n0, t])
	await _wait(3.0)
	await _fresh()
	d = _trooper(STREET + Vector3(14, 0, 0))
	await a.pframes(20)
	var broken0: int = sq.calls_broken
	var drops0: int = sq.drops
	sq.call_help(d)
	await _wait(1.0)
	d.damage(10.0)
	await _wait(5.5)
	TestLib.check(sq.calls_broken - broken0 == 1 and sq.drops == drops0 and sq.caller == null, "C2 [old fails] a hit broke the call (%d), ships %d" % [sq.calls_broken - broken0, sq.drops - drops0])


func _dome() -> void:
	await _fresh()
	sq.set("_link_cool", 999.0)
	sq.set("_call_cool", 999.0)
	var d := em.spawn(&"operative", STREET + Vector3(7, 0, 0), true, true)
	d.max_hp = 2000.0
	d.hp = 2000.0
	d.dome_at = SquadTactics.DOME_AT
	await a.pframes(20)
	d.damage(999999.0, true)
	await a.pframes(10)
	var at_dome := d.hp
	for i in 20:
		d.damage(200.0, true)
	await a.pframes(4)
	TestLib.check(not d.dead and d.dome and is_equal_approx(at_dome, 1100.0) and d.hp == at_dome, "D1 [old fails] the elite stopped at %.0f of 2000 under his dome %s; gunfire left him at %.0f" % [at_dome, d.dome, d.hp])
	p.camera_rig.reset_view(-PI * 0.5, -0.05)
	await a.pframes(20)
	await _shot("dome")
	var disc: Dictionary = a.hud_button("pulse")
	if not disc.is_empty():
		await a.tap_hud("pulse", 4)
	await a.pframes(6)
	await _shot("dome_broken")
	var before := d.hp
	d.damage(50.0)
	TestLib.check(not disc.is_empty() and not d.dome and d.hp < before, "D2 [old fails] a finger on PULSE (disc %s) broke the dome %s; he can be hurt (%.0f to %.0f)" % [not disc.is_empty(), not d.dome, before, d.hp])
