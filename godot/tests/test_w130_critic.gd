extends RefCounted
## w130-critic: the defects the independent review of wave 130 found, each checked with REAL FINGERS in the real main scene (Game.force_touch, the phone-only layers on:
## CrateReveal._quiet = 0, InputEventScreenTouch / Drag through Input.parse_input_event via tests/w116_fingers.gd, window 1200 x 540). Set-up by code only: the hero is put at the
## spot, the hour is set. W130C_OLD=1 = the code before the review's fixes: every check marked [old fails] fails with it. C130_PARTS=aliens,... (default all).
##   aliens   the hero walks by the left thumb round the airport gates, the terminal and the army base (wave 130 put crews, travellers and soldiers there) with the alien world
##            as in normal play (street encounters off): no alien is put on the field (first seen within 60 m of the pad) and none bites him. Before: a DUNE MAW rose under him every ~10 s (30 hp), he died at the terminal (review bot frame).
##   events   the hero walks about the army base (out of the city) for 60 game s doing nothing: no street event is put 300 m away at the city's edge and the heat stays 0.
##            Before: CONVOY AMBUSH at the city's edge, its strikers went back to the pool, the ambush ended as a SUCCESS (+1.0 heat), the wave 130 hunters came and
##            killed him at the base.
##   heli     wanted level 4 in the downtown core (towers of 44-88 m): the hero runs by the left thumb; the police helicopter (wave 130) must never be inside a building.
##            Before: it flew at 34 m over the ground, straight through the towers on its circle and on its way in.
##   striker  on a downtown street (the people's own calls switched off), two STRIKER drones (kamikaze) come at the hero as he walks by the left thumb and blow themselves up: the heat stays 0 and no hunter comes.
##            Before: each blast counted as his kill (+0.15 heat each): wanted level 1 and the wave 130 hunters after him for nothing.
##   camera   wanted level 5 on a downtown street, the hero runs and turns by the thumbs: no hunter is drawn inside 2 m of the camera (a drone or trooper there fills the
##            phone's screen: review frames showed a blue stalker and a dark body covering the view).
## Run: tools/test.sh tests/test_w130_critic.gd (camera, striker, heli), tests/test_w130_critic_b.gd (events), tests/test_w130_critic_c.gd (aliens)
const TIMEOUT_SECONDS := 140
const Fingers := preload("res://tests/w116_fingers.gd")
const CE := preload("res://scripts/world/city_events.gd")

var host: Node
var main: Node
var fg: Fingers
var p: Player
var old := OS.get_environment("W130C_OLD") == "1"
var hits := 0
var parts_here: Array = ["camera", "striker", "heli"]             ## this file's parts (the runner gives a file 140 s): events in _b, aliens in _c


func f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame


func run(h: Node) -> void:
	host = h
	CriticW130.on = not old
	for fl in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fl))
	Sfx.muted = true
	Game.force_touch = true
	seed(1300)
	h.get_tree().root.size = Vector2i(1200, 540)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await f(20)
	Game.state = &"play"
	CrateReveal._quiet = 0
	MissionGuide.auto_recover = false
	p = Game.player as Player
	fg = Fingers.new(h)
	Engine.physics_ticks_per_second = 120
	Engine.time_scale = 3.0
	Engine.max_physics_steps_per_frame = 8
	var parts := OS.get_environment("C130_PARTS")
	for part in parts_here:
		if parts == "" or parts.contains(part):
			var t0 := Time.get_ticks_msec()
			await call("_part_" + part)
			fg.up_all()
			print("part %s %.1f s" % [part, (Time.get_ticks_msec() - t0) / 1000.0])
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	MissionGuide.auto_recover = true
	CrateReveal._quiet = -1
	CriticW130.on = true
	Game.state = &"menu"
	Game.force_touch = false
	main.queue_free()
	await f(2)


func _put(at: Vector3, yaw: float) -> void:
	fg.up_all()
	for i in 4:
		p.teleport_to(at)
		p.velocity = Vector3.ZERO
		await f(20)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.1)


