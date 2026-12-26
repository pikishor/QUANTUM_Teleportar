extends RefCounted
## w149 store trailer (not a suite test; tools/release/trailer_w149.sh runs it under Movie Maker, so the picture AND the game's own audio mix are recorded).
## REAL PLAY: the real main scene with the phone HUD, traffic, people, music and sound on. Every move is a finger (tests/w116_fingers.gd: the left thumb on the stick, fingers on
## SPRINT, FIRE, PULSE, THROW, ENTER, GAS). STAGED, and said so in trailer.txt: the place and hour of each scene, the enemies of the fight (spawned 16 to 30 m ahead, they
## shoot back; the hero is kept alive), the car at the kerb and the helicopter on the avenue.
## Prints "W149CUT <scene> <first frame> <last frame>" (movie frames): the tool keeps those stretches, picture and sound together, and drops the set-up between them.
const TIMEOUT_SECONDS := 3000
const Fingers := preload("res://tests/w116_fingers.gd")

var host: Node
var fg: Fingers
var p: Player
var em: EnemyManager
var vm: VehicleManager
var f0 := 0


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().process_frame


func _frame() -> int:
	return Engine.get_process_frames() - f0


func _cut(scene: String, a: int) -> void:
	print("W149CUT %s %d %d" % [scene, a, _frame()])


func _place(pos: Vector3, yaw: float, hour: float) -> void:
	fg.up_all()
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(hour)
	if p.vehicle != null:
		vm.exit_vehicle()
		await _f(20)
	p.teleport_to(pos)
	p.camera_rig.reset_view(yaw, -0.08)
	p.yaw = yaw
	p.velocity = Vector3.ZERO
	p.hp = p.max_hp
	await _f(50)


func _tap(finger: int, action: StringName, hold := 5) -> bool:
	if not fg.press(finger, action):
		print("W149 note: no %s button on screen" % action)
		return false
	await _f(hold)
	fg.up(finger)
	return true


func run(h: Node) -> void:
	host = h
	f0 = 0                                                            # Movie Maker writes a picture for every engine frame from the first one
	Game.force_touch = true
	Sfx.muted = false
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(30)
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	await _f(20)
	Game.state = &"play"
	CrateReveal._quiet = 0
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	vm = Game.vehicles as VehicleManager
	fg = Fingers.new(host)
	for n in host.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	for n in host.get_tree().root.find_children("*", "Weather", true, false):
		(n as Weather).set_state(&"clear", true)
	var board := (Game.missions as Missions).board if Game.missions != null else null
	if board != null:
		board.auto_open = false
		board.first_pending = false
	em.patrol_groups().clear()
	em.clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	Game.heat = 0.0
	TestMode.god = false
	TestLib.check(p != null and fg.tc != null, "the game runs with the phone HUD")
	var only := OS.get_environment("W149_SCENES")
	for s: String in ["run", "fight", "drive", "blast", "fly"]:
		if only == "" or only.split(",").has(s):
			await call("_s_" + s)
	fg.up_all()
	await _f(4)
	print("W149END %d" % _frame())
	main.queue_free()
	await _f(2)


## The hero sprints up the avenue's sidewalk at dusk.
func _s_run() -> void:
	await _place(Vector3(12.5, 0.5, 66.0), 0.0, 18.8)
	# the first take ran the hero into a cafe chair and held him there: the lane is probed first (rays at shin, hip and head height along 34 m, three abreast,
	# against everything the hero's body collides with) and the clearest one of the sidewalk is taken
	var best := 12.5
	var best_d := -1.0
	for x: float in [12.5, 11.4, 13.4, 10.6, 14.2, 9.8]:
		var d := _lane_clear(Vector3(x, 0.0, 66.0), Vector3(0.0, 0.0, -1.0), 34.0)
		if d > best_d + 0.5:
			best_d = d
			best = x
	print("W149 note: the run takes the lane x=%.1f (clear for %.0f m)" % [best, best_d])
	if best != 12.5:
		await _place(Vector3(best, 0.5, 66.0), 0.0, 18.8)
	fg.stick(Vector2(0.0, -1.0))                                      # a full push of the stick is the sprint
	await _f(26)
	var a := _frame()
	await _f(50)
	fg.look(-50.0, 0.0, 10)
	await _f(55)
	_cut("run", a)
	fg.up_all()


