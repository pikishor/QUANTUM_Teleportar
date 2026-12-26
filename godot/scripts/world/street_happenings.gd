class_name StreetHappenings
extends Node
## w149-freedom: the streets start things by themselves round the hero (FREE ROAM and the DEMO): a robbery, a gang fight, a car chase, a crash. Each can be joined (stop it: paid),
## ignored (it ends by itself) or caused (the hero's own crimes bring witnesses who film and call the Authority). Built only from pooled things that are drawn anyway: the enemy
## pool, the traffic cars and the crowd. Rifts, ambushes, races, rescues and drops keep coming from CityEvents beside it.
## W149H_OLD=1: none of it.

const KINDS: Array[StringName] = [&"robbery", &"gang", &"chase", &"crash"]
const TITLES := {&"robbery": "ROBBERY ON YOUR BLOCK", &"gang": "GANG FIGHT", &"chase": "CAR CHASE", &"crash": "CRASH"}
const HOW := {&"robbery": "STOP THEM OR WALK ON", &"gang": "BREAK IT UP OR STAY CLEAR", &"chase": "WRECK THE RUNNER OR WATCH", &"crash": "HELP THE DRIVER OR DRIVE BY"}
const PAY := {&"robbery": 140, &"gang": 220, &"chase": 180, &"crash": 90}
const TTL := {&"robbery": 45.0, &"gang": 40.0, &"chase": 40.0, &"crash": 40.0}
const FIRST := 12.0               ## seconds of roaming before the first one
const GAP_MIN := 25.0             ## seconds between the end of one and the start of the next
const GAP_MAX := 40.0
const FILM_SECS := 5.0            ## a witness films this long, then calls
const CALL_HEAT := 0.5
const CALL_COOLDOWN := 30.0
const HOLD_UP_R := 9.0

static var on := OS.get_environment("W149H_OLD") != "1"
static var current: StreetHappenings

var event := {}                   ## {kind, pos, ttl, t, foes, cars, ...} ({} none)
var next_in := FIRST
var started := 0
var won := 0
var ignored := 0
var witness := {}                 ## {i, life, t} the person who is filming ({} none)
var calls := 0
var _call_cd := 0.0
var _heat_was := 0.0
var _rng := RandomNumberGenerator.new()
var _hooked: Object
var robbed := 0                   ## walk-in shops held up (tests)


func _ready() -> void:
	name = "StreetHappenings"
	current = self
	_rng.randomize()
	Game.heat_changed.connect(_on_heat)
	for sig: Signal in [Game.new_game, Game.respawn, Game.next_sector]:
		sig.connect(reset)


func _exit_tree() -> void:
	if current == self:
		current = null


func reset() -> void:
	_end(false, false)
	witness = {}
	next_in = FIRST
	_call_cd = 0.0
	_heat_was = 0.0


func active() -> bool:
	return on and (FreeRoam.on or DemoMode.active)


## A story step, a board job under way, a contract, a side job, a heist, a stealth run or a chase (an offer waiting on the board is not a job).
static func job_running() -> bool:
	var m := Game.missions as Missions
	if m == null or not is_instance_valid(m):
		return false
	return (m.board != null and m.board.state == &"running") or (m.contracts != null and m.contracts.is_active()) or (m.campaign != null and m.campaign.is_active()) \
			or (m.sides != null and m.sides.active) or (m.heists != null and m.heists.is_running()) or (m.stealth != null and m.stealth.is_running()) or (m.chases != null and m.chases.is_running())


func _crowd() -> Object:
	var w: Object = Game.world if is_instance_valid(Game.world) else null
	var a: Object = w.get(&"ambient") if w != null else null
	return a.get(&"crowd") if a != null else null


## A shot beside a walk-in shop's keeper is a hold-up: he ducks and pays out the till, once, and the alarm goes.
func _on_fired() -> void:
	if not active() or InteriorGameplay.active or not is_instance_valid(Game.player):
		return
	var pp := (Game.player as Node3D).global_position
	for owner: Object in [ShopFronts.instance, TowerFloors.instance]:
		var k: Variant = owner.get(&"_keeper") if owner != null else null
		if k is InteriorCivilian and is_instance_valid(k) and (k as InteriorCivilian).active and not (k as InteriorCivilian).hands_up and (k as Node3D).global_position.distance_to(pp) < HOLD_UP_R:
			hold_up(k)
			return


