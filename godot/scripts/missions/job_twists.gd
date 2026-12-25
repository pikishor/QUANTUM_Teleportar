## (preloaded by MissionBoard as JobTwists)
extends Node3D
## w147-missions (score_w146 gap 3: "give each job kind a verb or a change in place rather than the same street fight"): the DRIVING board jobs each get their own thing on the road.
## All of it is extra (no step needs it, the recipes and their goals are unchanged), only for Mission Board jobs:
##   courier  (DELIVERY)           two QUANTUM GATES stand on the way of each delivery leg: through one on foot or at the wheel = a burst of speed and GATE_PAY credits
##   hijack   (HIJACK AND DELIVER) a RESPRAY bay stands on the way to the buyer: drive through = the car is repainted, the heat is gone, SPRAY_PAY credits
##   chase    (CHASE)              PIT RAM: hit the fleeing car with yours at RAM_SPEED or more and it takes RAM_SHARE of its hull and spins out
##   vehicle  (DESTROY VEHICLE)    a QUANTUM CHARGE is laid on the road ahead of each armoured car: when the car rolls onto it, it blows (CHARGE_SHARE of the hull, the car stalls)
##   convoy   (CONVOY INTERCEPT)   PIT RAM, and CORE CHAIN: a stopped car's quantum core blows and takes CHAIN_SHARE off every other car of the convoy nearby
## The FOOT jobs get one thing on the street too (walk onto it with the stick; no new button, no step needs it):
##   patrol   VOLATILE CORE: walk onto it and it is hurled at the patrol: a wide blast (CORE_SHARE of every foe near the target)
##   hack     RELAYS: two relay masts stand in the ring, each one touched adds RELAY_ADD to the upload
##   defend   PULSE PYLON: a shockwave that hurts and stops every Vael within PYLON_R; recharges in PYLON_COOL s
##   arena    SURGE PAD: throws the hero up, his landing slams every Vael within SLAM_R; recharges in SURGE_COOL s
##   bounty   SCAN UPLINK: the mark and his guards are exposed (hurt) and jammed for SCAN_JAM s
##   boss     SIPHON: drains SIPHON_SHARE of the elite's hull; recharges in SIPHON_COOL s
## w148-play (score_w146: rescue, escort, heist, stealth and demolition had no verb of their own): each of them gets one LOCK on the street, worked by the PULSE (scripts/combat/pulse.gd),
## with a slow way round for a hero who never presses it (the step itself is unchanged and every job can still be finished without the pulse):
##   rescue      PHASE CAGE: the freed hostage stands inside it until it is shattered (PULSE at once + CAGE_PAY and a tougher hostage; or CAGE_SLOW s of standing beside it)
##   escort      CHECKPOINT: a laser gate across the VIP's way with two warded guards; the VIP waits at it (PULSE it down, or GATE_SLOW s)
##   heist       BLACKOUT: a junction box by the door: PULSE it (or walk onto it) and the patrol's eyes are out: a longer getaway, less heat, and the gates round the safe
##               inside have no power: the way to it stands open
##   stealth     CAR ALARM: a lure box on the way: PULSE it and the guards walk off to the far side to see what wails; the quiet way opens
##   demolition  FUEL STACK: a stack of drums at each site: PULSE it (or walk onto it) and it blows, taking the props round it (up to the step's count less FUEL_LEFT)
## Draws: at most 2 (gate rings, a spray arch, or the devices), none outside these jobs. W147M_OLD=1: none of it (the wave 146 jobs).

const FuelTower := preload("res://scripts/missions/fuel_tower.gd")
const JobLandmarks := preload("res://scripts/missions/job_landmarks.gd")
var marks_big: Node3D                  ## w149: the job's own large landmark (scripts/missions/job_landmarks.gd)
static var tall := OS.get_environment("W149P_OLD") != "1"      ## w149: the fuel tower over each demolition stack
static var on := OS.get_environment("W147M_OLD") != "1"
static var by_car := OS.get_environment("W147C_OLD") != "1"   ## off: a step begun at the wheel never gets its device (the fail-first of test_w147_verbs_by_car)

const TYPES: Array[StringName] = [&"courier", &"hijack", &"chase", &"convoy", &"vehicle", &"patrol", &"hack", &"defend", &"arena", &"bounty", &"boss", &"rescue", &"escort", &"heist", &"stealth", &"demolition"]
const LOCKS: Array[StringName] = [&"cage", &"gate_lock", &"fuse", &"alarm", &"fuel"]
const CAGE_SLOW := 6.0
const CAGE_PAY := 60
const GATE_SLOW := 20.0
const GATE_AT := 0.35                  ## share of the VIP's way where the checkpoint stands
const BLACKOUT_TIME := 45.0
const LURE_FAR := 26.0
const FUEL_R := 14.0
const FUEL_LEFT := 2
const SITE_R := 45.0
const ESCORT_HEAT := 0.9               ## the wanted level while someone is being walked out: under one star, two come looking at most
const DEVICES: Array[StringName] = [&"core", &"relay", &"pylon", &"surge", &"uplink", &"siphon"]
const DEVICE_R := 2.6                  ## m from a device that counts as on it
const CORE_R := 14.0
const CORE_SHARE := 0.7
const CORE_FLY := 0.6
const RELAY_ADD := 0.25
const PYLON_R := 24.0
const PYLON_SHARE := 0.6
const PYLON_COOL := 10.0
const SURGE_UP := 14.0
const SURGE_COOL := 6.0
const SLAM_R := 22.0
const SLAM_SHARE := 0.6
const SCAN_SHARE := 0.35
const SCAN_JAM := 5.0
const SIPHON_SHARE := 0.25
const SIPHON_COOL := 8.0
const CHARGE_AHEAD := 6.0              ## m ahead of the armoured car's nose
const CHARGE_R := 3.5
const CHARGE_SHARE := 0.45
const GATE_R := 5.5                    ## m from a gate's centre that counts as through it (the ring is drawn 4 m wide)
const GATE_PAY := 30
const SPRAY_PAY := 60
const BOOST_FOOT := 1.9
const BOOST_SECS := 3.5
const BOOST_CAR := 1.4
const BOOST_CAR_MIN := 16.0
const RAM_SPEED := 5.0                 ## m/s of closing speed
const RAM_GAP := 2.6                   ## m from the hero car's hull to the target's centre
const RAM_SHARE := 0.4
const RAM_COOL := 1.4
const CHAIN_SHARE := 0.3
const CHAIN_R := 70.0

var board: MissionBoard
var gates: Array[Dictionary] = []      ## {pos, kind (&"gate" / &"spray"), node}
var passed := 0                        ## gates gone through this session
var sprays := 0
var rams := 0
var chains := 0
var charges := 0                       ## quantum charges sprung under an armoured car
var paid := 0                          ## bonus credits paid by the gates and sprays
var last_paint := Color.BLACK
var cores := 0                         ## volatile cores thrown
var relays := 0
var pulses := 0
var slams := 0
var scans := 0
var siphons := 0
var hurt := 0.0                        ## hp the devices took off Vael this session
var cages := 0                         ## w148 locks opened by any means
var checkpoints := 0
var blackouts := 0
var alarms := 0
var stacks := 0
var towers: Array[Node3D] = []         ## w149: the demolition towers standing or coming down
var lock_pulses := 0                   ## locks opened by a PULSE
var _lock_t := 0.0                     ## seconds beside a lock (the slow way)
var _pulse_hooked: Pulse
var _blackout := false
var gates_out := 0                      ## gates inside a heist's building that a blackout opened