## Metres of free way from `from` along `dir`: the shortest hit of nine rays (three heights, three abreast) against the hero's own collision mask.
func _lane_clear(from: Vector3, dir: Vector3, reach: float) -> float:
	var space := p.get_world_3d().direct_space_state
	var side := Vector3(-dir.z, 0.0, dir.x)
	var free := reach
	for h: float in [0.35, 0.95, 1.6]:
		for k: float in [-0.5, 0.0, 0.5]:
			var o := from + side * k + Vector3(0.0, h, 0.0)
			var q := PhysicsRayQueryParameters3D.create(o, o + dir * reach, p.collision_mask)
			q.exclude = [p.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				free = minf(free, o.distance_to(hit["position"]))
	return free


func _foes(yaw: float, kinds: Array, d0: float) -> Array:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var rt := Vector3(cos(yaw), 0.0, -sin(yaw))
	var out: Array = []
	for i in kinds.size():
		var at := p.global_position + fwd * (d0 + 2.6 * float(i)) + rt * (float(i % 3) - 1.0) * 3.5
		var d := em.spawn(kinds[i], Vector3(at.x, 0.0, at.z), true)
		if d != null:
			out.append(d)
	return out


## A street fight on the avenue: FIRE held, the thumb strafes, then QUANTUM PULSE.
func _s_fight() -> void:
	await _place(Vector3(11.5, 0.5, 96.0), 0.0, 12.5)
	var foes := _foes(0.0, [&"operative", &"sentinel", &"operative", &"striker", &"operative", &"sentinel"], 16.0)
	TestLib.check(foes.size() >= 4, "the fight has its enemies (%d)" % foes.size())
	await _f(20)
	var a := _frame()
	fg.press(1, &"fire")
	fg.stick(Vector2(-0.8, -0.3))
	await _f(55)
	fg.stick(Vector2(0.8, -0.3))
	await _f(55)
	p.hp = p.max_hp                                                   # staged: the hero is kept alive for the film
	fg.stick(Vector2(0.0, -1.0))
	await _f(30)
	fg.up(1)
	await _tap(2, &"pulse", 6)
	fg.press(1, &"fire")
	await _f(70)
	_cut("fight", a)
	fg.up_all()
	em.clear()
	Game.heat = 0.0
	await _f(30)


## A car at the kerb: ENTER by finger, GAS held, the thumb steers down the avenue at dusk.
func _s_drive() -> void:
	await _place(Vector3(4.0, 0.5, 150.0), 0.0, 18.6)
	vm._fixed_n += 1                                                  # the street's cars fill the cap: this one stands outside it, as a car the hero called in does
	var car := vm.spawn_parked(&"sport", Vector3(1.5, 0.3, 146.0), 0.0)
	TestLib.check(car != null, "a car stands at the kerb")
	if car == null:
		vm._count_fixed()
		return
	car.set_meta(&"hold", true)
	car.set_meta(&"called", true)
	vm._count_fixed()
	await _f(20)
	var a := _frame()
	for i in 120:
		if fg.button_label(&"interact") == "ENTER":
			break
		fg.stick(Vector2(-0.6, -0.8))
		await _f(1)
	fg.stick(Vector2.ZERO)
	await _f(3)
	await _tap(2, &"interact", 5)
	for i in 90:
		if p.vehicle == car:
			break
		await _f(1)
	TestLib.check(p.vehicle == car, "a finger on ENTER takes the car")
	fg.press(7, &"move_forward")
	await _f(110)
	fg.stick(Vector2(0.55, 0.0))
	await _f(16)
	fg.stick(Vector2(-0.55, 0.0))
	await _f(22)
	fg.stick(Vector2.ZERO)
	await _f(60)
	_cut("drive", a)
	fg.up_all()
	await _f(10)


## Amped up: a singularity frag into a squad at night, then the guns again.
func _s_blast() -> void:
	await _place(Vector3(-40.0, 0.5, 12.6), PI * 0.5, 21.5)
	Gear.throwable = &"singularity"
	p.throwables.refill()
	var foes := _foes(PI * 0.5, [&"operative", &"operative", &"sentinel", &"operative", &"striker"], 13.0)
	TestLib.check(foes.size() >= 3, "the squad is there (%d)" % foes.size())
	await _f(15)
	var a := _frame()
	if not await _tap(2, &"throw_item", 5):
		if await _tap(2, &"more", 5):
			await _f(8)
			await _tap(2, &"throw_item", 5)
	fg.press(1, &"fire")
	fg.stick(Vector2(0.5, 0.4))
	await _f(75)
	p.hp = p.max_hp
	fg.up(1)
	await _tap(2, &"pulse", 6)
	fg.press(1, &"fire")
	await _f(50)
	_cut("blast", a)
	fg.up_all()
	em.clear()
	Game.heat = 0.0
	await _f(30)


## A helicopter on the avenue: ENTER by finger, UP held, over the roofs at dusk.
func _s_fly() -> void:
	await _place(Vector3(3.6, 0.5, 46.5), PI, 18.9)                   # ahead of the helicopter: the first take came from behind it, where the street's cars queue, and ENTER took a taxi
	vm._fixed_n += 1
	var heli := vm.spawn_parked(&"h_utility", Vector3(0.0, 0.3, 52.0), 0.0)
	vm._count_fixed()
	TestLib.check(heli != null, "a helicopter stands on the avenue")
	if heli == null:
		return
	heli.set_meta(&"hold", true)
	heli.set_meta(&"called", true)
	vm._count_fixed()
	await _f(20)
	var dd := heli.global_position - p.global_position
	p.camera_rig.reset_view(atan2(-dd.x, -dd.z), -0.1)
	await _f(3)
	var a := _frame()
	for i in 150:
		# ENTER is pressed only when the helicopter is the nearest vehicle to the hero (ENTER takes the nearest one)
		var nearest: Vehicle = null
		var nd := 1.0e9
		for v: Vehicle in vm.list:
			var d := Vector2(v.global_position.x - p.global_position.x, v.global_position.z - p.global_position.z).length()
			if d < nd:
				nd = d
				nearest = v
		if fg.button_label(&"interact") == "ENTER" and nearest == heli:
			break
		var to := heli.global_position - p.global_position
		p.camera_rig.reset_view(atan2(-to.x, -to.z), -0.1)
		fg.stick(Vector2(0.0, -1.0) if Vector2(to.x, to.z).length() > 2.2 else Vector2.ZERO)
		await _f(1)
	fg.stick(Vector2.ZERO)
	await _f(3)
	await _tap(2, &"interact", 5)
	for i in 90:
		if p.vehicle != null:
			break
		await _f(1)
	TestLib.check(p.vehicle == heli, "a finger on ENTER boards the helicopter")
	if p.vehicle != heli:
		return                                                        # no cut is printed: the tool refuses a scene that was not filmed
	await _f(20)
	var up := fg.press(5, &"jump") or fg.press(5, &"fly")
	if not up:
		print("W149 note: no UP button on screen")
	await _f(80)
	fg.stick(Vector2(0.0, -1.0))
	await _f(130)
	_cut("fly", a)
	fg.up_all()
