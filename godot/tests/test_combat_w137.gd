extends RefCounted
## WAVE 137 (w137-combat, docs/sprint/audit_w137/combat.md): the combat audit, part A (weapon logic). The real main scene as a phone (touch forced, 844x390), the hero on an open street,
## the set-up (a wall, a platform, a frozen trooper) built where the hero stands. Each block is one audit row and FAILS on the wave 136 code:
##   row 1   a STICKY NOVA on the ground blows after its fuse and frees its live slot (it raised a script error every frame and never blew); refill() drops what is still live
##   row 2   after a BLINK the weapon's world ray still sees cars and still excludes the hero
##   row 4   a kill by the MELEE button, by a burn tick and by the whip reaches Player.hit_confirmed(kill = true) (the side jobs and the kill stats count it)
##   row 6   the blade LUNGE stops in front of a car (it went into it) and never off a roof edge
##   row 7   a blade does not cut a man hovering 10 m up through open air
##   row 8   the MELEE button does not hit through a wall, costs no energy on a whiff
##   row 14  the whip does not pull a man out from behind a wall; a throwable singularity does not drag him through it
##   row 15  an overheated SOLAR BOLTCASTER is still overheated after a quick swap away and back
##   row 16  a wall-piercing round beyond its falloff range does less through a wall than in the open
##   row 18  a RELOAD pressed during the swap runs once the gun is up; an ALT pressed right after a shot fires when the gun is ready
## Run: tools/test.sh tests/test_combat_w137.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")

var a: Audit
var p: Player
var em: EnemyManager
var start := Vector3.ZERO
var heading := Vector3.ZERO
var props: Array[Node] = []
var kills := 0
var marks := 0
var walls := 0


func run(h: Node) -> void:
	Sfx.muted = true
	a = Audit.new()
	TestLib.check(await a.boot(h, "w137c"), "the main scene boots as a phone")
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	if p == null or em == null:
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
	WeaponDefs.hero_mode = true
	start = p.global_position
	p.hit_confirmed.connect(func(k: bool, _c: bool) -> void:
		if k:
			kills += 1
		else:
			marks += 1)
	await _nova()
	await _blink_ray()
	await _kill_credit()
	await _lunge()
	await _blade_height()
	await _melee_button()
	await _pulls()
	await _overheat()
	await _falloff()
	await _buffers()
	Hunters.on = hunt0
	TestMode.no_heat = heat0
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	_clear_props()
	await a.shutdown()


# --- set-up ---------------------------------------------------------------------------------------------------------------

func _clear_props() -> void:
	for n in props:
		if is_instance_valid(n):
			n.queue_free()
	props.clear()


## A box collider (no mesh) at `pos` (its centre), on the world layer or another one.
func _box(pos: Vector3, size: Vector3, layer := Game.L_WORLD) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	p.get_parent().add_child(b)
	b.global_position = pos
	props.append(b)
	return b


## A wall square across the heading, `dist` m ahead of the hero (its centre), `width` wide, `thick` deep, from the ground up `height` m.
func _wall(dist: float, width: float, height: float, thick: float, layer := Game.L_WORLD) -> StaticBody3D:
	var b := _box(p.global_position + heading * dist + Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, thick), layer)
	b.rotation.y = p.yaw
	return b


func _flat_yaw(f: Vector3) -> float:
	return atan2(-f.x, -f.z)


## The hero back at the start, nothing around, facing an open direction (no wall, car or prop within 20 m), the camera level along it.
func _reset_hero(pitch := -0.05) -> void:
	_clear_props()
	em.clear()
	Game.heat = 0.0
	p.global_position = start
	p.velocity = Vector3.ZERO
	p.energy = p.max_energy
	p.weapon.fire_t = 0.0
	p.weapon.swap_t = 0.0
	p.melee.busy = 0.0
	await a.pframes(4)
	var space := p.get_world_3d().direct_space_state
	heading = Vector3.ZERO
	for k in 24:
		var yaw := TAU * float(k) / 24.0
		var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var clear := true
		for hgt in [0.5, 1.1, 2.2, 6.0]:
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0.0, hgt, 0.0) - f * 4.0, p.global_position + Vector3(0.0, hgt, 0.0) + f * 22.0, PlayerWeapon.MASK_SHOT)
			q.exclude = [p.get_rid()]
			if not space.intersect_ray(q).is_empty():
				clear = false
				break
		if clear:
			heading = f
			break
	if heading == Vector3.ZERO:
		heading = Vector3.FORWARD
	p.yaw = _flat_yaw(heading)
	p.camera_rig.reset_view(p.yaw, pitch)
	await a.pframes(4)


