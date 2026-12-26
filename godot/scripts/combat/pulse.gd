class_name Pulse
extends Node
## w148-play (score_w146 gap 6: "a second weapon verb beyond shoot / hurl"): the QUANTUM PULSE, a child of the Player (`player.pulse`). Action `pulse`, one disc beside FIRE that shows
## while there is something to use it on (a Vael near, a job's lock) and always in the MORE tray. It is one verb in every place the hero is:
##   on foot, indoors, on the snakes   a shockwave cone RANGE m ahead (he turns to the best target): every Vael in it is stopped, thrown and hurt; a PHASE WARD (Drone.ward) and a shield
##                                     collapse; bolts in the air are wiped; cars are shoved
##   at the wheel (car, boat, tank)    a ring VEH_RANGE m round the vehicle, the same effects
##   in a helicopter or a plane        WARP: the craft jumps WARP_DIST m ahead in WARP_TIME s (over a gate, up to a rescue): every missile that tracked it loses it, and its WAKE rips
##                                     into a job's bandits it passes within WAKE_R m of (WAKE_DMG each, once a warp)
## The warded troopers are what forces the change of tactics: a gun cannot hurt them until the ward is down (about WARD_HP of fire), a pulse takes it down at once but only from close.
## Draws: one wave front while it runs out (the light tunnel in the air) (nothing otherwise). Numbers are constants here. W148P_OLD=1: no pulse, no wards (the wave 147 game).

signal pulsed(at: Vector3, forward: Vector3, radius: float)

const RANGE := 15.0
const CONE := 0.25                     ## dot with the hero's facing: about 150 degrees
const VEH_RANGE := 17.0
const COOL := 4.0
const WARP_COOL := 5.0
const WARP_DIST := 130.0
const WARP_TIME := 0.5
const WAKE_R := 40.0
const WAKE_DMG := 90.0
const ENERGY := 10.0
const DMG := 40.0
const THROW_UP := 6.0
const CAR_DMG := 80.0
const CAR_SHOVE := 14.0
const RING_TIME := 0.4
const NEAR_R := 24.0                   ## m: a Vael this close puts the disc on screen

static var on := OS.get_environment("W148P_OLD") != "1"
static var craft_old := OS.get_environment("W149C_OLD") == "1"     ## the old code: every vehicle with a craft state (tank, boat) WARPs

var casts := 0
var hits := 0
var wards_broken := 0
var warps := 0
var cool := 0.0
var wakes := 0                         ## bandits hurt by a warp's wake
var shaken := 0                        ## missiles a warp shook off

var _p: Player
var _near := false
var _near_t := 0.0
var _down := false
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_t := 0.0
var _ring_r := RANGE
var _ring_life := RING_TIME
var _ring_yaw := 0.0
var _tunnel := false
static var _waves := {}                ## the meshes of a cast: arc, ring, tunnel
var _warp_t := 0.0
var _warp_v: Vehicle
var _warp_dir := Vector3.ZERO
var _waked: Array[Vehicle] = []


func _ready() -> void:
	_p = get_parent() as Player
	if not InputMap.has_action(&"pulse"):
		InputMap.add_action(&"pulse")


static func of_hero() -> Pulse:
	var p := Game.player as Player
	return p.pulse if p != null and is_instance_valid(p) else null


## The helicopter or plane he flies, null else. w149 CI: a tank and a boat have a `craft` state too: PULSE jumped a tank 130 m down the street (WARP) and its disc stayed away with a Vael at the
## hull; they pulse the ring now, as the table above says. W149C_OLD=1: the old code.
func _craft() -> Vehicle:
	var v := _p.vehicle as Vehicle
	if v == null or not is_instance_valid(v) or v.craft == null:
		return null
	return v if v.cls in [&"heli", &"plane"] or craft_old else null


## The disc's word: WARP in the air, PULSE elsewhere, the seconds while it charges.
func label() -> String:
	var w := "WARP" if _craft() != null else "PULSE"
	return "%s %ds" % [w, ceili(cool)] if cool > 0.0 else w


## Something to use it on is near (polled 5 times a second): the disc shows.
func near() -> bool:
	return on and _near


func _physics_process(delta: float) -> void:
	if not on or _p == null:
		return
	_tick_ring(delta)
	if not Game.is_playing():
		return
	cool = maxf(0.0, cool - delta)
	_tick_warp(delta)
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.2
		_near = _scan()
	var want := Input.is_action_pressed(&"pulse")
	if want and not _down:
		cast()
	_down = want


