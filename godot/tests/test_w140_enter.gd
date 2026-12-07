extends RefCounted
## w140-controls (docs/sprint/score_w139.md, Vehicles: "MED, heat 2.5: the hero walked toward the skiff, a stopped VAEL PATROL roadblock car stood in his path, and ENTER put
## him in Car_interceptor while the skiff stood 3.2 m away"; "at 4 to 5 stars ENTER did not seat the hero in 2 of 12 rides: the scooter offered no ENTER at all, and on the
## sport ENTER was shown, pressed and did nothing"). The real main scene as a phone (Game.force_touch, 844x390), LOW, REAL FINGERS (tests/w116_fingers.gd) for every ENTER;
## the set-up (the parked car, the police car held beside the hero, its speed) is by hand, as in tests/test_w139_vehicles.gd.
##  #1 _roadblock_in_path  heat 2.5, a skiff nose-on 3.2 m ahead (hull edge), a STOPPED police interceptor with its driver inside ENTER's reach: the slot says ENTER for the skiff and
##                         a finger on it seats him in the skiff [old fails: in the interceptor]
##  #2 _shoved_at_arrival  heat 4.5, the sport he walked to stands 3.6 m ahead (a ram shoved it out of the 1.9 m reach as he arrived): ENTER is offered and seats him
##                         [old fails: no ENTER at all]. Guard: with no heat and no police the same car at 3.6 m is NOT offered (the reach in peace is unchanged)
##  #3 _offered_then_rolls heat 5, a quad 15 m ahead, a stopped patrol beside him: the slot says ENTER (the patrol; the quad is far). The patrol pulls away at 3 m/s and the
##                         finger lands 8 ticks later: he is seated in the patrol, the car the word was drawn for [old fails: the press did nothing]
##  #4 _police_only        guard: a stopped police car beside him and no other car in range: ENTER takes it (old passes)
##  #5 _skiff_behind       guard: the skiff stands 3 m BEHIND him (he does not aim for it), a stopped police car beside him: ENTER takes the police car (old passes)
## W140C_OLD=1: the wave 139 rules. Run: tools/test.sh tests/test_w140_enter.gd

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
	for part: Callable in [_roadblock_in_path, _shoved_at_arrival, _offered_then_rolls, _police_only, _skiff_behind]:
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

func _roadblock_in_path() -> void:
	heat = 2.5
	var skiff := _park_ahead(&"skiff", 3.2, true)        # nose-on: 3.2 m to its hull, its middle 5.8 m off (across his way its middle is within the 4.2 m of the old reach and wave 139 already took it)
	var pc := _police_beside(&"interceptor", 1.5)
	await _pin(pc, 20, 0.0, 1.5)
	var se := skiff.edge_distance(p.global_position)
	var pe := pc.edge_distance(p.global_position)
	TestLib.check(absf(se - 3.2) < 0.4 and pe <= VehicleSpecs.ENTER_REACH and absf(pc.speed) < 1.5, "[#1] heat 2.5: a skiff %.2f m ahead, a stopped police interceptor with its driver %.2f m beside him (%.2f m/s)" % [se, pe, pc.speed])
	var lab := await _label_after(pc, 1.5)
	var q := vm.reach_query(p.global_position)
	TestLib.check(lab == "ENTER" and q.get("car") == skiff, "[#1] the slot says ENTER for the skiff he faces (label '%s', the pick is %s) [old fails]" % [lab, _name(q.get("car"))])
	var sent := L.fg.press(6, &"interact")
	await _pin(pc, 6, 0.0, 1.5)
	L.fg.up(6)
	await _pin(pc, 20, 0.0, 1.5)
	TestLib.check(sent and p.vehicle == skiff, "[#1] a finger on ENTER seats him in the skiff, not in the police car (in %s) [old fails]" % _name(p.vehicle))


# --- #2 --------------------------------------------------------------------------------------------------------------------------