func _foe(at: Vector3, type: StringName = &"operative") -> Drone:
	var d := em.spawn(type, at, false)
	if d != null:
		d.disable(60.0)
	return d


# --- row 1 ----------------------------------------------------------------------------------------------------------------

func _nova() -> void:
	await _reset_hero(-1.0)                                      # looking down at the street a few metres ahead
	var thr := p.throwables
	thr.clear()
	thr.stock[&"plasma"] = 2
	var det0 := thr.detonations
	var stuck0 := thr.stuck_n
	var ok := thr.throw(&"plasma")
	var t := 0
	while t < 260 and (thr.live_count() > 0 or thr.detonations == det0):
		await a.pframes(1)
		t += 1
	TestLib.check(ok and thr.stuck_n > stuck0, "row 1: a STICKY NOVA thrown at the street sticks to it")
	TestLib.check(thr.detonations == det0 + 1 and thr.live_count() == 0, "row 1: the nova on the ground blows after its fuse and frees its slot (detonations +%d, live %d)" % [thr.detonations - det0, thr.live_count()])
	thr.stock[&"mine"] = 2
	thr.throw(&"mine")                                           # a FLUX MINE lies armed for a long time
	await a.pframes(30)
	var live := thr.live_count()
	for c: Dictionary in Game.respawn.get_connections():       # what the throwables do on a respawn (their handler of Game.respawn, the rest of the game left alone)
		if (c["callable"] as Callable).get_object() == thr:
			(c["callable"] as Callable).call()
	await a.pframes(2)
	TestLib.check(live >= 1 and thr.live_count() == 0, "row 1: a respawn drops what is still lying (live %d -> %d)" % [live, thr.live_count()])


# --- row 2 ----------------------------------------------------------------------------------------------------------------

func _blink_ray() -> void:
	await _reset_hero()
	var w := p.weapon
	w._blink_to_aim(12.0)
	await a.pframes(2)
	TestLib.check(w._ray_b.collision_mask & Game.L_VEHICLE != 0 and w._ray_b.collision_mask & Game.L_WORLD != 0, "row 2: after a BLINK the weapon ray still sees the world and cars (mask %d)" % w._ray_b.collision_mask)
	TestLib.check(w._ray_b.exclude.has(p.get_rid()), "row 2: after a BLINK the weapon ray still leaves the hero out (exclude %s)" % str(w._ray_b.exclude))


# --- row 4 ----------------------------------------------------------------------------------------------------------------

func _kill_credit() -> void:
	await _reset_hero()
	var d := _foe(p.global_position + heading * 1.6)
	TestLib.check(d != null, "row 4: a trooper stands at arm's length")
	if d == null:
		return
	await a.pframes(3)
	d.hp = 1.0
	var k0 := kills
	p.melee.busy = 0.0
	p.melee.light()
	await a.pframes(3)
	TestLib.check(PlayerWeapon._is_dead(d) and kills > k0, "row 4: a kill by the MELEE button reaches hit_confirmed(kill) (dead %s, kills +%d)" % [PlayerWeapon._is_dead(d), kills - k0])
	await _reset_hero()
	var b := _foe(p.global_position + heading * 8.0)
	await a.pframes(3)
	b.hp = 3.0
	k0 = kills
	p.weapon._ignite_ex(b, 20.0, 3.0)
	var t := 0
	while t < 150 and not PlayerWeapon._is_dead(b):
		await a.pframes(1)
		t += 1
	await a.pframes(2)
	TestLib.check(PlayerWeapon._is_dead(b) and kills > k0, "row 4: a man who burns to death is the hero's kill (dead %s, kills +%d)" % [PlayerWeapon._is_dead(b), kills - k0])
	await _reset_hero()
	p.weapon.switch_to(&"whip", true)
	var c := _foe(p.global_position + heading * 7.0)
	await a.pframes(3)
	c.hp = 1.0
	k0 = kills
	p.weapon._whip_pull(12.0)
	await a.pframes(2)
	TestLib.check(PlayerWeapon._is_dead(c) and kills > k0, "row 4: a kill by the whip's pull reaches hit_confirmed(kill) (kills +%d)" % (kills - k0))
	p.weapon.switch_to(&"carbine", true)


