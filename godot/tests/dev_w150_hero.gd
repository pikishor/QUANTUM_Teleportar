extends RefCounted
## w150 hero, a TOOL: frames of the new controls, the wheel, the HERO POWERS screen, TRY IT, the lesson, the tank and the parasol at 844x390. OWNER_OUT=<dir>, --quality=N, SHOTS=ui|world|all.
## Run under xvfb with tests/runner.tscn. W150H_OLD=1 W150C_OLD=1: the same views as wave 149.
const TIMEOUT_SECONDS := 560.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var host: Node
var p: Player
var hud: Hud
var tc: TouchControls


func shot(name: String, settle := 4) -> void:
	await a.frames(settle)
	await RenderingServer.frame_post_draw
	host.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OWNER_OUT"), name])
	var s := PerfProbe.snapshot(host.get_viewport())
	printerr("SHOT %s draws=%d prims=%d ts=%.2f y=%.1f mode=%s" % [name, s["total_draws"], s["total_prims"], Engine.time_scale, p.global_position.y if p != null else 0.0, p.snake.mode_name() if p != null else &""])


func at(action: StringName) -> Vector2:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == action and tc.button_visible(b):
			return tc._button_center(b)
	return Vector2.INF


func tap(action: StringName) -> bool:
	var c := at(action)
	if not c.is_finite():
		printerr("SHOT no button ", action)
		return false
	await a.tap(c)
	return true


func menu(id: StringName) -> bool:
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			await a.tap((b["rect"] as Rect2).get_center())
			await a.frames(4)
			return true
	printerr("SHOT no menu button ", id)
	return false


func run(h: Node) -> void:
	host = h
	a = Audit.new()
	a.quiet = true
	var what := OS.get_environment("SHOTS")
	DirAccess.make_dir_recursive_absolute(OS.get_environment("OWNER_OUT"))
	if not await a.boot(h, "w150hero"):
		printerr("SHOT boot failed")
		return
	hud = h.get_tree().get_first_node_in_group(&"hud") as Hud
	tc = hud.touch as TouchControls
	p = Game.player as Player
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	Game.state = &"play"
	await a.frames(20)
	if what != "world":
		await shot("10_foot_rest")
		if TouchControls.simple():
			var c := at(&"ability")
			a.finger_down(c)
			await shot("11_wheel", 3)
			a.finger_move(c + Vector2(0.0, -20.0))
			a.finger_move(c + Vector2(-40.0, -64.0))
			await shot("12_wheel_pick", 3)
			a.finger_move(c)
			a.finger_up()
			tc.wheel.close()
			tc._open_power(&"bombs", -1, c)
			await shot("13_wheel_bombs", 3)
			tc.wheel.close()
			await a.frames(4)
			p.camera_rig.pitch = 0.05
			var c2 := at(&"teleport_now")
			a.finger_down(c2)
			a.finger_up()
			for i in 5:
				await shot("20_blink_%d" % i, 1)
			Input.action_press(&"jump")
			await a.frames(4)
			await shot("21_air", 1)
			Input.action_release(&"jump")
			await a.frames(6)
			PowerTry.open(&"fly")
			await a.frames(12)
			await shot("30_try_fly")
			p.snake._start_flight(false)
			await a.frames(12)
			await shot("31_try_fly_done")
			PowerTry.instance.begin(&"blink_roof")
			await a.frames(12)
			await shot("32_try_wall")
			p.quick_blink.go(p, Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw)))
			await a.frames(6)
			await shot("33_try_wall_done")
			PowerTry.instance.begin(&"sv_net")
			await a.frames(16)
			await shot("34_try_net")
			PowerTry.instance.end()
			DemoMode.quit()
			await a.frames(6)
		Game.state = &"menu"
		await a.frames(10)
		await shot("01_title")
		if await menu(&"powers"):
			await shot("02_powers")
			await menu(&"pw_tab_1")
			await menu(&"pw_sel_slam")
			await shot("03_powers_air")
			await menu(&"pw_tab_4")
			await shot("04_powers_bombs")
			Tr.set_lang("hi")
			hud._layout_key = ""
			await shot("05_powers_hi")
			Tr.set_lang("es")
			hud._layout_key = ""
			await shot("06_powers_es")
			Tr.set_lang("en")
			await menu(&"pw_back")
		await menu(&"options")
		await menu(StringName("opt_tab_%d" % OptionsScreen.tab_of(&"opt_haptic")))
		await shot("07_options_sound")
		await menu(&"options_back")
		Game.state = &"play"
		await a.frames(4)
		Game.state = &"paused"
		await shot("08_pause")
		Game.state = &"play"
		await a.frames(4)
	if what != "ui":
		(Game.enemies as EnemyManager).clear()
		var vm := Game.vehicles as VehicleManager
		p.teleport_to(Vector3(-30.0, 0.1, -30.0))
		await a.frames(8)
		while vm.list.size() >= vm.cap():
			vm._release(vm.list[0])
		var tank := vm.spawn_parked(&"tank", Vector3(-45.0, 0.0, 5.0), -PI * 0.5)
		vm.enter(tank)
		await a.frames(15)
		await shot("40_tank_stand")
		Input.action_press(&"move_forward")
		await a.frames(25)
		await shot("41_tank_drive")
		Input.action_release(&"move_forward")
		p.camera_rig.add_look(0.001, 0.25)
		await a.frames(12)
		await shot("42_tank_sight")
		vm.exit_vehicle()
		await a.frames(4)
		var seats := StreetDetail.instance.terrace_seats
		var best := 0
		for i in range(0, seats.size(), 2):
			if Vector2(seats[i].x, seats[i].y).length() < Vector2(seats[best].x, seats[best].y).length():
				best = i
		var mid := Vector3((seats[best].x + seats[best + 1].x) * 0.5, 0.0, (seats[best].y + seats[best + 1].y) * 0.5)
		for k in 4:
			var ang := TAU * (float(k) + 0.3) / 4.0
			p.teleport_to(mid + Vector3(sin(ang), 0.1, cos(ang)) * 2.1)
			p.camera_rig.yaw = atan2(-sin(ang), -cos(ang))
			p.camera_rig.pitch = 0.0
			Input.action_press(&"aim")
			await a.frames(14)
			await shot("50_parasol_%d" % k)
			Input.action_release(&"aim")
		for k in 3:
			await a.frames(60)
			await shot("60_street_%d" % k)
