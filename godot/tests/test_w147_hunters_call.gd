extends RefCounted
## WAVE 147, the real cause of the test_hunters_w130_c flake ("8 hunting before, 8 after", "hp lost 1346": CI of waves 137 and 146, never on a quiet machine).
## The test sets Game.heat = 0 in the middle of a fight and expects the hunters to calm. The street is still running from that fight: a citizen within
## NpcLife.CALL_RADIUS of the hero calls the patrol (NpcLife._try_call: CALL_CHANCE a scan, heat + CALL_HEAT). With the heat above 0 the hunters hunt on, as they
## should: the game is right, the set-up was not held. Which scan rolls the call depends on the frames, so a loaded runner saw it and a quiet machine did not.
## Real scene, the set-up of the hunters tests (tests/hunters_w130_lib.gd); the call is the GAME'S OWN function, asked until it says yes:
##   C1 the mechanism: with the bare Game.heat = 0 one citizen's call puts the heat above 0 again and the hunt is on (printed: hunters hunting before and after)
##   C2 [old set-up fails] with the lib's heat_gone() the same call happens (the call counter rises) and the heat stays 0
##   C3 [old set-up fails] and every hunter stops hunting within 15 s, as test_hunters_w130_c asks
## W147H_OLD=1 makes heat_gone() the bare Game.heat = 0 of before: C2 and C3 fail.
## Run: tools/test.sh tests/test_w147_hunters_call.gd
const Lib := preload("res://tests/hunters_w130_lib.gd")
const TIMEOUT_SECONDS := 140

var L: Lib


func _hunting() -> int:
	var n := 0
	for e in L.em.list:
		if e.active and not e.dead and e.reinforce and e.aware:
			n += 1
	return n


func _npc(root: Node) -> Object:
	for n in root.find_children("*", "Node3D", true, false):
		var sc := n.get_script() as Script
		if sc != null and sc.resource_path.ends_with("ambient/ambient_city.gd"):
			return n.get(&"npc")
	return null


## One citizen calls the patrol: the game's own roll, asked until it says yes (the cooldown cleared before each ask).
func _call(npc: Object) -> bool:
	for i in 400:
		npc.set(&"_call_cd", 0.0)
		if bool(npc.call(&"_try_call", L.p.global_position)):
			return true
	return false


func run(h: Node) -> void:
	L = Lib.new()
	await L.setup(h)
	var city := Game.world as City
	var at: Vector3 = city.road_point_near(Vector3(60.0, 0.0, 60.0), 0.0, 30.0)
	await L.place(Vector3(at.x, 0.0, at.z), 0.7)
	var npc := _npc(h.get_tree().root)
	TestLib.check(npc != null, "set-up: the street's citizens (NpcLife) are there")
	if npc == null:
		await L.teardown()
		return
	L.heat_on(3.4)
	var came := await L.until(func() -> bool: return _hunting() >= 2, 40.0)
	TestLib.check(came, "set-up: the wanted level sent hunters (%d hunting)" % _hunting())
	# C1: the bare set-up
	var n0 := _hunting()
	Game.heat = 0.0
	var called := _call(npc)
	var heat1 := Game.heat
	await L.wait(1.0)
	TestLib.check(called and heat1 > 0.0, "C1 the mechanism: after a bare Game.heat = 0 one citizen's call (the game's own NpcLife._try_call) puts the heat at %.2f again: %d hunting before, %d one second later" % [heat1,
		n0, _hunting()])
	# C2, C3: the held set-up
	L.heat_on(3.4)
	await L.until(func() -> bool: return _hunting() >= 2, 30.0)
	var n1 := _hunting()
	var calls0 := int(npc.get(&"calls"))
	L.heat_gone()
	var called2 := _call(npc)
	TestLib.check(called2 and int(npc.get(&"calls")) > calls0 and Game.heat <= 0.0, "C2 [old set-up fails] with heat_gone() the citizen still calls (%d call) and the heat stays 0 (%.2f)" % [int(npc.get(&"calls")) - calls0,
		Game.heat])
	var stopped := await L.until(func() -> bool: return _hunting() == 0, 15.0)
	TestLib.check(n1 > 0 and stopped, "C3 [old set-up fails] every hunter stops hunting within 15 s of it (%d hunting before, %d after)" % [n1, _hunting()])
	await L.teardown()