# --- row 6 ----------------------------------------------------------------------------------------------------------------

func _lunge() -> void:
	await _reset_hero()
	p.weapon.switch_to(&"blade", true)
	_wall(4.0, 4.6, 1.5, 4.6, Game.L_VEHICLE)                                # a car's body (the vehicle layer) square across the path, its face 1.7 m ahead
	await a.pframes(2)
	var p0 := p.global_position
	p.weapon._blade_lunge(8.0, 1.0, false)
	var along := (p.global_position - p0).dot(heading)
	TestLib.check(along < 4.0 - 2.3 + 0.05, "row 6: the blade LUNGE stops in front of a car 4 m ahead (moved %.2f m, the car's face at %.2f m)" % [along, 4.0 - 2.3])
	# w137-combat (checker): the EMBERFANG tap lunge at a man on the far side of that car (its old ray saw the world layer only: the hero ended inside the car)
	p.global_position = p0
	p.velocity = Vector3.ZERO
	p.weapon.switch_to(&"w_fang", true)
	var far := _foe(p0 + heading * 7.5)
	await a.pframes(2)
	var went := EnergyW134.tap_lunge(p.weapon, false)
	var along2 := (p.global_position - p0).dot(heading)
	TestLib.check(far != null and went and along2 < 4.0 - 2.3 + 0.05, "row 6: the EMBERFANG lunge at a man behind a car stops in front of the car (lunged %s, moved %.2f m, the car's face at %.2f m)" % [went, along2, 4.0 - 2.3])
	# w137-combat (checker), row 12: auto-fire with a blade swings only inside its reach / lunge (it held the trigger on a man at any range)
	var aa := p.get_node_or_null("AimAssist") as AimAssist
	if aa != null and far != null:
		var auto0 := AimAssist.auto_fire
		var tgt0 := aa.target
		var on0 := aa.on_target
		AimAssist.auto_fire = true
		p.global_position = p0
		p.weapon.switch_to(&"blade", true)
		far.global_position = p0 + heading * 16.0
		aa.target = far
		aa.on_target = true
		var far_fire := aa.wants_auto_fire()
		far.global_position = p0 + heading * 1.6
		aa.on_target = true
		var near_fire := aa.wants_auto_fire()
		TestLib.check(not far_fire and near_fire, "row 12: auto-fire with a blade does not swing at a man 16 m away (%s) and does at arm's reach (%s)" % [far_fire, near_fire])
		AimAssist.auto_fire = auto0
		aa.target = tgt0
		aa.on_target = on0
	em.clear()
	p.weapon.switch_to(&"blade", true)
	# a roof edge: the hero on a 6 m block whose edge is 2 m ahead, the lunge (8 m) must not leave it
	_clear_props()
	var top := start + Vector3(0.0, 6.0, 0.0)
	var edge := 2.0
	var roof := _box(top + heading * (edge - 5.0) + Vector3(0.0, -0.5, 0.0), Vector3(10.0, 1.0, 10.0))       # local -Z along the heading: the roof ends `edge` m ahead
	roof.rotation.y = p.yaw
	await a.pframes(2)
	p.global_position = top
	p.velocity = Vector3.ZERO
	p.weapon._blade_lunge(8.0, 1.0, false)
	var moved := (p.global_position - top).dot(heading)
	TestLib.check(moved <= edge + 0.05, "row 6: the blade LUNGE never carries the hero off a roof edge 2 m ahead (moved %.2f m)" % moved)
	p.global_position = start
	p.velocity = Vector3.ZERO
	_clear_props()
	p.weapon.switch_to(&"carbine", true)
	await a.pframes(4)


