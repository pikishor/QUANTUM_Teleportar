class_name SquadTactics
extends Node3D
## w149-play: the Vael fight TOGETHER, and it is seen. A child of the EnemyManager. Three things, each a large thing in the world:
##   SHIELD LINK  three or more troopers in a fight: the one at the back raises a gold mast and ties up to two mates to him with a beam and a gold bubble; a tied body takes LINK_LEAK of a blow.
##                Drop the one with the mast (or PULSE him: stopped = no link).
##   CALL DROP    one of them stops and lights a red signal pillar for CALL_WIND s. Hit him and the call dies; left alone, a DROP SHIP comes down and puts DROP_N fresh troopers on the street.
##                (The same ship brings in a patrol job's second patrol.)
##   BOSS DOME    a job's elite raises a PHASE DOME at DOME_AT of its health that only the PULSE opens (Drone.raise_dome).
## Live game only (the board has taken over: tools and the old tests keep the fights they were written for), and not before the second job or two stars. `force` turns it on for tests.
## Draws: two while a link holds, one for a signal, one for a ship; nothing otherwise. W149P_OLD=1: none of it.

const Twists := preload("res://scripts/missions/job_twists.gd")
const NEAR_R := 45.0
const LINK_MIN := 3
const LINK_MATES := 2
const LINK_R := 20.0
const LINK_COOL := 12.0
const CALL_MIN := 2
const CALL_AFTER := 6.0                  ## s of a fight before anyone calls
const CALL_WIND := 5.0
const CALL_COOL := 45.0
const DROP_N := 2
const DROP_HIGH := 26.0
const DROP_LOW := 8.0
const DOME_AT := 0.55
const GOLD := Color(1.0, 0.72, 0.15)

static var on := OS.get_environment("W149P_OLD") != "1"
static var force := false

var links := 0                          ## links raised (tests)
var breaks := 0
var calls := 0
var calls_broken := 0
var drops := 0                          ## ships that came
var dropped: Array[Drone] = []
var warden: Drone
var mates: Array[Drone] = []
var caller: Drone

var _t := 0.0
var _link_cool := 4.0
var _call_cool := 12.0
var _fight := 0.0
var _call_t := 0.0
var _call_hp := 0.0
var _ring_t := 0.0
var _told := {}
var _beams: MultiMesh
var _beams_i: MultiMeshInstance3D
var _bubbles: MultiMesh
var _bubbles_i: MultiMeshInstance3D
var _pillar: MeshInstance3D
var _ships: Array[Dictionary] = []       ## {node, t, at, n, done, from}
var _ship_mesh: ArrayMesh
var _jobkey := ""


static func current() -> SquadTactics:
	var em := Game.enemies as EnemyManager
	return em.squad if em != null else null


## A live game (the board runs it), past the first job or in real trouble.
func armed() -> bool:
	if not on:
		return false
	if force:
		return true
	var b := _board()
	return b != null and b.take_over and (b.done_count >= 1 or Game.heat >= 2.0)


func _board() -> MissionBoard:
	var m := Game.missions as Missions
	return m.board if m != null and is_instance_valid(m) else null


func _physics_process(delta: float) -> void:
	if not on or not Game.is_playing():
		return
	_tick_ships(delta)
	_tick_link_look()
	_tick_call(delta)
	_link_cool -= delta
	_call_cool -= delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	_dome_watch()
	_job_ship()
	if not armed() or InteriorGameplay.active:
		_drop_link(false)
		return
	var squad := _squad()
	_fight = _fight + 0.4 if squad.size() >= CALL_MIN else 0.0
	_update_link(squad)
	if caller == null and _call_cool <= 0.0 and _fight >= CALL_AFTER and squad.size() >= CALL_MIN:
		_start_call(squad)


## The plain troopers fighting the hero close by.
func _squad() -> Array[Drone]:
	var out: Array[Drone] = []
	var em := Game.enemies as EnemyManager
	var pl := Game.player as Node3D
	if em == null or pl == null or not is_instance_valid(pl):
		return out
	for e in em.list:
		if e is Operative and not (e is Specialist) and e.active and not e.dead and e.aware and not e.friendly and not bool(e.cfg.get("boss", false)) \
				and e.global_position.distance_to(pl.global_position) < NEAR_R:
			out.append(e)
	return out


# --- the shield link ------------------------------------------------------------------------------------------------------------------------

