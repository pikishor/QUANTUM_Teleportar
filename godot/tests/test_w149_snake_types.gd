extends RefCounted
## w149-freedom (owner: "different types for different kind of weapons and web just based on snakes and types"): THE CHOSEN SNAKE TYPE DRIVES EVERYTHING THE SNAKES DO, in the real scene.
##   web      WEB SHOT of each of the eight types: sticks to an enemy (held, bitten by its type), a wall / the street (a web that waits and bites who walks in) and a car (carried along)
##   bite     the effect of each type is its own: burn, freeze, chain, eaten armour, biters, pulled together, poison that spreads, erased
##   verbs    NET, TRAP, LASH, SHIELD, GUARD, PULL carry the type (SnakeSpecies.by_src) and their snakes its skin (Body.pattern, SnakeTendril.pattern)
##   rounds   the gun in hand loads the type once chosen: STITCH / SPRAY / FANG / WEB / CLAW by the kind of gun; plain when nothing was chosen; energy is paid, plain under the reserve
##   save     the type is kept with the profile
## Fail first: W149S_OLD=1 (the system off) fails every group. Run: tools/test.sh tests/test_w149_snake_types.gd
const TIMEOUT_SECONDS := 140.0
const Base := preload("res://tests/test_snake_combat.gd")

var b: Base
var h: Node
var p: Player
var war: SnakeWar
var sp: SnakeSpecies
var main: Node


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


func _type(id: StringName) -> void:
	SnakeBlasts.instance.species = id


func run(host: Node) -> void:
	h = host
	b = Base.new()
	b.host = h
	main = load("res://scenes/main.tscn").instantiate()
	h.add_child(main)
	await TestLib.frames(h, 8)
	p = Game.player as Player
	b.p = p
	b.main = main
	war = SnakeWar.of(p)
	b.war = war
	Game.state = &"play"
	Game.quality = 1
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
	(Game.vehicles as VehicleManager)._reset_all()
	var ok_lane := b._lane()
	_ck(ok_lane, "an open street for the stage")
	sp = SnakeSpecies.instance
	if not _ck(SnakeSpecies.live() and sp != null, "the snake types are live [old fails]"):
		main.queue_free()
		await TestLib.frames(h, 3)
		return
	_ck(SnakeBlasts.SPECIES.size() >= 8 and SnakeBlasts.ROWS.has(&"sp_venom") and SnakeBlasts.ROWS.has(&"sp_void"), "eight snake types, VENOM and VOID among them (%d)" % SnakeBlasts.SPECIES.size())
	_looks()
	await _webs()
	await _bites()
	await _verbs()
	await _rounds()
	_save()
	main.queue_free()
	await TestLib.frames(h, 3)


## Every type has its own colour (far apart in RGB), its own skin number and its own three sounds.
func _looks() -> void:
	var pats := {}
	var worst := 9.0
	var pair := ""
	for i in SnakeBlasts.SPECIES.size():
		var a: StringName = SnakeBlasts.SPECIES[i]
		pats[SnakeSpecies.pattern_of(a)] = true
		for v in ["throw", "burst", "web"]:
			_ck(ResourceLoader.exists("res://assets/audio/sn_%s_%s.ogg" % [SnakeBlasts.VOICE[a], v]), "%s has its %s sound" % [a, v]) if not ResourceLoader.exists("res://assets/audio/sn_%s_%s.ogg" % [SnakeBlasts.VOICE[a], v]) else null
		for j in range(i + 1, SnakeBlasts.SPECIES.size()):
			var ca := SnakeBlasts.color_of(a)
			var cb := SnakeBlasts.color_of(SnakeBlasts.SPECIES[j])
			var d := Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length()
			if d < worst:
				worst = d
				pair = "%s / %s" % [a, SnakeBlasts.SPECIES[j]]
	_ck(pats.size() == SnakeBlasts.SPECIES.size(), "every type has its own skin and web pattern (%d)" % pats.size())
	_ck(worst > 0.35, "no two types share a colour (closest %s: %.2f)" % [pair, worst])


