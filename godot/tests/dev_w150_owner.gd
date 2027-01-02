extends RefCounted
## w150 integration, a TOOL: the owner's first fifteen minutes by finger on a real profile, a frame at every step, its errors and draw numbers in the log. OWNER_OUT=<dir>, --quality=N, --timeout=560, PHASE=
##   new     title, PLAY, skip the film, TELEPORT, SWING, FLY, the wheel, HERO POWERS, a walk-in tower, a USE room, the street burnt and wrecked, quit to the title
##   rooms, street, ride   the parts of it on the saved game
##   again   (the same user:// afterwards, a new process) CONTINUE: the damage is still there; FREE ROAM, a train ride, DEMO, REPAIR CITY
## Between the saved frames the 3D picture is tiny (fast on the software renderer). Do NOT switch RenderingServer.render_loop_enabled off: the worker threads that make floors and facades wait for the
## renderer and would stand still for good.
const TIMEOUT_SECONDS := 140.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var host: Node
var hud: Hud
var tc: TouchControls
var p: Player
var n := 0


func say(t: String) -> void:
	printerr("OWNER " + t)


func shot(name: String, settle := 3) -> void:
	host.get_viewport().scaling_3d_scale = 1.0
	await a.frames(settle)
	await RenderingServer.frame_post_draw
	n += 1
	var tf := TowerFloors.instance
	if tf != null and tf._mesh != null:
		say("tower open %d floor %d surfaces %d job %s again %s transparency %.2f indoors %s jobs %d" % [TowerFloors.open_lot, tf._floor, tf._mesh.mesh.get_surface_count() if tf._mesh.mesh != null else -1, tf._job.get("id", "-"), tf._again, tf._mesh.transparency, tf._indoors, tf.jobs_done])
	host.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [OS.get_environment("OWNER_OUT"), n, name])
	var s := PerfProbe.snapshot(host.get_viewport())
	say("%02d_%s state=%s draws=%d prims=%d pos=%s msg=[%s]" % [n, name, Game.state, s["total_draws"], s["total_prims"], (p.global_position.round() if is_instance_valid(p) else Vector3.ZERO), hud.message_text])
	host.get_viewport().scaling_3d_scale = 0.1


func menu(id: StringName) -> bool:
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			await a.tap((b["rect"] as Rect2).get_center())
			await a.frames(8)
			return true
	say("NO MENU BUTTON %s: %s" % [id, str(hud.buttons.map(func(x: Dictionary) -> Variant: return x["id"]))])
	return false


func at(action: StringName) -> Vector2:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == action and tc.button_visible(b):
			return tc._button_center(b)
	return Vector2.INF


func tap(action: StringName) -> bool:
	var c := at(action)
	if not c.is_finite():
		say("NO BUTTON %s" % action)
		return false
	await a.tap(c)
	return true


func stick(v: Vector2, secs: float) -> void:
	var c := Vector2(170.0, a.vp().y - 170.0)
	a.finger_down(c, 1)
	a.finger_move(c + v * 100.0, 1)
	await a.pframes(int(secs * 60.0))
	a.finger_up(1)
	await a.pframes(2)


func look(to: Vector3) -> void:
	var d := to - p.global_position
	p.yaw = atan2(-d.x, -d.z)
	p.camera_rig.reset_view(p.yaw, -0.06)


func calm() -> void:
	p.invuln = 900.0
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()


func start() -> bool:
	host.get_tree().root.size = Vector2i(844, 390)
	Game.force_touch = true
	Game.autostart = false
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for k in 20:
		await host.get_tree().process_frame
	a = Audit.new()
	a.quiet = true
	if not await a.boot(host, "w150owner", false):
		say("boot: no hud yet")
	a.hud = host.get_tree().get_first_node_in_group(&"hud") as Hud
	a.tc = a.hud.touch
	hud = a.hud
	tc = hud.touch as TouchControls
	p = Game.player as Player
	await a.frames(20)
	return hud != null


func run(h: Node) -> void:
	host = h
	DirAccess.make_dir_recursive_absolute(OS.get_environment("OWNER_OUT"))
	await start()
	await shot("title")
	match OS.get_environment("PHASE"):
		"again":
			n = 60
			await again()
		"ride":
			n = 80
			await ride()
		"tower":
			n = 20
			await tower()
		"menus":
			n = 90
			await menus()
		"rooms":
			n = 30
			await rooms()
		"street":
			n = 40
			await street()
		_:
			await fresh()
	TestLib.check(true, "walked")