func _update_link(squad: Array[Drone]) -> void:
	if warden != null:
		if not is_instance_valid(warden) or warden.dead or not warden.active:
			_drop_link(true)
			return
		for i in range(mates.size() - 1, -1, -1):
			var m := mates[i]
			if not is_instance_valid(m) or m.dead or not m.active or m.guard_by != warden or m.global_position.distance_to(warden.global_position) > LINK_R * 1.4:
				if is_instance_valid(m) and m.guard_by == warden:
					m.guard_by = null
				mates.remove_at(i)
		for e in squad:
			if mates.size() >= LINK_MATES:
				break
			if e != warden and not mates.has(e) and e.guard_by == null and e.global_position.distance_to(warden.global_position) < LINK_R:
				e.guard_by = warden
				mates.append(e)
		return
	if _link_cool > 0.0 or squad.size() < LINK_MIN:
		return
	var pl := Game.player as Node3D
	var best: Drone = null
	var bd := -1.0
	for e in squad:                                    # the one who stands back holds the shield
		var d := e.global_position.distance_to(pl.global_position)
		if e != caller and e.ward_max <= 0.0 and d > bd:
			bd = d
			best = e
	if best == null:
		return
	warden = best
	mates.clear()
	_update_link(squad)
	if mates.is_empty():
		warden = null
		return
	links += 1
	for m in mates:
		Spectacle.ring(Vector3(m.global_position.x, _floor(m), m.global_position.z), 2.4, GOLD, 0.5)
	Sfx.play_at(&"melee_blade", warden.center(), 0.0, 0.5)
	_tell("link", "SHIELD LINK: DROP THE ONE WITH THE GOLD MAST")


func _floor(d: Drone) -> float:
	return d.center().y - d.center_y + 0.1


func _drop_link(broken: bool) -> void:
	if warden == null and mates.is_empty():
		return
	for m in mates:
		if is_instance_valid(m):
			m.guard_by = null
			if broken and not m.dead:
				Spectacle.shatter(m.center(), Vector3.ZERO, GOLD, false, _floor(m))
				m.stagger(1.0)
	if broken:
		breaks += 1
		_link_cool = LINK_COOL
		Game.say("LINK BROKEN!", 1.4)
		Sfx.play(&"pickup")
	mates.clear()
	warden = null


func _tell(key: String, text: String) -> void:
	if _told.has(key):
		return
	_told[key] = true
	Game.say(text, 3.5)


## The mast, the beams and the bubbles (two draws while a link holds).
func _tick_link_look() -> void:
	var up := warden != null and is_instance_valid(warden) and not warden.dead and warden.active and not warden.is_disabled() and not mates.is_empty()
	if _beams == null:
		if not up:
			return
		_build_link()
	_beams_i.visible = up
	_bubbles_i.visible = up
	if not up:
		return
	var a := warden.center()
	var n := 0
	var b := 0
	var pulse := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
	var top := a + Vector3(0.0, 3.6, 0.0)
	_beams.set_instance_transform(n, _beam(a, top, 0.14 * pulse))
	n += 1
	_beams.set_instance_transform(n, _beam(top + Vector3(-0.7, 0.0, 0.0), top + Vector3(0.7, 0.0, 0.0), 0.3))
	n += 1
	for m in mates:
		if not is_instance_valid(m):
			continue
		var c := m.center()
		_beams.set_instance_transform(n, _beam(top, c, 0.09 * pulse))
		n += 1
		_bubbles.set_instance_transform(b, Transform3D(Basis(Vector3.UP, Time.get_ticks_msec() * 0.002).scaled(Vector3(1.05, 1.35, 1.05) * pulse), c))
		b += 1
	_beams.visible_instance_count = n
	_bubbles.visible_instance_count = b


static func _beam(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var d := b - a
	var l := maxf(d.length(), 0.01)
	var z := d / l
	var x := z.cross(Vector3.UP) if absf(z.y) < 0.98 else z.cross(Vector3.RIGHT)
	x = x.normalized()
	var y := x.cross(z)
	return Transform3D(Basis(x * w, y * w, z * l), (a + b) * 0.5)


func _build_link() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Twists._box(st, Vector3.ZERO, Vector3.ONE, Color.WHITE)
	var mat := Spectacle._light(false)
	mat.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.9)
	st.set_material(mat)
	_beams = MultiMesh.new()
	_beams.transform_format = MultiMesh.TRANSFORM_3D
	_beams.mesh = st.commit()
	_beams.instance_count = LINK_MATES + 2
	_beams_i = _mmi(_beams)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var bm := Spectacle._light(false)
	bm.vertex_color_use_as_albedo = false
	bm.albedo_texture = EnemyTells.shield_texture()
	bm.uv1_scale = Vector3(4.0, 2.0, 1.0)
	bm.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.8)
	sm.material = bm
	_bubbles = MultiMesh.new()
	_bubbles.transform_format = MultiMesh.TRANSFORM_3D
	_bubbles.mesh = sm
	_bubbles.instance_count = LINK_MATES
	_bubbles_i = _mmi(_bubbles)


func _mmi(mm: MultiMesh) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-6000, -200, -6000), Vector3(12000, 2000, 12000))
	n.top_level = true
	add_child(n)
	return n


