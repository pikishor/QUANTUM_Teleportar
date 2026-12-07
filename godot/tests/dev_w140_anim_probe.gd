extends RefCounted
## w140-animation probe (not a CI test): the critic's vehicle ride (tests/dev_w135_critic.gd _veh) for a few kinds, printing speed per 0.25 s.
## KINDS=tank,bike Q=0|1. Run: tools/test.sh tests/dev_w140_anim_probe.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
var L: Lib
var spot := Vector3(12.0, 0.5, 40.0)


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	var vm := Game.vehicles as VehicleManager
	for k in (OS.get_environment("KINDS") if OS.get_environment("KINDS") != "" else "tank,bike").split(","):
		await L.tp(spot, 0.0)
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		vm._fixed_n += 1
		var car := vm.spawn_parked(StringName(k), spot + fwd * 8.0, L.p.camera_rig.yaw + PI * 0.5)
		vm._count_fixed()
		await L.f(20)
		await L.walk(car.global_position, 12.0, 3.2)
		for i in 60:
			if L.fg.button_label(&"interact") == "ENTER":
				break
			await L.f(1)
		await L.press(&"interact")
		await L.f(30)
		print("PROBE %s seated %s" % [k, L.p.vehicle == car])
		var p0 := car.global_position
		var gas := L.fg.press(5, &"move_forward")
		var t := 0.0
		while t < (float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 7.0):
			await L.secs(0.25)
			t += 0.25
			if not gas:
				L.fg.stick(Vector2(0.3 if (t > 2.0 and t < 4.0) else 0.0, -1.0))
			elif t > 2.0 and t < 4.0:
				L.fg.stick(Vector2(0.5, 0))
			else:
				L.fg.stick(Vector2.ZERO)
			print("PROBE %s t=%.2f speed=%.2f moved=%.1f pos=%s wedges=%d nudge=%.2f wt=%.2f hd=%.2f" % [k, t, car.speed, car.global_position.distance_to(p0), car.global_position.snapped(Vector3.ONE*0.1), car.wedge_count, car._nudge_t, car._world_touch, car.heading])
		L.fg.up_all()
		print("PROBE %s gas=%s moved %.1f m" % [k, gas, car.global_position.distance_to(p0)])
		await L.press(&"interact")
		await L.f(30)
		vm._release(car)
	await L.finish()
