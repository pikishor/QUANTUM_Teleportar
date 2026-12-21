extends RefCounted
## WAVE 146 THE HIT THAT WRECKS THE CAR (found by the 60-minute first hour, run 3: a drone blew up beside the car the hero drove; Player.damage passed 60 % to the hull,
## the hull died and threw him out, and the next line read the position of a vehicle that was null: SCRIPT ERROR, the rest of damage() never ran, so the HUD showed no hit).
##   H1 set-up holds: the hero sits in a car with 1 hp left, no god mode
##   H2 [old fails] one hit of 60: the car is wrecked or the hero is out, AND damage() ran to its end (last_hurt_time and last_hurt_from are of this hit)
##   H3 a hit on a healthy car still goes to the hull at 60 % and the hero stays seated
## W146H_OLD=1 = the old order (H2 fails).   Run: tools/test.sh tests/test_w146_hull_hit.gd

const TIMEOUT_SECONDS := 120
const Lib := preload("res://tests/w120_reach_lib.gd")


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var L := Lib.new()
	await L.start(h)
	Game.set_quality(0)
	TestMode.god = false
	var p := L.p
	var vm := Game.vehicles as VehicleManager
	await L.secs(1.0)
	var at := PlayerUtil.nearest_street(p.global_position)
	# ---- H3 first (a healthy car)
	var car := vm.spawn_parked(&"sedan", at + Vector3(0.0, 0.3, 0.0), 0.0)
	if car == null:                                           # the pool is full on LOW: the starter car is as good
		car = vm.starter
	await L.f(10)
	TestLib.check(car != null and is_instance_valid(car), "H0 set-up: a car to sit in")
	if car == null:
		return
	vm.enter(car)                                             # set-up: the seat (ENTER by finger is tests/test_w146_enter_room.gd)
	await L.f(20)
	p.invuln = 0.0
	var hp0 := car.hp
	var from := car.global_position + Vector3(6.0, 0.0, 0.0)
	p.damage(20.0, from)
	TestLib.check(p.vehicle == car and absf((hp0 - car.hp) - 20.0 * Player.VEHICLE_DAMAGE_SHARE) < 0.6 and p.last_hurt_from.is_equal_approx(from),
		"H3 a hit of 20 on a healthy car: the hull lost %.1f hp (60 %% of it), the hero stays seated %s" % [hp0 - car.hp, p.vehicle == car])
	# ---- H1 / H2 the hit that wrecks it
	await L.secs(Player.VEHICLE_HURT_GAP + 1.0)               # the hull's hit sound is throttled: the next hit is heard again (that line is the one that read the null vehicle)
	car.hp = 1.0
	p.invuln = 0.0
	p.last_hurt_time = -100.0
	p.last_hurt_from = Vector3.ZERO
	TestLib.check(p.vehicle == car and car.hp <= 1.0 and not TestMode.god, "H1 the hero sits in a car with %.0f hp left, no god mode" % car.hp)
	var from2 := car.global_position + Vector3(-5.0, 0.0, 2.0)
	p.damage(60.0, from2)
	var gone := not is_instance_valid(car) or car.dead or car.wreck or p.vehicle != car
	TestLib.check(gone and p.last_hurt_time > -50.0 and p.last_hurt_from.is_equal_approx(from2),
		"H2 [old fails] a hit of 60 on a car with 1 hp: the car is gone or the hero is out %s, and damage() ran to its end (hurt time set %s, hurt from this hit %s)" % [gone, p.last_hurt_time > -50.0,
			p.last_hurt_from.is_equal_approx(from2)])
	await L.secs(1.0)
	TestLib.check(Game.state == &"play" or Game.state == &"dead", "H2 the game goes on after it (state %s)" % Game.state)
