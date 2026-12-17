extends RefCounted
## WAVE 144 BIG BOSSES TAKE AMPED DAMAGE (score_w143: "em:smelter 8448 -> 8072, em:hound 6336 -> 5983, em:skimmer 6688 -> 6279 lose only 4-6 percent in 12 s"; docs/design/quantum_amped.md:
## "bigger damage needs bigger foes ... so fights stay fun, not trivial"). The real main scene as a phone (844x390), REAL fingers only (tests/w116_fingers.gd), the same loop as the
## critic probe's foes phase (tests/dev_w135_critic.gd _foes: the carbine, FIRE held by finger 6, the view swiped onto centre() each pass, a pass counted as 0.2 s, FSEC = 12):
##   B1 [old fails] em:smelter, em:hound, em:skimmer each lose at least EM_MIN of their health in the 12 s (the w144 amp crack: the armour opens as it soaks the amped rounds)
##   B2 sea_leviathan and deep_kraken each lose at least SEA_MIN (already true in w143: a guard so the amp never slips back)
## and the rules that keep the verb the answer (VerbBoss, no fingers needed):
##   R1 a first armoured hit is still x ARMOR (100 -> 10): the plate is there
##   R2 [old fails] soaked armoured hits crack it open, never past AMP_CRACK_ARMOR, and it seals again once the shooting stops
##   R3 [old fails] a heavy amped round (a tank shell's damage) pierces a sealed plate at AMP_PIERCE
##   R4 exposed by its verb, the boss still takes full damage: more than the most cracked plate lets through
##   R5 [old fails] the deep kraken's mantle shield still stops a first round, and cracks open under sustained fire (scripts/aliens/alien_creature.gd shield_pass)
## Run: tools/test.sh tests/test_w144_boss_amp.gd
const TIMEOUT_SECONDS := 400
const Lib := preload("res://tests/w120_reach_lib.gd")
const EM_BOSSES: Array[StringName] = [&"smelter", &"hound", &"skimmer"]
const SEA_BOSSES: Array[StringName] = [&"sea_leviathan", &"deep_kraken"]
const FSEC := 12.0
const EM_MIN := 0.15
const SEA_MIN := 0.25

var L: Lib
var p: Player


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	p = L.p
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
	await _rules()
	var spot := p.global_position
	var yaw := p.yaw
	var only := OS.get_environment("W144_BOSSES")         # debug: a subset, e.g. W144_BOSSES=em:skimmer
	for id: StringName in EM_BOSSES:
		if only != "" and not only.split(",").has("em:" + String(id)):
			continue
		await _fight("em:" + String(id), spot, yaw, EM_MIN)
	for id: StringName in SEA_BOSSES:
		if only != "" and not only.split(",").has(String(id)):
			continue
		await _fight(String(id), spot, yaw, SEA_MIN)
	WeaponDefs.hero_mode = false
	TestMode.god = true
	await L.finish()


func _clear() -> void:
	(Game.enemies as EnemyManager).clear()
	AlienWorld.instance.clear_all()


func _center(n: Node3D) -> Vector3:
	return n.call(&"center") if n.has_method(&"center") else n.global_position + Vector3(0, 1.0, 0)


func _alive(n: Variant) -> bool:
	return is_instance_valid(n) and not PlayerWeapon._is_dead(n)


func _aim(at: Vector3) -> void:
	for k in 4:
		var cam := p.camera_rig.camera
		var d := at - cam.global_position
		var ey := wrapf(atan2(-d.x, -d.z) - p.camera_rig.yaw, -PI, PI)
		var ep := atan2(d.y, Vector2(d.x, d.z).length()) - p.camera_rig.pitch
		if absf(ey) < 0.03 and absf(ep) < 0.04:
			return
		L.fg.look(-ey * 160.0, -ep * 160.0, 3)
		await L.f(2)


