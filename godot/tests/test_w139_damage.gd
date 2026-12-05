extends RefCounted
## w139-damage (docs/sprint/score_w138.md: "monster damage is fair" NOT FIXED in play, the pouncer a coin flip). The real main scene as a phone (Game.force_touch, 844x390), REAL FINGERS
## (tests/w116_fingers.gd) for every aim swipe and FIRE; the set-up (spawning the foes) is by hand. Hp is measured per physics frame on the GAME clock (the critic's probe counted
## loop passes, and under lavapipe one of its "2 s" was about 10 game seconds: see docs/sprint/progress/w139-damage.md).
##  #1 test_w139_one_cap        in one moment a creature's bite (AlienWorld.hurt_hero), two kamikaze-size blasts (BlastTable, the path drone.gd:701 takes) and a train hit (a direct
##                              Player.damage): together at most HURT_CAP of the normal health; 2 s later the full limit is back [old fails: 34 + 19.5 + 19.5 + 35 hp]
##  #2 test_w139_in_play        the critic's foe pass as traced in play: a SAND LEVIATHAN 16 m ahead, the hero holds FIRE and swipes onto it, the city events and the human foes LIVE,
##                              and as its first hit lands two kamikaze strikers come in (in play their blasts, 19.3 and 19.8 hp, landed on top of the leviathan's capped 40):
##                              the hero never loses more than HURT_CAP of his health in any 2 s of game time [old fails: the strikers' blasts on top]
##  #3 test_w139_pouncer        a POUNCER that leaps onto the hero does not stay on him: it hops back to its ring, and a finger on FIRE drops it [old fails: it stood inside the hero
##                              (0.0-0.05 m) for good and no shot reached it]
##  #4 test_w139_driven_hull   (checker) the hero DRIVES a sedan and a creature hits six times in one moment: these hits go to the hull (60 %), never to the hero's hp, so only
##                              AlienWorld's own log limits them: the hull takes at most HURT_CAP of the hero's health [fails with W139V_OLD=1, the first wave 139 code: 6 x 34]
## W139D_OLD=1 (the damage limit) / W139P_OLD=1 (the pouncer): the wave 138 code. Run: tools/test.sh tests/test_w139_damage.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var p: Player
var spot := Vector3(12.0, 0.5, 40.0)


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	p = L.p
	await _one_cap()
	await _in_play()
	await _pouncer()
	await _driven_hull()
	await L.finish()


func _clear() -> void:
	(Game.enemies as EnemyManager).clear()
	if AlienWorld.instance != null:
		AlienWorld.instance.clear_all()


func _fwd() -> Vector3:
	return Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))


func _cap() -> float:
	return Upgrades.max_hp() * Player.HURT_CAP


## The right thumb swipes the view onto `at` (as the critic's probe aims).
func _aim(at: Vector3) -> void:
	for k in 4:
		var cam := p.camera_rig.camera
		var d := at - cam.global_position
		var ey := wrapf(atan2(-d.x, -d.z) - p.camera_rig.yaw, -PI, PI)
		var ep := atan2(d.y, Vector2(d.x, d.z).length()) - p.camera_rig.pitch
		if absf(ey) < 0.03 and absf(ep) < 0.04:
			return
		L.fg.look(-ey * 160.0, -ep * 160.0, 3)
		await L.f(2)


func _hero_big() -> void:
	TestMode.god = false
	p.invuln = 0.0
	p.max_hp = 100000.0
	p.hp = 100000.0


func _hero_back() -> void:
	TestMode.god = true
	p.max_hp = Upgrades.max_hp()
	p.hp = p.max_hp


# --- #1 --------------------------------------------------------------------------------------------------------------------------