var _fly_t := 0.0                      ## the thrown core in the air
var _air_t := 0.0                      ## the surge launch (0 = not launched)
var _device_meshes := {}

var _key := ""
var _cool := 0.0
var _boost_t := 0.0
var _downed: Array[int] = []
var _nodes: Array[MeshInstance3D] = []
var _ring_mesh: ArrayMesh
var _arch_mesh: ArrayMesh


func _ready() -> void:
	top_level = true
	if tall:
		marks_big = JobLandmarks.new()
		add_child(marks_big)


func _hook_pulse(pl: Player) -> void:
	if _pulse_hooked == pl.pulse or pl.pulse == null:
		return
	_pulse_hooked = pl.pulse
	_pulse_hooked.pulsed.connect(_on_pulsed)


## The wave of a PULSE reaches a lock: it gives at once.
func _on_pulsed(at: Vector3, fwd: Vector3, r: float) -> void:
	if board == null or board.state != &"running":
		return
	var k := board._campaign()
	if k == null or k.state != &"active":
		return
	for i in range(gates.size() - 1, -1, -1):
		var g := gates[i]
		if not LOCKS.has(g["kind"]):
			continue
		var to: Vector3 = (g["pos"] as Vector3) - at
		to.y = 0.0
		var d := to.length()
		if d <= r + 1.0 and (d < 3.0 or fwd.dot(to / d) > 0.0):
			lock_pulses += 1
			_open_lock(g, k, true)


func _drop_lock(g: Dictionary) -> void:
	var n := g["node"] as MeshInstance3D
	n.visible = false
	n.remove_from_group(&"pulse_target")
	gates.erase(g)
	_lock_t = 0.0


func _open_lock(g: Dictionary, k: CampaignRunner, by_pulse: bool) -> void:
	var at: Vector3 = g["pos"]
	var kind: StringName = g["kind"]
	_drop_lock(g)
	match kind:
		&"cage":
			cages += 1
			k.escort_hold = false
			if by_pulse:
				Game.heat = 0.0                                       # the burst scrambles their net: the hunt for her starts over
				k.escort_max *= 1.4
				k.escort_hp = k.escort_max
				_pay(CAGE_PAY)
				Game.say("CAGE SHATTERED  +%d" % CAGE_PAY, 2.0)
			else:
				Game.say("LOCK CUT: MOVE!", 2.0)
		&"gate_lock":
			checkpoints += 1
			k.escort_hold = false
			Game.say("CHECKPOINT DOWN: MOVE!", 2.0)
		&"fuse":
			blackouts += 1
			_blackout = true
			if k.kind == &"heist":
				k.step["escape_time"] = float(k.step.get("escape_time", 150.0)) + BLACKOUT_TIME
			Game.say("BLACKOUT: THE PATROL IS BLIND", 2.5)
			_jam(at, 40.0, 10.0)
		&"alarm":
			alarms += 1
			var dir: Vector3 = g.get("lure", Vector3.FORWARD)
			var lure: Vector3 = k.pos + dir * LURE_FAR
			for d: Drone in k._sneak_foes:
				if is_instance_valid(d) and d.active and not d.dead and not d.aware:
					d.hear(lure, 1.0)
					d.suspicion = 0.4                          # looking, not yet sure: walking past one is not an instant SPOTTED
					d.search_t = 25.0
			Sfx.play_at(&"horn", at, 0.0, 1.4)
			Game.say("ALARM! THE GUARDS GO TO LOOK: SLIP PAST", 3.0)
		&"fuel":
			stacks += 1
			Game.explode(at + Vector3(0.0, 1.0, 0.0), FUEL_R, {"enemy_dmg": 200.0, "car_dmg": 60.0, "player_dmg": 0.0, "color": Color(1.0, 0.5, 0.15)})
			if Breakables.current != null:
				Breakables.current.blast(at, FUEL_R + 4.0)
				_take_site(at, k)
			Game.say("FUEL STACK UP!", 2.0)
			_fell_tower(g, k)
	_boom(at, Color(0.55, 0.95, 1.0))
	Sfx.play(&"pickup")


## The chain climbs the tower and it comes down; the site is done when it lands.
func _fell_tower(g: Dictionary, k: CampaignRunner) -> void:
	var t: Variant = g.get("tower")
	if t == null or not is_instance_valid(t) or k.kind != &"smash":
		return
	var tower := t as FuelTower
	var step := k.step_index
	var mission: Variant = board.active.get("id", 0)
	tower.on_impact = func() -> void:
		var run := board._campaign() if is_instance_valid(board) else null
		if run == null or run.state != &"active" or run.kind != &"smash" or run.step_index != step or board.active.get("id", 0) != mission:
			return
		run.smash_hold = 0.0
		if Breakables.current != null:
			run._smash_base = Breakables.current.break_total - int(run.step["n"])     # the tower is the site: down it is, done
		Game.say("SITE FLATTENED", 2.0)
	k.smash_hold = tower.seconds_to_impact() + 0.3
	tower.ignite()


func _add_tower(at: Vector3, g: Dictionary, k: CampaignRunner) -> void:
	var pl := Game.player as Node3D
	var away := at - pl.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.5 else Vector3.FORWARD
	var dir := Vector3(-away.z, 0.0, away.x)                    # across his view, to the side with the room
	var city := Game.world as City
	if city != null:
		var best := INF
		for turn: float in [0.0, PI, PI * 0.5, -PI * 0.5]:
			var d := dir.rotated(Vector3.UP, turn)
			var blocked := 0.0
			for s: float in [5.0, 9.0, 13.0, 17.0]:
				if city.is_inside_building(at + d * s + Vector3(0.0, 2.0, 0.0)):
					blocked += 1.0
			blocked += absf(turn) * 0.05
			if blocked < best:
				best = blocked
				dir = d
	var tower := FuelTower.new()
	add_child(tower)
	tower.setup(at, dir)
	var key := _key
	tower.on_shot_open = func() -> void:
		var run := board._campaign() if is_instance_valid(board) else null
		if run != null and run.state == &"active" and _key == key and gates.has(g):
			_open_lock(g, run, false)
	towers.append(tower)
	g["tower"] = tower


## The tower of the running demolition step that still stands (null: none). Tests and the minimap.
func standing_tower() -> Node3D:
	for t in towers:
		if is_instance_valid(t) and (t as FuelTower).state == &"stand":
			return t
	return null


## The stack takes the props round it: the nearest ones within SITE_R go, up to the step's count less FUEL_LEFT (the city's 140 props are sparse: often only one or two stand that near).
func _take_site(at: Vector3, k: CampaignRunner) -> void:
	var b := Breakables.current
	if b == null or k.kind != &"smash":
		return
	var left := int(k.step["n"]) - FUEL_LEFT - (b.break_total - k._smash_base)
	while left > 0:
		var best := -1
		var bd := SITE_R
		for i in b.positions.size():
			if b.broken[i] == 0 and b.positions[i].distance_to(at) < bd:
				bd = b.positions[i].distance_to(at)
				best = i
		if best < 0:
			return
		var push := b.positions[best] - at
		push.y = 0.0
		b.break_prop(best, push.normalized() * 5.0)
		left -= 1


func _jam(at: Vector3, r: float, secs: float) -> void:
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var d := n as Drone
		if d != null and d.active and not d.dead and d.global_position.distance_to(at) < r:
			d.disable(secs)