func _spawn(sid: String, at: Vector3) -> Node3D:
	if sid.begins_with("em:"):
		return (Game.enemies as EnemyManager).spawn(StringName(sid.substr(3)), at, true, false)
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(StringName(sid), at, 1, &"", 0.0, true)
	return made[0] if made.size() > 0 else null


## The critic probe's foes loop, for one boss: 16 m ahead, the carbine, FIRE held by a finger, aim every pass.
func _fight(sid: String, spot: Vector3, yaw: float, want: float) -> void:
	_clear()
	await L.tp(spot, yaw)
	p.weapon.switch_to(&"carbine", true)
	TestMode.god = false
	p.max_hp = 100000.0
	p.hp = 100000.0
	Game.heat = 0.0
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0, -cos(p.camera_rig.yaw))
	var foe := _spawn(sid, p.global_position + fwd * 16.0)
	TestLib.check(foe != null, "%s spawns 16 m ahead" % sid)
	if foe == null:
		return
	await L.f(4)
	var hp0 := float(foe.get(&"hp"))
	var mx := float(foe.get(&"max_hp")) if foe.get(&"max_hp") != null else hp0
	var t := 0.0
	var cracks := 0
	var passes := 0
	var hit_passes := 0
	var far := 0.0
	L.fg.press(6, &"fire")
	while t < FSEC and _alive(foe):
		var hb := float(foe.get(&"hp"))
		await _aim(_center(foe))
		await L.secs(0.15)
		t += 0.2
		passes += 1
		if is_instance_valid(foe):
			if float(foe.get(&"hp")) < hb:
				hit_passes += 1
			far = maxf(far, foe.global_position.distance_to(p.global_position))
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
		if foe is VerbBoss:
			cracks = (foe as VerbBoss).amp_cracks
	L.fg.up(6)
	var hpn := float(foe.get(&"hp")) if is_instance_valid(foe) else 0.0
	var lost := (hp0 - hpn) / maxf(mx, 1.0)
	var row := "%-18s hp %.0f -> %.0f of %.0f: lost %.0f %% in %.1f s, hurt in %d of %d passes, up to %.0f m away%s" % [sid, hp0, hpn, mx, lost * 100.0, t, hit_passes, passes, far, ("  (plate cracked open %d x)" % cracks) if foe is VerbBoss else ""]
	print("  w144 boss ", row)
	TestLib.check(lost >= want or not _alive(foe), "%s%s takes amped damage by finger: %s (want %.0f %%)" % ["[old fails] " if sid.begins_with("em:") else "", sid, row, want * 100.0])
	TestMode.god = true
	p.hp = p.max_hp
	_clear()
	await L.f(4)


