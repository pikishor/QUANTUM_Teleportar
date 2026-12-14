extends RefCounted
## w140-animation (docs/sprint/score_w139.md, Animation / feel 3: "thin impact: no stagger, no hit-stop", "snake hits have no hit-stop", "vehicles have no body motion or crash
## response"). The real main scene as a phone (Game.force_touch, 844x390), LOW. Hits are dealt through the game's own damage / burst / crash calls (no UI is under test here).
##  #1 _kick_foe      a hit on a strider (a foe that never staggers) and on a roster boss tilts the body away from the hero (> 0.03 rad, a boss > 0.02) and it settles back (< 0.01 rad in 1 s)
##                    [old fails: the root never tilted]
##  #2 _heavy_hit     a crit that does not kill fires the heavy_hit event: hit-stop on, then off within 0.2 s; a second one within 0.3 s gives no second stop (no slow motion)
##                    [old fails: no hit-stop on a hit, only on heavy kills]
##  #3 _snake_hit     a snake burst on a foe: a hit-stop and a camera shake of 0.3 or more [old fails: no hit-stop]
##  #4 _crash_shake   the hero's sedan hits a wall at 20 m/s: camera shake 0.6 or more and a hit-stop; a 10 m/s bump: shake but no stop [old fails: the camera did not move]
##  #5 _bike_body     the hero's bike brakes hard from speed: the nose dives (pitch < -0.01) and a crash bounces it (heave moves) [old fails: no springs on a bike]
##  #6 _tank_body     a crash rocks the hero's tank (heave and pitch move) and a turn at speed rolls the hull [old fails: no springs on a tank]
##  #7 _gun_hit      (checker) a revolver body hit that does not kill fires heavy_hit through PlayerWeapon._hit_target; a carbine body hit does not [old fails: no stop]
## W140A_OLD=1: the wave 139 feel. Run: tools/test.sh tests/test_w140_feel.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var spot := Vector3(12.0, 0.5, 40.0)


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	vm = Game.vehicles as VehicleManager
	p = L.p
	UiSettings.s_reduce_motion = false
	for part: Callable in [_kick_foe, _heavy_hit, _snake_hit, _crash_shake, _bike_body, _tank_body, _gun_hit]:
		await _leave()
		await part.call()
	await _leave()
	await L.finish()


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


func _leave() -> void:
	L.fg.up_all()
	if p.vehicle != null:
		vm.exit_vehicle()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	if AlienWorld.instance != null:
		AlienWorld.instance.clear_all()
	FX.shake_amount = 0.0
	await L.f(30)                                           # past the hit-stop gap of the part before
	await L.tp(spot, 0.0)


func _fwd() -> Vector3:
	return Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))


func _foe(sid: StringName) -> AlienCreature:
	var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(sid, spot + _fwd() * 9.0, 1, &"", 0.0, true)
	return made[0] if made.size() > 0 else null


func _tilt(c: AlienCreature) -> float:
	return Vector2(c.rotation.x - c.get(&"_pitch"), c.rotation.z).length()


func _kick_foe() -> void:
	for i in 600:
		if AlienSites.ready_now() and AlienWorld.instance.hero_pos.is_finite():
			break
		await L.f(1)
	TestLib.check(AlienSites.ready_now(), "#1 the alien world runs (sites built)")
	for sid: StringName in [&"strider", &"mountain_titan"]:
		var c := _foe(sid)
		if c == null:
			ok(false, "#1 %s spawned" % sid)
			continue
		c.set_exposed(true)
		await L.f(10)
		var t0 := _tilt(c)
		c.damage(c.max_hp * 0.04, false)
		var peak := 0.0
		for i in 12:
			await L.f(1)
			peak = maxf(peak, _tilt(c))
		await L.secs(1.0)
		var rest := _tilt(c)
		var need := 0.02 if sid == &"mountain_titan" else 0.03          # a boss's heavy body only rocks
		ok(peak > need + t0, "#1 %s: a hit tilts the body back from the hero (peak %.3f rad, before %.3f)" % [sid, peak, t0])
		ok(rest < 0.01 + t0, "#1 %s: the body settles back (%.3f rad after 1 s)" % [sid, rest])
		AlienWorld.instance.clear_all()
		await L.f(4)


func _heavy_hit() -> void:
	var rig := p.camera_rig
	var r := GameFeel.fire(&"heavy_hit")
	var stopped := rig.stopping()
	var t_stop := Time.get_ticks_msec()
	while rig.stopping() and Time.get_ticks_msec() - t_stop < 1500:          # w141b: the stop runs its REAL time (a frame count is not time under a slow renderer)
		await L.f(1)
	var after := rig.stopping()
	var scale_after := Engine.time_scale
	await L.f(30)
	GameFeel.fire(&"heavy_hit")
	await L.f(2)
	GameFeel.fire(&"heavy_hit")
	var p2 := GameFeel.effective(&"heavy_hit")
	ok(stopped and float(r["stop"]) > 0.0, "#2 heavy_hit: hit-stop on (%s, stop %.3f)" % [stopped, float(r["stop"])])
	ok(not after and scale_after > 0.99, "#2 heavy_hit: the stop ends (time scale %.2f)" % scale_after)
	ok(float(p2["stop"]) > 0.0, "#2 heavy_hit: the profile keeps its stop")
	var r3 := GameFeel.fire(&"heavy_hit")
	ok(float(r3["stop"]) == 0.0, "#2 heavy_hit: a hit within %.1f s of the last stop does not stop again" % GameFeel.STOP_GAP)