func _lock(kind: StringName, p: Vector3, yaw := 0.0) -> Dictionary:
	_put_device(kind, p)
	var g := gates[gates.size() - 1]
	var n := g["node"] as MeshInstance3D
	n.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	n.add_to_group(&"pulse_target")
	_lock_t = 0.0
	return g


## The lock of this step, put where it belongs.
func _place_locks(t: StringName, k: CampaignRunner) -> void:
	var pl := Game.player as Player
	if not is_instance_valid(pl):
		return
	_blackout = false
	if t == &"rescue" and k.kind == &"escort" and is_instance_valid(k.escortee):
		k.escort_hold = true
		_lock(&"cage", k.escortee.global_position)
		Game.say("SHE IS IN A PHASE CAGE: PULSE IT", 3.5)
	elif t == &"escort" and k.kind == &"escort":
		var at := CampaignSteps.point_along(k._route, k._route_len * GATE_AT)
		var p: Vector3 = at["pos"]
		p.y = k._ground(p.x, p.z)
		var dir: Vector3 = at.get("dir", Vector3.FORWARD)
		var g := _lock(&"gate_lock", p, atan2(dir.x, dir.z))
		g["s"] = k._route_len * GATE_AT - 6.0
		var em := Game.enemies as EnemyManager
		var side := Vector3(-dir.z, 0.0, dir.x)
		for sgn: float in [-4.0, 4.0]:
			if em != null:
				var d := em.spawn(&"operative", p + side * sgn + dir * 9.0, false, false)                  # beyond the gate, out of reach of the VIP who waits before it
				if d != null:
					if Pulse.on:
						d.give_ward()
					k.foes.append(d)
		Game.say("CHECKPOINT AHEAD: PULSE IT DOWN", 3.5)
	elif t == &"heist" and k.kind == &"heist":
		var from := pl.global_position
		var route := CampaignSteps.street_route(from, k.pos)
		var total := CampaignSteps.route_length(route)
		var p: Vector3 = CampaignSteps.point_along(route, maxf(total - 8.0, total * 0.5))["pos"]
		p.y = from.y
		_lock(&"fuse", p)
		Game.say("JUNCTION BOX BY THE DOOR: PULSE IT FOR A BLACKOUT", 3.5)
	elif t == &"stealth" and k.kind == &"sneak":
		var from := pl.global_position
		var route := CampaignSteps.street_route(from, k.pos)
		var total := CampaignSteps.route_length(route)
		var at := CampaignSteps.point_along(route, maxf(total - 24.0, total * 0.3))
		var p: Vector3 = at["pos"]
		p.y = from.y
		var g := _lock(&"alarm", p)
		var dir: Vector3 = at.get("dir", Vector3.FORWARD)
		g["lure"] = Vector3(dir.x, 0.0, dir.z).normalized()
		Game.say("CAR ALARM AHEAD: PULSE IT TO PULL THE GUARDS AWAY", 3.5)
	elif t == &"demolition" and k.kind == &"smash":
		var p: Vector3 = k._smash_pos if k._smash_pos.is_finite() else k.pos
		p.y = k._ground(p.x, p.z)
		var g := _lock(&"fuel", p + Vector3(1.6, 0.0, 0.0))
		if tall:
			_add_tower(p + Vector3(1.6, 0.0, 0.0), g, k)
			Game.say("BRING DOWN THE FUEL TOWER: SHOOT OR PULSE", 3.5)
		else:
			Game.say("FUEL STACK: PULSE IT AND THE SITE GOES", 3.5)


## The blackout took the gates round the safe with it.
func dead_gates(pz: QuantumPuzzles) -> void:
	while pz.assist():
		gates_out += 1
	Game.say("THE GATES INSIDE ARE DEAD: GO", 2.5)


## The slow ways and the things that follow a lock.
func _tick_locks(delta: float, pl: Player, k: CampaignRunner) -> void:
	if k.kind == &"escort" and Game.heat > ESCORT_HEAT:
		Game.heat = ESCORT_HEAT                                       # w148: every Vael shot at beside the hostage raised the hunt to five stars and it never ended
	if _blackout and k.kind == &"heist" and InteriorGameplay.active and InteriorGameplay.instance != null:
		var pz := InteriorGameplay.instance.missions.puzzles
		if is_instance_valid(pz) and not pz.next_gate().is_empty():
			dead_gates(pz)
	if _blackout and k.kind == &"heist" and Game.heat > 1.0:
		Game.heat = 1.0                                               # blind: the getaway is at one star at most
	for i in range(gates.size() - 1, -1, -1):
		var g := gates[i]
		var kind: StringName = g["kind"]
		if not LOCKS.has(kind):
			continue
		var gp: Vector3 = g["pos"]
		var d := Vector2(pl.global_position.x - gp.x, pl.global_position.z - gp.z).length()
		match kind:
			&"cage":
				if d < 4.0 and not _any_foe(k, gp, 8.0):
					_lock_t += delta
					if _lock_t >= CAGE_SLOW:
						_open_lock(g, k, false)
			&"gate_lock":
				if k._esc_s >= float(g["s"]):
					k.escort_hold = true
					_lock_t += delta
					if _lock_t >= GATE_SLOW:
						_open_lock(g, k, false)
			&"fuse", &"fuel":
				if pl.vehicle == null and d < DEVICE_R and absf(pl.global_position.y - gp.y) < 3.0:
					_open_lock(g, k, false)


func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	if _boost_t > 0.0:
		_boost_t -= delta
		var pl0 := Game.player as Player
		if _boost_t <= 0.0 and is_instance_valid(pl0) and is_equal_approx(pl0.speed_boost, BOOST_FOOT):
			pl0.speed_boost = 1.0
	if not on or board == null or board.state != &"running":
		_clear()
		return
	var t := StringName(str(board.active.get("type", "")))
	var k := board._campaign()
	if not TYPES.has(t) or k == null:
		_clear()
		return
	if k.state != &"active":
		return
	var key := "%s|%d" % [str(board.active.get("id", 0)), k.step_index]
	if key != _key:
		_begin(t, k, key)
	var pl := Game.player as Player
	if not is_instance_valid(pl) or Game.state != &"play":
		return
	if marks_big != null:
		(marks_big as JobLandmarks).tick(delta, t, k, gates)
	_tick_gates(pl)
	if t == &"chase" or t == &"convoy":
		_tick_ram(pl, k)
	if t == &"convoy":
		_tick_chain(k)
	if t == &"vehicle":
		_tick_charge(k)
	_tick_devices(delta, pl, k)
	_hook_pulse(pl)
	_tick_locks(delta, pl, k)


func _clear() -> void:
	if marks_big != null and (marks_big as JobLandmarks).kind != &"" and (board == null or board.state != &"running"):
		(marks_big as JobLandmarks).clear()
	if _key == "" and gates.is_empty() and towers.is_empty():
		return
	_key = ""
	_fly_t = 0.0
	_air_t = 0.0
	gates.clear()
	_downed.clear()
	for i in range(towers.size() - 1, -1, -1):
		var t: Variant = towers[i]
		if not is_instance_valid(t):
			towers.remove_at(i)
		elif (t as FuelTower).state == &"stand":
			(t as Node).queue_free()                       # a tower already coming down finishes its fall
			towers.remove_at(i)
	for n in _nodes:
		n.visible = false
		n.remove_from_group(&"pulse_target")