func fresh() -> void:
	await menu(&"deploy")
	await a.frames(20)
	await shot("film")
	for k in 8:
		if Game.state == &"play" and not hud.skip_available():
			break
		await a.tap(a.vp() * 0.5)
		await a.frames(20)
	say("state after skip %s" % Game.state)
	p = Game.player as Player
	await shot("first_second")
	await a.pframes(240)
	await shot("after_4_s")
	await stick(Vector2(0, -1), 2.0)
	await shot("walked")
	var from := p.global_position
	await tap(&"teleport_now")
	await shot("teleport_now", 2)
	await a.pframes(20)
	say("teleport moved %.1f m" % p.global_position.distance_to(from))
	from = p.global_position
	await tap(&"snake")
	await a.pframes(20)
	await shot("swing", 2)
	await a.pframes(60)
	await shot("swing_late", 2)
	say("swing moved %.1f m" % p.global_position.distance_to(from))
	await tap(&"fly")
	await a.pframes(50)
	await shot("fly", 2)
	await stick(Vector2(0, -1), 1.5)
	await shot("fly_on", 2)
	await tap(&"slam_now")
	await a.pframes(70)
	await shot("slam", 2)
	var c := at(&"ability")
	a.finger_down(c)
	await a.frames(6)
	await shot("wheel", 3)
	a.finger_up()
	tc.wheel.close()
	await a.frames(4)
	await a.tap_hud("pause")
	await a.frames(8)
	await shot("pause")
	await menu(&"powers")
	await shot("hero_powers")
	await menu(&"pw_back")
	if Game.state == &"paused":
		await menu(&"resume")
	await a.frames(10)
	say("state %s" % Game.state)


func go_on() -> void:
	await menu(&"continue" if hud._has_save else &"deploy")
	for k in 8:
		if Game.state == &"play" and not hud.skip_available():
			break
		await a.tap(a.vp() * 0.5)
		await a.frames(20)
	p = Game.player as Player
	await a.pframes(60)
	if PowerTry.up():
		PowerTry.instance._lesson_over(true)
	calm()


func tower() -> void:
	await go_on()
	var tf := TowerFloors.instance
	var tw := tf.nearest(p.global_position, TowerFloors.MIN_H, &"office")
	p.teleport_to(TowerFloors.door_pos(tw, 7.0) + Vector3(0, 0.2, 0))
	look(TowerFloors.door_pos(tw, -3.0))
	await a.pframes(60)
	await shot("tower_outside")
	await stick(Vector2(0, -1), 0.9)
	await shot("tower_in")
	await stick(Vector2(0.5, -1), 0.6)
	await shot("tower_deeper")
	await tap(&"fire")
	await a.pframes(30)
	BlastOps.shared(host.get_tree()).fire_field(p.global_position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 4.0, 1.6, 12.0, 5.0, null)
	await a.pframes(150)
	await shot("tower_fire", 12)


func rooms() -> void:
	await go_on()
	# a USE room
	var ig := InteriorGameplay.instance
	var bank := ig.doors_of(&"bank", p.global_position)
	if bank.is_empty():
		bank = ig.doors_of(&"bar", p.global_position)
	var d: Dictionary = bank[0]
	p.teleport_to(Vector3(d["pos"]) + Vector3(d["normal"]) * 2.0 + Vector3(0, 0.2, 0))
	look(Vector3(d["pos"]))
	await a.pframes(60)
	await shot("use_door")
	await tap(&"interact")
	await a.pframes(120)
	say("inside %s %s" % [InteriorGameplay.active, d["type"]])
	await shot("use_room")
	await stick(Vector2(0, -1), 1.5)
	BlastTable.apply(&"la_rocket", p.global_position + Vector3(-sin(p.yaw), 0.2, -cos(p.yaw)) * 6.0, p)
	await a.pframes(6)
	await shot("use_room_boom", 2)
	await a.pframes(150)
	BlastOps.shared(host.get_tree()).fire_field(p.global_position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 4.0, 1.6, 12.0, 5.0, null)
	await a.pframes(120)
	await shot("use_room_fire", 12)
	await tap(&"leave_building")
	await a.pframes(120)
	say("outside %s" % [not InteriorGameplay.active])
	await shot("back_outside")


