extends RefCounted
## Wave 150, the known faults near the lens and the hero (score_w149 bugs 1, 2, 4, 5, 8). W150C_OLD=1 is the old behaviour: N1 to N5 fail there.
##   N1 a cafe parasol never swallows the lens   N2 a passer-by at the lens dissolves   N3 people make room for the hero, chairs stop him   N4 the whole tank is in the picture with a level gun sight
##   N5 a pouncer does not bite a helicopter 36 m above it
## Run: tools/test.sh tests/test_w150_near.gd
const TIMEOUT_SECONDS := 120
const AmbientCrowd := preload("res://scripts/ambient/ambient_crowd.gd")

var host: Node


func _ticks(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame


func run(h: Node) -> void:
	host = h
	h.get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	h.get_tree().root.size = Vector2i(844, 390)
	Game.autostart = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await _ticks(20)
	var p := Game.player as Player
	var rig := p.camera_rig
	if is_instance_valid(Game.enemies):
		(Game.enemies as EnemyManager).clear()
	Game.state = &"play"
	# N1
	var sd := StreetDetail.instance
	var seats := sd.terrace_seats
	TestLib.check(seats.size() > 2, "N1 there are cafe terraces")
	var mid := Vector3((seats[0].x + seats[1].x) * 0.5, 0.0, (seats[0].y + seats[1].y) * 0.5)
	p.teleport_to(mid + Vector3(3.0, 0.1, 3.0))
	await _ticks(15)
	var worst := INF
	var inside := 0
	var looks := 0
	for k in 24:                                                  # (the second round looks a little down: the lens stands higher, in the cloth) round the table at 2.2 m, looking away from it: the lens goes into the cloth
		var a := TAU * float(k % 12) / 12.0
		var at := mid + Vector3(sin(a), 0.0, cos(a)) * 2.2
		p.global_position = at + Vector3(0.0, 0.1, 0.0)
		p.velocity = Vector3.ZERO
		var out := (at - mid).normalized()
		rig.yaw = atan2(-out.x, -out.z)
		rig.pitch = 0.0 if k < 12 else -0.18
		await _ticks(2)
		rig.snap()
		for i in 12:
			await host.get_tree().process_frame
		var c := rig.camera.global_position
		var d := Vector2(c.x - mid.x, c.z - mid.z).length()
		looks += 1
		if d < 1.45 and c.y > 1.68 and c.y < 2.9:                   # in the cloth or right under it: it covers the picture
			inside += 1
		if d < 1.45:
			worst = minf(worst, 2.22 - c.y)
	TestLib.check(inside == 0 and worst > 0.5, "N1 %d looks round a parasol: the lens is never in the cloth or right under it (%d were; under it the lens stays %.2f m below the rim)" % [looks, inside, worst])
	# N3 chairs stop him
	var ch := Vector3(seats[0].x, 0.0, seats[0].y)
	var from := ch + (ch - mid).normalized() * 1.6
	p.global_position = from + Vector3(0.0, 0.1, 0.0)
	await _ticks(3)
	var kc := KinematicCollision3D.new()
	var blocked := p.test_move(p.global_transform, (ch - from) * 1.0, kc)
	TestLib.check(blocked and kc.get_travel().length() < 1.35, "N3 a cafe chair stops him (%.2f m before its middle)" % (1.6 - kc.get_travel().length()))
	# N2, N3 the crowd
	var amb: Node = null
	for n in main.find_children("*", "", true, false):
		if n.get(&"crowd") is AmbientCrowd:
			amb = n
			break
	var crowd: AmbientCrowd = amb.get(&"crowd") if amb != null else null
	TestLib.check(crowd != null, "the crowd is there")
	if crowd != null:
		p.teleport_to(Game.SPAWN)
		await _ticks(90)
		var who := -1
		for i in crowd.count:
			if crowd.is_alive(i) and not crowd.is_pinned(i) and not crowd.is_sitting(i) and not crowd.is_fleeing(i) and crowd.person_position(i).distance_to(p.global_position) < 40.0:
				who = i
				break
		TestLib.check(who >= 0, "somebody walks by")
		if who >= 0:
			var near := INF
			var made: int = crowd.made_room
			var q: Vector3 = crowd.person_position(who)
			for i in 40:                                          # he stands in the walker's way
				q = crowd.person_position(who)
				crowd.step(0.05, q + Vector3(0.3, 0.0, 0.3))
				near = minf(near, Vector2(crowd.person_position(who).x - q.x, crowd.person_position(who).z - q.z).length()) if i > 8 else near
			q = crowd.person_position(who)
			var hero: Vector3 = q + Vector3(0.2, 0.0, 0.2)
			for i in 20:
				crowd.step(0.05, hero)
			var gap := Vector2(crowd.person_position(who).x - hero.x, crowd.person_position(who).z - hero.z).length()
			TestLib.check(crowd.made_room > made and gap > 0.55, "N3 a walker makes room for the hero (%.2f m between them)" % gap)
			# the lens at his face
			var cam := rig.camera
			q = crowd.person_position(who)
			cam.global_position = q + Vector3(0.0, 1.6, 0.9)
			cam.look_at(q + Vector3(0.0, 1.5, 0.0))
			crowd.step(0.0, q + Vector3(5.0, 0.0, 5.0))
			var hidden := 0.0
			for buf: PackedFloat32Array in [crowd._buf, crowd._nbuf, crowd._hbuf]:
				for o in range(0, buf.size(), AmbientCrowd.STRIDE):
					if absf(buf[o + 3] - q.x) < 0.05 and absf(buf[o + 11] - q.z) < 0.05 and buf[o + 5] != 0.0:
						hidden = maxf(hidden, floorf(buf[o + 19] / 8.0) / 15.0)
			TestLib.check(hidden > 0.9, "N2 a passer-by 0.9 m from the lens is dissolved (%.0f %%)" % (hidden * 100.0))
	# N4 the tank
	p.teleport_to(Game.SPAWN)
	await _ticks(5)
	var vm := Game.vehicles as VehicleManager
	var tank: Vehicle = null
	while vm.list.size() >= vm.cap():
		vm._release(vm.list[0])
	for x: float in [-45.0, -25.0, 30.0, 50.0]:                     # on the road along z = 0, nose to +x, 40 m of street behind it
		tank = vm.spawn_parked(&"tank", Vector3(x, 0.0, 5.0), -PI * 0.5)
		if tank != null:
			p.teleport_to(tank.global_position + Vector3(0.0, 0.1, 4.0))
			break
	if tank == null:
		return
	await _ticks(3)
	vm.enter(tank)
	TestLib.check(tank != null and p.vehicle == tank, "N4 he boards a tank")
	for i in 600:                                                  # the boarding ease of the camera runs in rendered frames
		await host.get_tree().process_frame
		if rig._mode_mix > 0.995:
			break
	rig.yaw = tank.heading
	rig.pitch = 0.0
	rig._sight_for = tank
	rig.free_look = 5.0
	rig.snap()
	for i in 20:
		await host.get_tree().process_frame
	rig.pitch = 0.0
	rig._update_view(0.0)
	var vp := rig.camera.get_viewport().get_visible_rect().size
	var ln := float(tank.spec["len"])
	var rear := rig.camera.unproject_position(tank.global_position + tank.global_transform.basis.z * ln * 0.3 + Vector3(0.0, 0.3, 0.0))
	TestLib.check(rear.y < vp.y * 0.97, "N4 a level gun sight and the hull is in the picture (its foot at %.0f %% of the height; lens %s, tank %s, screen %s)" % [rear.y / vp.y * 100.0, str(rig.camera.global_position.round()), str(tank.global_position.round()), str(vp)])
	rig.pitch = CameraRig.VEH_PITCH
	for i in 90:
		await host.get_tree().process_frame
		rig.pitch = CameraRig.VEH_PITCH
	rig._update_view(0.0)
	rear = rig.camera.unproject_position(tank.global_position + tank.global_transform.basis.z * ln * 0.45 + Vector3(0.0, 0.3, 0.0))
	TestLib.check(rear.y < vp.y * 1.02, "N4 in the chase view the back of the hull is in it too (%.0f %%)" % (rear.y / vp.y * 100.0))
	vm.exit_vehicle()
	# N5
	var mgr := Game.enemies as EnemyManager
	p.teleport_to(Game.SPAWN)
	await _ticks(5)
	var pou := mgr.spawn(&"pouncer", p.global_position + Vector3(1.0, 0.0, 0.0), true) as Specialist
	TestLib.check(pou != null, "N5 a pouncer")
	if pou != null:
		pou.set_physics_process(false)
		var hp := p.hp
		p.invuln = 0.0
		p.global_position = pou.global_position + Vector3(0.5, 36.0, 0.0)
		pou._pounce_t = 1.0
		pou._pounce_hit = false
		pou._pounce_back = 0.0
		pou._move_pouncer(0.016, 1.0, 0.0, 0.5, 5.0)
		TestLib.check(p.hp >= hp and not pou._pounce_hit, "N5 36 m over it nothing is bitten")
		p.global_position = pou.global_position + Vector3(0.5, 0.2, 0.0)
		pou._move_pouncer(0.016, 1.0, 0.0, 0.5, 5.0)
		TestLib.check(pou._pounce_hit, "N5 beside it he is")
	main.queue_free()
	await _ticks(3)
