extends RefCounted
## w135-critic (independent review of wave 135): the vehicle you drive / fly must stay on the screen when a wall behind it cuts the chase camera's arm.
## In the review a helicopter parked beside the corner tower was entered by finger and lifted with UP: the tower behind cut the arm from 19 m to 5 m while the lens stayed 6 m over
## the rotor and looked level, so for the whole climb to 50 m the helicopter was under the bottom edge of the phone screen (a rotor arc at the edge, a tower wall filling the view).
## The real main scene at the phone's aspect (1200x540), Game.force_touch, reward cards on (CrateReveal._quiet = 0), REAL fingers only (tests/w116_fingers.gd via
## tests/w120_reach_lib.gd): the stick walks the hero to the helicopter, ENTER, UP held 5 s. Every half second the helicopter's body must be inside the camera view (and not in the
## bottom 4 % strip). The same helicopter on the open street is a control (the view there is unchanged: no extra tilt).
## W135CR_OLD=1 = the code before the review (it fails).   Run: tools/test.sh tests/test_critic_w135_c.gd
const TIMEOUT_SECONDS := 145
const Lib := preload("res://tests/w120_reach_lib.gd")
const SPOT := Vector3(12.0, 0.5, 40.0)

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	print("camera mode: ", "NEW (w135-critic)" if CameraRig.SHORT_TILT_W135 else "OLD (W135CR_OLD=1)")
	var vm := Game.vehicles as VehicleManager
	for case: Array in [["beside the tower", PI * 0.5], ["open street", 0.0]]:
		await L.tp(SPOT, 0.0)
		var fwd := Vector3(-sin(L.p.camera_rig.yaw), 0, -cos(L.p.camera_rig.yaw))
		vm._fixed_n += 1
		var heli := vm.spawn_parked(&"heli", SPOT + fwd * 14.0, L.p.camera_rig.yaw + float(case[1]))
		vm._count_fixed()
		TestLib.check(heli != null, "%s: a helicopter is parked" % case[0])
		if heli == null:
			continue
		await L.f(10)
		await L.walk(heli.global_position, 12.0, 3.5)
		for i in 60:
			if L.fg.button_label(&"interact") == "ENTER":
				break
			await L.f(1)
		await L.press(&"interact")
		await L.f(30)
		TestLib.check(L.p.vehicle == heli, "%s: ENTER by finger seats the hero" % case[0])
		if L.p.vehicle != heli:
			vm._release(heli)
			continue
		TestLib.check(L.fg.press(7, &"jump"), "%s: UP is on screen" % case[0])
		var off := 0
		var n := 0
		var worst := 0.0
		var t := 0.0
		var vs := L.p.get_viewport().get_visible_rect().size
		while t < 5.0:
			await L.secs(0.5)
			t += 0.5
			var cam := L.p.get_viewport().get_camera_3d()
			var c := heli.global_position + Vector3(0, 1.0, 0)
			n += 1
			var sp := cam.unproject_position(c)
			worst = maxf(worst, sp.y / vs.y)
			if cam.is_position_behind(c) or not cam.is_position_in_frustum(c) or sp.y > vs.y * 0.96:
				off += 1
		L.fg.up_all()
		var alt := heli.global_position.y
		TestLib.check(alt > 20.0, "%s: UP by finger lifts the helicopter (%.0f m)" % [case[0], alt])
		TestLib.check(off == 0, "%s: the helicopter stays on screen through the climb (off in %d of %d samples, lowest at %.0f %% of the screen height, camera arm ratio %.2f)" % [case[0], off, n, worst * 100.0, L.p.camera_rig._ratio])
		await L.press(&"interact")
		await L.f(10)
		if is_instance_valid(heli):
			vm._release(heli)
		await L.f(3)
	await L.finish()
