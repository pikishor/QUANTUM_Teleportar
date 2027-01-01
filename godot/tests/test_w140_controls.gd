extends RefCounted
## w140-controls (docs/sprint/score_w139.md: "BLAST and ENTER / HIJACK share one place ... a finger meant for BLAST seated the hero in a car in 3 of 6 snake runs";
## "the swipe back down returned in only 1 of 5 tries"; w139-snakes: "a held aim whose thumb drifts more than 34 px up or down now changes the species and cancels the throw").
## The real main scene as an 844x390 phone, REAL FINGERS (tests/touch_audit_lib.gd: InputEventScreenTouch / Drag through Input.parse_input_event), touch HUD on.
##   places   BLAST stays on screen, in the same place, when a car comes into reach; ENTER comes up in ANOTHER place (the two discs and their answering circles apart);
##            a finger on BLAST's place beside the car throws a snake and seats nobody; a finger on ENTER seats him and throws nothing
##   flicker  a car that goes in and out of reach every 4 frames: what answers at BLAST's place is BLAST in every frame
##   drift    a held aim (0.6 s) whose thumb then slides 20 px, or 45 px, still throws on release and keeps the species; a quick tap that slides 22 px throws
##            (px of the 844x390 phone: 22 px is 3.7 mm of glass; the wave 139 swipe began at 18 px)
##   swipes   a quick flick up (48 px in 4 moves) = the next species; a flick down along a thumb's arc (10 px sideways per 12 down) = the one before; five flicks down in a
##            row go back five; a flick down beside a stopped car changes the species and seats nobody; no flick throws
## Fail first: W140C_OLD=1 (the wave 139 controls) fails every check marked [old fails]. Run: tools/test.sh tests/test_w140_controls.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
const YAW := -PI * 0.5
var a: Audit
var p: Player
var sb: SnakeBlasts
var vm: VehicleManager
var at := Vector2.INF                 ## where BLAST stands on a bare street


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


func _blast() -> Dictionary:
	await a.until(func() -> bool: return not a.hud_button("snake_blast").is_empty(), 60)
	return a.hud_button("snake_blast")


## The action that answers a finger at `pos` right now.
func _under(pos: Vector2) -> String:
	return String(a.tc.button_under(pos).get("action", &""))


func _next(id: StringName, dir: int) -> StringName:
	var i := SnakeBlasts.SPECIES.find(id)
	return SnakeBlasts.SPECIES[(i + dir + SnakeBlasts.SPECIES.size() * 8) % SnakeBlasts.SPECIES.size()]


func _bare() -> void:
	a.release_all_fingers()
	if p.vehicle != null:
		vm.exit_vehicle()
	(Game.enemies as EnemyManager).clear()
	vm._reset_all()
	p.snake.cancel()
	p.teleport_to(STREET)
	p.yaw = YAW
	p.camera_rig.reset_view(YAW, 0.05)
	p.velocity = Vector3.ZERO
	sb.charges = SnakeBlasts.CHARGES
	await a.pframes(20)
	for k in 3:                                                   # a kerb car in reach is not part of a bare street
		var rc: Variant = vm.reach_car(p.global_position)
		if rc == null or not vm.list.has(rc):
			break
		vm._release(rc)
		await a.pframes(3)
	await a.until(func() -> bool: return a.hud_button("interact").is_empty(), 60)


func _car_beside() -> Vehicle:
	var car := vm.spawn_parked(&"sedan", p.global_position + Vector3(0.0, 0.0, 2.6), YAW)
	if car == null:                                               # the cap is full: set-up by hand, as the critic's probe does
		car = vm._acquire(&"sedan")
		car.activate(p.global_position + Vector3(0.0, 0.0, 2.6), YAW)
		vm.list.append(car)
	await a.until(func() -> bool: return not a.hud_button("interact").is_empty(), 300)
	return car


## A flick from `from`: down, `steps` drag events of `step` px each, up.
func _flick(from: Vector2, step: Vector2, steps := 4) -> void:
	a.finger_down(from)
	await a.pframes(2)
	for k in steps:
		a.finger_move(from + step * float(k + 1))
		await a.frames(1)
	a.finger_up()
	await a.pframes(4)


