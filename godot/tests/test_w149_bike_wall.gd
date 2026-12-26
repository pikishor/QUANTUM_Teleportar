extends RefCounted
## w149 integration: a bike held into a wall at a steep angle with the stick straight ground along it at walking pace for seconds (test_w140_drive #2 caught it: a 2.75 s
## stand). With the stick straight it is now turned along the wall and rides off. W149P_OLD=1: the old grind.
## Run: tools/test.sh tests/test_w149_bike_wall.gd
const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 30:
		await host.get_tree().physics_frame
	var vm := Game.vehicles as VehicleManager
	var p := Game.player as Player
	p.teleport_to(Vector3(-12.0, 0.5, -6.0))
	for i in 60:
		await host.get_tree().physics_frame
	for c: Vehicle in vm.list.duplicate():
		if c.active and c.global_position.distance_to(p.global_position) < 40.0:
			vm._release(c)
	vm._fixed_n += 1
	var bike := vm.spawn_parked(&"bike", Vector3(-13.5, 0.05, -10.6), 0.5)          # 29 degrees round from the street: its nose 61 degrees into the face at z = -12
	vm._count_fixed()
	await host.get_tree().physics_frame
	vm.enter(bike)
	for i in 30:
		await host.get_tree().physics_frame
	p.camera_rig.reset_view(bike.heading, -0.2)
	var v2 := 0.0
	Input.action_press(&"move_forward")
	for i in 150:                                                                   # 2.5 s of GAS
		await host.get_tree().physics_frame
		if i % 30 == 0:
			print("  %.1f s pos %s speed %.2f heading %.2f touch %.2f" % [float(i) / 60.0, bike.global_position, bike.speed, bike.heading, bike._world_touch])
	v2 = bike.speed
	Input.action_release(&"move_forward")
	TestLib.check(p.vehicle == bike, "the hero was on the bike")
	TestLib.check(v2 > 5.0, "[old fails] after 2.5 s of GAS into the wall the bike rides along it (%.1f m/s, heading %.2f)" % [v2, bike.heading])
	main.queue_free()
	await host.get_tree().process_frame