func _on_hurt(a: float) -> void:
	hits += 1
	if OS.get_environment("C130_DEBUG") != "" and hits < 12:
		var best := ""
		var bd := 1.0e9
		for e in (Game.enemies as EnemyManager).list:
			if e.active and not e.dead and e.global_position.distance_to(p.last_hurt_from) < bd:
				bd = e.global_position.distance_to(p.last_hurt_from)
				best = "%s %.0f m" % [e.type, bd]
		var info := ""
		for e in (Game.enemies as EnemyManager).list:
			if e.active and not e.dead and e.global_position.distance_to(p.last_hurt_from) < 4.0:
				info = "%s fac=%s squad=%s reinf=%s aware=%s friendly=%s home=%s metas=%s" % [e.type, e.get(&"faction"), e.get(&"squad"), e.reinforce, e.aware, e.friendly, e.home.snapped(Vector3.ONE), e.get_meta_list()]
		print("  DBG hurt %.0f from %s hero %s nearest enemy %s | %s heat=%.2f" % [a, p.last_hurt_from.snapped(Vector3.ONE), p.global_position.snapped(Vector3.ONE), best, info, Game.heat])


func _part_aliens() -> void:
	var aw := AlienWorld.instance
	TestLib.check(aw != null and aw.enabled, "aliens: the alien world runs")
	if aw == null:
		return
	p.hurt.connect(_on_hurt)
	var em := Game.enemies as EnemyManager
	var spots := {"gates": Vector3(1139.0, 0.0, -690.0), "terminal": Vector3(1099.0, 0.0, -680.0), "base": Vector3(TankRoster.BASE_LOCAL.x - 7.0, 0.0, TankRoster.BASE_LOCAL.z + 22.0)}
	var worst := {}
	if Encounters.current != null:
		Encounters.current.enabled = false                         # the street encounters are not the subject here (only the alien world)
	for k: String in spots:
		var at := Airport.to_world(spots[k])
		at.y = Vehicle._terrain_y(at.x, at.z) + 0.6
		aw.clear_all()
		em.patrol_groups().clear()
		em.clear()
		Game.heat = 0.0
		var ax := Airport.to_world(spots[k] + Vector3(1.0, 0.0, 0.0)) - Airport.to_world(spots[k])
		await _put(at, atan2(-ax.x, -ax.z))                             # facing airside (local +x): the land side of the terminal is the city's edge
		p.hp = p.max_hp
		hits = 0
		var h0 := int(aw.stats_data["hero_hits"])
		var near := 0
		var seeded := 0
		var seen := {}
		for s in 8:                                                      # 24 game s: the left thumb walks him about the place
			fg.stick(Vector2(0.4 * sin(float(s) * 1.7), -0.7) if s % 3 != 2 else Vector2.ZERO)
			await f(360)
			var n := 0
			for c in aw.creatures:
				if is_instance_valid(c) and not seen.has(c.get_instance_id()):
					seen[c.get_instance_id()] = true
					if Airport.inside(c.global_position.x, c.global_position.z, 60.0):
						seeded += 1                                     # first seen on the field (+60 m): it was put there
						if OS.get_environment("C130_DEBUG") != "":
							print("  DBG seeded %s site=%s at %s hero %s" % [c.id, c.site, c.global_position.snapped(Vector3.ONE), p.global_position.snapped(Vector3.ONE)])
				if is_instance_valid(c) and not c.dead and c.global_position.distance_to(p.global_position) < 60.0:
					n += 1
					if OS.get_environment("C130_DEBUG") != "":
						print("  DBG alien %s site=%s at %s inside90=%s hero %s" % [c.id, c.get(&"site"), c.global_position.snapped(Vector3.ONE), Airport.inside(c.global_position.x, c.global_position.z, 90.0), p.global_position.snapped(Vector3.ONE)])
			near = maxi(near, n)
		fg.stick(Vector2.ZERO)
		var bites := int(aw.stats_data["hero_hits"]) - h0
		worst[k] = [seeded, bites, near]
		print("aliens %s: aliens put on the field %d, alien bites %d, aliens within 60 m (max) %d, all hits %d, hp %.0f" % [k, seeded, bites, near, hits, p.hp])
	for k: String in worst:
		TestLib.check(int(worst[k][0]) == 0 and int(worst[k][1]) == 0, "aliens [old fails]: no alien put on the airfield and no bite at the %s (%d put there, %d bites)" % [k, worst[k][0], worst[k][1]])
	if Encounters.current != null:
		Encounters.current.enabled = true
	p.hurt.disconnect(_on_hurt)


var _events: Array = []


func _on_event(e: Dictionary) -> void:
	_events.append([e["kind"], Vector2(e["pos"].x - p.global_position.x, e["pos"].z - p.global_position.z).length()])