func _rules() -> void:
	_clear()
	var em := Game.enemies as EnemyManager
	var b := em.spawn(&"smelter", p.global_position + Vector3(30.0, 0.0, 0.0), true) as VerbBoss
	TestLib.check(b != null, "a smelter spawns")
	if b == null:
		return
	b.set_physics_process(false)
	b.global_position = Vector3(b.global_position.x + 200.0, b.global_position.y, b.global_position.z)      # out of every ring: armoured
	TestLib.check(not b.exposed(), "the smelter out of its rings is armoured")
	var h0 := b.hp
	b.damage(100.0)
	TestLib.check(is_equal_approx(h0 - b.hp, 100.0 * VerbBoss.ARMOR), "R1 a first armoured hit lands x%.1f (%.1f)" % [VerbBoss.ARMOR, h0 - b.hp])
	var c := 0
	while b.amp_crack < 1.0 and c < 400:
		b.damage(60.0)
		c += 1
	var h1 := b.hp
	b.damage(100.0)
	var cracked := h1 - b.hp
	TestLib.check(b.amp_crack >= 1.0 and cracked > 100.0 * VerbBoss.ARMOR * 4.0 and cracked <= 100.0 * VerbBoss.AMP_CRACK_ARMOR + 0.01,
		"R2 [old fails] %d carbine-sized hits crack the plate open: 100 now lands %.0f (sealed %.0f, cap %.0f)" % [c, cracked, 100.0 * VerbBoss.ARMOR, 100.0 * VerbBoss.AMP_CRACK_ARMOR])
	TestLib.check(b.amp_cracks >= 1, "R2 the crack is counted (%d)" % b.amp_cracks)
	for i in 120:                                       # 6 s of its own tick, no hits
		b._tick_boss(0.05)
	TestLib.check(b.amp_crack < 0.5, "R2 the plate seals again once the shooting stops (crack %.2f)" % b.amp_crack)
	b.amp_crack = 0.0
	var h2 := b.hp
	b.damage(VerbBoss.AMP_PIERCE_HIT + 100.0)
	TestLib.check(h2 - b.hp >= (VerbBoss.AMP_PIERCE_HIT + 100.0) * VerbBoss.AMP_PIERCE - 0.01 and h2 - b.hp >= (VerbBoss.AMP_PIERCE_HIT + 100.0) * VerbBoss.ARMOR * 3.0, "R3 [old fails] a heavy amped round pierces a sealed plate (%.0f of %.0f)" % [h2 - b.hp, VerbBoss.AMP_PIERCE_HIT + 100.0])       # w144 checker: and at least 3 x what the sealed plate let through, so R3 cannot pass with the pierce tuned down to the armour
	var sk := em.spawn(&"skimmer", p.global_position + Vector3(-30.0, 0.0, 0.0), true) as VerbBoss
	if sk != null:
		sk.set_physics_process(false)
		sk.disable(1.0)                                  # COLLAPSE crashes it: exposed
		var h3 := sk.hp
		sk.damage(100.0)
		TestLib.check(sk.exposed() and h3 - sk.hp > 100.0 * VerbBoss.AMP_CRACK_ARMOR, "R4 exposed by its verb it takes full damage (%.0f), more than the most cracked plate (%.0f)" % [h3 - sk.hp, 100.0 * VerbBoss.AMP_CRACK_ARMOR])
	await _kraken_rule()
	_clear()
	await L.f(4)


## R5 [old fails] the deep kraken's mantle shield (up while its arms live) still stops a first round to SHIELD_PASS, and cracks open under sustained amped fire.
func _kraken_rule() -> void:
	_clear()
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0, -cos(p.camera_rig.yaw))
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(&"deep_kraken", p.global_position + fwd * 20.0, 1, &"", 0.0, true)
	if made.is_empty():
		TestLib.check(false, "a deep kraken spawns")
		return
	var k := made[0]
	k.amp_crack = 0.0
	var first := 100.0 * k.shield_pass(100.0)            # what AlienCreature.damage lets through the raised shield (AlienBoss raises it while an arm lives)
	var n := 0
	while k.amp_crack < 1.0 and n < 400:
		k._shield_crack(60.0)                         # the rounds the shield soaked
		n += 1
	var cracked := 100.0 * k.shield_pass(100.0)
	var heavy := k.shield_pass(AlienCreature.AMP_PIERCE_HIT)
	for i in 40:                                     # 8 s of its own tick, no hits
		k.tick(0.2)
	print("  w144 kraken shield: first 100 -> %.1f, after %d hits the crack is 1 and 100 -> %.1f, a heavy round passes x%.2f, 8 s later the crack is %.2f" % [first, n, cracked, heavy, k.amp_crack])
	TestLib.check(first < 20.0, "R5 the kraken's shield still stops a first round (%.1f of 100)" % first)
	TestLib.check(cracked >= 40.0, "R5 [old fails] sustained amped fire cracks the kraken's shield open (100 -> %.1f after %d hits)" % [cracked, n])
	TestLib.check(k.amp_crack < 0.5, "R5 the kraken's shield seals again once the hits stop (%.2f)" % k.amp_crack)