## Phone px (844x390) as canvas px: the fingers of this test move in millimetres of glass, whatever the canvas is.
func _ph(v: float) -> float:
	return v * a.vp().y / 390.0


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await a.pframes(1)


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	a = Audit.new()
	a.quiet = true
	if not _ck(await a.boot(h, "w140c"), "main.tscn boots as a phone with the touch controls"):
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	p = Game.player as Player
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	vm = Game.vehicles as VehicleManager
	if Encounters.current != null:
		Encounters.current.enabled = false
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
	sb = SnakeBlasts.instance
	if not _ck(sb != null, "SnakeBlasts is on the hero"):
		await a.shutdown()
		return
	await _bare()
	var b := await _blast()
	if not _ck(not b.is_empty(), "BLAST is on screen on a bare street"):
		await a.shutdown()
		return
	at = a.centre_of(b)
	await _places()
	await _flicker()
	await _drift()
	await _swipes()
	await a.shutdown()


func _places() -> void:
	_ck(a.hud_button("interact").is_empty(), "on a bare street there is no ENTER button")
	sb.charges = SnakeBlasts.CHARGES
	a.tc._canvas.queue_redraw()
	await a.frames(3)
	var st0: Dictionary = a.tc.draw_stats.duplicate(true)
	print("W140C draw bare ", st0)
	_ck(int(st0.get("arcs", -1)) == 0, "draw calls: BLAST with its charges full draws no arc (its ring is a row of the button sprites): %s arcs [old fails]" % str(st0.get("arcs", "?")))
	var car := await _car_beside()
	a.tc._canvas.queue_redraw()
	await a.frames(3)
	var st1: Dictionary = a.tc.draw_stats.duplicate(true)
	print("W140C draw car ", st1)
	_ck(int(st1.get("arcs", -1)) == 0 and (st1.get("sizes", []) as Array).size() <= (st0.get("sizes", []) as Array).size(), "draw calls: beside a car ENTER and BLAST together cost no arc and no label size more than the bare street (%s; bare %s)" % [str(st1), str(st0)])
	var e := a.hud_button("interact")
	if not _ck(car != null and not e.is_empty(), "a sedan beside the hero: ENTER is on screen (%s)" % str(e.get("label", "-"))):
		return
	var b := a.hud_button("snake_blast")
	_ck(not b.is_empty() and a.centre_of(b).distance_to(at) < 1.0, "with the car in reach BLAST is still on screen, where it stood (%s, was %s) [old fails]" % [str(b.get("centre", "gone")), str(at)])
	var apart := a.centre_of(e).distance_to(at) - (e["hit"] as Rect2).size.x * 0.5 - (a.tc.hit_radius(b["b"]) if not b.is_empty() else (e["hit"] as Rect2).size.x * 0.5)
	_ck(apart >= 0.0, "ENTER stands in another place: the two answering circles are %.0f px apart [old fails]" % apart)
	_ck(_under(at) == "snake_blast", "what answers at BLAST's place beside the car is BLAST (%s) [old fails]" % _under(at))
	sb.charges = SnakeBlasts.CHARGES
	var t0 := sb.thrown
	a.finger_down(at)
	await a.pframes(3)
	a.finger_up()
	await a.until(func() -> bool: return sb.thrown > t0, 30)
	await a.pframes(20)
	_ck(sb.thrown == t0 + 1 and p.vehicle == null, "a finger on BLAST's place beside the car throws a snake and seats nobody (throws +%d, in %s) [old fails]" % [sb.thrown - t0, p.vehicle.name if p.vehicle != null else "no car"])
	if p.vehicle != null:
		vm.exit_vehicle()
		await a.pframes(20)
	await a.until(func() -> bool: return sb.flying.is_empty(), 120)
	await a.pframes(30)
	if car != null and vm.list.has(car) and not car.dead:           # the burst may have pushed the car: put it back beside the hero
		car.global_position = p.global_position + Vector3(0.0, 0.0, 2.6)
		car.velocity = Vector3.ZERO
	await a.until(func() -> bool: return not a.hud_button("interact").is_empty(), 300)
	var t1 := sb.thrown
	e = a.hud_button("interact")
	if not e.is_empty():
		await a.tap(a.centre_of(e))
		await a.pframes(40)
	_ck(p.vehicle != null and sb.thrown == t1, "a finger on ENTER seats him and throws nothing (in %s, throws +%d)" % [p.vehicle.name if p.vehicle != null else "no car", sb.thrown - t1])