# --- calling for help -----------------------------------------------------------------------------------------------------------------------

func _start_call(squad: Array[Drone]) -> void:
	var em := Game.enemies as EnemyManager
	if em.alive_count() > em.cap() - DROP_N:
		return
	var pl := Game.player as Node3D
	var best: Drone = null
	var bd := -1.0
	for e in squad:
		var d := e.global_position.distance_to(pl.global_position)
		if e != warden and not e.is_disabled() and d > bd:
			bd = d
			best = e
	if best == null:
		return
	call_help(best)


## `d` stands and signals. (Public: tests.)
func call_help(d: Drone) -> void:
	caller = d
	calls += 1
	_call_t = CALL_WIND
	_call_hp = d.hp
	_ring_t = 0.0
	d.channel = CALL_WIND
	if _pillar == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Twists._drum(st, Vector3.ZERO, 0.45, 16.0, Color(1.0, 0.18, 0.1), 8, 0.15)
		Twists._drum(st, Vector3.ZERO, 1.3, 0.12, Color(1.0, 0.3, 0.1), 16, 1.3)
		Twists._solid(st, Vector3(0.0, 16.6, 0.0), Vector3(1.6, 1.6, 1.6), Color(1.0, 0.75, 0.2), Vector2(0.2, 0.2), 0.7)
		var m := Spectacle._light(false)
		m.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
		st.set_material(m)
		_pillar = MeshInstance3D.new()
		_pillar.mesh = st.commit()
		_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pillar.top_level = true
		add_child(_pillar)
	_pillar.global_position = Vector3(d.global_position.x, _floor(d), d.global_position.z)
	_pillar.visible = true
	Sfx.play_at(&"horn", d.center(), 2.0, 0.7)
	_tell("call", "HE IS CALLING A DROP SHIP: STOP HIM!")


func _tick_call(delta: float) -> void:
	if caller == null:
		return
	if not is_instance_valid(caller) or caller.dead or not caller.active or caller.is_disabled() or caller.hp < _call_hp - 0.5:
		calls_broken += 1
		_end_call()
		Game.say("CALL BROKEN", 1.4)
		return
	_call_t -= delta
	_ring_t -= delta
	_pillar.scale = Vector3(1.0 + 0.2 * sin(_call_t * 14.0), 1.0, 1.0 + 0.2 * sin(_call_t * 14.0))
	if _ring_t <= 0.0:                                   # rings close in on him faster as the ship nears
		_ring_t = clampf(_call_t * 0.22, 0.25, 0.9)
		Spectacle.ring(Vector3(caller.global_position.x, _floor(caller), caller.global_position.z), 4.0, Color(1.0, 0.25, 0.12), 0.5)
	if _call_t <= 0.0:
		var at := caller.global_position
		at.y = _floor(caller) - 0.1
		_end_call()
		send_ship(at, DROP_N)
		Game.say("DROP SHIP INBOUND!", 2.0)


func _end_call() -> void:
	if caller != null and is_instance_valid(caller):
		caller.channel = 0.0
	caller = null
	_call_cool = CALL_COOL
	if _pillar != null:
		_pillar.visible = false


# --- the drop ship --------------------------------------------------------------------------------------------------------------------------

## A drop ship comes down over `at` (ground) and puts `n` troopers there (n 0: it only passes: the troopers are already on their way in).
func send_ship(at: Vector3, n: int) -> void:
	if not on or _ships.size() >= 1:
		return
	drops += 1
	var node := MeshInstance3D.new()
	node.mesh = _ship()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	var side := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, randf() * TAU)
	_ships.append({"node": node, "t": 0.0, "at": at, "n": n, "done": false, "side": side})
	Sfx.play_at(&"boom", at + Vector3(0.0, 12.0, 0.0), 0.0, 0.5)
	_tick_ships(0.0)


func ship_up() -> bool:
	return not _ships.is_empty()


func _tick_ships(delta: float) -> void:
	for i in range(_ships.size() - 1, -1, -1):
		var s := _ships[i]
		s["t"] = float(s["t"]) + delta
		var t := float(s["t"])
		var at: Vector3 = s["at"]
		var side: Vector3 = s["side"]
		var node: MeshInstance3D = s["node"]
		var p: Vector3
		if t < 2.2:                                     # down and in
			var k := 1.0 - pow(1.0 - t / 2.2, 2.0)
			p = at + Vector3(0.0, lerpf(DROP_HIGH, DROP_LOW, k), 0.0) - side * 40.0 * (1.0 - k)
		elif t < 3.6:
			p = at + Vector3(0.0, DROP_LOW + sin(t * 5.0) * 0.15, 0.0)
			if not bool(s["done"]):
				s["done"] = true
				_land(at, int(s["n"]))
		else:
			var k := (t - 3.6) / 2.4
			p = at + Vector3(0.0, DROP_LOW + 30.0 * k * k, 0.0) + side * 50.0 * k * k
			if k >= 1.0:
				node.queue_free()
				_ships.remove_at(i)
				continue
		node.global_transform = Transform3D(Basis(Vector3.UP, atan2(-side.x, -side.z)), p)