func _webs() -> void:
	var stuck := 0
	var held := 0
	var bitten := 0
	var ground := 0
	var walk := 0
	for id: StringName in SnakeBlasts.SPECIES:
		_type(id)
		sp.webs.clear()                                  # the web of the type before still lies on this spot: it would catch the new one
		await b._stage(1, 9.0)
		var foe: Drone = b._foes[0]
		b._aim(foe)
		await b.frames(3)
		var t0 := int(sp.touches.get(id, 0))
		var l0 := int(sp.webs.by_id.get(id, 0))
		war.cast(&"sv_web", true)
		await b.until(func() -> bool: return war.holds.is_held(foe), 1.5)
		held += 1 if war.holds.is_held(foe) else 0
		stuck += 1 if int(sp.webs.by_id.get(id, 0)) > l0 else 0
		bitten += 1 if int(sp.touches.get(id, 0)) > t0 else 0
		# a web on the street: the foe steps into it and is caught
		sp.webs.clear()
		await b._stage(1, 14.0)
		foe = b._foes[0]
		foe.global_position += b._right() * 6.0          # off the line: the shot is for the street, not for him
		p.camera_rig.aim_at(b._spot + b._dir() * 7.0)
		await b.frames(3)
		var g0 := sp.webs.laid
		war.cast(&"sv_web", true)
		await b.until(func() -> bool: return sp.webs.laid > g0, 1.5)
		var w: Dictionary = sp.webs.list[sp.webs.list.size() - 1] if not sp.webs.list.is_empty() else {}
		if w.is_empty() or (w["n"] as Vector3).y < 0.7:
			continue
		ground += 1
		await b.frames(24)
		var c0 := sp.webs.caught
		foe.global_position = (w["pos"] as Vector3) + Vector3(0.3, 0.0, 0.0)
		await b.until(func() -> bool: return sp.webs.caught > c0, 1.0)
		walk += 1 if sp.webs.caught > c0 and war.holds.is_held(foe) else 0
	var n := SnakeBlasts.SPECIES.size()
	_ck(stuck == n and held == n and bitten == n, "WEB SHOT of every type sticks to the enemy, holds him and bites as its type (%d / %d / %d of %d)" % [stuck, held, bitten, n])
	_ck(ground == n and walk == n, "a web on the street lies flat and catches who steps in, every type (%d laid, %d caught of %d)" % [ground, walk, n])
	# a wall
	_type(&"sp_venom")
	await b._stage(0)
	var wall := {}
	for k in 16:
		var a := TAU * float(k) / 16.0
		var q := PhysicsRayQueryParameters3D.create(b._spot + Vector3(0.0, 1.5, 0.0), b._spot + Vector3(sin(a) * 40.0, 4.0, cos(a) * 40.0), Game.L_WORLD)
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty() and absf((r["normal"] as Vector3).y) < 0.3 and (r["position"] as Vector3).distance_to(b._spot) > 4.0:
			wall = r
			break
	if _ck(not wall.is_empty(), "a wall in reach of the stage"):
		p.camera_rig.aim_at(wall["position"])
		await b.frames(4)
		var l1 := sp.webs.laid
		war.cast(&"sv_web", true)
		await b.until(func() -> bool: return sp.webs.laid > l1, 1.5)
		var w2: Dictionary = sp.webs.list[sp.webs.list.size() - 1] if not sp.webs.list.is_empty() else {"n": Vector3.UP}
		_ck(absf((w2["n"] as Vector3).y) < 0.4, "a web on a wall stands on the wall (normal %s)" % w2["n"])
		# the hero shoots it: it bursts
		await b.frames(30)
		var b0 := sp.webs.bursts
		if w2.has("pos"):
			sp.webs.shot_at(w2["pos"])
		_ck(sp.webs.bursts == b0 + 1, "a shot into a web bursts it")
	# a car: the web rides along
	_type(&"sp_shock")
	await b._stage(0, 10.0, true)
	b._car.global_position = b._spot + b._dir() * 9.0 + Vector3(0.0, 0.3, 0.0)
	await b.frames(6)
	p.camera_rig.aim_at(b._car.global_position + Vector3(0.0, 0.7, 0.0))
	await b.frames(3)
	var hp0 := b._car.hp
	war.cast(&"sv_web", true)
	await b.until(func() -> bool: return b._car.hp < hp0, 1.5)
	var w3: Dictionary = {}
	for e in sp.webs.list:
		if e["host"] == b._car:
			w3 = e
	var p0: Vector3 = w3.get("pos", Vector3.ZERO)
	b._car.global_position += b._right() * 3.0
	await b.frames(4)
	_ck(b._car.hp < hp0 and not w3.is_empty() and (w3["pos"] as Vector3).distance_to(p0) > 2.0, "a web on a car hurts it and rides along (hp %.0f -> %.0f)" % [hp0, b._car.hp])
	_ck(sp.webs.list.size() <= sp.webs.cap(), "never more webs than the tier allows (%d / %d)" % [sp.webs.list.size(), sp.webs.cap()])
	sp.webs.clear()
	await b.frames(2)
	_ck(not (sp.webs.get_node("Draw") as Node3D).visible, "without a web nothing is drawn")