func hold_up(keeper: InteriorCivilian) -> void:
	keeper.hands_up = true
	var body: Variant = keeper.get(&"_body")
	if body is MeshInstance3D:
		(body as MeshInstance3D).scale = Vector3(1.0, 0.7, 1.0)
	var cash := _rng.randi_range(InteriorDeeds.ROB_CREDITS[0], InteriorDeeds.ROB_CREDITS[1])
	if Game.progress is Progress:
		(Game.progress as Progress).add_credits(cash)
	robbed += 1
	Game.say("HOLD-UP  THE KEEPER PAYS OUT  +%d CR" % cash, 2.4)
	Game.add_heat(1.2)


func _process(delta: float) -> void:
	if is_instance_valid(Game.player) and Game.player != _hooked and Game.player.has_signal(&"fired"):
		_hooked = Game.player
		Game.player.connect(&"fired", _on_fired)
	if not Game.is_playing() or InteriorGameplay.active or not active() or not is_instance_valid(Game.player):
		return
	tick(delta, (Game.player as Node3D).global_position)


func tick(delta: float, pp: Vector3) -> void:
	_call_cd = maxf(_call_cd - delta, 0.0)
	_tick_witness(delta, pp)
	if event.is_empty():
		if job_running():
			return                                          # a running job is left alone
		next_in -= delta
		if next_in <= 0.0:
			var first := _rng.randi() % KINDS.size()
			for k in KINDS.size():                          # a kind with no room for it (full traffic, no foe slot) must not leave the street quiet
				if start(KINDS[(first + k) % KINDS.size()], pp):
					break
			if event.is_empty():
				next_in = 6.0
		return
	_step(delta, pp)


# --- witnesses ----------------------------------------------------------------------------------------------------------

func _on_heat(h: float) -> void:
	var rose := h > _heat_was + 0.05
	_heat_was = h
	if rose and active() and witness.is_empty() and _call_cd <= 0.0 and not InteriorGameplay.active and is_instance_valid(Game.player):
		find_witness((Game.player as Node3D).global_position)


## Somebody near (not too near) stops and films the hero.
func find_witness(pp: Vector3) -> bool:
	var crowd := _crowd()
	if crowd == null:
		return false
	var best := -1
	var bd := 30.0
	for i in int(crowd.get(&"count")):
		if not bool(crowd.call(&"is_alive", i)) or bool(crowd.call(&"is_fleeing", i)):
			continue
		var d := (crowd.call(&"person_position", i) as Vector3).distance_to(pp)
		if d > 7.0 and d < bd:
			bd = d
			best = i
	if best < 0:
		return false
	crowd.call(&"film", best, pp, FILM_SECS)
	witness = {"i": best, "life": (crowd.get(&"life") as PackedInt32Array)[best], "t": FILM_SECS}
	Game.say("SOMEBODY IS FILMING YOU  SCARE THEM OFF OR THEY CALL IT IN", 2.6)
	return true


func _tick_witness(delta: float, pp: Vector3) -> void:
	if witness.is_empty():
		return
	var crowd := _crowd()
	var i := int(witness["i"])
	if crowd == null or not bool(crowd.call(&"is_alive", i)) or (crowd.get(&"life") as PackedInt32Array)[i] != int(witness["life"]) or bool(crowd.call(&"is_fleeing", i)):
		witness = {}
		Game.say("THE WITNESS RAN", 1.6)
		_call_cd = CALL_COOLDOWN * 0.5
		return
	witness["t"] = float(witness["t"]) - delta
	if float(witness["t"]) <= 0.0:
		witness = {}
		calls += 1
		_call_cd = CALL_COOLDOWN
		Game.add_heat(CALL_HEAT)
		Game.say("A WITNESS CALLED THE AUTHORITY", 2.4)


# --- events ---------------------------------------------------------------------------------------------------------------

## A spot on a sidewalk 30 to 70 m from the hero, ahead of the camera when there is one.
func spot(pp: Vector3, near := 30.0, far := 70.0) -> Dictionary:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var fwd := -cam.global_transform.basis.z if cam != null else Vector3.FORWARD
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var lim := float(Game.HALF) - 20.0
	var want := pp + fwd.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(near, far)
	var axis := 0 if absf(fwd.x) > absf(fwd.z) else 1
	var road := clampi(roundi(((want.z if axis == 0 else want.x) + Game.HALF) / CityLayout.PITCH), 0, CityLayout.N)
	want.x = clampf(want.x, -lim, lim)
	want.z = clampf(want.z, -lim, lim)
	want.y = 0.0
	if axis == 0:
		want.z = CityLayout.road_center(road)
	else:
		want.x = CityLayout.road_center(road)
	var walk: Vector3 = preload("res://scripts/world/city_events.gd").sidewalk_spot(want, axis, road, pp)
	return {"pos": walk, "road_pos": want, "axis": axis, "road": road, "dir": 1 if (fwd.x if axis == 0 else fwd.z) >= 0.0 else -1}