func _one_cap() -> void:
	_clear()
	await L.tp(spot, 0.0)
	await L.secs(2.2)                                   # nothing from the set-up left in the window
	_hero_big()
	var hp0 := p.hp
	var at := p.global_position
	AlienWorld.instance.hurt_hero(34.0, at + _fwd() * 3.0)                                                             # a leviathan's bite
	Game.explode(at, 4.5, {"enemy_dmg": 0.0, "car_dmg": 0.0, "player_dmg": 19.5, "color": Color(1.0, 0.4, 0.2)})          # a kamikaze striker's blast (drone.gd:701)
	Game.explode(at, 4.5, {"enemy_dmg": 0.0, "car_dmg": 0.0, "player_dmg": 19.5, "color": Color(1.0, 0.4, 0.2)})
	p.damage(35.0, at + _fwd() * 2.0)                                                                                # a train (train.gd)
	var lost := hp0 - p.hp
	TestLib.check(lost > 0.0, "[#1] the hits do hurt (%.1f hp)" % lost)
	TestLib.check(lost <= _cap() + 0.5, "[#1] a creature, two blasts and a train at once cost at most %.0f hp (%.1f) [old fails]" % [_cap(), lost])
	await L.secs(2.2)
	var hp1 := p.hp
	p.damage(10.0, at + _fwd() * 2.0)
	var k := p.taken_mult()
	TestLib.check(absf((hp1 - p.hp) - 10.0 * k) < 0.5, "[#1] 2 s later the whole limit is back: a 10 hp hit costs %.1f (%.1f)" % [10.0 * k, hp1 - p.hp])
	_hero_back()


# --- #2 --------------------------------------------------------------------------------------------------------------------------

func _in_play() -> void:
	var w := AlienWorld.instance
	_clear()
	await L.tp(spot, 0.0)
	w.force_active = true
	w.ambient_enabled = false
	WeaponDefs.hero_mode = true
	p.weapon.switch_to(&"carbine", true)
	var made: Array[AlienCreature] = w.spawn_group(&"sand_leviathan", spot + _fwd() * 16.0, 1, &"", 0.0, true)
	TestLib.check(made.size() == 1, "[#2] a SAND LEVIATHAN 16 m in front of the hero")
	if made.is_empty():
		return
	var foe: AlienCreature = made[0]
	var em := Game.enemies as EnemyManager
	_hero_big()
	await L.f(4)
	var drops: Array[Vector2] = []                      # (game clock, hp lost that frame), read every physics frame: regeneration does not hide a hit
	var st := {"last": p.hp, "first": -1.0}
	var watch := func() -> void:
		if p.hp < float(st["last"]) - 0.001:
			drops.append(Vector2(p.hurt_clock, float(st["last"]) - p.hp))
			if float(st["first"]) < 0.0:
				st["first"] = p.hurt_clock
		st["last"] = p.hp
	p.get_tree().physics_frame.connect(watch)
	var strikers: Array[Drone] = []
	var t0 := p.hurt_clock
	L.fg.press(6, &"fire")
	while p.hurt_clock - t0 < 9.0:
		if is_instance_valid(foe) and not foe.dead:
			await _aim(foe.center())
		await L.secs(0.1)
		if float(st["first"]) >= 0.0 and strikers.is_empty():
			var rt := Vector3(-_fwd().z, 0.0, _fwd().x)
			for side in [-1.0, 1.0]:
				var s := em.spawn(&"striker", p.global_position + rt * 7.0 * side + _fwd() * 3.0 + Vector3(0.0, 2.0, 0.0), true)
				if s != null:
					strikers.append(s)
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
	p.get_tree().physics_frame.disconnect(watch)
	var t := p.hurt_clock - t0
	var first_hit := float(st["first"]) - t0 if float(st["first"]) >= 0.0 else -1.0
	L.fg.up(6)
	var worst := 0.0
	for i in drops.size():
		var sum := 0.0
		for j in range(i, drops.size()):
			if drops[j].x - drops[i].x > Player.HURT_WINDOW:
				break
			sum += drops[j].y
		worst = maxf(worst, sum)
	var total := 0.0
	for d in drops:
		total += d.y
	var blasts := 0
	for s in strikers:
		if is_instance_valid(s) and s._self_blast:
			blasts += 1
	TestLib.check(first_hit >= 0.0 and total > 0.0, "[#2] the leviathan does hurt the hero (first hit at %.1f s, %.0f hp in %.0f s)" % [first_hit, total, t])
	TestLib.check(strikers.size() == 2 and blasts >= 1, "[#2] the kamikaze strikers came in on top of it (%d spawned, %d set off their blast)" % [strikers.size(), blasts])
	TestLib.check(worst <= _cap() + 0.5, "[#2] never more than %.0f hp in any 2 s of game time (worst %.1f; %.0f hp over %.0f s) [old fails]" % [_cap(), worst, total, t])
	_hero_back()
	WeaponDefs.hero_mode = false
	w.force_active = false
	_clear()