func _part_events() -> void:
	var ce: Node = CE.current
	TestLib.check(ce != null, "events: the street events run")
	if ce == null:
		return
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	var at := Airport.to_world(Vector3(TankRoster.BASE_LOCAL.x - 7.0, 0.0, TankRoster.BASE_LOCAL.z + 22.0))
	at.y = Vehicle._terrain_y(at.x, at.z) + 0.6
	var em := Game.enemies as EnemyManager
	em.patrol_groups().clear()
	em.clear()
	await _put(at, 0.0)
	ce.call(&"reset")
	Game.heat = 0.0
	ce.spawned.connect(_on_event)
	var top := 0.0
	var ended0: int = ce.get(&"completed")
	for s in 20:                                                        # 60 game s, the left thumb walks him up and down the vehicle row
		fg.stick(Vector2(0.0, -0.8 if (s / 5) % 2 == 0 else 0.8))
		await f(360)
		top = maxf(top, Game.heat)
	fg.stick(Vector2.ZERO)
	ce.spawned.disconnect(_on_event)
	TestMode.god = false
	print("events: %s, completed %d, top heat %.2f" % [_events, int(ce.get(&"completed")) - ended0, top])
	var far := 0
	for ev in _events:
		if float(ev[1]) > 200.0:
			far += 1
	TestLib.check(far == 0, "events [old fails]: no street event put 200+ m away while out of the city (%d)" % far)
	TestLib.check(top <= 0.0, "events [old fails]: the heat stays 0 while he does nothing at the army base (top %.2f)" % top)
	Game.heat = 0.0
	if Encounters.current != null:
		Encounters.current.enabled = true


func _part_heli() -> void:
	var hu := Hunters.current
	TestLib.check(hu != null, "heli: the hunters run")
	if hu == null:
		return
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	var lay := (Game.world as City).layout
	var at := Vector3(CityLayout.road_center(CityLayout.N / 2), 0.6, CityLayout.road_center(CityLayout.N / 2) + 20.0)
	var em := Game.enemies as EnemyManager
	em.patrol_groups().clear()
	em.clear()
	await _put(at, 0.0)
	Game.heat = 4.0
	var samples := 0
	var inside := 0
	var worst := 0.0
	var top := 0.0
	for s in 120:                                                       # 40 game s: run along the street, stop, turn back
		if s % 30 == 0:
			fg.stick(Vector2(0.0, -1.0) if (s / 30) % 2 == 0 else Vector2(0.0, 1.0))
		if s % 30 == 20:
			fg.stick(Vector2.ZERO)
		Game.heat = maxf(Game.heat, 4.0)
		await f(40)
		var hv := hu.heli
		if hv == null or not is_instance_valid(hv):
			continue
		samples += 1
		var hp := hv.global_position
		top = maxf(top, hp.y)
		var roof := 0.0
		for o: Vector3 in [Vector3.ZERO, Vector3(5.0, 0.0, 0.0), Vector3(-5.0, 0.0, 0.0), Vector3(0.0, 0.0, 5.0), Vector3(0.0, 0.0, -5.0)]:
			roof = maxf(roof, lay.height_at(hp.x + o.x, hp.z + o.z))
		if hp.y - 1.0 < roof:
			inside += 1
			worst = maxf(worst, roof - hp.y)
	fg.stick(Vector2.ZERO)
	Game.heat = 0.0
	TestMode.god = false
	await f(60)
	print("heli: %d samples with the helicopter, %d inside a building (worst %.1f m under the roof), top %.0f m" % [samples, inside, worst, top])
	TestLib.check(samples >= 20, "heli: the police helicopter came at level 4 (%d samples)" % samples)
	TestLib.check(inside == 0, "heli [old fails]: the helicopter is never inside a building (%d of %d samples, %.1f m under a roof)" % [inside, samples, worst])
	if Encounters.current != null:
		Encounters.current.enabled = true


