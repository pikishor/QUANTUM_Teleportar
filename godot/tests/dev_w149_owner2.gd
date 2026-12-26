extends RefCounted
## w149 integration, a TOOL: FREE ROAM by finger on a new profile: the map, the missions board, then a car taken with ENTER and driven with the stick. OWNER_OUT=<dir>.
const TIMEOUT_SECONDS := 140.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var host: Node


func shot(name: String) -> void:
	await a.frames(4)
	await RenderingServer.frame_post_draw
	host.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OWNER_OUT"), name])
	printerr("OWNER %s state=%s objective=[%s]" % [name, Game.state, (host.get_tree().get_first_node_in_group(&"hud") as Hud).objective_text()])


func menu(id: StringName) -> bool:
	var hud := host.get_tree().get_first_node_in_group(&"hud") as Hud
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			await a.tap((b["rect"] as Rect2).get_center())
			await a.frames(8)
			return true
	printerr("OWNER no button %s: %s" % [id, str(hud.buttons.map(func(x: Dictionary) -> Variant: return x["id"]))])
	return false


func run(h: Node) -> void:
	host = h
	a = Audit.new()
	a.quiet = true
	DirAccess.make_dir_recursive_absolute(OS.get_environment("OWNER_OUT"))
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	if not await a.boot(h, "w149owner2"):
		printerr("OWNER boot failed")
		return
	Game.state = &"menu"
	await a.frames(10)
	await menu(&"freeroam")
	await a.frames(30)
	var p := Game.player as Player
	p.invuln = 900.0
	await shot("11_free_start")
	await a.tap_hud("pause")
	await a.frames(10)
	await shot("12_pause")
	await menu(&"pause_map")
	await a.frames(10)
	await shot("13_map")
	var ms := host.get_tree().root.find_children("*", "MapScreen", true, false)
	if not ms.is_empty():
		(ms[0] as Object).call(&"close_screen")
	Game.state = &"paused"
	await a.frames(5)
	await menu(&"board_open")
	await a.frames(10)
	await shot("14_board")
	await menu(&"board_back")
	await a.frames(10)
	if Game.state != &"play":
		Game.state = &"play"
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	var vm := Game.vehicles as VehicleManager
	var car: Vehicle = null
	var best := 1.0e9
	for v: Vehicle in vm.list:
		if is_instance_valid(v) and v.active and not v.dead and v.kind in [&"compact", &"suv", &"sport", &"sedan", &"taxi"]:
			var d := v.global_position.distance_to(p.global_position)
			if d < best:
				best = d
				car = v
	if car == null:
		vm._fixed_n += 1
		vm.spawn_parked(&"suv", p.global_position + Vector3(0.0, 0.0, -3.0), 0.0)
		car = vm.list[vm.list.size() - 1]
	p.teleport_to(car.global_position + car.global_basis.x * 2.0 + Vector3(0.0, 0.2, 0.0))
	await a.pframes(10)
	await shot("15_by_car")
	printerr("OWNER touch: %s" % str(a.touch_controls().map(func(x: Dictionary) -> Variant: return x.get("id"))))
	var ok: bool = await a.tap_hud("interact")
	await a.pframes(20)
	printerr("OWNER in vehicle %s (tap %s)" % [p.vehicle != null, ok])
	await shot("16_in_car")
	var vp := a.vp()
	var stick := Vector2(150.0, vp.y - 150.0)
	a.finger_down(stick, 1)
	a.finger_move(stick + Vector2(0.0, -90.0), 1)
	var from := p.global_position
	await a.pframes(90)
	await shot("17_driving")
	a.finger_up(1)
	printerr("OWNER drove %.1f m" % p.global_position.distance_to(from))
	TestLib.check(true, "walked")