func _scan() -> bool:
	if _craft() != null:
		var b: Variant = (Game.missions as Missions).board if is_instance_valid(Game.missions) else null
		return b != null and b.is_running()                       # any job flown: a big-world job (AIR RACE, HELI EXTRACTION) is one too
	var at := _origin()
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Drone
		if e != null and not e.dead and e.active and (e.aware or e.ward_hp > 0.0) and e.global_position.distance_to(at) < (NEAR_R * 1.5 if e.ward_hp > 0.0 else NEAR_R):
			return true
	for n in get_tree().get_nodes_in_group(&"pulse_target"):
		var t := n as Node3D
		if t != null and t.is_visible_in_tree() and t.global_position.distance_to(at) < NEAR_R:
			return true
	return false


func _origin() -> Vector3:
	var v := _p.vehicle as Node3D
	return v.global_position if v != null and is_instance_valid(v) else _p.global_position


## One cast. False while it charges or without the energy.
func cast() -> bool:
	if not on or cool > 0.0 or not Game.is_playing():
		return false
	var cost := HeroPower.cost(ENERGY)
	if _p.energy < cost:
		Game.say("NOT ENOUGH ENERGY", 1.2)
		return false
	_p.energy -= cost
	casts += 1
	if _craft() != null:
		_warp()
		return true
	cool = COOL
	var veh := _p.vehicle as Vehicle
	var at := _origin()
	var fwd := Vector3(-sin(_p.yaw), 0.0, -cos(_p.yaw))
	var r := RANGE
	var cone := CONE
	if veh != null and is_instance_valid(veh):
		r = VEH_RANGE
		cone = -2.0
		fwd = veh.forward()
	else:
		var best := _best_target(at, fwd)
		if best != null:
			var to := best.global_position - at
			to.y = 0.0
			if to.length() > 0.3:
				fwd = to.normalized()
				_p.yaw = PlayerUtil.yaw_of(fwd)
	_hit_enemies(at, fwd, r, cone)
	_hit_bolts(at, fwd, r, cone)
	_shove_cars(at, fwd, r, cone, veh)
	if Breakables.current != null:                                    # street props in front are smashed by the wave
		Breakables.current.blast(at + fwd * (0.0 if veh != null else r * 0.4), r * 0.5)
	_show_ring(at, r, Vector3.ZERO if veh != null else fwd)
	FX.shake(0.45)
	FX.burst(at + fwd * 3.0 + Vector3(0.0, 1.2, 0.0), Color(0.55, 0.95, 1.0), 30, 16.0, 0.45, 0.0, 0.4)
	Sfx.play(&"melee_blade", 0.0, 0.6)
	Sfx.play_at(&"boom", at, -6.0, 1.6)
	pulsed.emit(at, fwd, r)
	return true


## A warded Vael first, then the nearest one, within reach and in front or beside.
func _best_target(at: Vector3, fwd: Vector3) -> Drone:
	var best: Drone = null
	var bs := INF
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Drone
		if e == null or e.dead or not e.active or e.friendly:
			continue
		var to := e.global_position - at
		to.y = 0.0
		var d := to.length()
		if d > RANGE or (d > 0.5 and fwd.dot(to / d) < -0.4):
			continue
		var s := d - (100.0 if e.ward_hp > 0.0 else 0.0)
		if s < bs:
			bs = s
			best = e
	return best


func _in_wave(at: Vector3, fwd: Vector3, r: float, cone: float, p: Vector3) -> bool:
	var to := p - at
	if absf(to.y) > 6.0:
		return false
	to.y = 0.0
	var d := to.length()
	return d <= r and (d < 2.5 or fwd.dot(to / d) >= cone)


func _hit_enemies(at: Vector3, fwd: Vector3, r: float, cone: float) -> void:
	var all: Array = get_tree().get_nodes_in_group(&"enemy").duplicate()
	for n in all:
		var e := n as Drone
		if e == null or e.dead or not e.active or e.friendly or not _in_wave(at, fwd, r, cone, e.global_position):
			continue
		if _p.vehicle == null and not PlayerWeapon.melee_reach_clear(_p, e, e.center()):
			continue
		hits += 1
		if e.ward_hp > 0.0:
			e.break_ward()
			wards_broken += 1
		if e.has_method(&"break_shield"):
			e.call(&"break_shield")
		var boss := bool(e.cfg.get("boss", false))
		var before := e.hp
		var c := e.center()
		e.damage(TestMode.damage(DMG) * HeroPower.f("dmg"), true)
		BlastCredit.dealt(e, maxf(0.0, before - e.hp), c)
		if e.dead:
			continue
		e.stagger(1.5)
		if boss:
			continue
		e.disable(1.2)
		var away := e.global_position - at
		away.y = 0.0
		if _p.melee != null:
			_p.melee.launch(e, away.normalized() if away.length() > 0.3 else fwd, THROW_UP)