# --- row 7 ----------------------------------------------------------------------------------------------------------------

func _blade_height() -> void:
	await _reset_hero()
	p.weapon.switch_to(&"katana", true)
	var d := _foe(p.global_position + heading * 0.6 + Vector3(0.0, 10.0, 0.0))
	TestLib.check(d != null, "row 7: a man hangs 10 m over the hero")
	if d == null:
		return
	d.global_position = p.global_position + heading * 0.6 + Vector3(0.0, 10.0, 0.0)
	var hp0 := d.hp
	var n := p.weapon._melee_swing(false)
	TestLib.check(n == 0 and d.hp >= hp0, "row 7: a katana swing does not cut a man 10 m up through open air (hits %d, hp %.0f -> %.0f)" % [n, hp0, d.hp])
	var e := _foe(p.global_position + heading * 1.5)
	await a.pframes(2)
	p.weapon.fire_t = 0.0
	var hp1 := e.hp
	n = p.weapon._melee_swing(false)
	TestLib.check(n >= 1 and e.hp < hp1, "row 7: the same swing still cuts the man in front of the hero (hits %d)" % n)
	p.weapon.switch_to(&"carbine", true)


# --- row 8 ----------------------------------------------------------------------------------------------------------------

func _melee_button() -> void:
	await _reset_hero()
	_wall(0.9, 3.0, 3.0, 0.2)
	var d := _foe(p.global_position + heading * 1.6)
	await a.pframes(3)
	var hp0 := d.hp
	p.melee.busy = 0.0
	p.melee.light()
	TestLib.check(p.melee.last_hits == 0 and d.hp >= hp0, "row 8: the MELEE button does not hit a man behind a wall 1.6 m away (hits %d, hp %.0f -> %.0f)" % [p.melee.last_hits, hp0, d.hp])
	await _reset_hero()
	var e0 := p.energy
	p.melee.busy = 0.0
	p.melee.light()                                                  # nobody in reach: a whiff
	TestLib.check(p.melee.last_hits == 0 and p.energy >= e0, "row 8: a MELEE whiff costs no energy (%.1f -> %.1f)" % [e0, p.energy])
	var s := _foe(p.global_position + heading * 1.6, &"shield")
	if s != null:
		await a.pframes(2)
		s.set(&"yaw", atan2(-(p.global_position.x - s.global_position.x), -(p.global_position.z - s.global_position.z)))       # the shield faces the hero
		TestLib.check(s.has_method(&"shield_blocks") and bool(s.call(&"shield_blocks", p.global_position)), "row 8: a shield trooper faces the hero, shield up")
		if s.has_method(&"shield_blocks") and bool(s.call(&"shield_blocks", p.global_position)):
			var hs := s.hp
			p.melee.combo = 0                                         # a LIGHT blow (the third of a chain is the finisher, which breaks shields)
			p.melee.busy = 0.0
			p.melee.light()
			TestLib.check(s.hp >= hs, "row 8: a light MELEE blow is stopped by a frontal shield (hp %.0f -> %.0f)" % [hs, s.hp])


# --- row 14 ---------------------------------------------------------------------------------------------------------------

func _pulls() -> void:
	await _reset_hero()
	p.weapon.switch_to(&"whip", true)
	_wall(3.0, 6.0, 3.0, 0.3)
	var d := _foe(p.global_position + heading * 6.0)
	await a.pframes(3)
	var at := d.global_position
	var ok := p.weapon._whip_pull(12.0)
	TestLib.check(not ok and d.global_position.distance_to(at) < 0.05, "row 14: the whip does not pull a man out from behind a wall (pulled %s, moved %.2f m)" % [ok, d.global_position.distance_to(at)])
	# a singularity on this side of the wall drags him: the wall stops him
	var well := p.global_position + heading * 1.0
	for i in 30:
		p.throwables._pull(well, 12.0, 0.5, 0.35)
	var wall_face := 3.0 + 0.15
	var beyond := (d.global_position - p.global_position).dot(heading)
	TestLib.check(beyond > wall_face, "row 14: a singularity's pull does not drag a man through the wall (he is %.2f m out, the wall's far face at %.2f m)" % [beyond, wall_face])
	p.weapon.switch_to(&"carbine", true)