func _flicker() -> void:
	await _bare()
	var near := p.global_position + Vector3(0.0, 0.0, 2.6)
	var far := p.global_position + Vector3(0.0, 0.0, 40.0)
	var car := vm.spawn_parked(&"sedan", far, YAW)
	await a.pframes(10)
	var wrong := 0
	var entered := 0
	for k in 96:
		if car != null:
			car.global_position = near if (k / 4) % 2 == 0 else far
		await a.frames(1)
		if _under(at) != "snake_blast":
			wrong += 1
		if not a.hud_button("interact").is_empty():
			entered += 1
	_ck(wrong == 0, "a car that comes and goes every 4 frames: BLAST's place answers BLAST in every frame (%d of 96 frames it did not; ENTER was up in %d) [old fails]" % [wrong, entered])


func _drift() -> void:
	await _bare()
	for slide: float in [20.0, 45.0]:
		sb.charges = SnakeBlasts.CHARGES
		var s0 := sb.species
		var t0 := sb.thrown
		a.finger_down(at)
		await _wait_ms(600)
		var aimed := sb.aiming
		for k in 3:
			a.finger_move(at + Vector2(2.0, _ph(slide) / 3.0 * float(k + 1)))
			await a.frames(1)
		await a.pframes(2)
		var still := sb.aiming
		a.finger_up()
		await a.until(func() -> bool: return sb.thrown > t0, 30)
		_ck(aimed and still and sb.thrown == t0 + 1 and sb.species == s0, "a held aim whose thumb slides %d px of the phone still aims, and throws on release (aim %s -> %s, throws +%d, %s -> %s) [old fails]" % [int(slide), aimed, still, sb.thrown - t0, s0, sb.species])
		await a.until(func() -> bool: return sb.flying.is_empty(), 120)
		await a.pframes(10)
	sb.charges = SnakeBlasts.CHARGES
	var s1 := sb.species
	var t1 := sb.thrown
	a.finger_down(at)
	await a.frames(1)
	a.finger_move(at + Vector2(3.0, -_ph(22.0)))
	await a.frames(1)
	a.finger_up()
	await a.until(func() -> bool: return sb.thrown > t1, 30)
	_ck(sb.thrown == t1 + 1 and sb.species == s1, "a quick tap that slides 22 px of the phone is a throw, not a swipe (throws +%d, %s -> %s) [old fails]" % [sb.thrown - t1, s1, sb.species])
	await a.until(func() -> bool: return sb.flying.is_empty(), 120)


func _swipes() -> void:
	await _bare()
	var s0 := sb.species
	var t0 := sb.thrown
	await _flick(at, Vector2(0.0, -_ph(12.0)))
	_ck(sb.species == _next(s0, 1) and sb.thrown == t0, "a flick up on BLAST picks the next species and throws nothing (%s -> %s, throws +%d)" % [s0, sb.species, sb.thrown - t0])
	await _flick(at, Vector2(_ph(10.0), _ph(12.0)))
	_ck(sb.species == s0 and sb.thrown == t0, "a flick down along a thumb's arc (10 px sideways per 12 down) goes back (%s, throws +%d) [old fails]" % [sb.species, sb.thrown - t0])
	var good := 0
	for k in 5:
		var was := sb.species
		await _flick(at, Vector2(0.0, _ph(12.0)))
		if sb.species == _next(was, -1):
			good += 1
	_ck(good == 5 and sb.thrown == t0, "five flicks down in a row go back five species (%d of 5, throws +%d)" % [good, sb.thrown - t0])
	var car := await _car_beside()
	var s2 := sb.species
	await _flick(at, Vector2(0.0, _ph(12.0)))
	_ck(car != null and sb.species == _next(s2, -1) and p.vehicle == null and sb.thrown == t0, "a flick down beside a stopped car changes the species and seats nobody (%s -> %s, in %s, throws +%d) [old fails]" % [s2, sb.species, p.vehicle.name if p.vehicle != null else "no car", sb.thrown - t0])
	if p.vehicle != null:
		vm.exit_vehicle()
		await a.pframes(10)
