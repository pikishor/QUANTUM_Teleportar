extends RefCounted
## w149 CI round 1 (test_w140_drive #4 passed or failed by whether the pool handed back the last ride's tank): a recycled vehicle starts clean. Before, Vehicle.activate kept the state of the
## BACKING OUT rule: a car recycled in the middle of one reversed by itself when the next driver took it, and the first back-out was longer or shorter by what the last driver did.
##   R1 [old fails] a tank and a sedan left in the middle of a back-out come back from the pool with none of it
##   R2 [old fails] a recycled sedan with GAS held drives forward from the first second (the old code: backwards)
##   R3 [old fails] the first BACKING OUT of a fresh tank lasts 1.35 s, as every later one: its nose is clear of the wall it met
## W149C_OLD=1: the old code. Run: tools/test.sh tests/test_w149_recycled_ride.gd
const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 30:
		await host.get_tree().physics_frame
	var vm := Game.vehicles as VehicleManager
	var p := Game.player as Player
	p.teleport_to(Vector3(-8.0, 0.5, -6.0))
	for i in 60:
		await host.get_tree().physics_frame
	for c: Vehicle in vm.list.duplicate():
		if c.active and c != vm.starter and c.global_position.distance_to(p.global_position) < 40.0:
			vm._release(c)
	var at := Vector3(-6.0, 0.05, -10.0)
	for kind: StringName in [&"tank", &"sedan"]:
		vm._fixed_n += 1
		var v := vm.spawn_parked(kind, at, 0.0)
		v._nudge_t = 0.9
		v._nudge_steer = 1.0
		v._wedge_t = 0.7
		v._escape_t = 0.5
		v._since_nudge = 0.2
		v._world_touch = 0.0
		v._wall_n = Vector3.BACK
		v.wedge_count = 3
		v.activate(at, 0.0)                                              # what the pool does with it for the next driver
		TestLib.check(v._nudge_t == 0.0 and v._wedge_t == 0.0 and v._escape_t == 0.0 and v._since_nudge > 6.0 and v.wedge_count == 0 and v._wall_n == Vector3.ZERO,
			"R1 [old fails] a recycled %s starts with no back-out left (nudge %.1f s, %.1f s since the last, count %d)" % [kind, v._nudge_t, v._since_nudge, v.wedge_count])
		await host.get_tree().physics_frame
		vm.enter(v)
		for i in 10:
			await host.get_tree().physics_frame
		TestLib.check(p.vehicle == v, "the hero is in the %s" % kind)
		if kind == &"sedan":
			var from := v.global_position
			Input.action_press(&"move_forward")
			for i in 45:
				await host.get_tree().physics_frame
			Input.action_release(&"move_forward")
			var ahead := (v.global_position - from).dot(v.forward())
			TestLib.check(ahead > 0.5, "R2 [old fails] GAS drives the recycled sedan forward: %.1f m after 0.75 s" % ahead)
		else:
			v._since_nudge = 99.0
			for k in 80:                                                   # held on a wall, not moving (test_w140_drive #3)
				v.vel = Vector3.ZERO
				v.speed = 0.0
				v._world_touch = 0.0
				v._wall_n = (v.right() * 0.6 - v.forward() * 0.8).normalized()
				v.step_drive(1.0 / 60.0, 1.0, 0.0, false)
				if v.wedge_count > 0 and v._nudge_t > 0.0 and v._since_nudge < 0.1:
					break
			TestLib.check(v._nudge_t > 1.3, "R3 [old fails] the first BACKING OUT of a fresh tank lasts %.2f s (1.35)" % v._nudge_t)
		vm.exit_vehicle()
		await host.get_tree().physics_frame
		vm._release(v)
		await host.get_tree().physics_frame
	main.queue_free()
	await host.get_tree().process_frame