func _bites() -> void:
	# each type leaves its own mark on the middle one of three foes 2.6 m apart
	for id: StringName in SnakeBlasts.SPECIES:
		_type(id)
		await b._stage(3, 9.0)
		var foe: Drone = b._foes[1]
		var hp: Array[float] = []
		for f in b._foes:
			hp.append(f.hp)
		var burn0 := foe.hp
		var ch0 := sp.chained
		var hat0 := sp.hatched
		var dr0 := sp.dragged
		var er0 := sp.erased
		if id == &"sp_void":
			foe.hp = foe.max_hp * 0.2
		sp.touch(foe, 1.0, &"test")
		await b.frames(4)
		match id:
			&"sp_fire":
				await b.frames(70)
				_ck(foe.hp < burn0 - 10.0, "BLAZE burns on after the touch (%.0f)" % (burn0 - foe.hp))
			&"sp_frost": _ck(float(foe._off) > 1.0, "FROST freezes in place (%.1f s)" % float(foe._off))
			&"sp_shock": _ck(sp.chained - ch0 >= 2 and b._foes[0].hp < hp[0], "SHOCK chains to two more (%d)" % (sp.chained - ch0))
			&"sp_acid": _ck(SnakeSpecies.soft(foe) > 1.3 and SnakeSpecies.soft(b._foes[0]) == 1.0, "ACID eats the armour: the gun hits him %.2f times as hard" % SnakeSpecies.soft(foe))
			&"sp_swarm": _ck(sp.hatched > hat0, "SWARM hatches biters (%d)" % (sp.hatched - hat0))
			&"sp_gravity": _ck(sp.dragged - dr0 >= 1, "GRAVITY drags the others to him (%d)" % (sp.dragged - dr0))
			&"sp_venom":
				sp.touch(foe, 1.0, &"test")
				var st := sp.venom_stacks(foe)
				var s0 := sp.spread
				foe.damage(1.0e9)
				await b.until(func() -> bool: return sp.spread > s0, 1.0)
				_ck(st == 2 and sp.spread > s0, "VENOM stacks (%d) and jumps to the next when he falls (%d)" % [st, sp.spread - s0])
			&"sp_void": _ck(sp.erased == er0 + 1 and foe.dead, "VOID erases the weak")
	# two types one after the other: the body wears the web of the last one
	await b._stage(1, 9.0)
	sp.touch(b._foes[0], 1.0, &"test", &"sp_frost")
	sp.touch(b._foes[0], 1.0, &"test", &"sp_fire")
	var worn: Array = sp.webs.list.filter(func(w: Dictionary) -> bool: return bool(w["mark"]) and w["host"] == b._foes[0]).map(func(w: Dictionary) -> StringName: return w["id"])
	_ck(worn == [&"sp_fire"], "a foe bitten by FROST, then BLAZE wears the BLAZE web (%s)" % str(worn))
	# the strong is not erased
	_type(&"sp_void")
	await b._stage(1, 9.0)
	sp.touch(b._foes[0], 1.0, &"test")
	_ck(not b._foes[0].dead, "VOID does not erase a foe with full health")


