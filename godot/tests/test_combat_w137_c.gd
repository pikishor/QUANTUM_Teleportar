extends RefCounted
## WAVE 137 (w137-combat, docs/sprint/audit_w137/combat.md): the combat audit, part C (aliens, roster foes, death). The real main scene as a phone (touch forced, 844x390). Each block is one
## audit row and FAILS on the wave 136 code:
##   row 5   a bullet on the front plate of a PLATE BRUTE pops the number of the hp it really took (about 8 % of the round), in the soaked colour (it showed the round's full damage)
##   row 13  a DECOY draws an alien (its target point moves to the hologram), a FLASH and a PHASE SHROUD make it lose the hero (they did nothing to aliens and roster foes but freeze them)
##   row 11  dying far from the city spawn (at 800, 800 in the city; out in the forest) comes back within 200 m of the death, not at the one spawn point; a death near the spawn still
##           comes back at the spawn; the hover-bike / garage car can be called right after
## Run: tools/test.sh tests/test_combat_w137_c.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const ARENA := Vector3(-1500.0, 0.0, -900.0)           ## open forest, no site within 400 m (tests/test_enemy_roster2.gd)

var a: Audit
var p: Player
var aw: AlienWorld
var heading := Vector3.ZERO


func run(h: Node) -> void:
	Sfx.muted = true
	a = Audit.new()
	TestLib.check(await a.boot(h, "w137cc"), "the main scene boots as a phone")
	p = Game.player as Player
	var city := Game.world as City
	aw = city.aliens as AlienWorld if city != null else null
	TestLib.check(p != null and aw != null and aw.enabled, "the real city has its alien world")
	if p == null or aw == null:
		await a.shutdown()
		return
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	var hunt0 := Hunters.on
	Hunters.on = false
	var heat0 := TestMode.no_heat
	TestMode.no_heat = true
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	(Game.enemies as EnemyManager).clear()
	aw.ambient_enabled = false
	Game.damage_numbers = true
	WeaponDefs.hero_mode = true
	await _to_arena()
	await _plate_number()
	await _decoy_flash()
	await _respawn()
	Hunters.on = hunt0
	TestMode.no_heat = heat0
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	await a.shutdown()


func _to_arena() -> void:
	var gy := TerrainHeight.height_at(ARENA.x, ARENA.z)
	p.teleport_to(Vector3(ARENA.x, gy + 0.2, ARENA.z))
	p.velocity = Vector3.ZERO
	await a.pframes(30)
	heading = Vector3(1.0, 0.0, 0.0)
	p.yaw = atan2(-heading.x, -heading.z)
	p.camera_rig.reset_view(p.yaw, -0.05)
	await a.pframes(6)


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, TerrainHeight.height_at(at.x, at.z), at.z)


func _face_hero(c: AlienCreature) -> void:
	var h := p.global_position
	c.heading = atan2(-(h.x - c.position.x), -(h.z - c.position.z))


# --- row 5 ----------------------------------------------------------------------------------------------------------------

func _plate_number() -> void:
	aw.clear_all()
	var pb := aw.spawn_one(&"plate_brute", _ground(p.global_position + heading * 12.0), &"", false) as RosterFoe
	TestLib.check(pb != null and pb.plates.size() > 0, "row 5: a PLATE BRUTE stands 12 m ahead with its plates")
	if pb == null:
		return
	pb.disable(30.0)
	_face_hero(pb)
	await a.pframes(3)
	_face_hero(pb)
	var w := p.weapon
	w.switch_to(&"carbine", true)
	var hp0 := pb.hp
	var front := float((pb.plates[0] as Dictionary)["hp"])
	pb.wk.ray_t = RosterWeak.now()                                   # a bullet (the ray found him)
	var n0 := w.numbers_spawned
	w._hit_target(pb, pb.center(), -heading, 1.0, &"body")
	var lost := hp0 - pb.hp
	var text := w._numbers[(w._number_i + PlayerWeapon.NUMBER_POOL - 1) % PlayerWeapon.NUMBER_POOL].text if w.numbers_spawned > n0 else "-"
	var plate_took := front - float((pb.plates[0] as Dictionary)["hp"])
	print("  row 5: hp %.1f -> %.1f (lost %.2f), front plate took %.1f, number '%s'" % [hp0, pb.hp, lost, plate_took, text])
	TestLib.check(lost > 0.0 and text == str(int(roundf(lost))), "row 5: the number over the plated brute is the hp he lost (%s, lost %.2f), not the round's damage" % [text, lost])
	var col: Color = w._numbers[(w._number_i + PlayerWeapon.NUMBER_POOL - 1) % PlayerWeapon.NUMBER_POOL].modulate
	TestLib.check(col.b > col.r, "row 5: a hit the plate soaked shows in the soaked (steel blue) colour (%s)" % str(col))
	aw.clear_all()


# --- row 13 ---------------------------------------------------------------------------------------------------------------