func _hit_bolts(at: Vector3, fwd: Vector3, r: float, cone: float) -> void:
	var em := Game.enemies as EnemyManager
	if em != null:
		em.wipe_bolts(func(p: Vector3) -> bool: return _in_wave(at, fwd, r, cone, p))


func _shove_cars(at: Vector3, fwd: Vector3, r: float, cone: float, own: Vehicle) -> void:
	var vm := Game.vehicles as VehicleManager
	if vm == null:
		return
	for v: Vehicle in vm.list.duplicate():
		if not is_instance_valid(v) or v == own or not v.active or v.dead or v.craft != null or not _in_wave(at, fwd, r, cone, v.global_position):
			continue
		if v.has_meta(&"hold"):                        # a job's own car (the courier's, the hijack's prize) is not wrecked by the wave
			continue
		var away := v.global_position - at
		away.y = 0.0
		v.vel += away.normalized() * CAR_SHOVE
		if v.ai or v.chasing or v.patrol:
			v.ai_stun = maxf(v.ai_stun, 1.5)
			v.damage(CAR_DMG)


func _warp() -> void:
	var v := _craft()
	cool = WARP_COOL
	warps += 1
	_warp_v = v
	_warp_dir = v.forward()
	_warp_dir.y = 0.0
	_warp_dir = _warp_dir.normalized()
	_warp_t = WARP_TIME
	_waked.clear()
	if is_instance_valid(AirRockets.instance):
		shaken += AirRockets.instance.lose(v)
	_show_ring(v.global_position, 9.0, _warp_dir, true)
	FX.burst(v.global_position, Color(0.55, 0.95, 1.0), 40, 20.0, 0.6, 0.0, 0.8)
	Sfx.play(&"melee_blade", 0.0, 0.45)
	Game.say("WARP!", 0.8)


func _tick_warp(delta: float) -> void:
	if _warp_t <= 0.0:
		return
	_warp_t -= delta
	var v := _warp_v
	if v == null or not is_instance_valid(v) or _p.vehicle != v:
		_warp_t = 0.0
		return
	var np := v.global_position + _warp_dir * (WARP_DIST / WARP_TIME) * minf(delta, _warp_t + delta)
	var city := Game.world as City
	if city != null and (city.is_inside_building(np) or city.is_inside_building(np + _warp_dir * 8.0)):
		_warp_t = 0.0                                   # a wall ahead ends the jump short of it
		return
	np.y = maxf(np.y, Hunters.ground_at(np.x, np.z) + 4.0) if v.craft.airborne else np.y
	v.global_position = np
	_wake(np)


func _wake(at: Vector3) -> void:
	for n: Vehicle in (Game.vehicles as VehicleManager).list.duplicate():
		if not is_instance_valid(n) or n.dead or not n.active or not n.has_meta(&"air_bandit") or _waked.has(n) or n.global_position.distance_to(at) > WAKE_R:
			continue
		_waked.append(n)
		wakes += 1
		FX.burst(n.global_position, Color(0.55, 0.95, 1.0), 30, 18.0, 0.7, 0.0, 0.8)
		Game.say("WAKE HIT", 1.0)
		n.damage(WAKE_DMG)


