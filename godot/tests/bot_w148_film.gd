extends "res://tests/bot_w147_film.gd"
## w148-look film bot: vehicle feel and hero weight in the real main scene (844x390, HUD off, 30 fps game time). Frames W144_OUT/<tag>_<view>_NNN.png; tools/w148_film.sh makes the strips.
##   corner / brake   the hero's sedan thrown into a bend, and a full stop from speed: body roll and dive over planted wheels, rubber on the road
##   crash            a sedan and an SUV after a corner hit (folds, bare metal, a bent wheel), 1 frame
##   front / back / side   the hero standing, close
##   stop / turn / land / hit   the hero's weight
##   traffic          the avenue from the kerb by day (near traffic, detailed people)
## W148_OLD=1: everything as wave 147 had it.
const F148 := {"front": 1, "back": 1, "side": 1, "stop": 24, "turn": 32, "land": 32, "hit": 16, "corner": 32, "brake": 32, "crash": 1, "traffic": 1}
const S148 := {"front": 40, "back": 40, "side": 40, "stop": 46, "turn": 46, "land": 40, "hit": 24, "corner": 60, "brake": 60, "crash": 60, "traffic": 90}

var _car: Vehicle
var _car2: Vehicle


func _init() -> void:
	VIEWS.clear()
	var only := OS.get_environment("W144_VIEWS")
	for v: String in F148:
		if only == "" or only.split(",").has(v):
			VIEWS.append(v)


func _begin() -> void:
	_f = 0
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(float(OS.get_environment("W148_HOUR")) if OS.get_environment("W148_HOUR") != "" else 13.0)
	if OS.get_environment("W148_WEATHER") != "":
		for w0 in Game.world.get_tree().root.find_children("*", "Weather", true, false):
			(w0 as Weather).set_state(StringName(OS.get_environment("W148_WEATHER")), true)
		Weather.cycle_enabled = false
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	if p.vehicle != null:
		vm.exit_vehicle()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	_car = null
	_car2 = null
	var w: String = VIEWS[_i]
	p.teleport_to(Vector3(12.5, 0.5, 84.0) if w not in ["corner", "brake", "crash"] else Vector3(5.0, 0.5, 100.0))
	if w == "traffic":
		p.teleport_to(Vector3(12.5, 0.5, 50.0))
	if w in ["corner", "brake", "crash"]:
		vm._fixed_n += 1
		_car = vm.spawn_parked(&"sedan", Vector3(3.0, 0.5, 94.0), 0.0)
		_car.visual.set_paint(Color(0.75, 0.06, 0.05))
		if w == "crash":
			_car2 = vm.spawn_parked(&"suv", Vector3(7.0, 0.5, 92.0), 0.35)
			_car2.visual.set_paint(Color(0.1, 0.25, 0.6))
		vm._count_fixed()


func step(t: float, d: float) -> bool:
	var p := Game.player as Player
	if p == null or Game.world == null or _i < 0 or _i >= VIEWS.size():
		return super.step(t, d)
	for n in Game.world.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.get_script() == null or not String((n.get_script() as Script).resource_path).ends_with("atmosphere_post.gd"):      # w149: the grade of the picture stays: without it the films were brighter than the game
			(n as CanvasLayer).visible = false
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	TestMode.god = true
	_f += 1
	var v: String = VIEWS[_i]
	var at: int = S148[v]
	var b := p.body as Node3D
	var rel := _f - at
	var f := -b.global_basis.z
	var r := b.global_basis.x
	if v in ["front", "back", "side"]:
		var o: Vector3 = {"front": f * 2.6 + r * 0.9, "back": -f * 2.6 - r * 0.9, "side": r * 2.7 + f * 0.4}[v]
		_look(p, b.global_position + o + Vector3(0.0, 1.25, 0.0), b.global_position + Vector3(0.0, 0.92, 0.0), 44.0)
	elif v in ["stop", "turn", "land", "hit"]:
		if v in ["stop", "turn"] and _f == 8:              # the stick is camera-relative: right = across the picture
			Input.action_press(&"move_right", 1.0)
		if v == "stop" and rel == 6:
			Input.action_release(&"move_right")
		if v == "turn" and rel == 4:
			Input.action_press(&"move_forward", 1.0)
		if v == "turn" and rel == 14:
			Input.action_release(&"move_right")
			Input.action_release(&"move_forward")
			Input.action_press(&"move_left", 1.0)
		if v == "land" and rel == -14:
			p.global_position.y += 4.0
		if v == "hit" and rel == 3:
			p.body.flinch(1.0, b.global_position + r * 4.0 + f * 1.5)
		var e := p.global_position + Vector3(-3.6, 1.0, -0.6)
		_look(p, e, p.global_position + Vector3(0.0, 0.85, 0.0), 46.0)
	elif v in ["corner", "brake"]:
		for q: Vehicle in (Game.vehicles as VehicleManager).list.duplicate():      # nobody parks in the take
			if q != _car and q != (Game.vehicles as VehicleManager).starter:
				(Game.vehicles as VehicleManager)._release(q)
		if _f == 30:
			(Game.vehicles as VehicleManager).enter(_car)
		if rel == -2:
			_car.vel = _car.forward() * (17.0 if v == "corner" else 24.0)
			_car.speed = _car.vel.length()
		if rel == 0:
			if v == "corner":
				Input.action_press(&"move_forward", 1.0)
				Input.action_press(&"move_left", 1.0)
			else:
				Input.action_press(&"move_back", 1.0)
		if v == "corner" and rel == 14:
			Input.action_release(&"move_left")
			Input.action_press(&"move_right", 1.0)
		var c := _car.global_position
		var cf := _car.forward()
		var cr := _car.right()
		_look(p, c + (cf * 5.2 + cr * 2.4 if v == "corner" else -cf * 5.6 + cr * 3.0) + Vector3(0.0, 1.25, 0.0), c + Vector3(0.0, 0.62, 0.0), 50.0)
	elif v == "crash":
		if _f == 30:
			for q: Vehicle in [_car, _car2]:
				var ln := float(q.spec["len"])
				var wd := float(q.spec["wid"])
				q.visual.add_dent(Vector3(-wd * 0.42, 0.62, -ln * 0.44), Vector3(0.45, 0.0, 1.0), 0.6)
				q.visual.add_dent(Vector3(-wd * 0.5, 0.65, ln * 0.05), Vector3(1.0, 0.0, 0.0), 0.35)
				q.visual.set_damage_look(0.35)
		_look(p, Vector3(0.6, 1.5, 87.4), Vector3(4.2, 0.65, 92.6), 46.0)
	else:
		var e4 := Vector3(10.9, 1.75, 46.0)
		_look(p, e4, Vector3(4.5, 0.6, 30.0), 55.0)
	if rel < 0:
		return false
	p.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%03d.png" % [_out, _tag, v, rel])
	if rel + 1 < int(F148[v]):
		return false
	print("W148FILM ", v)
	_release()
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(a)
	_i += 1
	if _i >= VIEWS.size():
		Game.world.get_tree().quit()
		return true
	_begin()
	return false


func _look(p: Player, eye: Vector3, to: Vector3, fov: float) -> void:
	var wide := rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * 844.0 / 390.0))      # the rig keeps the width
	p.camera_rig.cine_set(Transform3D(Basis.looking_at(to - eye, Vector3.UP), eye), wide)