# --- row 15 ---------------------------------------------------------------------------------------------------------------

func _overheat() -> void:
	await _reset_hero()
	var w := p.weapon
	w.switch_to(&"w_solar", true)
	w.heat = 1.0
	w._overheat()
	TestLib.check(w.overheated, "row 15: the SOLAR BOLTCASTER overheats")
	w.switch_to(&"carbine")
	await a.pframes(20)
	w.switch_to(&"w_solar")
	await a.pframes(2)
	TestLib.check(w.overheated and w.heat > 0.5, "row 15: swapped away and back within the vent it is still overheated (overheated %s, heat %.2f)" % [w.overheated, w.heat])
	w.switch_to(&"carbine", true)


# --- row 16 ---------------------------------------------------------------------------------------------------------------

func _falloff() -> void:
	await _reset_hero()
	var w := p.weapon
	w.switch_to(&"amr", true)
	w.spread_override = 0.0
	var d := _foe(p.global_position + heading * 18.0)
	await a.pframes(3)
	d.max_hp = 1.0e6
	d.hp = 1.0e6
	var base := w.def.duplicate()
	walls = 0
	var hit := func() -> float:
		w.def = base.duplicate()
		w.def["falloff_from"] = 4.0                                  # the falloff starts near: the man 18 m out is well beyond it
		w.def["range"] = 40.0
		w.def["wall"] = 3                                            # it may pass whatever else stands in the line of this street (a lamp post, a sign) and the test wall
		p.camera_rig.aim_at(d.center())
		await a.pframes(2)
		var cam := p.camera_rig.camera
		var fwd := -cam.global_basis.z
		var on_line := cam.global_position + fwd * fwd.dot(d.center() - cam.global_position)
		d.global_position += on_line - d.center()                    # his centre exactly on the crosshair line (the camera settles on its own)
		var h0 := d.hp
		var wh := w.wall_hits
		w._trace_pellet()
		walls = w.wall_hits - wh
		var lost := h0 - d.hp
		print("  row 16 shot: target %s, zone %s, dist %.1f, active %s, dead %s, lost %.1f" % [str(w.last_shot.get("target")), str(w.last_shot.get("zone")), float(w.last_shot.get("dist", 0.0)), d.active, d.dead, lost])
		d.hp = 1.0e6
		return lost
	var open: float = await hit.call()
	var open_walls := walls
	_wall(9.0, 6.0, 3.0, 0.3)
	await a.pframes(2)
	var through: float = await hit.call()
	TestLib.check(walls == open_walls + 1 and open > 0.0 and through > 0.0 and through < open * 0.95, "row 16: beyond the falloff a round through one more wall does less (%.1f vs %.1f, walls %d vs %d): the wall cost and the range stack" % [through, open, walls, open_walls])
	w.def = base
	w.spread_override = -1.0
	_clear_props()
	w.switch_to(&"carbine", true)


# --- row 18 ---------------------------------------------------------------------------------------------------------------

func _buffers() -> void:
	await _reset_hero()
	var w := p.weapon
	w.switch_to(&"pistol", true)
	w.switch_to(&"carbine")                                          # the swap animation runs
	w.ammo = 5
	var started := w.start_reload()
	await a.pframes(int(0.4 * Engine.physics_ticks_per_second) + 2)
	TestLib.check(not started and (w.reload_t > 0.0 or w.ammo == w.mag), "row 18: a RELOAD pressed during the swap runs once the gun is up (reload_t %.2f, ammo %d)" % [w.reload_t, w.ammo])
	await a.pframes(int(1.6 * Engine.physics_ticks_per_second))
	w.ammo = w.mag
	w.fire_t = 0.0
	w._shoot(0.0, false)                                             # a shot: the gap before the next one runs
	var alt0 := w.alt_fired
	Input.action_press(&"altfire")
	await a.pframes(1)
	Input.action_release(&"altfire")
	await a.pframes(int(0.4 * Engine.physics_ticks_per_second))
	TestLib.check(w.alt_fired > alt0, "row 18: an ALT pressed right after a shot fires when the gun is ready (alt shots +%d)" % (w.alt_fired - alt0))
