extends RefCounted
## w134-critic (independent review of wave 134): a blade never cuts through a floor, a ceiling or a wall, and the EMBERFANG never lunges at a man on another floor.
## Wave 134 opened the city's buildings floor by floor, with armed men on any floor. In the review a KATANA swung on floor 2 killed a man on floor 1 under the hero AND one on
## floor 3 over him (melee measured flat distance only), the EMBERFANG blade killed the man over him, and its tap lunged at a man on the floor below.
## The real main scene at the phone's aspect (1200x540), Game.force_touch, reward cards on (CrateReveal._quiet = 0), REAL fingers only (tests/w116_fingers.gd via
## tests/w120_reach_lib.gd): the stick walks the hero into an apartment block and up its stairs to floor 2; FIRE is tapped by a finger. Set-up: the blade in hand (switch_to with
## the armoury open, as HERO MODE gives it), the men frozen where the case puts them.
##   katana: a man 1.4 m ahead on the floor BELOW and one on the floor ABOVE are unhurt; the same man on the hero's own floor is cut down (the blade still works)
##   EMBERFANG: a man 5 m ahead on the floor below: no lunge (the hero stays); one 1.5 m ahead on the floor above: unhurt; one 5 m ahead on his floor: lunge and kill
## W134C_OLD=1 = the code before the review (it fails).   Run: tools/test.sh tests/test_critic_w134_b.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const B := preload("res://tests/test_buildings_w134.gd")

var L: Lib
var b


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	b = B.new()
	b.L = L
	var tf := TowerFloors.instance
	tf.set_w134(true)
	var tw := {}
	var bd := INF
	for t: Dictionary in tf.towers:                  # the nearest apartment block without armed men (the frozen men are the only ones)
		var dd := TowerFloors.door_pos(t).length()
		if not t.has("h") and t["kind"] == &"apartment" and TowerFloors.foe_floor_of(t) < 0 and dd < bd and b._levels(t).size() >= 5:
			bd = dd
			tw = t
	TestLib.check(not tw.is_empty(), "an apartment block to walk into")
	if tw.is_empty():
		await L.finish()
		return
	var lv: PackedFloat32Array = b._levels(tw)
	var d: Dictionary = b._city_door(tw)
	var gpos: Vector3 = d["pos"]
	var pts: Array = b._path(tw, 2)
	await L.tp(gpos, Lib.yaw_to(gpos, pts[0]))
	var ok: bool = await b._follow(pts, "floor 2")
	ok = ok and (await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.4, lv[2]), 5.0))["reached"]
	ok = ok and (await b._step(TowerFloors.at(tw, TowerFloors.LAND * 0.5 + 3.0, TowerFloors.SHAFT_W + 2.5, lv[2]), 5.0))["reached"]
	var gp := L.p.global_position
	TestLib.check(ok and absf(gp.y - lv[2]) < 0.5, "by the stick through the door, up to floor 2 and out onto the floor (hero %s)" % gp)
	# w150-rooms: the floor has rooms with walls now (it was one open hall), so he looks along the hall, where 5 m ahead is still on the same side of a wall
	var hall := Lib.yaw_to(TowerFloors.at(tw, 0.0, 0.0), TowerFloors.at(tw, 6.0, 0.0))
	for i in 12:
		L.fg.look(-wrapf(hall - L.p.camera_rig.yaw, -PI, PI) * 160.0, 0.0, 4)
		await L.f(3)
	WeaponDefs.hero_mode = true
	var below := lv[1] - lv[2]
	var above := lv[3] - lv[2]
	var r1 := await _case(&"katana", below, 1.4)
	var r2 := await _case(&"katana", above, 1.4)
	var r3 := await _case(&"katana", 0.0, 1.4)
	TestLib.check(not r1["hurt"] and not r2["hurt"], "a KATANA swung on floor 2 does not cut the man on the floor below (%.0f -> %.0f) nor the one above (%.0f -> %.0f) [old fails]" % [r1["hp0"], r1["hp"], r2["hp0"], r2["hp"]])
	TestLib.check(r3["dead"], "and it cuts down the man on his own floor (%.0f -> %.0f)" % [r3["hp0"], r3["hp"]])
	var f1 := await _case(&"w_fang", below, 5.0)
	var f2 := await _case(&"w_fang", above, 1.5)
	var f3 := await _case(&"w_fang", 0.0, 5.0)
	TestLib.check(f1["lunges"] == 0 and not f1["hurt"], "the EMBERFANG does not lunge at the man on the floor below (lunges %d, hero moved %.1f m) [old fails]" % [f1["lunges"], f1["moved"]])
	TestLib.check(not f2["hurt"], "nor cut the man over the ceiling (%.0f -> %.0f) [old fails]" % [f2["hp0"], f2["hp"]])
	TestLib.check(f3["lunges"] >= 1 and f3["dead"], "its tap still lunges at the man 5 m ahead on his own floor and drops him (lunges %d, %.0f -> %.0f)" % [f3["lunges"], f3["hp0"], f3["hp"]])
	WeaponDefs.hero_mode = false
	await L.finish()


## A frozen trooper `ahead` m in front of the hero and `dy` m up or down; three FIRE taps by the finger with `weapon` in hand.
func _case(weapon: StringName, dy: float, ahead: float) -> Dictionary:
	var em := Game.enemies as EnemyManager
	em.clear()
	var p0 := L.p.global_position
	if L.p.weapon.current != weapon:
		L.p.weapon.switch_to(weapon, true)
	await L.secs(0.8)
	var yaw := L.p.camera_rig.yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var foe := em.spawn(&"operative", p0 + fwd * ahead + Vector3(0.0, dy, 0.0), false)
	if foe == null:
		return {"hurt": true, "dead": false, "hp0": 0.0, "hp": 0.0, "lunges": 99, "moved": 0.0}
	foe.set_physics_process(false)
	await L.f(3)
	var hp0 := foe.hp
	var l0 := EnergyW134.lunges
	var moved := 0.0
	for k in 3:
		L.fg.press(6, &"fire")
		await L.f(3)
		L.fg.up(6)
		await L.secs(0.7)
		moved = maxf(moved, Lib.flat(L.p.global_position, p0))
	var dead := not is_instance_valid(foe) or PlayerWeapon._is_dead(foe)
	var hp := foe.hp if is_instance_valid(foe) else 0.0
	var out := {"hurt": dead or hp < hp0, "dead": dead, "hp0": hp0, "hp": hp, "lunges": EnergyW134.lunges - l0, "moved": moved}
	print("  case %s dy %.1f ahead %.1f: %s" % [weapon, dy, ahead, out])
	L.p.global_position = p0
	L.p.velocity = Vector3.ZERO
	em.clear()
	await L.f(4)
	return out
