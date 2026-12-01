extends RefCounted
## WAVE 135 (w135-polish, critic w134): "g_twinbore needs 5 blasts at 10 m, it feels weak". The real main scene as a phone (touch forced, 844x390, reward cards on), REAL fingers only:
## a finger held on FIRE (InputEventScreenTouch through Input.parse_input_event in window coordinates) at a frozen trooper (operative) standing 10 m ahead on an open street.
##   TWIN BORE: both barrels (one magazine, 2 blasts) drop the trooper at 10 m, and ONE blast drops him at 5 m (a close-range shotgun)
##   the whole shotgun family (every hitscan weapon of class SHOTGUN): drops the trooper at 10 m within 2.2 s of a held finger (a man thrown back by a knock-back gun comes back to 10 m); the median under 1.2 s
## The aim is set up (camera_rig.aim_at, as the critic did); every shot is the finger. Run: tools/test.sh tests/test_shotgun_ttk_w135.gd   (W135S_OLD=1 = the old twin bore numbers: the checks fail)

const TIMEOUT_SECONDS := 260
const Audit := preload("res://tests/touch_audit_lib.gd")

var a: Audit
var p: Player
var em: EnemyManager
var start := Vector3.ZERO
var heading := Vector3.ZERO


func run(h: Node) -> void:
	Sfx.muted = true
	a = Audit.new()
	TestLib.check(await a.boot(h, "w135s"), "the main scene boots as a phone")
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	if p == null or em == null:
		await a.shutdown()
		return
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	var hunt0 := Hunters.on
	Hunters.on = false
	var heat0 := TestMode.no_heat
	TestMode.no_heat = true
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	start = p.global_position
	WeaponDefs.hero_mode = true
	var ids: Array[StringName] = []
	for id: StringName in WeaponDefs.IDS:
		var d := WeaponDefs.def(id)
		if WeaponDefs.class_of(id) == &"shotgun" and String(d.get("kind", "")) == "hit" and not d.has("bid") and not d.has("cone"):
			ids.append(id)
	# the twin bore up close: one blast at 5 m
	var r5 := await _drop(&"g_twinbore", 5.0, 1)
	TestLib.check(r5["dead"], "TWIN BORE: ONE blast drops a trooper at 5 m (%s)" % _fmt(r5))
	var r10 := await _drop(&"g_twinbore", 10.0, 2)
	TestLib.check(r10["dead"] and int(r10["shots"]) <= 2, "TWIN BORE: both barrels (2 blasts, one magazine) drop a trooper at 10 m (%s)" % _fmt(r10))
	var times: Array = []
	var slow: Array[String] = []
	for id in ids:
		var r := await _drop(id, 10.0, 12)
		print("  SHOTGUN %-12s dmg %5.1f x%2d spread %.3f: %s" % [id, float(WeaponDefs.def(id)["damage"]), int(WeaponDefs.def(id)["pellets"]), float(WeaponDefs.def(id)["spread_hip"]), _fmt(r)])
		times.append(float(r["t"]) if r["dead"] else 99.0)
		if not r["dead"] or float(r["t"]) > 2.2:
			slow.append("%s %s" % [id, _fmt(r)])
	times.sort()
	var med := float(times[times.size() / 2]) if not times.is_empty() else 99.0
	TestLib.check(ids.size() >= 8 and slow.is_empty(), "every shotgun (%d) drops a trooper at 10 m within 2.2 s of a held finger (%s)" % [ids.size(), str(slow)])
	TestLib.check(med <= 1.2, "the shotgun family's median time to drop a trooper at 10 m is <= 1.2 s: %.2f s" % med)
	Hunters.on = hunt0
	TestMode.no_heat = heat0
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	await a.shutdown()


func _fmt(r: Dictionary) -> String:
	return "%s after %d blasts in %.2f s, hp %.0f -> %.0f" % ["DROPPED" if r["dead"] else "ALIVE", r["shots"], r["t"], r["hp0"], r["hp1"]]