func _begin(t: StringName, k: CampaignRunner, key: String) -> void:
	_clear()
	_key = key
	if t in [&"rescue", &"escort", &"heist", &"stealth", &"demolition"]:
		_place_locks(t, k)
		return
	if t == &"vehicle" and k.kind == &"chase" and k.car != null and is_instance_valid(k.car):
		var at := k.car.global_position + k.car.forward() * CHARGE_AHEAD
		var n := _node(0)
		n.mesh = _charge_mesh()
		n.global_transform = Transform3D(Basis.IDENTITY, at)
		n.visible = true
		gates.append({"pos": at, "kind": &"charge", "node": n})
		Game.say("QUANTUM CHARGE ON ITS ROAD: LET IT ROLL ON", 3.0)
	elif t == &"chase":
		Game.say("PIT RAM: HIT THE CAR AT SPEED", 3.0)
	elif t == &"convoy":
		Game.say("RAM A CAR: ITS CORE BLOWS THE CONVOY", 3.0)
	elif k.kind == &"reach" and ((t == &"courier" and k.step_index > 0) or (t == &"hijack" and k.step_index > 0)):
		var pl := Game.player as Player
		if not is_instance_valid(pl):
			_key = ""
			return
		var from: Vector3 = pl.vehicle.global_position if pl.vehicle != null else pl.global_position
		var route := CampaignSteps.street_route(from, k.pos)
		var total := CampaignSteps.route_length(route)
		if total < 24.0:
			return
		if t == &"courier":
			_add_gate(&"gate", route, total * 0.33)
			_add_gate(&"gate", route, total * 0.68)
			Game.say("QUANTUM GATES ON THE ROUTE: GO THROUGH", 3.0)
		else:
			_add_gate(&"spray", route, total * 0.45)
			Game.say("RESPRAY BAY ON THE WAY: DRIVE THROUGH", 3.0)
	else:
		var hero := Game.player as Player
		if by_car and is_instance_valid(hero) and hero.vehicle != null:
			_key = ""                                                 # came by car: the device is put down once he steps out (a key kept here meant no device for the whole step)
			return
		_place_devices(t, k)


## The foot job's device for this step, on the street route between the hero and the step's place.
func _place_devices(t: StringName, k: CampaignRunner) -> void:
	var pl := Game.player as Player
	if not is_instance_valid(pl) or pl.vehicle != null:
		return
	var from := pl.global_position
	var goal: Vector3 = k.pos
	if k.kind == &"survive" or Vector2(goal.x - from.x, goal.z - from.z).length() < 4.0:
		goal = from + Vector3(0.0, 0.0, -30.0)
	var route := CampaignSteps.street_route(from, goal)
	var total := CampaignSteps.route_length(route)
	if t == &"patrol" and k.kind == &"kill_target":
		_add_device(&"core", route, maxf(total - 16.0, total * 0.5))
		Game.say("VOLATILE CORE ON THE STREET: STEP ON IT TO THROW IT", 3.0)
	elif t == &"hack" and k.kind == &"hack":
		var dir: Vector3 = CampaignSteps.point_along(route, total).get("dir", Vector3.FORWARD)
		for sgn: float in [-1.0, 1.0]:
			_put_device(&"relay", Vector3(goal.x, pl.global_position.y, goal.z) + dir * (5.0 * sgn))
		Game.say("TOUCH THE TWO RELAYS: THE UPLOAD JUMPS", 3.0)
	elif t == &"defend" and k.kind == &"defend":
		_add_device(&"pylon", route, maxf(total - 9.0, total * 0.5))
		Game.say("PULSE PYLON: STEP ON IT WHEN THEY CROWD YOU", 3.0)
	elif t == &"arena" and k.kind == &"survive":
		_add_device(&"surge", route, minf(10.0, total))
		Game.say("SURGE PAD: LEAP AND SLAM THE WAVE", 3.0)
	elif t == &"bounty" and k.kind == &"kill_target":
		_add_device(&"uplink", route, maxf(total - 28.0, total * 0.4))
		Game.say("SCAN UPLINK ON THE WAY: EXPOSE THE MARK", 3.0)
	elif t == &"boss" and k.kind == &"kill_target":
		_add_device(&"siphon", route, maxf(total - 18.0, total * 0.5))
		Game.say("SIPHON: STEP ON IT TO DRAIN THEIR ARMOUR", 3.0)


func _add_device(kind: StringName, route: PackedVector3Array, s: float) -> void:
	var p: Vector3 = CampaignSteps.point_along(route, s)["pos"]
	p.y = (Game.player as Player).global_position.y
	_put_device(kind, p)


func _put_device(kind: StringName, p: Vector3) -> void:
	var n := _node(gates.size())
	n.mesh = _device_mesh(kind)
	n.global_transform = Transform3D(Basis.IDENTITY, p)
	n.visible = true
	gates.append({"pos": p, "kind": kind, "node": n, "cool": 0.0})