## A wave front of light, radius 1, height 1: a soft floor glow that brightens to a thin bright rim, and a low curtain with a broken upper edge that fades out upwards. `arc` radians wide
## round -Z (TAU = a ring), its two ends fading. Vertex alpha only: additive and mostly clear, never a slab. The driving verbs' flare (JobTwists) is the same mesh.
static func wave_mesh(arc: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var full := arc >= TAU - 0.01
	const N := 40
	for i in N:
		var t0 := float(i) / N
		var t1 := float(i + 1) / N
		var d0 := Vector3(sin((t0 - 0.5) * arc), 0.0, -cos((t0 - 0.5) * arc))
		var d1 := Vector3(sin((t1 - 0.5) * arc), 0.0, -cos((t1 - 0.5) * arc))
		var e0 := 1.0 if full else smoothstep(0.0, 0.2, minf(t0, 1.0 - t0))
		var e1 := 1.0 if full else smoothstep(0.0, 0.2, minf(t1, 1.0 - t1))
		var up := Vector3(0.0, 1.0 if i % 2 == 0 else 0.45, 0.0)
		_quad(st, [d0 * 0.55, d1 * 0.55, d1 * 0.94, d0 * 0.94], [0.0, 0.0, 0.4 * e1, 0.4 * e0])
		_quad(st, [d0 * 0.94, d1 * 0.94, d1, d0], [e0, e1, e1, e0])
		_quad(st, [d0, d1, d1 + up, d0 + up], [0.6 * e0, 0.6 * e1, 0.0, 0.0])
	return st.commit()


static func light_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	return m


static func _quad(st: SurfaceTool, v: Array, al: Array) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(1.0, 1.0, 1.0, float(al[k])))
		st.add_vertex(v[k])


## The light tunnel of a WARP, 1 m long along -Z: streaks round the craft, bright in the middle of their length.
static func _tunnel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 148
	for i in 34:
		var a := TAU * (float(i) + rng.randf() * 0.7) / 34.0
		var out := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-sin(a), cos(a), 0.0) * rng.randf_range(0.05, 0.14)
		var c := out * rng.randf_range(6.0, 13.0)
		var z0 := rng.randf_range(0.0, 0.45)
		var z1 := z0 + rng.randf_range(0.25, 0.55)
		var zm := (z0 + z1) * 0.5
		var br := rng.randf_range(0.5, 1.0)
		_quad(st, [c - side + Vector3(0, 0, z0), c + side + Vector3(0, 0, z0), c + side + Vector3(0, 0, zm), c - side + Vector3(0, 0, zm)], [0.0, 0.0, br, br])
		_quad(st, [c - side + Vector3(0, 0, zm), c + side + Vector3(0, 0, zm), c + side + Vector3(0, 0, z1), c - side + Vector3(0, 0, z1)], [br, br, 0.0, 0.0])
	return st.commit()


## The wave of a cast: on foot the front runs out over the arc it hits, at the wheel all round, in the air it is the light tunnel the craft flies down. One draw, only while it lives.
func _show_ring(at: Vector3, r: float, fwd := Vector3.ZERO, tunnel := false) -> void:
	if _ring == null:
		_ring_mat = light_material()
		_ring = MeshInstance3D.new()
		_ring.material_override = _ring_mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.top_level = true
		add_child(_ring)
	var key := &"tunnel" if tunnel else (&"ring" if fwd == Vector3.ZERO else &"arc")
	if not _waves.has(key):
		_waves[key] = _tunnel_mesh() if tunnel else wave_mesh(TAU if fwd == Vector3.ZERO else 2.7)
	_ring.mesh = _waves[key]
	_tunnel = tunnel
	_ring_r = r
	_ring_t = WARP_TIME + 0.15 if tunnel else RING_TIME
	_ring_life = _ring_t
	var yaw := 0.0 if fwd == Vector3.ZERO else atan2(-fwd.x, -fwd.z)
	_ring.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0.0, 0.0 if tunnel else 0.12, 0.0))
	_ring_yaw = yaw
	_ring.visible = true
	_tick_ring(0.0)


func _tick_ring(delta: float) -> void:
	if _ring == null or not _ring.visible:
		return
	_ring_t -= delta
	if _ring_t <= 0.0:
		_ring.visible = false
		return
	var k := 1.0 - _ring_t / _ring_life
	if _tunnel:
		var len := 90.0
		_ring.basis = Basis(Vector3.UP, _ring_yaw).scaled_local(Vector3(1.0, 1.0, len))
		if _warp_v != null and is_instance_valid(_warp_v):
			_ring.global_position = _warp_v.global_position + _warp_dir * (len * (0.72 - 0.5 * k))          # it streams back past him while he is in it
		_ring_mat.albedo_color = Color(0.55, 0.95, 1.0, sin(minf(k * 1.25 + 0.15, 1.0) * PI) * 0.95)
		return
	var s := lerpf(2.0, _ring_r, sqrt(k))
	_ring.basis = Basis(Vector3.UP, _ring_yaw).scaled_local(Vector3(s, 1.2 + 1.4 * (1.0 - k), s))
	_ring_mat.albedo_color = Color(0.45, 0.95, 1.0, 1.0 - k * k)
