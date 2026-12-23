extends RefCounted
## w130-hunters, plan line 130 "ENEMIES THAT FIND YOU", part C: ESCALATE AND CALM DOWN. Real scene, real fingers (tests/hunters_w130_lib.gd). At level 3 a helicopter comes looking for the
## hero (from out of view) and circles over him; at level 4 a tank comes; at night the foot hunters include alien and machine kinds; when the heat is gone the hunters stop hunting at once,
## stop shooting, walk off and are gone out of view, and the helicopter leaves. Every check marked [old fails] fails with W130H_OLD=1 (the old code: no helicopter, the same street troopers
## by night, and reinforcements that never gave up the hunt).
## Run: tools/test.sh tests/test_hunters_w130_c.gd
const Lib := preload("res://tests/hunters_w130_lib.gd")
const TIMEOUT_SECONDS := 140
const NIGHT_TYPES := [&"stalker", &"hound", &"pouncer", &"walker"]

var L: Lib


func run(h: Node) -> void:
	L = Lib.new()
	await L.setup(h)
	var city := Game.world as City
	var dn := h.get_tree().root.find_children("*", "DayNight", true, false)
	var day_night: DayNight = dn[0] as DayNight if not dn.is_empty() else null
	if day_night != null:
		day_night.hour = 12.0                              # by day first
		day_night.frozen = true
	await L.f(4)
	var at: Vector3 = city.road_point_near(Vector3(60.0, 0.0, 60.0), 0.0, 30.0)
	await L.place(Vector3(at.x, 0.0, at.z), 0.7)
	Game.heat = 3.4
	await L.wait(1.0)
	await L.walk(3.0)
	var t0 := L.t
	var heli_came := await L.until(func() -> bool: return _heli_near(150.0) != null, 30.0)
	TestLib.check(heli_came, "[old fails] at level 3 a helicopter comes looking for the hero (within 150 m after %.1f s)" % (L.t - t0))
	var over := heli_came and await L.until(func() -> bool:
		var hv := _heli_near(70.0)
		return hv != null and hv.global_position.y > L.p.global_position.y + 15.0, 20.0)
	TestLib.check(over, "[old fails] the helicopter circles low over the hero's area (within 70 m, 15 m up)")
	Game.heat = 4.6
	var tank := await L.until(func() -> bool: return TankCrews.current != null and TankCrews.current.count(&"wanted") > 0, 40.0)
	TestLib.check(tank, "at level 4 a tank is sent after the hero (kept from wave 127)")
	# --- calm down: the heat runs out
	await L.wait(4.0)
	var hunting0 := _hunting()
	L.heat_gone()                                           # w147: the heat is gone and stays gone (a citizen's call during the calm set it above 0 again: the CI flake, see the lib)
	var hp0 := L.p.hp
	var stopped := await L.until(func() -> bool: return _hunting() == 0, 15.0)
	TestLib.check(hunting0 > 0 and stopped, "[old fails] with the heat gone every reinforcement stops hunting within 15 s (%d hunting before, %d after)" % [hunting0, _hunting()])
	if not stopped:
		_why_hunting()
	await L.wait(10.0)
	TestLib.check(L.p.hp >= hp0, "[old fails] nobody shoots the hero once the heat is gone (hp lost %.0f)" % (hp0 - L.p.hp))
	if L.p.hp < hp0 and stopped:
		_why_hunting()
	var gone := await L.until(func() -> bool: return _reinforce_near(45.0) == 0 and _heli_near(150.0) == null, 40.0)
	var hv := _heli_near(150.0)
	TestLib.check(Game.heat <= 0.0, "set-up: the heat stayed at 0 through the calm (%.2f)" % Game.heat)
	TestLib.check(gone, "[old fails] the hunters walk off and the helicopter leaves (%d hunters within 45 m, helicopter %s)" % [_reinforce_near(45.0), (hv.kind + " " + str(hv.get_meta_list())) if hv != null else "gone"])
	# --- night: alien and machine hunters
	if day_night != null:
		day_night.hour = 23.5
		day_night.frozen = false
		await L.f(3)
		day_night.frozen = true
	DayNight.night_now = 1.0
	at = city.road_point_near(Vector3(-200.0, 0.0, -60.0), 0.0, 30.0)
	await L.place(Vector3(at.x, 0.0, at.z), 2.0)
	DayNight.night_now = 1.0
	L.heat_on(2.8)
	var kinds := {}
	await L.until(func() -> bool:
		for e in L.em.list:
			if e.active and not e.dead:
				kinds[e.type] = true
		return false, 25.0)
	var night := 0
	for k in kinds:
		if NIGHT_TYPES.has(k):
			night += 1
	TestLib.check(night > 0, "[old fails] at night alien and machine kinds hunt too (%s)" % [kinds.keys()])
	print("escalate/calm: spawns ", L.spawns, " in view ", L.in_view, " stuck ", L.stuck)
	TestLib.check(L.in_view.is_empty(), "[old fails] no hunter, car, tank or helicopter appeared in view (%d of %d: %s)" % [L.in_view.size(), L.spawns, L.in_view.slice(0, 4)])
	TestLib.check(L.stuck.is_empty(), "no hunter stood stuck (%s)" % [L.stuck.slice(0, 4)])
	if day_night != null:
		day_night.frozen = false
	await L.teardown()


## A helicopter that is not the hero's, in the air, within `r` m of him (flat distance).
func _heli_near(r: float) -> Vehicle:
	var hp := L.p.global_position
	for v in L.vm.list:
		if v.active and not v.dead and VehicleSpecs.cls_of(v.kind) == &"heli" and not v.driver_is_player \
				and v.global_position.y > Hunters_ground(v.global_position) + 8.0 and L.flat(v.global_position, hp) < r:
			return v
	return null


static func Hunters_ground(p: Vector3) -> float:
	return (Game.world as City).ground_height(p.x, p.z) if Game.world is City else 0.0


## (CI diagnosis, w137 integration) who is still hunting or near after the heat ran out: the run said "8 hunting before, 8 after" on CI and never here.
func _why_hunting() -> void:

	print("hunters after calm: heat %.2f playing %s state %s Hunters.on %s" % [Game.heat, Game.is_playing(), Game.state, Hunters.on])
	for e in L.em.list:
		if e.active and not e.dead and (e.aware or e.reinforce) and L.flat(e.global_position, L.p.global_position) < 90.0:
			print("  %s aware %s reinforce %s friendly %s tagged %s at %.0f m metas %s" % [e.type, e.aware, e.reinforce, e.friendly, e.has_meta(&"w130_hunter"), L.flat(e.global_position, L.p.global_position), str(e.get_meta_list())])
	var ce: Node = load("res://scripts/world/city_events.gd").get(&"current")
	if ce != null:
		print("  city events: ", (ce.get(&"events") as Array).map(func(ev: Dictionary) -> String: return "%s %.0f m" % [ev["kind"], L.flat(ev["pos"], L.p.global_position)]))



func _hunting() -> int:
	var n := 0
	for e in L.em.list:
		if e.active and not e.dead and e.reinforce and e.aware:
			n += 1
	return n


func _reinforce_near(r: float) -> int:
	var n := 0
	for e in L.em.list:
		if e.active and not e.dead and e.reinforce and L.flat(e.global_position, L.p.global_position) < r:
			n += 1
	return n