## A lit plate on the ground with its own shape on top (one mesh per kind, built once).
func _device_mesh(kind: StringName) -> ArrayMesh:
	if _device_meshes.has(kind):
		return _device_meshes[kind]
	var col: Color = {&"cage": Color(1.0, 0.3, 0.9), &"gate_lock": Color(1.0, 0.15, 0.15), &"fuse": Color(1.0, 0.85, 0.2), &"alarm": Color(1.0, 0.55, 0.1), &"fuel": Color(1.0, 0.35, 0.1), &"core": Color(1.0, 0.45, 0.1), &"relay": Color(0.25, 1.0, 0.55), &"pylon": Color(0.25, 0.9, 1.0), &"surge": Color(0.95, 0.25, 0.85), &"uplink": Color(1.0, 0.85, 0.2), &"siphon": Color(0.6, 0.4, 1.0)}[kind]
	var white := Color(0.95, 1.0, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if LOCKS.has(kind):
		_lock_shape(st, kind, col)
		_device_meshes[kind] = _finish_mesh(st)
		return _device_meshes[kind]
	for i in 8:
		var a := TAU * float(i) / 8.0
		_box(st, Vector3(cos(a) * 1.6, 0.12, sin(a) * 1.6), Vector3(0.6, 0.18, 0.6), col)
	match kind:
		&"core":
			_box(st, Vector3(0.0, 1.0, 0.0), Vector3(1.0, 1.0, 1.0), col, 0.785)
			_box(st, Vector3(0.0, 1.0, 0.0), Vector3(1.6, 0.18, 0.18), white)
		&"relay":
			_box(st, Vector3(0.0, 1.6, 0.0), Vector3(0.18, 3.2, 0.18), white)
			for h: float in [1.6, 2.4, 3.2]:
				_box(st, Vector3(0.0, h, 0.0), Vector3(1.4 - h * 0.3, 0.14, 0.3), col)
		&"pylon":
			_box(st, Vector3(0.0, 1.8, 0.0), Vector3(0.5, 3.6, 0.5), col)
			_box(st, Vector3(0.0, 4.0, 0.0), Vector3(1.1, 0.5, 1.1), white, 0.785)
		&"surge":
			for h: float in [0.7, 1.5, 2.3]:
				_box(st, Vector3(-0.4, h, 0.0), Vector3(1.0, 0.2, 0.3), col, 0.6)
				_box(st, Vector3(0.4, h, 0.0), Vector3(1.0, 0.2, 0.3), col, -0.6)
		&"uplink":
			_box(st, Vector3(0.0, 0.9, 0.0), Vector3(0.22, 1.8, 0.22), white)
			_box(st, Vector3(0.0, 2.1, 0.0), Vector3(2.0, 0.9, 0.2), col, 0.35)
			_box(st, Vector3(0.0, 2.1, 0.3), Vector3(0.3, 0.3, 0.3), white)
		&"siphon":
			for sx: float in [-0.8, 0.8]:
				_box(st, Vector3(sx, 1.4, 0.0), Vector3(0.3, 2.8, 0.3), col, sx * 0.25)
				_box(st, Vector3(sx * 0.55, 2.9, 0.0), Vector3(0.35, 0.35, 0.35), white)
	st.set_material(_light())
	_device_meshes[kind] = st.commit()
	return _device_meshes[kind]


## Every live enemy of the running step.
func _step_foes(k: CampaignRunner) -> Array[Drone]:
	var out: Array[Drone] = []
	var all: Array = k.foes.duplicate()
	if is_instance_valid(k.target) and not all.has(k.target):
		all.append(k.target)
	for f: Variant in all:
		if not is_instance_valid(f):
			continue
		var d := f as Drone
		if d != null and d.active and not d.dead and not d.remove:
			out.append(d)
	return out


func _any_foe(k: CampaignRunner, at: Vector3, r: float) -> bool:
	for d in _step_foes(k):
		if Vector2(d.global_position.x - at.x, d.global_position.z - at.z).length() <= r:
			return true
	return false


## `share` of its hull off every foe within `r` of `at` (and `jam` seconds switched off); returns how many it reached.
func _blast(k: CampaignRunner, at: Vector3, r: float, share: float, jam: float) -> int:
	var n := 0
	for d in _step_foes(k):
		if Vector2(d.global_position.x - at.x, d.global_position.z - at.z).length() > r:
			continue
		var before := d.hp
		if jam > 0.0:
			d.disable(jam)
		d.damage(d.max_hp * share)
		hurt += before - maxf(d.hp, 0.0)
		n += 1
	return n


func _boom(at: Vector3, col: Color) -> void:
	FX.burst(at + Vector3(0.0, 1.0, 0.0), col, 40, 14.0, 0.9, 6.0, 0.55)
	FX.shake(0.6)
	Sfx.crash_at(at, 0.9, &"car", true)


func _tick_devices(delta: float, pl: Player, k: CampaignRunner) -> void:
	if _fly_t > 0.0:                                                  # the thrown core lands on the target
		_fly_t -= delta
		if _fly_t <= 0.0:
			var at: Vector3 = (k.target as Node3D).global_position if is_instance_valid(k.target) else k.pos
			var n := _blast(k, at, CORE_R, CORE_SHARE, 1.0)
			_boom(at, Color(1.0, 0.45, 0.1))
			Game.say("CORE STRIKE! %d HIT" % n, 1.8)
	if _air_t > 0.0:                                                  # the surge leap: the landing slams
		_air_t += delta
		if (_air_t > 0.3 and pl.is_on_floor()) or _air_t > 5.0:
			_air_t = 0.0
			var n := _blast(k, pl.global_position, SLAM_R, SLAM_SHARE, 2.0)
			_boom(pl.global_position, Color(0.95, 0.25, 0.85))
			Game.say("SURGE SLAM! %d HIT" % n, 1.8)
	for i in range(gates.size() - 1, -1, -1):
		var g := gates[i]
		var kind: StringName = g["kind"]
		if not DEVICES.has(kind):
			continue
		var node := g["node"] as MeshInstance3D
		if float(g["cool"]) > 0.0:
			g["cool"] = float(g["cool"]) - delta
			node.visible = float(g["cool"]) <= 0.0
			continue
		var gp: Vector3 = g["pos"]
		if pl.vehicle != null or Vector2(pl.global_position.x - gp.x, pl.global_position.z - gp.z).length() > DEVICE_R or absf(pl.global_position.y - gp.y) > 3.0:
			continue
		var again := 0.0                                              # 0 = used up
		match kind:
			&"core":
				cores += 1
				_fly_t = CORE_FLY
				Game.say("CORE AWAY!", 0.8)
			&"relay":
				relays += 1
				k.progress = clampf(k.progress + RELAY_ADD, 0.0, 1.0)
				Game.say("RELAY LINKED  +%d%%" % int(RELAY_ADD * 100.0), 1.6)
			&"pylon":
				if not _any_foe(k, gp, PYLON_R):
					continue                                          # nobody in reach: the pylon keeps its charge
				pulses += 1
				again = PYLON_COOL
				Game.say("PULSE! %d HIT" % _blast(k, gp, PYLON_R, PYLON_SHARE, 2.0), 1.8)
			&"surge":
				slams += 1
				again = SURGE_COOL
				_air_t = 0.001
				pl.velocity.y = SURGE_UP
				pl.global_position.y += 0.25
				Game.say("SURGE!", 0.8)
			&"uplink":
				scans += 1
				Game.say("MARK EXPOSED! %d JAMMED" % _blast(k, k.pos, 60.0, SCAN_SHARE, SCAN_JAM), 2.0)
			&"siphon":
				siphons += 1
				again = SIPHON_COOL
				_blast(k, k.pos, 60.0, SIPHON_SHARE, 0.0)
				Game.say("ARMOUR DRAINED", 1.6)
		_boom(gp, Color(0.6, 0.9, 1.0))
		Sfx.play(&"pickup")
		if again > 0.0:
			g["cool"] = again
			node.visible = false
		else:
			node.visible = false
			gates.remove_at(i)


func _add_gate(kind: StringName, route: PackedVector3Array, s: float) -> void:
	var at: Dictionary = CampaignSteps.point_along(route, s)
	var p: Vector3 = at["pos"]
	p.y = 0.0
	var dir: Vector3 = at.get("dir", Vector3.FORWARD)
	var n := _node(gates.size())
	n.mesh = _spray_mesh() if kind == &"spray" else _gate_mesh()
	n.global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), p)
	n.visible = true
	gates.append({"pos": p, "kind": kind, "node": n})


func _node(i: int) -> MeshInstance3D:
	while _nodes.size() <= i:
		var n := MeshInstance3D.new()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		_nodes.append(n)
	return _nodes[i]


