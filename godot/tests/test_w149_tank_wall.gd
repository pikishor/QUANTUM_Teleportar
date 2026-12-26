extends RefCounted
## w149 integration: a tank that meets a wall at a shallow angle with the stick straight turns along it and keeps its speed. Before, it lost speed every tick and crawled
## along the wall (test_w140_drive #4 caught it once the sapling that used to stop it was rolled over). W149P_OLD=1: the old crawl.
## Run: tools/test.sh tests/test_w149_tank_wall.gd
const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 30:
		await host.get_tree().physics_frame
	var vm := Game.vehicles as VehicleManager
	var city := Game.world as City
	var p := Game.player as Player
	p.teleport_to(Vector3(-8.0, 0.5, -6.0))
	for i in 60:
		await host.get_tree().physics_frame
	for c: Vehicle in vm.list.duplicate():
		if c.active and c.global_position.distance_to(p.global_position) < 40.0:
			vm._release(c)
	vm._fixed_n += 1
	var tank := vm.spawn_parked(&"tank", Vector3(-9.6, 0.05, -10.0), 0.14)          # beside the building face at x = -12, the nose 8 degrees into it
	vm._count_fixed()
	await host.get_tree().physics_frame
	TestLib.check(city.is_inside_building(Vector3(-13.0, 2.0, -20.0)), "a building face stands at x = -12")
	vm.enter(tank)
	for i in 30:
		await host.get_tree().physics_frame
	p.camera_rig.reset_view(tank.heading, -0.2)
	var from := tank.global_position
	Input.action_press(&"move_forward")
	for i in 240:                                                                   # 4 s of the stick, straight ahead
		await host.get_tree().physics_frame
	var v_end := tank.speed
	var moved := tank.global_position.distance_to(from)
	Input.action_release(&"move_forward")
	TestLib.check(p.vehicle == tank, "the hero was in the tank")
	TestLib.check(v_end > 7.0 and moved > 20.0, "[old fails] after 4 s the tank runs at %.1f m/s and has gone %.1f m (heading %.2f, x %.1f)" % [v_end, moved, tank.heading, tank.global_position.x])
	main.queue_free()
	await host.get_tree().process_frame
