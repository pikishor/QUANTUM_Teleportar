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
## Draws: at most 2 (gate rings, a spray arch, or the devices), none outside these jobs. W147M_OLD=1: none of it (the wave 146 jobs).

static var on := OS.get_environment("W147M_OLD") != "1"
static var by_car := OS.get_environment("W147C_OLD") != "1"   ## off: a step begun at the wheel never gets its device (the fail-first of test_w147_verbs_by_car)

const TYPES: Array[StringName] = [&"courier", &"hijack", &"chase", &"convoy", &"vehicle", &"patrol", &"hack", &"defend", &"arena", &"bounty", &"boss"]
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
	_tick_gates(pl)
	if t == &"chase" or t == &"convoy":
		_tick_ram(pl, k)
	if t == &"convoy":
		_tick_chain(k)
	if t == &"vehicle":
		_tick_charge(k)
	_tick_devices(delta, pl, k)


func _clear() -> void:
	if _key == "" and gates.is_empty():
		return
	_key = ""
	_fly_t = 0.0
	_air_t = 0.0
	gates.clear()
	_downed.clear()
	for n in _nodes:
		n.visible = false


func _begin(t: StringName, k: CampaignRunner, key: String) -> void:
	_clear()
	_key = key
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
	var col: Color = {&"core": Color(1.0, 0.45, 0.1), &"relay": Color(0.25, 1.0, 0.55), &"pylon": Color(0.25, 0.9, 1.0), &"surge": Color(0.95, 0.25, 0.85), &"uplink": Color(1.0, 0.85, 0.2), &"siphon": Color(0.6, 0.4, 1.0)}[kind]
	var white := Color(0.95, 1.0, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