func _land(at: Vector3, n: int) -> void:
	Spectacle.ring(at + Vector3(0.0, 0.15, 0.0), 8.0, Color(1.0, 0.3, 0.15), 0.7)
	FX.shake(0.35)
	var em := Game.enemies as EnemyManager
	if em == null:
		return
	for i in n:
		var p := at + Vector3((float(i) - 0.5 * float(n - 1)) * 2.6, 0.0, 1.5)
		var d := em.spawn(&"operative", p, true, true)
		if d == null:
			continue
		dropped.append(d)
		Spectacle.ring(p + Vector3(0.0, 0.2, 0.0), 2.6, Color(1.0, 0.45, 0.2), 0.5)
		FX.burst(p + Vector3(0.0, DROP_LOW * 0.5, 0.0), Color(1.0, 0.5, 0.25), 14, 3.0, 0.5, 14.0, 1.2)      # the drop streak


## The ship, one mesh, shading painted in.
func _ship() -> ArrayMesh:
	if _ship_mesh != null:
		return _ship_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := Color(0.34, 0.20, 0.42)
	var dark := Color(0.10, 0.08, 0.14)
	Twists._solid(st, Vector3(0.0, 0.0, 0.0), Vector3(3.6, 1.7, 7.6), hull, Vector2(0.7, 0.8))
	Twists._solid(st, Vector3(0.0, 0.35, -4.5), Vector3(2.4, 1.0, 2.0), hull * 1.2, Vector2(0.55, 0.5))
	Twists._solid(st, Vector3(0.0, 0.9, -4.2), Vector3(1.4, 0.35, 1.2), Color(0.45, 0.85, 1.0), Vector2(0.6, 0.6))
	for sx: float in [-1.0, 1.0]:
		Twists._solid(st, Vector3(sx * 3.1, 0.25, 0.6), Vector3(3.0, 0.3, 2.6), hull * 0.85, Vector2(0.9, 0.6))
		Twists._drum(st, Vector3(sx * 4.3, -0.7, 0.6), 1.05, 1.5, dark, 12, 0.85)
		Twists._box(st, Vector3(sx * 4.3, -0.82, 0.6), Vector3(1.4, 0.18, 1.4), Color(1.0, 0.55, 0.15))
		Twists._solid(st, Vector3(sx * 1.4, 1.2, 3.2), Vector3(0.25, 1.6, 1.5), hull * 1.1, Vector2(1.0, 0.4))
		Twists._box(st, Vector3(sx * 1.82, 0.0, -0.8), Vector3(0.08, 0.22, 4.0), Color(1.0, 0.18, 0.12))
	Twists._box(st, Vector3(0.0, -0.9, 0.6), Vector3(1.6, 0.12, 2.6), Color(1.0, 0.45, 0.15))
	Twists._box(st, Vector3(0.0, 0.2, 3.9), Vector3(2.2, 0.7, 0.2), Color(1.0, 0.6, 0.2))
	st.set_material(Twists._light())
	_ship_mesh = st.commit()
	return _ship_mesh


# --- a patrol arrives, a boss raises its dome ------------------------------------------------------------------------------------------------

## The patrol job's second patrol is flown in: the ship is seen over them from where the hero stands.
func _job_ship() -> void:
	var b := _board()
	if b == null or b.state != &"running" or StringName(str(b.active.get("type", ""))) != &"patrol":
		_jobkey = ""
		return
	var k := b._campaign()
	if k == null or k.state != &"active" or k.kind != &"kill_target" or k.step_index < 1:
		return
	var key := "%s|%d" % [str(b.active.get("id", 0)), k.step_index]
	if key == _jobkey:
		return
	_jobkey = key
	send_ship(k.pos, 0)
	Game.say("A DROP SHIP IS PUTTING DOWN THE SECOND PATROL", 3.0)


func _dome_watch() -> void:
	var b := _board()
	if b == null or (not b.take_over and not force) or b.state != &"running":
		return
	var k := b._campaign()
	if k == null or k.state != &"active" or k.kind != &"kill_target" or not is_instance_valid(k.target):
		return
	var t := k.target as Drone
	if t == null or str(k.step.get("target", "")) not in ["specialist", "boss"]:
		return
	arm_dome(t)


## A job's elite gets his dome (once).
static func arm_dome(t: Drone) -> void:
	if on and t.domes == 0 and not t.dome and Pulse.on:
		t.dome_at = DOME_AT
