extends RefCounted
## w142-vehicle-fire: the reef lurker and the kraken arm took 0 damage at LOW and MED (score_w141: a first shot never reached a submerged body that had not woken yet). Now both are
## shot, aimed at and blasted once the hero is inside their sight, while a buried dune maw, a lurker out of sight and a stalker mid-blink (tests/test_enemy_variety.gd) stay untouchable.
## Checks marked [old fails] were verified to FAIL with scripts/aliens/alien_creature.gd at origin/main.
## Run: tools/test.sh tests/test_w142_water_shot.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var p: Player


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	p = L.p
	await L.f(20)
	_water(&"reef_lurker", 9.0)
	_water(&"kraken_arm", 14.0)
	_untouchable()
	await L.finish()


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


func _spawn(id: StringName, dist: float) -> AlienCreature:
	var at := p.global_position + Vector3(0.0, 0.0, -dist)
	return AlienWorld.instance.spawn_one(id, at, &"", false)


func _water(id: StringName, dist: float) -> void:
	var c := _spawn(id, dist)
	ok(c != null, "%s spawns" % id)
	if c == null:
		return
	c.global_position.y = p.global_position.y - c._bury_depth()          # w143: sunk by the depth, as its own _apply() sinks the node of a submerged body (level with the hero hid the double sink)
	c.aggro = false
	c.set_exposed(false)
	c.rise = 0.0
	ok(not c.aggro and not c.exposed, "%s lies submerged and has not woken" % id)
	var hp0 := c.hp
	var from := p.global_position + Vector3(0.0, 1.4, 0.0)
	var dir := (c.center() - from).normalized()                          # w143: aimed at centre(), as aim assist and the probe aim (was centre() + one depth by hand)
	c.set_exposed(c.exposed)                            # what its own tick does each frame
	ok(c.is_hittable(), "[old fails] %s in sight is hittable before it wakes" % id)
	ok(c.is_in_group(&"enemy"), "[old fails] %s in sight joins the enemy group (aim assist, blasts)" % id)
	ok(not c.hit_ray(from, dir).is_empty(), "[old fails] a ray from the hero hits the submerged %s" % id)
	c.damage(10.0)
	ok(c.hp < hp0, "[old fails] %s takes damage (%.1f -> %.1f)" % [id, hp0, c.hp])
	var hp1 := c.hp
	var rr := Game.explode(c.center(), 5.0,                                 # w143: at the body where it is seen (centre()), not at the node sunk under it
		 {"enemy_dmg": 60.0, "car_dmg": 0.0, "player_dmg": 0.0})
	ok(c.hp < hp1, "[old fails] a blast reaches the submerged %s (%.1f -> %.1f)" % [id, hp1, c.hp])
	# out of sight it is untouchable again (a far shot cannot reach what the hero cannot see)
	c.aggro = false
	c.global_position = p.global_position + Vector3(0.0, 0.0, -float(c.spec["sight"]) - 40.0)
	c.set_exposed(false)
	ok(not c.is_hittable() and not c.is_in_group(&"enemy"), "%s far out of sight is not hittable" % id)
	c.queue_free()


func _untouchable() -> void:
	var m := _spawn(&"dune_maw", 8.0)
	if m == null:
		ok(false, "a dune maw spawns")
		return
	m.aggro = false
	m.set_exposed(false)
	m.set_exposed(m.exposed)
	var hp0 := m.hp
	var from := p.global_position + Vector3(0.0, 1.4, 0.0)
	ok(not m.is_hittable() and m.hit_ray(from, (m.center() - from).normalized()).is_empty(), "a buried dune maw cannot be shot")
	m.damage(50.0)
	ok(is_equal_approx(m.hp, hp0), "a buried dune maw takes no damage")
	m.queue_free()
