extends RefCounted
## WAVE 145 THE AIR GUNSHIP TAKES AMPED DAMAGE (score_w144: "Still weak: air_gunship 5440 -> 5062 (-7) while it took 169 hero hp"; docs/design/quantum_amped.md).
## The same loop as the wave 144 boss test and the critic probe's foes phase (real main scene, 844x390, REAL fingers: the carbine, FIRE held by finger 6, the view swiped onto
## centre() each pass, 12 s), for the boss the wave 144 fix did not reach:
##   A1 [old fails] air_gunship loses at least AIR_MIN of its health in the 12 s
##   A2 two other roster bosses keep what they had (a guard: mountain_titan, mech_colossus at least GUARD_MIN)
## W145_OLD=1 switches the fix off (RosterBoss.air_amp = false): A1 fails.
## Run: tools/test.sh tests/test_w145_gunship.gd
const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w144_boss_amp.gd")      ## its _fight loop and helpers (not extended: a test's own TIMEOUT_SECONDS is read from its own constants)
const Lib := preload("res://tests/w120_reach_lib.gd")
const AIR_MIN := 0.2
const GUARD_MIN := 0.15
const FSEC := 12.0
var L: Lib
var p: Player
var B


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	p = L.p
	B = Base.new()
	B.L = L
	B.p = p
	if OS.get_environment("W145_OLD") == "1":
		RosterBoss.air_amp = false
	var w := AlienWorld.instance
	w.enabled = true
	w.force_active = true
	w.ambient_enabled = false
	WeaponDefs.hero_mode = true
	for i in 600:
		if AlienSites.ready_now():
			break
		await L.f(1)
	await L.f(20)
	var spot := p.global_position
	var yaw := p.yaw
	if OS.get_environment("W145_DIAG") == "1":
		await _diag("air_gunship", spot, yaw)
	await B._fight("air_gunship", spot, yaw, AIR_MIN)
	if OS.get_environment("W145_ONLY") == "":
		for sid: String in ["mountain_titan", "mech_colossus"]:
			await B._fight(sid, spot, yaw, GUARD_MIN)
	WeaponDefs.hero_mode = false
	RosterBoss.air_amp = true
	TestMode.god = true
	await L.finish()


## W145_DIAG=1: the same fight with a census per pass: is the gunship the assist's target, is the crosshair on it, is the line to it clear, how far it moved across the view.
func _diag(sid: String, spot: Vector3, yaw: float) -> void:
	B._clear()
	await L.tp(spot, yaw)
	p.weapon.switch_to(&"carbine", true)
	p.max_hp = 100000.0
	p.hp = 100000.0
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0, -cos(p.camera_rig.yaw))
	var foe: Node3D = B._spawn(sid, p.global_position + fwd * 16.0)
	await L.f(4)
	var aa: AimAssist = p.get_node("AimAssist") as AimAssist
	var n := 0
	var is_t := 0
	var on_t := 0
	var los := 0
	var hurt := 0
	var t := 0.0
	L.fg.press(6, &"fire")
	while t < FSEC and B._alive(foe):
		var hb := float(foe.get(&"hp"))
		await B._aim(B._center(foe))
		for k in 3:
			await L.secs(0.05)
			n += 1
			is_t += 1 if aa.target == foe else 0
			on_t += 1 if aa.on_target else 0
			var cam := p.camera_rig.camera
			los += 1 if aa.clear_line(cam.global_position, B._center(foe), foe) else 0
		t += 0.2
		if float(foe.get(&"hp")) < hb:
			hurt += 1
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
		if int(t * 5.0) % 10 == 0:
			var cam2 := p.camera_rig.camera
			var d: Vector3 = B._center(foe) - cam2.global_position
			print("  diag t %.1f dist %.0f ang off %.3f rad state %s hp %.0f exposed %s tracked %.2f" % [t, d.length(), (-cam2.global_basis.z).angle_to(d.normalized()), foe.get(&"state"), float(foe.get(&"hp")), foe.get(&"exposed"), aa.tracked])
	L.fg.up(6)
	print("  diag %s: samples %d, assist target %d, on target %d, clear line %d, hurt passes %d, tracked %.2f rad" % [sid, n, is_t, on_t, los, hurt, aa.tracked])
	B._clear()
	await L.f(4)