func _verbs() -> void:
	_type(&"sp_frost")
	var want := SnakeSpecies.pattern()
	for v: StringName in [&"sv_net", &"sv_trap", &"sv_lash", &"sv_pull", &"sv_guard"]:
		await b._stage(3, 3.2 if v == &"sv_lash" else (4.0 if v == &"sv_guard" else 9.0))
		b._aim(b._foes[1])
		await b.frames(3)
		var src := StringName(String(v).substr(3))
		var n0 := int(sp.by_src.get(src, 0))
		war.cast(v, true)
		var skin := [false]
		var bit := func() -> bool:
			for bd in SnakeSwarm.current.bodies:
				if bd.pattern == want:
					skin[0] = true
			if SnakeTendrilPool.current != null:
				for t in SnakeTendrilPool.current.tendrils:
					if t.pattern == want:
						skin[0] = true
			return int(sp.by_src.get(src, 0)) > n0
		if v == &"sv_trap":
			await b.frames(50)
			bit.call()
			if not war.verbs.trap_list.is_empty():
				b._foes[1].global_position = (war.verbs.trap_list[0]["pos"] as Vector3) + Vector3(0.4, 0.0, 0.0)
		await b.until(bit, 5.0)
		_ck(int(sp.by_src.get(src, 0)) > n0, "%s bites as the chosen type" % SnakeRows.row(v)["name"])
		_ck(skin[0], "%s: its snakes wear the skin of the type" % SnakeRows.row(v)["name"])
	await b._stage(1, 9.0)
	war.cast(&"sv_shield", true)
	await b.frames(20)
	var s0 := int(sp.by_src.get(&"shield", 0))
	war.verbs.shield_absorb(20.0, SnakeAim.center_of(b._foes[0]))
	_ck(int(sp.by_src.get(&"shield", 0)) > s0, "SNAKE SHIELD answers a hit with the bite of the type")
	_ck(SnakeWar.look_color(&"sv_trap") == SnakeBlasts.color_of(&"sp_frost") and SnakeWar.look_color(&"sb_coil") == SnakeRows.color_of(&"sb_coil"), "the aim ring and the hands of a verb shine in the type's colour, a bomb keeps its own")
	_ck(SnakeSpecies.tint(Color.WHITE) == SnakeBlasts.color_of(&"sp_frost"), "the swing and zip ropes take the colour of the type")


func _rounds() -> void:
	WeaponDefs.hero_mode = false
	_type(&"sp_acid")
	sp.chosen = false
	SnakeSpecies.forced_rounds = -1
	_ck(not SnakeSpecies.loaded() and SnakeSpecies.tracer(Color.WHITE) == Color.WHITE, "nothing chosen: the gun shoots plain rounds")
	sp.chosen = true
	var forms := {}
	for id: StringName in WeaponDefs.IDS:
		forms[SnakeSpecies.form_of(WeaponDefs.DEFS[id])] = true
	_ck(forms.size() >= 5, "the form of the rounds follows the kind of gun: %s" % str(forms.keys()))
	for g: StringName in [&"carbine", &"scatter"]:
		if not WeaponDefs.DEFS.has(g):
			continue
		WeaponDefs.unlock(g)
		await b._stage(1, 7.0)
		p.weapon.switch_to(g, true)
		b._aim(b._foes[0])
		await b.frames(30)
		var r0 := sp.round_bites
		var e0 := war.energy()
		Input.action_press(&"fire")
		await b.until(func() -> bool:
			b._aim(b._foes[0])
			return sp.round_bites > r0, 3.0)
		Input.action_release(&"fire")
		_ck(sp.round_bites > r0 and StringName(sp.last_round.get("id", &"")) == &"sp_acid", "%s: a hit bites as ACID (%s)" % [g, sp.last_round.get("form", "")])
		_ck(war.energy() < e0, "%s: the bite costs snake energy (%.1f -> %.1f)" % [g, e0, war.energy()])
		p.snake.energy = SnakeSpecies.RESERVE - 5.0
		_ck(not SnakeSpecies.loaded(), "%s: under the reserve the gun goes plain, the swing keeps its energy" % g)
		p.snake.energy = SnakePower.max_energy()


func _save() -> void:
	SnakeBlasts.instance.select(&"sp_void")
	SnakeBlasts.instance.species = &"sp_fire"
	sp.load_choice()
	_ck(not ProfileFiles.writable() or SnakeSpecies.current() == &"sp_void", "the chosen type is kept with the profile (%s)" % SnakeSpecies.current())
	ProfileFiles.remove([SnakeSpecies.SAVE] as Array[String])
