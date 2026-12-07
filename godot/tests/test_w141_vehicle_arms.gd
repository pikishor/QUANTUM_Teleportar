extends RefCounted
## w141-vehicle-arms: #1 ENTER takes the sedan 2.6 m ahead, not a neighbour at his side 1.2 m away (W141E_OLD=1 fails); #2 a police ram never takes the driven sport below 45 % hull (W141R_OLD=1 fails).

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var spot := Vector3(12.0, 0.5, 40.0)
var heat := 0.0


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	vm = Game.vehicles as VehicleManager
	p = L.p
	for part: Callable in [_cluster, _ram_floor]:
		await _leave()
		await part.call()
	await _leave()
	await L.finish()


func _leave() -> void:
	L.fg.up_all()
	heat = 0.0
	Game.heat = 0.0
	if Wanted.current != null:
		Wanted.current.reset()
	if p.vehicle != null:
		vm.exit_vehicle()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	vm.ride = null
	vm._count_fixed()
	(Game.enemies as EnemyManager).clear()
	await L.f(4)
	await L.tp(spot, 0.0)
	for v in vm.list.duplicate():                           # the starter may stand here: this street is the test's own
		if L.flat(v.global_position, p.global_position) < VehicleManager.APPROACH_LOSE:
			vm._release(v)


func _fwd() -> Vector3:
	return Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))


func _side() -> Vector3:
	return _fwd().cross(Vector3.UP)


## Set-up: a driverless `kind` across the hero's way, its hull edge `edge` m in front of him (the cap is the test's to overrun, as the critic's probe does).
## `nose`: it stands nose-on to him (its length along his way) instead of across it.
func _park_ahead(kind: StringName, edge: float, nose := false) -> Vehicle:
	var car := vm._acquire(kind)
	var half := float(car.spec["len" if nose else "wid"]) * 0.5
	car.activate(p.global_position + _fwd() * (edge + half), p.camera_rig.yaw + (0.0 if nose else PI * 0.5))
	vm.list.append(car)
	car.publish_hull(true)
	return car


## Set-up: a police car with its driver holding a roadblock, its near flank `gap` m from the hero's side, heading as he does.
func _police_beside(kind: StringName, gap: float) -> Vehicle:
	var pc := vm._acquire(kind)
	pc.activate(p.global_position + _side() * (gap + float(pc.spec["wid"]) * 0.5) + _fwd() * 0.4, p.camera_rig.yaw)
	pc.chasing = true
	pc.tactic = &"block"                                    # the roadblock tactic: within VehicleSpecs.BLOCK_STOP of a hero on foot the car stands (Vehicle._chase_step)
	vm.list.append(pc)
	return pc


## Set-up: holds the police car at the hero's side for `frames` physics frames at `speed` m/s (0 = it stands, as at a roadblock) and the heat where the part wants it.
func _pin(pc: Vehicle, frames: int, speed: float, gap: float) -> void:
	for i in frames:
		Game.heat = heat
		if pc != null and pc.active and not pc.driver_is_player:
			pc.chasing = true
			pc.tactic = &"block" if speed == 0.0 else &"ram"       # block: it stands; ram: it drives at him
			pc.global_position = Vector3(p.global_position.x, pc.global_position.y, p.global_position.z) + _side() * (gap + float(pc.spec["wid"]) * 0.5) + _fwd() * 0.4
			pc.rotation.y = p.camera_rig.yaw
			pc.velocity = Vector3.ZERO
			pc.speed = speed
		await L.host.get_tree().physics_frame


func _label_after(pc: Vehicle, gap: float, frames := 60) -> String:
	for i in frames:                                        # the slot settles on ENTER 0.25 s after a car came into reach
		if L.fg.button_label(&"interact") != "":
			break
		await _pin(pc, 1, 0.0, gap)
	return L.fg.button_label(&"interact")


func _name(v: Variant) -> String:
	return String((v as Node).name) if v is Node else "no car"


# --- #1 --------------------------------------------------------------------------------------------------------------------------

func _cluster() -> void:
	var sedan := _park_ahead(&"sedan", 2.6, true)
	var van := vm._acquire(&"van")
	van.activate(p.global_position + _side() * (1.2 + float(van.spec["wid"]) * 0.5) - _fwd() * 0.3, p.camera_rig.yaw)
	vm.list.append(van)
	van.publish_hull(true)
	heat = 2.5
	for i in 30:
		Game.heat = heat
		await L.host.get_tree().physics_frame
	var q := vm.reach_query(p.global_position)
	TestLib.check(q.get("car") == sedan, "[#1] ENTER picks the sedan ahead (%s), not the neighbour (van edge %.2f)" % [_name(q.get("car")), van.edge_distance(p.global_position)])


func _ram_floor() -> void:
	var sport := vm._acquire(&"sport")
	sport.activate(p.global_position, p.camera_rig.yaw)
	vm.list.append(sport)
	vm.enter(sport)
	await L.f(4)
	var cop := vm._acquire(&"interceptor")
	cop.activate(p.global_position + _side() * 6.0, p.camera_rig.yaw)
	vm.list.append(cop)
	TestMode.god = false
	for i in 60:
		p.invuln = 0.0
		cop._ram(p)
	TestLib.check(sport.hp >= sport.max_hp * 0.44 and sport.dmg_state != 2, "[#2] 60 police rams leave the sport at %.0f%% hull, not burning (state %d)" % [100.0 * sport.hp / sport.max_hp, sport.dmg_state])
