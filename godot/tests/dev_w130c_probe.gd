extends RefCounted
## w130-critic DEV PROBE (not a check): who hurts the hero when he just stands / walks at the airport, the army base and in the city, with the world as in normal play
## (encounters, traffic, patrols on). Prints every hit: amount, the attacker's position, the nearest enemies with type, faction, aware, reinforce; and the heat.
##   tools/test.sh tests/dev_w130c_probe.gd
const TIMEOUT_SECONDS := 140
const Fingers := preload("res://tests/w116_fingers.gd")
var host: Node
var p: Player
var log_n := 0


func f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame


func run(h: Node) -> void:
	host = h
	for fl in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fl))
	Sfx.muted = true
	Game.force_touch = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await f(20)
	Game.state = &"play"
	CrateReveal._quiet = 0
	p = Game.player as Player
	var fg := Fingers.new(h)
	Engine.physics_ticks_per_second = 120
	Engine.time_scale = 3.0
	Engine.max_physics_steps_per_frame = 8
	p.hurt.connect(_on_hurt)
	var spots := {"city": p.global_position, "gates": Airport.to_world(Vector3(1139.0, 0.0, -690.0)), "terminal": Airport.to_world(Vector3(1099.0, 0.0, -680.0)),
		"base": Airport.to_world(Vector3(TankRoster.BASE_LOCAL.x - 7.0, 0.0, TankRoster.BASE_LOCAL.z + 22.0))}
	var only := OS.get_environment("PROBE_ONLY")
	for k: String in spots:
		if only != "" and only != k:
			continue
		var at: Vector3 = spots[k]
		at.y = Vehicle._terrain_y(at.x, at.z) + 0.6
		p.hp = p.max_hp
		Game.heat = 0.0
		for i in 4:
			p.teleport_to(at)
			p.velocity = Vector3.ZERO
			await f(20)
		print("=== %s at %s" % [k, at.snapped(Vector3.ONE)])
		_enemies()
		for s in 12:
			fg.stick(Vector2(0.3 * sin(float(s)), -0.6) if s % 3 != 2 else Vector2.ZERO)
			await f(120)
			print("t=%d hp=%.0f heat=%.2f dead=%s pos=%s" % [s, p.hp, Game.heat, p._dead, p.global_position.snapped(Vector3.ONE)])
			if s % 4 == 3:
				_enemies()
			if p._dead:
				break
		fg.stick(Vector2.ZERO)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Game.state = &"menu"
	main.queue_free()
	await f(2)


func _enemies() -> void:
	var em := Game.enemies as EnemyManager
	var hp := p.global_position
	var rows: Array = []
	for e in em.list:
		if e.active and not e.dead:
			rows.append([e.global_position.distance_to(hp), "%s fac=%s aware=%s friendly=%s reinf=%s los=%s" % [e.type, e.get(&"faction"), e.aware, e.friendly, e.reinforce, e.los]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r in rows.slice(0, 6):
		print("   enemy %.0f m %s" % [r[0], r[1]])
	for w in host.get_tree().root.find_children("*", "", true, false):
		pass


func _on_hurt(amount: float) -> void:
	log_n += 1
	if log_n > 40:
		return
	var from := p.last_hurt_from
	var em := Game.enemies as EnemyManager
	var best := ""
	var bd := 1.0e9
	for e in em.list:
		if e.active and not e.dead and e.global_position.distance_to(from) < bd:
			bd = e.global_position.distance_to(from)
			best = "%s (%.1f m from the source)" % [e.type, bd]
	print("HURT %.1f from %s (%.0f m) nearest enemy to source: %s heat=%.2f" % [amount, from.snapped(Vector3.ONE), from.distance_to(p.global_position), best, Game.heat])