func start(kind: StringName, pp: Vector3) -> bool:
	if not event.is_empty():
		return false
	if absf(pp.x) > Game.HALF + 30.0 or absf(pp.z) > Game.HALF + 30.0 or pp.y > 12.0:
		return false                                         # the streets' things happen in the city's streets
	var s := spot(pp)
	var e := {"kind": kind, "pos": s["pos"], "ttl": float(TTL[kind]), "t": 0.0, "foes": [], "sides": [], "cars": [], "fired": 0.0, "hero": false}
	var em := Game.enemies as EnemyManager
	var vm := Game.vehicles as VehicleManager
	var pos: Vector3 = s["pos"]
	var along := Vector3.RIGHT if int(s["axis"]) == 0 else Vector3.BACK
	match kind:
		&"robbery":
			if em == null:
				return false
			for k in 2:
				var d := em.spawn(&"striker", pos + along * (float(k) * 2.2 - 1.1), false)
				if d != null:
					e["foes"].append(d)
			if e["foes"].is_empty():
				return false
		&"gang":
			if em == null:
				return false
			for k in 4:
				var d := em.spawn(&"striker" if k < 2 else &"operative", pos + along * (-6.0 if k < 2 else 6.0) + along.cross(Vector3.UP) * (float(k % 2) * 1.6 - 0.8), false)
				if d != null:
					e["foes"].append(d)
					e["sides"].append(0 if k < 2 else 1)
			if e["foes"].size() < 2:
				return false
		&"chase":
			if vm == null:
				return false
			var rp: Vector3 = s["road_pos"]
			var a := rp.x if int(s["axis"]) == 0 else rp.z
			var dir := int(s["dir"])
			for k in 2:
				for n in 4:
					if vm.list.size() >= vm.cap():
						vm._free_slot()
				var v := vm.spawn_traffic(&"sport" if k == 0 else &"vael_patrol", int(s["axis"]), int(s["road"]), dir, a - float(dir) * 12.0 * float(k))
				if v != null:
					v.ai_cruise = 21.0 if k == 0 else 22.0
					v.ai_speed = 14.0                          # it is already running when the hero hears of it
					v.set_meta(&"hold", true)
					if k == 1:
						v.patrol = true
					e["cars"].append(v)
			if e["cars"].is_empty():
				return false
			e["pos"] = (e["cars"][0] as Vehicle).global_position
		&"crash":
			if vm == null:
				return false
			var rp: Vector3 = s["road_pos"]
			var side := (pos - rp).normalized()
			var yaw := atan2(-along.x, -along.z)
			for k in 2:
				for n in 4:
					if vm.list.size() >= vm.cap():
						vm._free_slot()
				var v := vm.spawn_parked(&"compact" if k == 0 else &"muscle", rp + side * 3.2 + along * (float(k) * 3.4 - 1.7), yaw + (0.55 if k == 0 else PI - 0.4))
				if v != null:
					v.damage(v.max_hp * 0.62)
					v.set_meta(&"hold", true)
					e["cars"].append(v)
			if e["cars"].is_empty():
				return false
			FX.burst(rp + side * 3.2 + Vector3(0, 1.0, 0), Color(0.9, 0.85, 0.7), 14, 6.0, 0.8, 6.0, 1.0)
	event = e
	started += 1
	var crowd := _crowd()
	if crowd != null:
		if kind == &"crash":
			_gather(crowd, e["pos"])
		elif kind != &"chase":
			crowd.call(&"scare_from", e["pos"], 9.0)
	Game.say("%s  %s" % [TITLES[kind], HOW[kind]], 3.2)
	Sfx.play(&"radio_glitch", -10.0)
	return true


## The people round a crash stop, turn to it and film.
func _gather(crowd: Object, at: Vector3) -> void:
	var n := 0
	for i in int(crowd.get(&"count")):
		if n >= 6:
			break
		if bool(crowd.call(&"is_alive", i)) and (crowd.call(&"person_position", i) as Vector3).distance_to(at) < 22.0:
			crowd.call(&"film", i, at, 14.0)
			n += 1