# --- #3 --------------------------------------------------------------------------------------------------------------------------

func _pouncer() -> void:
	_clear()
	await L.tp(spot, 0.0)
	p.weapon.switch_to(&"carbine", true)
	var em := Game.enemies as EnemyManager
	var pc := em.spawn(&"pouncer", spot + _fwd() * 8.0, true) as Specialist
	TestLib.check(pc != null, "[#3] a POUNCER 8 m in front of the hero")
	if pc == null:
		return
	_hero_big()
	var t := 0.0
	while t < 6.0 and pc.pounce_count() == 0:          # the hero lets it come: it crouches and leaps onto him
		await L.secs(0.1)
		t += 0.1
	TestLib.check(pc.pounce_count() >= 1, "[#3] it leapt onto the hero (%d leaps landed in %.1f s)" % [pc.pounce_count(), t])
	var near := INF
	var far := 0.0
	for i in 15:
		await L.secs(0.1)
		var d := Vector2(pc.global_position.x - p.global_position.x, pc.global_position.z - p.global_position.z).length()
		far = maxf(far, d)
		near = minf(near, d) if i >= 10 else near
	var d_end := Vector2(pc.global_position.x - p.global_position.x, pc.global_position.z - p.global_position.z).length()
	TestLib.check(d_end >= 3.0, "[#3] 1.5 s after the leap it stands clear of the hero, in front of his gun (%.2f m, farthest %.2f m) [old fails: 0.0-0.05 m]" % [d_end, far])
	L.fg.press(6, &"fire")
	t = 0.0
	while t < 6.0 and is_instance_valid(pc) and not pc.dead:
		await _aim(pc.center())
		await L.secs(0.15)
		t += 0.2
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30))
	L.fg.up(6)
	TestLib.check(not is_instance_valid(pc) or pc.dead, "[#3] a finger on FIRE drops it (%.1f s) [old fails]" % t)
	_hero_back()
	_clear()


# --- #4 --------------------------------------------------------------------------------------------------------------------------

func _driven_hull() -> void:
	_clear()
	await L.tp(spot, 0.0)
	var vm := Game.vehicles as VehicleManager
	for v in vm.list.duplicate():                       # room under the vehicle cap for one more (as tests/test_w138_vehicles_a.gd)
		if v != vm.starter:
			vm._release(v)
	var car := vm.spawn_parked(&"sedan", spot + _fwd() * 5.0, p.camera_rig.yaw)
	TestLib.check(car != null, "[#4] a sedan beside the hero")
	if car == null:
		return
	vm.enter(car)                                       # set-up: seated
	await L.secs(2.2)                                   # nothing of the fights before left in the window
	TestLib.check(p.vehicle == car, "[#4] the hero drives it")
	TestMode.god = false
	p.invuln = 0.0
	car.max_hp = 100000.0
	car.hp = 100000.0
	var hp0 := car.hp
	var hero0 := p.hp
	var at := p.global_position
	for i in 6:
		AlienWorld.instance.hurt_hero(34.0, at + _fwd() * 3.0)                  # a leviathan's bites, all in one moment
	var lost := hp0 - car.hp
	var most := _cap() * Player.VEHICLE_DAMAGE_SHARE * VehicleSpecs.EXTERNAL_DAMAGE
	TestLib.check(lost > 0.0 and absf(p.hp - hero0) < 0.01, "[#4] the hull takes the creature's hits, not the driver (hull %.1f, hero %.1f)" % [lost, hero0 - p.hp])
	TestLib.check(lost <= most + 0.5, "[#4] six bites at once cost the hull at most %.1f hp, the hero's limit at the hull's share (%.1f) [fails with W139V_OLD=1]" % [most, lost])
	TestMode.god = true
	vm.exit_vehicle()
	await L.f(4)
	_clear()