func street() -> void:
	await go_on()
	# burn and wreck the street
	p.teleport_to(Vector3(-28.0, 0.3, 3.0))
	calm()
	look(Vector3(-30.0, 1.0, 16.0))
	await a.pframes(60)
	for k in 4:
		BlastTable.apply(&"la_rocket", Vector3(-34.0 + 3.0 * k, 2.0 + float(k % 2), 15.2), p)
		await a.pframes(25)
	var vm := Game.vehicles as VehicleManager
	var car: Vehicle = null
	for v: Vehicle in vm.list:
		if v.active and not v.dead and v != p.vehicle:
			car = v
	if car != null:
		car.activate(Vector3(-24.0, 0.0, 12.0), 1.2)
		await a.pframes(10)
		car.explode()
	await a.pframes(8)
	await shot("street_boom", 2)
	await a.pframes(200)
	await shot("street_burning", 10)
	p.teleport_to(Vector3(250.0, 0.3, 30.0))
	await a.pframes(200)
	await shot("far_away")
	p.teleport_to(Vector3(-28.0, 0.3, 1.0))
	look(Vector3(-30.0, 1.0, 16.0))
	await a.pframes(1200)
	calm()
	await shot("street_later")
	say("record: marks %d wrecks %d down %d rooms %d" % [DamageLedger.total, DamageLedger.wrecks.size(), DamageLedger.down.size(), DamageLedger.rooms.size()])
	await a.tap_hud("pause")
	await a.frames(8)
	await shot("pause2")
	for id: StringName in [&"menu_gear", &"menu"]:
		await menu(id)
		await a.frames(10)
	await shot("quit_to_title")
	say("state %s saved=%s" % [Game.state, FileAccess.file_exists(DamageLedger.SAVE)])


func again() -> void:
	say("record read: marks %d wrecks %d" % [DamageLedger.total, DamageLedger.wrecks.size()])
	await go_on()
	await shot("continued")
	say("state %s record: marks %d wrecks %d" % [Game.state, DamageLedger.total, DamageLedger.wrecks.size()])
	calm()
	p.teleport_to(Vector3(-28.0, 0.3, 1.0))
	look(Vector3(-30.0, 1.0, 16.0))
	await a.pframes(90)
	await shot("damage_after_continue")


func ride() -> void:
	await go_on()
	# a train: stand on a platform, let it come, step in
	var rw := RailWorld.instance
	var best: Train = null
	for t in rw.trains:
		if not t.kind in [&"freight", &"container", &"tank"] and (best == null or t.centre().length() < best.centre().length()):
			best = t
	for k in 400:
		if int(best.state["stop"]) >= 0 and float(best.state["dwell_left"]) > 7.0:
			break
		rw.set_clock(rw.clock + 2.0)
	say("train %s stop %s" % [best.kind, best.state["stop"]])
	var xf := best.car_xf(1)
	p.teleport_to(xf.origin + xf.basis.x * 5.0 + Vector3(0, 1.4, 0))
	look(xf.origin)
	await a.pframes(40)
	await shot("train_at_platform", 8)
	p.teleport_to(xf.origin + Vector3(0, 1.3, 0))
	await a.pframes(30)
	p.yaw = atan2(-xf.basis.z.x, -xf.basis.z.z)
	p.camera_rig.reset_view(p.yaw, -0.06)
	say("riding %s at %s, floor %s" % [rw.riding(p.global_position), p.global_position, p.is_on_floor()])
	await shot("train_inside", 8)
	var t0 := p.global_position
	await a.pframes(900)
	say("rode %.0f m, riding %s" % [p.global_position.distance_to(t0), rw.riding(p.global_position)])
	await shot("train_moving", 8)


func menus() -> void:
	await go_on()
	# the demo
	await a.tap_hud("pause")
	await a.frames(8)
	for id: StringName in [&"menu_gear", &"menu", &"menu_gear", &"demo"]:
		await menu(id)
		await a.frames(10)
	await a.pframes(60)
	p = Game.player as Player
	await shot("demo")
	var dp := host.get_tree().get_first_node_in_group(&"demo_panel") as DemoPanel
	if dp != null:
		await a.tap(dp.entry_rect().get_center())
		await a.frames(8)
		await shot("demo_menu")
		await a.tap(dp._close_rect().get_center())
	DemoMode.quit()
	await a.frames(20)
	Game.state = &"menu"
	await a.frames(10)
	await menu(&"options")
	await menu(&"opt_tab_1")
	await shot("options_graphics")
	await menu(&"opt_tab_2")
	await shot("options_sound")
	await menu(&"opt_tab_4")
	await shot("options_game")
	await menu(&"opt_repair")
	await menu(&"opt_repair")
	say("repaired: marks %d wrecks %d" % [DamageLedger.total, DamageLedger.wrecks.size()])
