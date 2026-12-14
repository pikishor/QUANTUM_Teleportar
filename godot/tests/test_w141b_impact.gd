extends RefCounted
## w141b-impact (docs/sprint/score_w140.md): #1 hit-stop lasts its time, #2 hit-stop is gated per target, #3 em:* foes recoil, #4 hunting submerged foes (blinking stalkers stay untouchable: test_enemy_variety),
## #5 the chase lens does not sit inside a neighbouring vehicle. Run: tools/test.sh tests/test_w141b_impact.gd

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
	await _stop_len()
	await _stop_target()
	await _em_kick()
	await _damageable()
	await _chase()
	await L.finish()


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


func _stop_len() -> void:
	var rig := p.camera_rig
	await L.f(30)
	rig.hit_stop(0.1)
	var t0 := Time.get_ticks_msec()
	while rig.stopping() and Time.get_ticks_msec() - t0 < 1500:
		await L.f(1)
	var took := Time.get_ticks_msec() - t0
	ok(took >= 80 and took <= 400, "#1 a 0.1 s hit-stop lasts about its time (%d ms)" % took)
	ok(Engine.time_scale > 0.99, "#1 the time scale is back")


func _real(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await L.f(1)


func _stop_target() -> void:
	await _real(0.5)
	var a := Node.new()
	var b := Node.new()
	var r1 := GameFeel.fire(&"heavy_hit", a)
	await _real(0.4)
	var r2 := GameFeel.fire(&"heavy_hit", a)
	await _real(0.4)
	var r3 := GameFeel.fire(&"heavy_hit", b)
	ok(float(r1["stop"]) > 0.0 and float(r2["stop"]) == 0.0 and float(r3["stop"]) > 0.0, "#2 one stop per foe per gap: %.3f %.3f %.3f" % [r1["stop"], r2["stop"], r3["stop"]])
	a.free()
	b.free()
	await L.secs(0.3)


func _em_kick() -> void:
	var op := Game.enemies.spawn(&"operative", p.global_position + Vector3(0.0, 0.0, -8.0), true) as Operative
	await L.f(10)
	op.damage(op.max_hp * 0.04)
	var peak := 0.0
	for i in 12:
		await L.f(1)
		peak = maxf(peak, Vector2(op.rotation.x, op.rotation.z).length())
	ok(peak > 0.03, "#3 an em:* foe recoils (%.3f rad)" % peak)


func _damageable() -> void:
	var c := AlienWorld.instance.spawn_one(&"reef_lurker", spot + Vector3(0.0, 0.0, -9.0), &"", true)
	if c != null:
		c.aggro = true
		c._wake()
		var hp0 := c.hp
		ok(c.is_hittable() and is_instance_valid(c) and c.is_in_group(&"enemy"), "#4 a hunting reef lurker is hittable and an enemy")
		c.damage(10.0)
		ok(c.hp < hp0, "#4 a hunting reef lurker takes damage (%.1f -> %.1f)" % [hp0, c.hp])


func _chase() -> void:
	vm._fixed_n += 2
	var car := vm.spawn_parked(&"sedan", spot, 0.0)
	vm._count_fixed()
	await L.f(10)
	vm.enter(car)
	await L.f(20)
	vm._fixed_n += 1
	var other := vm.spawn_parked(&"van", car.global_position + Vector3(0.0, 0.0, 6.0), 0.0)
	vm._count_fixed()
	await L.f(3)
	var rig := p.camera_rig
	ok(other.collision_layer != 0, "#5 the neighbouring van is solid")
	var to_o := other.global_position - car.global_position
	to_o.y = 0.0
	var cam := other.global_position + to_o.normalized() * 3.0 + Vector3(0.0, 1.0, 0.0)
	var n0 := rig.chase_veh_pulls
	var out: Vector3 = rig._chase_vehicle_clear(cam)
	ok(rig.chase_veh_pulls > n0 and out.distance_to(car.global_position) < cam.distance_to(car.global_position) - 1.0, "#5 a vehicle behind the car pulls the lens in front of it (%.1f m of %.1f)" % [out.distance_to(car.global_position), cam.distance_to(car.global_position)])
	vm.exit_vehicle()
	vm._release(other)
