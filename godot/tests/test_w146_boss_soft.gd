extends RefCounted
## WAVE 146 THE SMELTER AND THE COLOSSUS TAKE AMPED DAMAGE LIKE THE REST (score_w145: "smelter / colossus are still the soft spots (-24 / -25 %)" while the other eight bosses
## lose 34 to 67 % in the critic probe's 12 s; docs/design/quantum_amped.md: "bigger damage needs bigger foes ... so fights stay fun, not trivial").
## The same loop as the wave 144 boss test, the wave 145 gunship test and the critic probe's foes phase (real main scene, 844x390, REAL fingers: the carbine, FIRE held by finger 6,
## the view swiped onto centre() each pass, a pass counted as 0.2 s, 12 s):
##   S1 [old fails] em:smelter loses at least SOFT_MIN of its health in the 12 s
##   S2 [old fails] mech_colossus loses at least SOFT_MIN of its health in the 12 s
##   S3 the verb is still the answer: a first armoured hit on a sealed smelter is still x ARMOR, a sealed colossus hull still x ARMOUR_K (the plates are there)
##   S4 neither one drops in the 12 s (a boss fight stays a fight, not a single burst)
##   S5 [old fails, checker] the rule itself, without aim or clock: 60 rounds of 40 into the plate overheat the smelter; the same into the colossus hull land at least x1.4 of the sealed rule
##      (S2 alone passed one old-code run at 34 % when every pass hit: the 12 s fight depends on the aim)
## W146B_OLD=1 switches the fix off (VerbBoss.hazard_amp = false, RosterBoss.ground_amp = false): S1 and S2 fail.
## Run: tools/test.sh tests/test_w146_boss_soft.gd
const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w144_boss_amp.gd")
const Lib := preload("res://tests/w120_reach_lib.gd")
const SOFT_MIN := 0.33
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
	if OS.get_environment("W146B_OLD") == "1":
		VerbBoss.hazard_amp = false
		RosterBoss.ground_amp = false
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
	_rules()
	var spot := p.global_position
	var yaw := p.yaw
	for sid: String in ["em:smelter", "mech_colossus"]:
		await _fight(sid, spot, yaw)
	WeaponDefs.hero_mode = false
	VerbBoss.hazard_amp = true
	RosterBoss.ground_amp = true
	TestMode.god = true
	await L.finish()


func _rules() -> void:
	B._clear()
	var em := Game.enemies as EnemyManager
	var b := em.spawn(&"smelter", p.global_position + Vector3(230.0, 0.0, 0.0), true) as VerbBoss
	if b != null:
		b.set_physics_process(false)
		var h0 := b.hp
		b.damage(100.0)
		TestLib.check(not b.exposed() and is_equal_approx(h0 - b.hp, 100.0 * VerbBoss.ARMOR), "S3 a first hit on a sealed smelter still lands x%.1f (%.1f)" % [VerbBoss.ARMOR, h0 - b.hp])
		for i in 60:                                # S5 (checker): no aim, no clock: 60 rounds of 40 straight into the plate
			b.damage(40.0)
		TestLib.check(b.overheats >= 1 and b.exposed(), "S5 [old fails] 2400 damage soaked by the smelter's plate overheats it (overheated %d x, exposed %s)" % [b.overheats, b.exposed()])
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(&"mech_colossus", p.global_position + Vector3(0.0, 0.0, 230.0), 1, &"", 0.0, true)
	if not made.is_empty() and made[0] is RosterBoss:
		var c := made[0] as RosterBoss
		c.set_physics_process(false)
		c.exposed = true
		c.amp_crack = 0.0
		var h1 := c.hp
		var raw := 100.0
		var wi := c.wk.take() if c.wk != null else -1
		if wi < 0 and c._armoured():
			c.damage(raw)
			TestLib.check(is_equal_approx(h1 - c.hp, raw * RosterBoss.ARMOUR_K), "S3 a first hit on a sealed colossus hull still lands x%.2f (%.1f)" % [RosterBoss.ARMOUR_K, h1 - c.hp])
			var h2 := c.hp                              # S5 (checker): the same 60 rounds of 40 into the hull, no aim, no clock
			for i in 60:
				c.damage(40.0)
			var sealed := 60.0 * 40.0 * RosterBoss.ARMOUR_K
			TestLib.check(h2 - c.hp >= sealed * 1.4, "S5 [old fails] 2400 damage into the colossus hull cracks it: %.0f lands (sealed rule: %.0f, want x1.4)" % [h2 - c.hp, sealed])
		else:
			TestLib.check(c._armoured(), "S3 the colossus is armoured while its knees stand")
	B._clear()


## The critic probe's foes loop for one boss (Base._fight), with the row kept for S1 / S2 / S4.
func _fight(sid: String, spot: Vector3, yaw: float) -> void:
	B._clear()
	await L.tp(spot, yaw)
	p.weapon.switch_to(&"carbine", true)
	TestMode.god = false
	p.max_hp = 100000.0
	p.hp = 100000.0
	Game.heat = 0.0
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0, -cos(p.camera_rig.yaw))
	var foe: Node3D = B._spawn(sid, p.global_position + fwd * 16.0)
	TestLib.check(foe != null, "%s spawns 16 m ahead" % sid)
	if foe == null:
		return
	await L.f(4)
	var hp0 := float(foe.get(&"hp"))
	var mx := float(foe.get(&"max_hp")) if foe.get(&"max_hp") != null else hp0
	var t := 0.0
	var passes := 0
	var hit_passes := 0
	L.fg.press(6, &"fire")
	while t < FSEC and B._alive(foe):
		var hb := float(foe.get(&"hp"))
		await B._aim(B._center(foe))
		await L.secs(0.15)
		t += 0.2
		passes += 1
		if is_instance_valid(foe) and float(foe.get(&"hp")) < hb:
			hit_passes += 1
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
	L.fg.up(6)
	var alive: bool = B._alive(foe)
	var hpn := float(foe.get(&"hp")) if is_instance_valid(foe) else 0.0
	var lost := (hp0 - hpn) / maxf(mx, 1.0)
	var cracks := int(foe.get(&"amp_cracks")) if is_instance_valid(foe) and foe.get(&"amp_cracks") != null else 0
	var heats := int(foe.get(&"overheats")) if is_instance_valid(foe) and foe.get(&"overheats") != null else 0
	var row := "%-14s hp %.0f -> %.0f of %.0f: lost %.0f %% in %.1f s, hurt in %d of %d passes, plate cracked open %d x, overheated %d x" % [sid, hp0, hpn, mx, lost * 100.0, t, hit_passes, passes, cracks, heats]
	print("  w146 boss ", row)
	TestLib.check(lost >= SOFT_MIN, "%s [old fails] %s takes amped damage by finger like the other bosses: %s (want %.0f %%)" % ["S1" if sid.begins_with("em:") else "S2", sid, row, SOFT_MIN * 100.0])
	TestLib.check(alive, "S4 %s is still standing after 12 s of carbine fire (a fight, not a burst)" % sid)
	TestMode.god = true
	p.hp = p.max_hp
	B._clear()
	await L.f(4)