## A frozen trooper `dist` m ahead, the gun in hand with a full magazine, FIRE held by the finger until he drops, `max_shots` blasts are out or 6 s pass.
func _drop(id: StringName, dist: float, max_shots: int) -> Dictionary:
	seed(1350 + int(dist))
	await _reset_hero()
	p.weapon.switch_to(id, true)                    # set-up: the gun in hand (the demo armoury by finger is checked by test_energy_weapons_w134)
	p.weapon.ammo = int(WeaponDefs.def(id).get("mag", 30))
	await a.pframes(30)
	var d := em.spawn(&"operative", p.global_position + heading * dist, false)
	if d == null:
		return {"dead": false, "shots": 0, "t": 0.0, "hp0": 0.0, "hp1": 0.0}
	d.set_physics_process(false)
	await a.pframes(3)
	var spot := d.global_position
	p.camera_rig.aim_at(d.center())
	await a.pframes(3)
	var hp0: float = d.hp
	var s0 := p.weapon.shots_fired
	var t0 := Time.get_ticks_msec()
	var t_first := -1
	a.finger_down(_fire_button())
	var frames := 0
	while frames < 900:
		await a.pframes(1)
		frames += 1
		if t_first < 0 and p.weapon.shots_fired > s0:
			t_first = Time.get_ticks_msec()
		if not is_instance_valid(d) or PlayerWeapon._is_dead(d) or p.weapon.shots_fired - s0 >= max_shots:
			break
		if d.global_position.distance_to(spot) > 0.3:          # a knock-back gun threw him: he comes back to the same 10 m (a frozen man would else fly out of range, blast by blast)
			d.global_position = spot
		p.camera_rig.aim_at(d.center())
	# the last blast lands on the frame it is fired; give a frame for the death to register
	await a.pframes(2)
	a.finger_up()
	await a.frames(2)
	var dead := not is_instance_valid(d) or PlayerWeapon._is_dead(d)
	var hp1: float = d.hp if is_instance_valid(d) else 0.0
	# the time counts physics ticks from the first blast (the machine's speed does not count)
	var shots := p.weapon.shots_fired - s0
	var t := _sim_time(id, shots)
	em.clear()
	return {"dead": dead, "shots": shots, "t": t, "hp0": hp0, "hp1": hp1}


## The time a held trigger needs for `shots` blasts: the first leaves at once, the rest wait the interval (bursts the gap); a reload when the magazine runs dry.
func _sim_time(id: StringName, shots: int) -> float:
	var d := WeaponDefs.def(id)
	var burst := int(d.get("burst", 1))
	var mag := int(d["mag"])
	var t := 0.0
	for i in range(1, shots):
		if i % mag == 0:
			t += float(d["reload"])
		elif burst > 1 and i % burst != 0:
			t += float(d.get("burst_gap", 0.1))
		else:
			t += float(d["interval"])
	return t


func _fire_button() -> Vector2:
	var c := a.hud_button("fire")
	return a.centre_of(c) if not c.is_empty() else Vector2(-1.0, -1.0)


func _reset_hero() -> void:
	em.clear()
	Game.heat = 0.0
	p.global_position = start
	p.velocity = Vector3.ZERO
	p.weapon.fire_t = 0.0
	await a.pframes(4)
	var space := p.get_world_3d().direct_space_state
	heading = Vector3.ZERO
	for k in 24:
		var yaw := TAU * float(k) / 24.0
		var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var clear := true
		for hgt in [0.5, 1.1, 2.2]:
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0.0, hgt, 0.0) - f * 4.0, p.global_position + Vector3(0.0, hgt, 0.0) + f * 20.0, PlayerWeapon.MASK_SHOT)
			q.exclude = [p.get_rid()]
			if not space.intersect_ray(q).is_empty():
				clear = false
				break
		if clear:
			heading = f
			break
	if heading == Vector3.ZERO:
		heading = Vector3.FORWARD
	p.camera_rig.aim_at(p.global_position + Vector3(0.0, 1.1, 0.0) + heading * 30.0)
	await a.pframes(6)