func _part_striker() -> void:
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	var em := Game.enemies as EnemyManager
	var rc := CityLayout.road_center(CityLayout.N / 2 + 3)
	var at := Vector3(rc, 0.6, rc + 40.0)                              # a downtown street (the drones are held to the city)
	var npc = (Game.world as City).ambient.npc
	npc.enabled = false                                               # set-up: the people's own 'call the patrol' after a blast is not the subject here
	em.patrol_groups().clear()
	em.clear()
	await _put(at, 0.0)
	Game.heat = 0.0
	var fwd := Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	var made := 0
	for i in 2:
		var sp := at + fwd * 26.0 + Vector3(-fwd.z, 0.0, fwd.x) * (float(i) * 4.0 - 2.0)
		sp.y = Vehicle._terrain_y(sp.x, sp.z) + 2.0
		var d := em.spawn(&"striker", sp, true)                        # set-up: two strikers that already saw him
		if d != null:
			made += 1
	TestLib.check(made == 2, "striker: two strikers set up (%d)" % made)
	var top := 0.0
	var gone := 0
	for s in 40:                                                        # 12 game s: he walks towards them, then stands
		fg.stick(Vector2(0.0, -0.6) if s < 10 else Vector2.ZERO)
		await f(36)
		top = maxf(top, Game.heat)
		if OS.get_environment("C130_DEBUG") != "" and s % 5 == 0:
			for e in em.list:
				if e.type == &"striker":
					print("  DBG striker active=%s dead=%s aware=%s d=%.1f y=%.1f hero_y=%.1f" % [e.active, e.dead, e.aware, e.global_position.distance_to(p.global_position), e.global_position.y, p.global_position.y])
	fg.stick(Vector2.ZERO)
	var hunters := 0
	for e in em.list:
		if e.active and not e.dead:
			if e.type == &"striker":
				gone -= 1
			if e.reinforce:
				hunters += 1
	gone += made
	npc.enabled = true
	print("striker: %d of %d blew up, top heat %.2f, hunters %d" % [gone, made, top, hunters])
	TestLib.check(gone >= 1, "striker: a striker reached him and blew up (%d)" % gone)
	TestLib.check(top <= 0.0 and hunters == 0, "striker [old fails]: their own blasts make him no wanted man (top heat %.2f, %d hunters)" % [top, hunters])
	TestMode.god = false
	Game.heat = 0.0
	await f(30)
	if Encounters.current != null:
		Encounters.current.enabled = true


## Runs last in every frame (after the camera rig and the enemies' lens guard): what this frame draws.
class LastSampler extends Node:
	var cb: Callable
	func _ready() -> void:
		process_priority = 1000
	func _process(_d: float) -> void:
		if cb.is_valid():
			cb.call()


var _cam_frames := 0
var _cam_blocked := 0
var _cam_closest := 1.0e9


func _sample_camera() -> void:
	var cam := Game.camera
	var em := Game.enemies as EnemyManager
	if cam == null or em == null:
		return
	_cam_frames += 1
	var hit := false
	for e in em.list:
		if not e.active or e.dead or e.model == null or not e.model.is_visible_in_tree():
			continue
		var d := cam.global_position.distance_to(e.center())
		_cam_closest = minf(_cam_closest, d)
		if d < 2.0:
			hit = true
	if hit:
		_cam_blocked += 1


func _part_camera() -> void:
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	var em := Game.enemies as EnemyManager
	var rc := CityLayout.road_center(CityLayout.N / 2 - 2)
	var at := Vector3(rc, 0.6, rc + 30.0)
	em.patrol_groups().clear()
	em.clear()
	await _put(at, 0.0)
	Game.heat = 5.0
	var smp := LastSampler.new()
	smp.cb = _sample_camera
	host.add_child(smp)
	for s in 900:                                                       # 30 game s
		if s % 150 == 0:
			fg.stick(Vector2(0.0, -1.0) if (s / 150) % 2 == 0 else Vector2(0.3, 1.0))
		if s % 150 == 90:
			fg.stick(Vector2.ZERO)
			fg.look(300.0, 0.0, 6)
		Game.heat = 5.0
		await f(4)
	smp.queue_free()
	fg.stick(Vector2.ZERO)
	Game.heat = 0.0
	TestMode.god = false
	await f(30)
	print("camera: %d of %d frames with a hunter drawn inside 2 m of the camera (closest %.2f m)" % [_cam_blocked, _cam_frames, _cam_closest])
	TestLib.check(_cam_frames > 100, "camera: frames sampled (%d)" % _cam_frames)
	TestLib.check(_cam_blocked == 0, "camera [old fails]: no hunter drawn inside 2 m of the camera (%d of %d frames, closest %.2f m)" % [_cam_blocked, _cam_frames, _cam_closest])
	if Encounters.current != null:
		Encounters.current.enabled = true