static func _light() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, roll := 0.0) -> void:
	var b := Basis(Vector3.BACK, roll)
	var h := s * 0.5
	var v: Array[Vector3] = []
	for i in 8:
		v.append(c + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(v[f[i]])


static func _finish_mesh(st: SurfaceTool) -> ArrayMesh:
	st.set_material(_light())
	return st.commit()


const STEEL := Color(0.30, 0.34, 0.40)
const DARK := Color(0.10, 0.11, 0.14)


## A block with its shading painted in (lit from above and one side), so an unlit one-draw mesh still reads as a solid thing. `top` narrows its upper face (a cabin, a hood).
static func _solid(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, top := Vector2.ONE, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := s * 0.5
	var v: Array[Vector3] = []
	for i in 8:
		var up := (i & 2) != 0
		v.append(c + b * Vector3((h.x if i & 1 else -h.x) * (top.x if up else 1.0), h.y if up else -h.y, (h.z if i & 4 else -h.z) * (top.y if up else 1.0)))
	var f := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	var k := [0.62, 0.8, 0.25, 1.25, 0.5, 0.7]
	for n in 6:
		_shade_quad(st, v[f[n][0]], v[f[n][1]], v[f[n][2]], v[f[n][3]], col, k[n], k[n] * (0.7 if n != 2 and n != 3 else 1.0))


## A quad, `ka` at its first edge's side below and `kb`: the lower verts get the darker of the two (a contact shade).
static func _shade_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, hi: float, lo: float) -> void:
	var mid := (a.y + b.y + c.y + d.y) * 0.25
	for p: Vector3 in [a, b, c, a, c, d]:
		var k := hi if p.y >= mid - 0.001 else lo
		var l := col.srgb_to_linear()
		st.set_color(Color(minf(l.r * k, 1.0), minf(l.g * k, 1.0), minf(l.b * k, 1.0)))
		st.add_vertex(p)


## An upright cylinder of `n` sides from `c` (its foot), lit from one side round its body; r1 = the top radius.
static func _drum(st: SurfaceTool, c: Vector3, r: float, h: float, col: Color, n := 12, r1 := -1.0) -> void:
	var rt := r if r1 < 0.0 else r1
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var k := 0.62 + 0.42 * cos((a0 + a1) * 0.5 - 0.9)
		var up := Vector3(0.0, h, 0.0)
		_shade_quad(st, c + d0 * r, c + d1 * r, c + d1 * rt + up, c + d0 * rt + up, col, k, k * 0.7)
		_shade_quad(st, c + up, c + d0 * rt + up, c + d1 * rt + up, c + up, col, 1.2, 1.2)


## A thin glowing ring flat on the ground: "this can be worked", in the lock's colour.
static func _halo(st: SurfaceTool, r: float, w: float, col: Color, y := 0.06) -> void:
	for i in 32:
		var a0 := TAU * float(i) / 32.0
		var a1 := TAU * float(i + 1) / 32.0
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var up := Vector3(0.0, y, 0.0)
		_shade_quad(st, d0 * r + up, d1 * r + up, d1 * (r + w) + up, d0 * (r + w) + up, col, 1.0, 1.0)


## The five locks of rescue, escort, heist, stealth and demolition (LOCKS), each one mesh, one draw.
static func _lock_shape(st: SurfaceTool, kind: StringName, col: Color) -> void:
	var glow := func(c: Vector3, s: Vector3, k: Color) -> void: _box(st, c, s, k.srgb_to_linear())
	var hot := Color(1.0, 0.95, 0.85)
	match kind:
		&"cage":
			_halo(st, 1.75, 0.10, col)
			_drum(st, Vector3.ZERO, 1.62, 0.16, STEEL, 20, 1.5)
			_drum(st, Vector3(0.0, 2.9, 0.0), 1.45, 0.22, STEEL, 20, 1.1)
			_drum(st, Vector3(0.0, 3.12, 0.0), 0.5, 0.25, DARK, 10, 0.3)
			for i in 12:                                                     # field bars, thin, with a bright core knot
				var a := TAU * float(i) / 12.0
				var p := Vector3(cos(a) * 1.36, 0.0, sin(a) * 1.36)
				glow.call(p + Vector3(0.0, 1.53, 0.0), Vector3(0.05, 2.75, 0.05), col)
				glow.call(p + Vector3(0.0, 0.8 + 1.4 * float(i % 3) * 0.5, 0.0), Vector3(0.1, 0.22, 0.1), hot)
			for i in 4:                                                      # the four emitters in the foot
				var a := TAU * (float(i) + 0.5) / 4.0
				_solid(st, Vector3(cos(a) * 1.6, 0.25, sin(a) * 1.6), Vector3(0.45, 0.5, 0.45), DARK, Vector2(0.6, 0.6), -a)
				glow.call(Vector3(cos(a) * 1.6, 0.54, sin(a) * 1.6), Vector3(0.18, 0.08, 0.18), col)
		&"gate_lock":
			for sx: float in [-6.0, 6.0]:
				_solid(st, Vector3(sx, 0.35, 0.0), Vector3(1.5, 0.7, 1.7), DARK, Vector2(0.8, 0.8))
				for i in 4:                                                    # hazard stripes on the foot
					glow.call(Vector3(sx, 0.36, -0.62 + 0.42 * float(i)), Vector3(1.46, 0.16, 0.16), Color(0.95, 0.72, 0.1))
				_solid(st, Vector3(sx, 2.35, 0.0), Vector3(0.62, 3.3, 0.8), STEEL, Vector2(0.75, 0.75))
				_solid(st, Vector3(sx, 4.2, 0.0), Vector3(0.85, 0.42, 1.0), DARK, Vector2(0.7, 0.7))
				glow.call(Vector3(sx, 4.52, 0.0), Vector3(0.26, 0.24, 0.26), col)
				for h: float in [0.9, 1.7, 2.5, 3.3]:
					glow.call(Vector3(sx - signf(sx) * 0.34, h, 0.0), Vector3(0.12, 0.26, 0.34), hot)
			for h: float in [0.9, 1.7, 2.5, 3.3]:
				glow.call(Vector3(0.0, h, 0.0), Vector3(11.3, 0.05, 0.05), Color(1.0, 0.55, 0.5))
				glow.call(Vector3(0.0, h - 0.07, 0.0), Vector3(11.3, 0.03, 0.03), col)
				glow.call(Vector3(0.0, h + 0.07, 0.0), Vector3(11.3, 0.03, 0.03), col)
			glow.call(Vector3(0.0, 0.05, 0.0), Vector3(11.0, 0.02, 0.3), col)
		&"fuse":
			_halo(st, 1.55, 0.09, col)
			_solid(st, Vector3(0.0, 0.12, 0.0), Vector3(1.9, 0.24, 1.1), DARK)
			_solid(st, Vector3(0.0, 1.2, 0.0), Vector3(1.5, 1.95, 0.7), STEEL, Vector2(0.97, 0.94))
			_solid(st, Vector3(0.0, 2.24, 0.0), Vector3(1.66, 0.16, 0.86), DARK, Vector2(0.9, 0.8))
			for sgn: float in [-1.0, 1.0]:                                    # both faces: two doors, a lit bolt sign, meters, a run of lamps
				_solid(st, Vector3(-0.36, 1.2, 0.36 * sgn), Vector3(0.66, 1.6, 0.05), STEEL * 1.25)
				_solid(st, Vector3(0.36, 1.2, 0.36 * sgn), Vector3(0.66, 1.6, 0.05), STEEL * 1.25)
				for bolt: Array in [[Vector3(-0.32, 1.62, 0.41), Vector3(0.09, 0.3, 0.03)], [Vector3(-0.39, 1.43, 0.41), Vector3(0.22, 0.07, 0.03)], [Vector3(-0.44, 1.26, 0.41), Vector3(0.08, 0.3, 0.03)]]:
					glow.call((bolt[0] as Vector3) * Vector3(1.0, 1.0, sgn), bolt[1], col)
				for i in 4:
					glow.call(Vector3(0.18 + 0.12 * float(i), 1.75, 0.41 * sgn), Vector3(0.07, 0.07, 0.03), Color(0.3, 1.0, 0.5) if i < 3 else Color(1.0, 0.2, 0.15))
				for i in 5:
					_solid(st, Vector3(0.36, 0.62 + 0.11 * float(i), 0.4 * sgn), Vector3(0.44, 0.05, 0.03), DARK)
			for x: float in [-0.5, 0.0, 0.5]:                                 # insulators and the live arc over them
				_drum(st, Vector3(x, 2.3, 0.0), 0.13, 0.16, Color(0.75, 0.78, 0.82), 8)
				_drum(st, Vector3(x, 2.46, 0.0), 0.09, 0.3, Color(0.75, 0.78, 0.82), 8, 0.05)
				glow.call(Vector3(x, 2.82, 0.0), Vector3(0.12, 0.12, 0.12), hot)
			for i in 6:
				var x := -0.42 + 0.17 * float(i)
				_box(st, Vector3(x, 2.84 + (0.07 if i % 2 == 0 else -0.07), 0.0), Vector3(0.21, 0.035, 0.035), col.srgb_to_linear(), 0.7 if i % 2 == 0 else -0.7)
		&"alarm":
			_halo(st, 2.5, 0.09, col)
			var paint := Color(0.16, 0.42, 0.72)
			var glass := Color(0.12, 0.17, 0.24)
			_solid(st, Vector3(0.0, 0.42, 0.0), Vector3(4.1, 0.34, 1.72), paint * 0.85)
			_solid(st, Vector3(0.0, 0.72, 0.0), Vector3(4.1, 0.28, 1.76), paint, Vector2(0.97, 0.9))
			_solid(st, Vector3(-0.2, 1.1, 0.0), Vector3(2.4, 0.5, 1.52), glass, Vector2(0.62, 0.84))
			_solid(st, Vector3(-0.2, 1.37, 0.0), Vector3(1.5, 0.06, 1.28), paint, Vector2(0.94, 0.94))
			for x: float in [-1.28, 1.28]:
				for z: float in [-0.8, 0.8]:
					_solid(st, Vector3(x, 0.32, z), Vector3(0.64, 0.42, 0.24), DARK)
					_solid(st, Vector3(x, 0.32, z), Vector3(0.42, 0.64, 0.24), DARK)
					_solid(st, Vector3(x, 0.32, z * 1.03), Vector3(0.28, 0.28, 0.24), Color(0.6, 0.62, 0.66))
			for z: float in [-0.6, 0.6]:
				glow.call(Vector3(2.04, 0.7, z), Vector3(0.06, 0.14, 0.34), hot)
				glow.call(Vector3(-2.04, 0.7, z), Vector3(0.06, 0.12, 0.36), Color(1.0, 0.12, 0.1))
				glow.call(Vector3(1.0, 0.72, z * 1.48), Vector3(0.24, 0.1, 0.05), col)
				glow.call(Vector3(-1.5, 0.72, z * 1.48), Vector3(0.24, 0.1, 0.05), col)
			for i in 3:                                                      # the wail over the roof: three rising bars each side
				for sgn: float in [-1.0, 1.0]:
					_box(st, Vector3(-0.2 + sgn * (0.42 + 0.26 * float(i)), 1.95 + 0.08 * float(i), 0.0), Vector3(0.07, 0.3 + 0.2 * float(i), 0.07), col.srgb_to_linear(), -sgn * 0.35)
			glow.call(Vector3(-0.2, 1.5, 0.0), Vector3(0.24, 0.16, 0.24), col)
		&"fuel":
			_halo(st, 1.75, 0.10, col)
			for z: float in [-0.75, 0.0, 0.75]:                               # a pallet, five drums, two on top
				_solid(st, Vector3(0.0, 0.08, z), Vector3(2.3, 0.16, 0.34), Color(0.42, 0.30, 0.18))
			_solid(st, Vector3(0.0, 0.2, 0.0), Vector3(2.4, 0.08, 1.9), Color(0.5, 0.36, 0.22))
			var red := Color(0.80, 0.13, 0.08)
			for o: Vector3 in [Vector3(-0.68, 0.24, -0.42), Vector3(0.1, 0.24, -0.45), Vector3(0.8, 0.24, -0.3), Vector3(-0.35, 0.24, 0.42), Vector3(0.5, 0.24, 0.45), Vector3(-0.28, 1.28, -0.1), Vector3(0.46, 1.28, 0.0)]:
				_drum(st, o, 0.36, 0.98, red)
				for h: float in [0.02, 0.34, 0.64, 0.94]:
					_drum(st, o + Vector3(0.0, h, 0.0), 0.385, 0.05, red * 0.7)
				_drum(st, o + Vector3(0.0, 0.42, 0.0), 0.372, 0.18, Color(0.98, 0.78, 0.12))      # the hazard band
				_drum(st, o + Vector3(0.12, 0.98, 0.1), 0.06, 0.05, DARK, 6)
			glow.call(Vector3(0.1, 2.42, -0.05), Vector3(0.16, 0.16, 0.16), hot)       # the charge on top, blinking hot
			glow.call(Vector3(0.1, 2.34, -0.05), Vector3(0.5, 0.06, 0.1), col)


## A standing ring of 16 lit bars, 8 m across, cyan with white joints (96 triangles of bars).
func _gate_mesh() -> ArrayMesh:
	if _ring_mesh != null:
		return _ring_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var a := TAU * float(i) / 16.0
		_box(st, Vector3(cos(a), sin(a), 0.0) * 4.0 + Vector3(0.0, 3.4, 0.0), Vector3(0.45, 1.5, 0.45), Color(0.25, 0.95, 1.0) if i % 2 == 0 else Color(0.85, 1.0, 1.0), a)
	st.set_material(_light())
	_ring_mesh = st.commit()
	return _ring_mesh


## A spray bay: two posts, a lit beam and hanging paint bars in three colours over the lane.
func _spray_mesh() -> ArrayMesh:
	if _arch_mesh != null:
		return _arch_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-4.6, 4.6]:
		_box(st, Vector3(sx, 2.6, 0.0), Vector3(0.6, 5.2, 1.6), Color(1.0, 0.2, 0.75))
		_box(st, Vector3(sx * 0.9, 1.4, 0.0), Vector3(0.25, 2.4, 0.9), Color(1.0, 0.85, 0.2))
	_box(st, Vector3(0.0, 5.4, 0.0), Vector3(9.8, 0.8, 1.8), Color(1.0, 0.2, 0.75))
	_box(st, Vector3(0.0, 6.3, 0.0), Vector3(5.0, 0.9, 0.3), Color(1.0, 0.95, 0.9))
	var cols := [Color(0.2, 1.0, 0.55), Color(0.25, 0.9, 1.0), Color(1.0, 0.85, 0.2)]
	for i in 7:
		_box(st, Vector3(-3.0 + float(i), 4.6, 0.0), Vector3(0.28, 0.8, 0.28), cols[i % 3])
	st.set_material(_light())
	_arch_mesh = st.commit()
	return _arch_mesh


