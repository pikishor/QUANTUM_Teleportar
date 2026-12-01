extends RefCounted
## w135-critic (independent review of wave 135): getting OFF a vehicle must never put the hero through a wall.
## In the review a bike, a scooter and a quad driven by finger stopped against the glass LIFT cabin on the street corner beside the start; EXIT stepped the hero 1.5-3 m to the
## side straight THROUGH the cabin wall, so he stood inside the cabin with its LIFT panel (VehicleManager._exit_point checked only is_inside_building, which does not know a
## lift cabin, a kiosk or the inside of an open walk-in tower; with all four sides refused it used the first one anyway).
## The real main scene at the phone's aspect (1200x540), Game.force_touch, reward cards on (CrateReveal._quiet = 0), REAL fingers only (tests/w116_fingers.gd via
## tests/w120_reach_lib.gd): the stick walks the hero to the parked vehicle, ENTER, GAS held 4 s into the cabin, EXIT. Then: no world collider between the seat and where the hero
## stands, his body is not inside one, and he is not inside the cabin (TowerLift.in_cabin; a LIFT button at the call spot outside is fine). The same vehicles turned the other way (open street) still put him 1.5-3 m to the side.
## W135CR_OLD=1 = the code before the review (it fails).   Run: tools/test.sh tests/test_critic_w135.gd
const TIMEOUT_SECONDS := 145
const Lib := preload("res://tests/w120_reach_lib.gd")
const SPOT := Vector3(12.0, 0.5, 40.0)

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	print("exit mode: ", "NEW (w135-critic)" if VehicleManager.EXIT_W135 else "OLD (W135CR_OLD=1)")
	var vm := Game.vehicles as VehicleManager
	var space := L.p.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.4
	for k: StringName in [&"bike", &"scooter", &"quad", &"sedan"]:
		for turn: float in [PI * 0.5, -PI * 0.5]:
			await L.tp(SPOT, 0.0)
			var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
			vm._fixed_n += 1
			var car := vm.spawn_parked(k, SPOT + fwd * 8.0, L.p.camera_rig.yaw + turn)
			vm._count_fixed()
			TestLib.check(car != null, "%s: parked beside the start" % k)
			if car == null:
				continue
			await L.f(10)
			await L.walk(car.global_position, 12.0, 3.2)
			for i in 60:
				if L.fg.button_label(&"interact") == "ENTER":
					break
				await L.f(1)
			await L.press(&"interact")
			await L.f(30)
			TestLib.check(L.p.vehicle == car, "%s: ENTER by finger seats the hero" % k)
			if L.p.vehicle != car:
				vm._release(car)
				continue
			TestLib.check(L.fg.press(5, &"move_forward"), "%s: GAS is on screen" % k)
			await L.secs(4.0)
			L.fg.up(5)
			await L.secs(1.0)
			var cp := car.global_position
			await L.press(&"interact")
			await L.f(20)
			var hp := L.p.global_position
			TestLib.check(L.p.vehicle == null, "%s: EXIT by finger" % k)
			var q := PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.9, 0), hp + Vector3(0, 0.9, 0), Game.L_WORLD)
			var hit := space.intersect_ray(q)
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = shape
			sq.transform = Transform3D(Basis.IDENTITY, hp + Vector3(0, 1.1, 0))
			sq.collision_mask = Game.L_WORLD
			var inside := space.intersect_shape(sq, 1)
			var lab := L.fg.button_label(&"interact")
			var what := "%s turned %+.0f deg (car stopped at %s, hero at %s, %.1f m)" % [k, rad_to_deg(turn), cp.snapped(Vector3.ONE * 0.1), hp.snapped(Vector3.ONE * 0.1), Lib.flat(cp, hp)]
			TestLib.check(hit.is_empty(), "%s: no wall between the seat and the hero (%s)" % [what, (hit["collider"] as Node).name if not hit.is_empty() else "-"])
			TestLib.check(inside.is_empty(), "%s: the hero's body is not inside a world collider" % what)
			var cab := TowerLift.instance != null and TowerLift.instance.in_cabin(hp)
			TestLib.check(not cab, "%s: the hero is not inside the lift cabin (door button '%s')" % [what, lab])
			if turn < 0.0:
				TestLib.check(Lib.flat(cp, hp) > 1.0 and Lib.flat(cp, hp) < 4.0, "%s: on the open street he steps off beside it" % what)
			vm._release(car)
			await L.f(3)
	await L.finish()