func _alive_foes() -> int:
	var n := 0
	for d in event.get("foes", []):
		if is_instance_valid(d) and d.active and not d.dead:
			n += 1
	return n


func _step(delta: float, pp: Vector3) -> void:
	event["t"] = float(event["t"]) + delta
	event["ttl"] = float(event["ttl"]) - delta
	var kind: StringName = event["kind"]
	var at: Vector3 = event["pos"]
	var dist := Vector2(pp.x - at.x, pp.z - at.z).length()
	match kind:
		&"robbery", &"gang":
			if _alive_foes() == 0:
				_end(bool(event["hero"]) or dist < 25.0, true)        # men run down by a car while he was elsewhere pay him nothing
				return
			for d in event["foes"]:
				if dist < 35.0 and is_instance_valid(d) and d.active and d.aware:
					event["hero"] = true
					event["ttl"] = maxf(float(event["ttl"]), 8.0)       # a fight the hero is in does not end under him
			if kind == &"gang" and not bool(event["hero"]):
				event["fired"] = float(event["fired"]) - delta
				if float(event["fired"]) <= 0.0:
					event["fired"] = 0.35
					_gang_shot()
		&"chase":
			var runner: Variant = event["cars"][0]
			if not is_instance_valid(runner) or runner.dead or not runner.active or runner.hp < runner.max_hp * 0.55 or runner.driver_is_player:
				_end(dist < 45.0 or (is_instance_valid(runner) and runner.driver_is_player), true)
				return
			event["pos"] = runner.global_position
		&"crash":
			if dist < 4.5 and pp.y < 2.5:
				_end(true, true)
				return
	if float(event["ttl"]) <= 0.0 or dist > 220.0:
		_end(false, true)


## One shot of the gang fight: a tracer from one side to the other; the side that is hit loses health.
func _gang_shot() -> void:
	var foes: Array = event["foes"]
	var sides: Array = event["sides"]
	var side := _rng.randi() % 2
	var from: Array = []
	var to: Array = []
	for k in foes.size():
		var d: Variant = foes[k]
		if is_instance_valid(d) and d.active and not d.dead:
			(from if sides[k] == side else to).append(d)
	if from.is_empty() or to.is_empty():
		return
	var a: Drone = from[_rng.randi() % from.size()]
	var b: Drone = to[_rng.randi() % to.size()]
	var p0 := a.global_position + Vector3(0, 1.3, 0)
	var p1 := b.global_position + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.8, 1.8), _rng.randf_range(-0.6, 0.6))
	FX.tracer(p0, p1, Color(1.0, 0.75, 0.3) if side == 0 else Color(0.5, 0.9, 1.0))
	Sfx.play(&"dry_fire", -8.0)
	if _rng.randf() < 0.3:
		b.hp = maxf(b.hp - b.max_hp * 0.2, 1.0)            # (they wound each other; a kill is the hero's to make)
		FX.burst(p1, Color(1.0, 0.8, 0.4), 4, 3.0, 0.3, 8.0, 0.6)


## `joined`: the hero ended it (paid). `say`: tell him.
func _end(joined: bool, say: bool) -> void:
	if event.is_empty():
		return
	var e := event
	event = {}
	var kind: StringName = e["kind"]
	var em := Game.enemies as EnemyManager
	if em != null:
		for d in e["foes"]:
			if is_instance_valid(d) and d.active and not d.dead and not d.aware:
				em.release(d)
	for v in e["cars"]:
		if is_instance_valid(v):
			v.remove_meta(&"hold")
			if v.ai:
				v.ai_cruise = 12.0
	if joined:
		won += 1
		if Game.progress is Progress:
			(Game.progress as Progress).add_credits(int(PAY[kind]))
		Game.heat = maxf(Game.heat - 0.5, 0.0)
		if say:
			Game.say("%s STOPPED  +%d CR" % [TITLES[kind], int(PAY[kind])] if kind != &"crash" else "DRIVER PULLED OUT  +%d CR" % int(PAY[kind]), 2.6)
	else:
		ignored += 1
		if say:
			Game.say("%s OVER" % TITLES[kind], 1.8)
	next_in = _rng.randf_range(GAP_MIN, GAP_MAX)


## Minimap markers in CityEvents' own shape.
func markers() -> Array:
	if event.is_empty():
		return []
	var icon: StringName = {&"robbery": &"drop", &"gang": &"ambush", &"chase": &"race", &"crash": &"rescue"}[event["kind"]]
	return [{"kind": icon, "pos": event["pos"], "radius": 8.0, "ttl": event["ttl"]}]
