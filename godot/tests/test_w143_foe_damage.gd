extends RefCounted
## WAVE 143 (score_w142 gap 2: reef_lurker and kraken_arm took 0 damage three waves running). The real main scene as a phone (844x390), REAL fingers only (tests/w116_fingers.gd):
## the hero aims by swiping the view at the foe's centre() (what aim assist, the critic probe, blasts and the HUD brackets all aim at) and holds FIRE with a finger, as the wave 136
## critic probe does. Each foe must lose health.
## Root cause found: a submerged body was sunk TWICE (AlienCreature._apply() lowers the node by the bury depth and _to_world() lowers the shapes by it again), while hit_ray() lifted the
## shapes by ONE depth: centre() pointed 4-11 m below the body that hit_ray() tests, so every aimed shot and every blast went into the ground under it. tests/test_w142_water_shot.gd
## missed it because it placed the node level with the hero (no first sink) and aimed at centre() + one depth by hand.
## Guards kept: a buried dune maw (a burrower) and a lurker far out of sight are still not hittable, and a stalker mid-blink still takes no damage.
## Checks marked [old fails] fail with scripts/aliens/alien_creature.gd at origin/main.
## Run: tools/test.sh tests/test_w143_foe_damage.gd
const TIMEOUT_SECONDS := 260
const Lib := preload("res://tests/w120_reach_lib.gd")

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
	for i in 600:                                   # the alien world ticks its creatures once its sites are ready (a fresh scene streams them in)
		if AlienSites.ready_now():
			break
		await L.f(1)
	await L.f(20)
	for id: StringName in [&"reef_lurker", &"kraken_arm"]:
		await _shoot_water(id)
	_aim_agrees(&"reef_lurker")
	_buried_maw()
	await _stalker_blink()
	WeaponDefs.hero_mode = false
	await L.finish()


func _clear() -> void:
	(Game.enemies as EnemyManager).clear()
	AlienWorld.instance.clear_all()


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


## As the critic probe: the foe 16 m ahead, the carbine, FIRE held by finger 6 while the view is swiped onto centre() every 0.2 s, for up to 6 s.
func _shoot_water(id: StringName) -> void:
	_clear()
	var spot := p.global_position
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(id, spot + fwd * 16.0, 1, &"", 0.0, true)
	TestLib.check(made.size() == 1, "%s spawns 16 m ahead" % id)
	if made.is_empty():
		return
	var c := made[0]
	p.weapon.switch_to(&"carbine", true)
	await L.f(4)
	var hp0 := c.hp
	var g := TerrainHeight.height_at(c.global_position.x, c.global_position.z)
	var above := c.center().y - g
	L.fg.press(6, &"fire")
	var t := 0.0
	while t < 6.0 and is_instance_valid(c) and not c.dead and c.hp >= hp0:
		await _aim(c.center())
		await L.secs(0.15)
		t += 0.2
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
	L.fg.up(6)
	if is_instance_valid(c):
		var cam := p.camera_rig.camera.global_position
		print("  w143 %s: node %s centre %s ground %.1f water %.1f rise %.2f exposed %s aggro %s hittable %s in enemy %s, ray from camera %s" % [id, c.global_position.snapped(Vector3.ONE * 0.1),
			c.center().snapped(Vector3.ONE * 0.1), g, c.water_y, c.rise, c.exposed, c.aggro, c.is_hittable(), c.is_in_group(&"enemy"), str(c.hit_ray(cam, (c.center() - cam).normalized()))])
	var hp1 := c.hp if is_instance_valid(c) else 0.0
	TestLib.check(hp1 < hp0, "[old fails] %s: aimed at its centre() by finger and shot, it loses health (%.0f -> %.0f in %.1f s; centre %.1f m above the ground at the start)" % [id, hp0, hp1, t, above])
	_clear()
	await L.f(4)


## centre() (where everything aims) lies inside the shape hit_ray() tests, for a submerged lurker in sight after its own tick sank it.
func _aim_agrees(id: StringName) -> void:
	_clear()
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(id, p.global_position + fwd * 12.0, 1, &"", 0.0, false)
	if made.is_empty():
		TestLib.check(false, "%s spawns" % id)
		return
	var c := made[0]
	c._apply()                                      # its own tick: the node sinks by the bury depth
	c.set_exposed(c.exposed)
	var from := p.global_position + Vector3(0.0, 1.4, 0.0)
	var hit := c.hit_ray(from, (c.center() - from).normalized())
	TestLib.check(c.is_hittable() and not hit.is_empty(), "[old fails] a ray aimed at the submerged %s's centre() hits its body (node y %.1f, centre y %.1f, hero y %.1f)" % [id, c.global_position.y, c.center().y, p.global_position.y])
	var hp0 := c.hp
	Game.explode(c.center(), 4.0, {"enemy_dmg": 60.0, "car_dmg": 0.0, "player_dmg": 0.0})
	TestLib.check(c.hp < hp0, "a 4 m blast at its centre() hurts it (%.0f -> %.0f)" % [hp0, c.hp])
	c.aggro = false
	c.global_position = p.global_position + Vector3(0.0, 0.0, -float(c.spec["sight"]) - 40.0)
	c.set_exposed(false)
	TestLib.check(not c.is_hittable() and c.hit_ray(from, (c.center() - from).normalized()).is_empty(), "%s far out of sight still cannot be shot" % id)
	_clear()


## A buried dune maw (a burrower) stays untouchable: its centre() is not lifted, a ray at it misses, damage does nothing.
func _buried_maw() -> void:
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var m := AlienWorld.instance.spawn_one(&"dune_maw", p.global_position + fwd * 8.0, &"", false)
	if m == null:
		TestLib.check(false, "a dune maw spawns")
		return
	m.aggro = false
	m.rise = 0.0
	m.set_exposed(false)
	m._apply()
	var from := p.global_position + Vector3(0.0, 1.4, 0.0)
	var g := TerrainHeight.height_at(m.global_position.x, m.global_position.z)
	TestLib.check(not m.is_hittable() and m.hit_ray(from, (m.center() - from).normalized()).is_empty() and m.center().y < g, "a buried dune maw cannot be shot and its centre stays under the ground")
	var hp0 := m.hp
	m.damage(50.0)
	TestLib.check(is_equal_approx(m.hp, hp0), "a buried dune maw takes no damage")
	_clear()


## A stalker mid-blink takes no damage (specialist.gd), however it is hit.
func _stalker_blink() -> void:
	_clear()
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	var s := (Game.enemies as EnemyManager).spawn(&"stalker", p.global_position + fwd * 12.0, true, false)
	if s == null:
		TestLib.check(false, "a stalker spawns")
		return
	await L.f(2)
	var hp0 := float(s.get(&"hp"))
	s.set(&"_blink_wind", 0.2)
	s.call(&"damage", 40.0)
	TestLib.check(is_equal_approx(float(s.get(&"hp")), hp0), "a stalker mid-blink takes no damage")
	s.set(&"_blink_wind", 0.0)
	s.call(&"damage", 40.0)
	TestLib.check(float(s.get(&"hp")) < hp0, "out of the blink it does (%.0f -> %.0f)" % [hp0, float(s.get(&"hp"))])
	_clear()