func _shoved_at_arrival() -> void:
	var sport := _park_ahead(&"sport", 3.6)
	await _pin(null, 40, 0.0, 0.0)
	var e := sport.edge_distance(p.global_position)
	TestLib.check(e > VehicleSpecs.ENTER_REACH and e < VehicleManager.AIM_REACH and L.fg.button_label(&"interact") == "", "[#2] guard: no heat, no police: a sport %.1f m ahead is out of ENTER's reach, no ENTER (label '%s')" % [e, L.fg.button_label(&"interact")])
	heat = 4.5
	await _pin(null, 4, 0.0, 0.0)
	var lab := await _label_after(null, 0.0)
	TestLib.check(lab == "ENTER", "[#2] heat 4.5: the car he walked to, shoved to %.1f m ahead, is offered (label '%s') [old fails]" % [e, lab])
	var sent := L.fg.press(6, &"interact")
	await _pin(null, 6, 0.0, 0.0)
	L.fg.up(6)
	await _pin(null, 20, 0.0, 0.0)
	TestLib.check(sent and p.vehicle == sport, "[#2] a finger on ENTER seats him in it (in %s) [old fails]" % _name(p.vehicle))


# --- #3 --------------------------------------------------------------------------------------------------------------------------

func _offered_then_rolls() -> void:
	heat = 5.0
	var quad := _park_ahead(&"quad", 15.0)
	var pc := _police_beside(&"vael_patrol", 1.2)
	await _pin(pc, 20, 0.0, 1.2)
	var lab := await _label_after(pc, 1.2)
	var q := vm.reach_query(p.global_position)
	TestLib.check(quad != null and lab == "ENTER" and q.get("car") == pc, "[#3] heat 5, a quad 15 m ahead, a stopped patrol beside him: the slot says ENTER for the patrol (label '%s', the pick is %s)" % [lab, _name(q.get("car"))])
	await _pin(pc, 40, 0.0, 1.2)                            # the word is on screen for two thirds of a second: the thumb is on its way
	await _pin(pc, 8, 3.0, 1.2)                             # it pulls away: 3 m/s for 8 ticks before the finger lands
	TestLib.check(absf(pc.speed) > 1.5 and L.fg.button_label(&"interact") == "ENTER", "[#3] the patrol rolls at %.1f m/s, the slot still says ENTER (label '%s')" % [pc.speed, L.fg.button_label(&"interact")])
	var sent := L.fg.press(6, &"interact")
	await _pin(pc, 6, 3.0, 1.2)
	L.fg.up(6)
	await _pin(pc, 20, 3.0, 1.2)
	TestLib.check(sent and p.vehicle == pc, "[#3] the finger on ENTER gets the car the word was drawn for (in %s) [old fails]" % _name(p.vehicle))


# --- #4 --------------------------------------------------------------------------------------------------------------------------

func _police_only() -> void:
	heat = 3.0
	var pc := _police_beside(&"interceptor", 1.5)
	await _pin(pc, 20, 0.0, 1.5)
	var lab := await _label_after(pc, 1.5)
	var sent := L.fg.press(6, &"interact")
	await _pin(pc, 6, 0.0, 1.5)
	L.fg.up(6)
	await _pin(pc, 20, 0.0, 1.5)
	TestLib.check(sent and p.vehicle == pc, "[#4] guard: the only car in range is a stopped police car: a finger on ENTER (label '%s') takes it (in %s)" % [lab, _name(p.vehicle)])


# --- #5 --------------------------------------------------------------------------------------------------------------------------

func _skiff_behind() -> void:
	heat = 2.5
	var skiff := vm._acquire(&"skiff")
	skiff.activate(p.global_position - _fwd() * (3.0 + float(skiff.spec["wid"]) * 0.5), p.camera_rig.yaw + PI * 0.5)
	vm.list.append(skiff)
	skiff.publish_hull(true)
	var pc := _police_beside(&"interceptor", 1.5)
	await _pin(pc, 20, 0.0, 1.5)
	var lab := await _label_after(pc, 1.5)
	var sent := L.fg.press(6, &"interact")
	await _pin(pc, 6, 0.0, 1.5)
	L.fg.up(6)
	await _pin(pc, 20, 0.0, 1.5)
	TestLib.check(sent and p.vehicle == pc, "[#5] guard: the skiff stands %.1f m behind him, he does not aim for it: a finger on ENTER (label '%s') takes the stopped police car (in %s)" % [skiff.edge_distance(p.global_position), lab, _name(p.vehicle)])