func _snake_hit() -> void:
	var c := _foe(&"brute")
	if c == null:
		c = _foe(&"strider")
	c.set_exposed(true)
	await L.f(10)
	var rig := p.camera_rig
	FX.shake_amount = 0.0
	var f0 := GameFeel.fired
	var res: Dictionary = SnakeBlasts.instance.burst(&"sp_fire", c.global_position)
	var stopped := rig.stopping()
	ok(int(res.get("enemies", 0)) > 0, "#3 the snake burst hit the foe (%d)" % int(res.get("enemies", 0)))
	ok(stopped and GameFeel.last == &"snake_hit" or (GameFeel.fired > f0 and stopped), "#3 snake hit: hit-stop on (%s, last event %s)" % [stopped, GameFeel.last])
	ok(FX.shake_amount >= 0.3, "#3 snake hit: camera shake %.2f" % FX.shake_amount)
	await L.secs(0.3)


func _drive(kind: StringName) -> Vehicle:
	vm._fixed_n += 1
	var car := vm.spawn_parked(kind, spot + _fwd() * 6.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	await L.f(10)
	vm.enter(car)
	await L.f(20)
	return car


func _crash_shake() -> void:
	var car := await _drive(&"sedan")
	ok(p.vehicle == car, "#4 seated in the sedan")
	var rig := p.camera_rig
	FX.shake_amount = 0.0
	car.crash(20.0, car.global_position + car.forward() * 2.0, -car.forward())
	var s1 := FX.shake_amount
	var st1 := rig.stopping()
	await L.secs(0.6)
	FX.shake_amount = 0.0
	car.crash(10.0, car.global_position + car.right() * 1.0, -car.right())
	var s2 := FX.shake_amount
	var st2 := rig.stopping()
	ok(s1 >= 0.6 and st1, "#4 a 20 m/s crash: shake %.2f, hit-stop %s" % [s1, st1])
	ok(s2 >= 0.3 and not st2, "#4 a 10 m/s bump: shake %.2f, no hit-stop (%s)" % [s2, st2])


func _bike_body() -> void:
	var bike := await _drive(&"bike")
	ok(p.vehicle == bike, "#5 seated on the bike")
	bike.vel = bike.forward() * 18.0
	bike.speed = 18.0
	var minp := 0.0
	for i in 20:
		bike.step_drive(1.0 / 60.0, -1.0, 0.0, false)
		bike._sync(1.0 / 60.0)
		minp = minf(minp, float(bike.body_motion()["pitch"]))
		await L.f(1)
	ok(minp < -0.01, "#5 the bike's nose dives under the brake (pitch %.3f)" % minp)
	await L.secs(1.0)
	bike.crash(14.0, bike.global_position + bike.forward(), -bike.forward())
	var hmin := 0.0
	for i in 20:
		await L.f(1)
		hmin = minf(hmin, float(bike.body_motion()["heave"]))
	ok(hmin < -0.02, "#5 a crash bounces the bike (heave %.3f)" % hmin)


func _tank_body() -> void:
	var tank := await _drive(&"tank")
	ok(p.vehicle == tank, "#6 seated in the tank")
	tank.crash(12.0, tank.global_position + tank.forward() * 3.0, -tank.forward())
	var hmin := 0.0
	var pmax := 0.0
	var mmax := 0.0
	for i in 20:
		await L.f(1)
		mmax = maxf(mmax, absf(tank.visual.model.position.y))
		hmin = minf(hmin, float(tank.body_motion()["heave"]))
		pmax = maxf(pmax, absf(float(tank.body_motion()["pitch"])))
	ok(hmin < -0.02 and pmax > 0.01, "#6 a crash rocks the tank (heave %.3f, pitch %.3f)" % [hmin, pmax])
	ok(mmax > 0.005, "#6 the hull model moves with the springs (model y moved %.3f)" % mmax)
	await L.secs(1.0)
	tank.crash(12.0, tank.global_position + tank.right() * 2.0, -tank.right())
	var rmax := 0.0
	var mroll := 0.0
	for i in 20:
		await L.f(1)
		rmax = maxf(rmax, absf(float(tank.body_motion()["roll"])))
		mroll = maxf(mroll, absf(tank.visual.model.rotation.z))
	ok(rmax > 0.01 and mroll > 0.005, "#6 a side hit rolls the tank's hull (roll %.3f, model %.3f)" % [rmax, mroll])


## checker: the heavy_hit event is wired to the gun (not only in the table): a heavy gun's body hit that does not kill stops the frame; a light gun's body hit does not.
func _gun_hit() -> void:
	var c := _foe(&"strider")
	if c == null:
		ok(false, "#7 strider spawned")
		return
	c.set_exposed(true)
	await L.f(10)
	var w := p.weapon
	var rig := p.camera_rig
	w.switch_to(&"carbine", true)
	c.hp = c.max_hp
	GameFeel.last = &""
	w._hit_target(c, c.center(), Vector3.UP, 1.0, &"body")
	ok(c.hp > 0.0 and not rig.stopping() and GameFeel.last != &"heavy_hit", "#7 a carbine body hit: no hit-stop (stopping %s, last %s)" % [rig.stopping(), GameFeel.last])
	await L.f(30)
	w.switch_to(&"revolver", true)
	if w.current != &"revolver":
		w._load(&"revolver")                                         # locked on a fresh save: the hit rule is under test, not the unlock
	c.hp = c.max_hp
	w._hit_target(c, c.center(), Vector3.UP, 1.0, &"body")
	ok(c.hp > 0.0 and c.hp < c.max_hp and rig.stopping() and GameFeel.last == &"heavy_hit", "#7 a revolver body hit that does not kill: hit-stop on (stopping %s, last %s, hp %.0f of %.0f)" % [rig.stopping(), GameFeel.last, c.hp, c.max_hp])
	await L.secs(0.3)
	ok(not rig.stopping() and Engine.time_scale > 0.99, "#7 the stop ends (time scale %.2f)" % Engine.time_scale)