func _decoy_flash() -> void:
	aw.clear_all()
	var g := aw.spawn_one(&"hive_grunt", _ground(p.global_position + heading * 16.0), &"", false)
	TestLib.check(g != null, "row 13: a HIVE GRUNT stands 16 m ahead")
	if g == null:
		return
	var thr := p.throwables
	thr.clear()
	thr.stock[&"decoy"] = 2
	thr._cool = 0.0
	p.camera_rig.reset_view(p.yaw, -0.35)                           # the decoy lands a few metres ahead, between the hero and the grunt
	await a.pframes(3)
	var ok := thr.throw(&"decoy")
	var t := 0
	while t < 150 and not (thr.live_of(&"decoy") > 0 and (thr._live[0] as Dictionary)["state"] == &"live" and float((thr._live[0] as Dictionary)["t"]) > 0.7):
		await a.pframes(1)
		t += 1
	var decoy: Vector3 = (thr._live[0] as Dictionary)["pos"] if thr.live_of(&"decoy") > 0 else Vector3.INF
	var tp := g.hero_pos()
	TestLib.check(ok and decoy.is_finite() and decoy.distance_to(p.global_position) > 3.0, "row 13: a DECOY lies between the hero and the grunt (%s)" % str(decoy))
	TestLib.check(decoy.is_finite() and tp.is_finite() and Vector2(tp.x - decoy.x, tp.z - decoy.z).length() < 1.0, "row 13: the grunt goes for the hologram: its target point is the decoy (%s, decoy %s, hero %s)" % [str(tp), str(decoy), str(p.global_position)])
	thr.clear()
	await a.pframes(int(2.0 * Engine.physics_ticks_per_second))
	var hb := g.hero_pos()
	TestLib.check(hb.is_finite() and Vector2(hb.x - p.global_position.x, hb.z - p.global_position.z).length() < 1.0, "row 13: with the decoy gone the grunt is back on the hero (%s)" % str(hb))
	thr._flash(g.global_position + Vector3(0.0, 0.5, 0.0), 12.0, 2.6)
	await a.pframes(2)
	TestLib.check(not g.hero_pos().is_finite() and not g.aggro, "row 13: a FLASH makes the grunt lose the hero (target %s, aggro %s)" % [str(g.hero_pos()), g.aggro])
	await a.pframes(int(6.0 * Engine.physics_ticks_per_second))
	var r := aw.spawn_one(&"merc_rifle", _ground(p.global_position + heading * 10.0), &"", true)
	if r != null:
		await a.pframes(2)
		thr._blind(r.global_position, 5.5)
		TestLib.check(not r.hero_pos().is_finite(), "row 13: a roster mercenary inside a PHASE SHROUD loses the hero (target %s)" % str(r.hero_pos()))
	aw.clear_all()


# --- row 11 ---------------------------------------------------------------------------------------------------------------

func _die_at(at: Vector3) -> Vector3:
	p.teleport_to(at)
	p.velocity = Vector3.ZERO
	await a.pframes(20)
	var died_at := p.global_position
	p.invuln = 0.0
	p.max_hp = 100.0
	p.damage(1.0e6)
	await a.pframes(10)
	TestLib.check(Game.state == &"dead", "row 11: the hero dies at %s" % str(died_at))
	Game.do_respawn()
	await a.pframes(10)
	return died_at


func _respawn() -> void:
	var died := await _die_at(Vector3(800.0, 0.5, 800.0))
	var back := p.global_position
	TestLib.check(Game.state == &"play" and Vector2(back.x - died.x, back.z - died.z).length() < 200.0 and back.distance_to(Game.SPAWN) > 50.0, "row 11: a death at (800, 800) in the city comes back within 200 m of it (back at %s, %.0f m)" % [str(back), Vector2(back.x - died.x, back.z - died.z).length()])
	TestLib.check(p.is_on_floor() or absf(back.y) < 1.0, "row 11: ... standing on the street (y %.2f)" % back.y)
	var v: Variant = Game.vehicles.call(&"summon_any") if is_instance_valid(Game.vehicles) and Game.vehicles.has_method(&"summon_any") else null
	TestLib.check(v != null, "row 11: right after the respawn a ride can be called (%s)" % str(v))
	await a.pframes(10)
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	died = await _die_at(_ground(ARENA) + Vector3(0.0, 0.3, 0.0))
	back = p.global_position
	TestLib.check(Vector2(back.x - died.x, back.z - died.z).length() < 200.0 and back.y > TerrainHeight.SEA_LEVEL, "row 11: a death in the forest at %s comes back within 200 m on dry ground (%s)" % [str(died), str(back)])
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	died = await _die_at(Game.SPAWN + Vector3(12.0, 0.5, 0.0))
	TestLib.check(p.global_position.distance_to(Game.SPAWN) < 0.6, "row 11: a death near the spawn still comes back at the spawn point (%s)" % str(p.global_position))
	p.max_hp = 1.0e6
	p.hp = p.max_hp