const FLARE_TIME := 0.9
var _flare_n: MeshInstance3D
var _flare_t := 0.0
var _flare_col := Color.WHITE


## w148 (score_w146: "the verbs are not seen in the frame"): for FLARE_TIME s a ring of light runs out over the road from the place where a driving verb happened, with a low curtain that
## fades upward. Additive and mostly clear, so the car and the road stay readable through it. One draw, only while it lives.
func _flare(at: Vector3, col: Color) -> void:
	if _flare_n == null:
		_flare_n = MeshInstance3D.new()
		_flare_n.mesh = Pulse.wave_mesh(TAU)
		_flare_n.material_override = Pulse.light_material()
		_flare_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flare_n)
	_flare_col = col
	_flare_n.global_position = Vector3(at.x, at.y + 0.08, at.z)
	_flare_n.visible = true
	_flare_t = FLARE_TIME
	_process(0.0)


func _process(delta: float) -> void:
	if _flare_t <= 0.0:
		return
	_flare_t -= delta
	var k := 1.0 - clampf(_flare_t / FLARE_TIME, 0.0, 1.0)
	var r := lerpf(2.6, 8.0, sqrt(k))
	_flare_n.scale = Vector3(r, 1.5 * (1.0 - 0.5 * k), r)
	(_flare_n.material_override as StandardMaterial3D).albedo_color = Color(_flare_col.r, _flare_col.g, _flare_col.b, 0.95 * (1.0 - k * k))
	_flare_n.visible = _flare_t > 0.0


