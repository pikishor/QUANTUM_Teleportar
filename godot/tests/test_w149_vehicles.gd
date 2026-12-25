extends RefCounted
## w149-play EACH RIDE HAS A WEAPON MOMENT. The real main scene as a phone (844x390), REAL fingers: ENTER, the NITRO and GAS in the car, FIRE in the tank.
## (Set-up, not play: the car and the tank are spawned beside the hero on the street, three troopers stand ahead of the car.)
##   R1 [old fails] CAR: NITRO into the Vael: one NITRO SHOCK, and troopers it did not touch are hurt too
##   R2 [old fails] TANK: a finger on FIRE: the main gun kicks a shock ring off the street
##   R3 [old fails] HELICOPTER: rockets by finger into the street ahead: each throws a shock ring and fire splinters
## W149P_OLD=1: neither. Frames: C_SHOTS=<dir> under xvfb (w149_veh_*.jpg), C_Q=0|1|2.   Run: tools/test.sh tests/test_w149_vehicles.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149veh")
	TestLib.check(w != null, "R0 the phone HUD")
	if w == null:
		return
	var god_was: bool = TestMode.god
	TestMode.god = true
	var L = w.pr.L
	var p := L.p as Player
	var vm := Game.vehicles as VehicleManager
	var em := Game.enemies as EnemyManager
	em.patrol_groups().clear()
	for kind: StringName in [&"sedan", &"tank", &"gunship"]:
		em.clear()
		Game.heat = 0.0
		await L.tp(STREET + Vector3(0.0, 0.5, 0.0), 0.0)
		DemoMenu.spawn_vehicle(kind)
		var v: Vehicle = null
		for o: Vehicle in vm.list:
			if is_instance_valid(o) and o.kind == kind and (v == null or o.global_position.distance_to(p.global_position) < v.global_position.distance_to(p.global_position)):
				v = o
		if v == null or not await w.j._enter(v, 30.0):
			TestLib.check(false, "R [old fails] ENTER by finger boards the %s" % kind)
			continue
		v.global_position = Vector3(STREET.x, v.global_position.y, STREET.z)
		v.heading = -PI * 0.5                              # down the street (+x)
		v.vel = Vector3.ZERO
		v.speed = 0.0
		await L.f(30)
		if kind == &"sedan":
			var ahead := v.forward()
			var foes: Array[Drone] = []
			for off: Array in [[38.0, 0.0], [39.0, 4.5], [39.0, -4.5]]:
				var d := em.spawn(&"operative", v.global_position + ahead * float(off[0]) + v.right() * float(off[1]), true, true)
				d.max_hp = 900.0
				d.hp = 900.0
				d.aware_dist = 0.0
				d.set_physics_process(false)                              # set-up: they stand where they were put (they walked to cover, out of the car's line)
				foes.append(d)
			for o: Vehicle in vm.list.duplicate():                     # set-up: the run is down a clear street (a passing car must not stop it short)
				if is_instance_valid(o) and o != v and o.global_position.distance_to(v.global_position + ahead * 25.0) < 40.0:
					vm._release(o)
			await L.f(6)
			var n0: int = vm.nitro_shocks
			var from := v.global_position
			w.j._pedal(true, false)
			await w.m.gs(0.6)
			var nitro: Vector2 = L.fg.button(&"sprint")                 # (the NITRO circle shows only while GAS is held)
			var lit := false                                            # NITRO goes down 22 m short of them: the tank holds 3.5 s of burn
			var t0: float = w.m.clock
			var shot := false
			var closest := INF
			var burned := 0.0
			var hit_v := 0.0
			while w.m.clock - t0 < 8.0 and vm.nitro_shocks == n0:
				await h.get_tree().physics_frame
				if not lit and nitro != Vector2.INF and is_instance_valid(foes[0]) and v.global_position.distance_to(foes[0].global_position) < 22.0:
					L.fg.down(7, nitro)
					lit = true
				if v.boosting:
					burned += 1.0 / 60.0
				if is_instance_valid(foes[0]) and v.global_position.distance_to(foes[0].global_position) < closest:
					closest = v.global_position.distance_to(foes[0].global_position)
					hit_v = v.speed
			await L.f(4)
			if vm.nitro_shocks > n0:
				shot = true
				await w.shot("veh_nitro")
			L.fg.up(7)
			w.j._pedal(false, true)
			await w.m.gs(1.0)
			w.j._pedal(false, false)
			var hurt := 0
			for d: Drone in foes:
				if not is_instance_valid(d) or d.dead or d.hp < 899.0:
					hurt += 1
			TestLib.check(vm.nitro_shocks - n0 >= 1 and hurt >= 2 and shot, "R1 [old fails] NITRO into the Vael: %d shock, %d of 3 troopers hurt (the car ran %.0f m, %.1f m from the middle one at the closest at %.0f m/s, nitro button %s, burned %.1f s)" % [vm.nitro_shocks - n0, hurt, v.global_position.distance_to(from), closest, hit_v, nitro != Vector2.INF, burned])
		elif kind == &"gunship":
			v.global_position = Vector3(STREET.x, 22.0, STREET.z)
			v.craft.airborne = true
			v.craft.spool = 1.0
			vm._fixed_n += 1
			v.set_meta(&"aim_at", v.global_position + v.forward() * 55.0 + Vector3(0.0, -22.0, 0.0))        # set-up: the nose on a spot of the street ahead
			await L.f(30)
			var rings0: int = Spectacle.rings_run
			var arm: Vector2 = L.fg.button(&"aim")
			if arm != Vector2.INF:
				L.fg.down(6, arm)
				await w.m.gs(1.2)
				await w.shot("veh_heli_salvo")
				await w.m.gs(1.0)
				L.fg.up(6)
				await w.m.gs(1.0)
			TestLib.check(arm != Vector2.INF and Spectacle.rings_run - rings0 >= 2, "R3 [old fails] rockets from the gunship: %d shock rings on the street" % (Spectacle.rings_run - rings0))
			v.remove_meta(&"aim_at")
		else:
			var rings0: int = Spectacle.rings_run
			var fire: Vector2 = L.fg.button(&"fire")
			if fire != Vector2.INF:
				L.fg.down(6, fire)
				await w.m.gs(0.25)
				await w.shot("veh_tank_shot")
				await w.m.gs(0.6)
				L.fg.up(6)
			TestLib.check(fire != Vector2.INF and Spectacle.rings_run - rings0 >= 2, "R2 [old fails] FIRE in the tank: %d shock rings off the street" % (Spectacle.rings_run - rings0))
		vm.exit_vehicle()
		await L.f(10)
		if is_instance_valid(v):
			vm._release(v)
	TestMode.god = god_was
	w.close()