func _pay(n: int) -> void:
	paid += n
	var prog := Game.progress as Progress
	if prog != null:
		prog.add_credits(n)


func _tick_gates(pl: Player) -> void:
	var car := pl.vehicle as Vehicle
	var p: Vector3 = car.global_position if car != null else pl.global_position
	for i in range(gates.size() - 1, -1, -1):
		var g := gates[i]
		var gp: Vector3 = g["pos"]
		if g["kind"] != &"gate" and g["kind"] != &"spray":
			continue                                              # the armoured car springs a charge (_tick_charge), the foot devices are _tick_devices
		if Vector2(p.x - gp.x, p.z - gp.z).length() > GATE_R or absf(p.y - gp.y) > 6.0:
			continue
		if g["kind"] == &"spray":
			if car == null or car.visual == null:
				continue                                          # the bay paints cars, not couriers
			var cols := [Color(0.1, 0.9, 0.55), Color(1.0, 0.82, 0.1), Color(0.95, 0.15, 0.7), Color(0.2, 0.7, 1.0)]
			last_paint = cols[sprays % cols.size()]
			car.visual.set_paint(last_paint, true)
			sprays += 1
			Game.heat = 0.0
			_pay(SPRAY_PAY)
			Game.say("CLEAN PLATES  +%d" % SPRAY_PAY, 2.0)
			_flare(car.global_position, last_paint)
			FX.burst(gp + Vector3(0.0, 2.0, 0.0), last_paint, 24, 7.0, 0.7, 5.0, 0.4)
		else:
			passed += 1
			_pay(GATE_PAY)
			if car != null:
				var fwd := car.forward()
				var v := car.vel.dot(fwd)
				if v > 1.0:
					car.vel += fwd * (maxf(v * BOOST_CAR, BOOST_CAR_MIN) - v)
					car.speed = car.vel.dot(fwd)
			elif pl.speed_boost <= 1.0:
				pl.speed_boost = BOOST_FOOT
				_boost_t = BOOST_SECS
			Game.say("QUANTUM BOOST  +%d" % GATE_PAY, 1.6)
			_flare(gp, Color(0.25, 0.95, 1.0))
			FX.burst(gp + Vector3(0.0, 2.6, 0.0), Color(0.25, 0.95, 1.0), 20, 8.0, 0.5, 2.0, 0.35)
		Sfx.play(&"pickup")
		(g["node"] as MeshInstance3D).visible = false
		gates.remove_at(i)


func _targets(k: CampaignRunner) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	if k.kind == &"chase" and k.car != null and is_instance_valid(k.car):
		out.append(k.car)
	elif k.kind == &"convoy_intercept":
		for c: Vehicle in k.convoy:
			if is_instance_valid(c):
				out.append(c)
	return out


func _tick_ram(pl: Player, k: CampaignRunner) -> void:
	var car := pl.vehicle as Vehicle
	if car == null or _cool > 0.0:
		return
	for t in _targets(k):
		if t.dead or not t.active or car.edge_distance(t.global_position) > RAM_GAP:
			continue
		var to := t.global_position - car.global_position
		to.y = 0.0
		var closing := (car.vel - t.vel).dot(to.normalized())
		if maxf(closing, _last_closing) < RAM_SPEED:
			continue
		rams += 1
		_cool = RAM_COOL
		var at := car.global_position.lerp(t.global_position, 0.5) + Vector3(0.0, 0.9, 0.0)
		t.ai_stun = maxf(t.ai_stun, 1.5)
		t.damage(t.max_hp * RAM_SHARE)
		Game.say("PIT RAM!", 1.4)
		_flare(t.global_position, Color(0.35, 0.85, 1.0))
		FX.burst(at, Color(0.35, 0.85, 1.0), 26, 10.0, 0.6, 8.0, 0.4)
		FX.shake(0.7)
		Sfx.crash_at(at, 0.8, &"car", true)
		return
	_last_closing = 0.0
	for t in _targets(k):                                          # the closing speed of the frame before the hulls meet (the solver stops the car on contact)
		if not t.dead and t.active:
			var d := t.global_position - car.global_position
			d.y = 0.0
			if d.length() < 9.0:
				_last_closing = maxf(_last_closing, (car.vel - t.vel).dot(d.normalized()))


var _last_closing := 0.0


func _tick_chain(k: CampaignRunner) -> void:
	if k.kind != &"convoy_intercept":
		return
	for c: Vehicle in k.convoy:
		if not is_instance_valid(c) or not (c.dead or k.stopped.has(c)) or _downed.has(c.get_instance_id()):
			continue
		_downed.append(c.get_instance_id())
		chains += 1
		var at := c.global_position + Vector3(0.0, 1.2, 0.0)
		FX.burst(at, Color(0.45, 0.6, 1.0), 36, 14.0, 0.9, 6.0, 0.55)
		Sfx.crash_at(at, 1.0, &"car", true)
		Game.say("CORE CHAIN!", 1.6)
		_flare(c.global_position, Color(0.55, 0.45, 1.0))
		for o: Vehicle in k.convoy:
			if o != c and is_instance_valid(o) and not o.dead and o.global_position.distance_to(c.global_position) < CHAIN_R:
				o.damage(o.max_hp * CHAIN_SHARE)
				FX.burst(o.global_position + Vector3(0.0, 1.0, 0.0), Color(0.45, 0.6, 1.0), 16, 8.0, 0.6, 6.0, 0.35)


func _tick_charge(k: CampaignRunner) -> void:
	for i in range(gates.size() - 1, -1, -1):
		var g := gates[i]
		var c := k.car
		if g["kind"] != &"charge" or c == null or not is_instance_valid(c) or c.dead:
			continue
		var gp: Vector3 = g["pos"]
		if Vector2(c.global_position.x - gp.x, c.global_position.z - gp.z).length() > CHARGE_R:
			continue
		charges += 1
		c.ai_stun = maxf(c.ai_stun, 3.0)
		c.damage(c.max_hp * CHARGE_SHARE)
		var at := gp + Vector3(0.0, 1.0, 0.0)
		FX.burst(at, Color(1.0, 0.35, 0.2), 40, 13.0, 0.9, 8.0, 0.55)
		FX.burst(at + Vector3(0.0, 1.5, 0.0), Color(0.45, 0.75, 1.0), 24, 9.0, 0.7, 2.0, 0.45)
		FX.shake(0.6)
		Sfx.crash_at(at, 1.0, &"car", true)
		Game.say("CHARGE SPRUNG!", 1.6)
		(g["node"] as MeshInstance3D).visible = false
		gates.remove_at(i)


var _charge: ArrayMesh


## A charge on the road: a red star of lit bars lying flat with a blue core post.
func _charge_mesh() -> ArrayMesh:
	if _charge != null:
		return _charge
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * float(i) / 6.0
		_box(st, Vector3(cos(a) * 1.3, 0.18, sin(a) * 1.3), Vector3(0.7, 0.3, 0.7), Color(1.0, 0.25, 0.15))
	_box(st, Vector3(0.0, 0.5, 0.0), Vector3(0.8, 1.0, 0.8), Color(0.3, 0.85, 1.0))
	_box(st, Vector3(0.0, 1.7, 0.0), Vector3(0.18, 1.4, 0.18), Color(1.0, 0.9, 0.3))
	st.set_material(_light())
	_charge = st.commit()
	return _charge
