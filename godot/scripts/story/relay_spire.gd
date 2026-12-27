extends Node3D
## w149-play: THE SET PIECE of story chapter 3, THE RELAY (preloaded by StoryRunner as RelaySpire). No other mission has any of it.
##   step 1 HACK     THE RELAY SPIRE stands over the node (27 m, open legs: the hero walks in under it); its three rings spin up and a beam climbs into the sky with the upload
##   step 2 HOLD     the VAEL EYE opens in the sky above it and watches; the spire is hijacked: every ZAP_EVERY s a bolt jumps from it to a Vael near its foot
##   step 3 CHIEF    the eye turns red; the chief stands at the foot of the spire
##   mission done    the spire overloads: fire climbs it, the rings tear off, the eye shatters and the mast TOPPLES across the street (the result card waits for it)
## All three steps stand on one spot (the later steps' positions are set to the hack node's). Draws while it stands: mast, rings, beam, eye, bolt. W149P_OLD=1: none of it.

const Twists := preload("res://scripts/missions/job_twists.gd")
const ID := "the_relay"
const TOP := 26.0
const RING_AT := [13.0, 17.0, 21.0]
const EYE_AT := 19.0
const ZAP_EVERY := 2.2
const ZAP_R := 40.0
const ZAP_SHARE := 0.45
const BOLT_SEG := 8
const FALL_AT := 1.6
const FALL_TIME := 1.8

static var zapped := 0                  ## bolts that hit (tests)
static var fallen := 0
static var looks := 0                   ## wide shots shown (tests)

## The spire stands over the hero's head: from his camera only its legs are seen. So its two moments are shown from down the street, a wide shot each: the eye opening, and the fall.
## The hero cannot be hurt meanwhile; after LOOK_KEEP s a tap on FIRE or JUMP hands the view back.
const LOOK_R := 36.0
const LOOK_MIN := 15.0                  ## m: with less open street than this no shot is taken
const LOOK_EYE := 2.6
const LOOK_KEEP := 0.8
var _look_t := 0.0
var _look_from := Vector3.INF
var _look_len := 0.0
var _looked := false

var runner: StoryRunner
var board: MissionBoard
var state: StringName = &"wait"         ## wait | stand | falling | down
var charge := 0.0
var angle := 0.0
var fall_dir := Vector3.RIGHT
var _mast: Node3D
var _rings: Array[Node3D] = []
var _rings_mi: MeshInstance3D
var _beam: MeshInstance3D
var _eye: MeshInstance3D
var _eye_mat: StandardMaterial3D
var _bolt: MultiMesh
var _bolt_i: MultiMeshInstance3D
var _bolt_t := 0.0
var _zap_t := 1.0
var _t := 0.0
var _eye_k := 0.0
var _placed_steps := false


func setup(r: StoryRunner) -> void:
	runner = r
	board = r.board
	top_level = true


func standing() -> bool:
	return state == &"stand"


func eye_open() -> bool:
	return _eye != null and _eye.visible


func _process(delta: float) -> void:
	_t += delta
	_tick_bolt(delta)
	_tick_look(delta)
	if state == &"falling" or state == &"down":
		_tick_fall(delta)
		return
	var k := board._campaign() if is_instance_valid(board) else null
	if k == null or runner == null or runner.running_id != ID:
		if state != &"wait" or _t > 3.0:
			queue_free()                                   # the mission was dropped
		return
	if k.state != &"active":
		return
	if state == &"wait":
		_stand(k)
		return
	var i := k.step_index
	charge = clampf(k.progress, 0.0, 1.0) if i == 0 else 1.0
	for n in _rings.size():
		_rings[n].rotate_y(delta * (0.3 + 3.5 * charge) * (1.0 if n % 2 == 0 else -1.0))
		_rings[n].position.y = RING_AT[n] + sin(_t * 2.0 + n * 2.1) * 0.4 * charge
	_beam.scale = Vector3(1.0 + 0.3 * sin(_t * 9.0) * charge, maxf(0.02, charge), 1.0 + 0.3 * sin(_t * 9.0) * charge)
	_eye_k = move_toward(_eye_k, 1.0 if i >= 1 else 0.0, delta * 0.9)
	if i == 1 and not _looked:
		_looked = true
		_look(LOOK_EYE)
	_tick_eye(i)
	if i == 1:
		_zap_t -= delta
		if _zap_t <= 0.0:
			_zap_t = ZAP_EVERY
			_zap(k)


## The spire goes up over the node of the first step; the later steps are fought at its foot.
func _stand(k: CampaignRunner) -> void:
	if not k.pos.is_finite():
		return
	state = &"stand"
	global_position = Vector3(k.pos.x, k._ground(k.pos.x, k.pos.z), k.pos.z)
	for n in range(k.step_index + 1, k.steps.size()):
		k.steps[n]["pos"] = global_position
	_placed_steps = true
	_build()
	var pl := Game.player as Node3D
	if pl != null and is_instance_valid(pl):
		var d := global_position - pl.global_position
		d.y = 0.0
		if d.length() > 1.0:
			fall_dir = Vector3(-d.z, 0.0, d.x).normalized()
	Spectacle.ring(global_position + Vector3(0.0, 0.2, 0.0), 14.0, Color(0.7, 0.3, 1.0), 0.9)


func _build() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.30, 0.30, 0.42)
	var vael := Color(0.55, 0.20, 0.85)
	var Tower := load("res://scripts/missions/fuel_tower.gd")
	for i in 4:                                                          # four legs, wide apart, meeting high up
		var a := TAU * (float(i) + 0.5) / 4.0
		var foot := Vector3(cos(a), 0.0, sin(a)) * 6.0
		var knee := Vector3(cos(a), 0.0, sin(a)) * 2.4 + Vector3(0.0, 8.0, 0.0)
		var neck := Vector3(cos(a), 0.0, sin(a)) * 0.9 + Vector3(0.0, 16.0, 0.0)
		Tower._strut(st, foot, knee, 0.55, steel)
		Tower._strut(st, knee, neck, 0.38, steel * 1.15)
		var b := TAU * (float(i) + 1.5) / 4.0
		Tower._strut(st, knee, Vector3(cos(b), 0.0, sin(b)) * 2.4 + Vector3(0.0, 8.0, 0.0), 0.2, vael)
		Twists._solid(st, foot + Vector3(0.0, 0.35, 0.0), Vector3(1.5, 0.7, 1.5), Color(0.16, 0.14, 0.22), Vector2(0.7, 0.7), -a)
		Twists._box(st, foot + Vector3(0.0, 0.9, 0.0), Vector3(0.45, 0.45, 0.45), Color(0.9, 0.45, 1.0))
	Twists._drum(st, Vector3(0.0, 8.0, 0.0), 0.75, 16.0, steel, 8, 0.4)
	for h: float in [9.5, 12.0, 15.0, 19.0, 23.0]:
		Twists._drum(st, Vector3(0.0, h, 0.0), 0.95, 0.3, Color(0.9, 0.45, 1.0), 8)
	Twists._drum(st, Vector3(0.0, 24.0, 0.0), 1.7, 0.7, vael, 10, 1.2)
	Twists._solid(st, Vector3(0.0, TOP, 0.0), Vector3(1.6, 2.2, 1.6), Color(1.0, 0.55, 1.0), Vector2(0.1, 0.1), 0.6)
	st.set_material(Twists._light())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mast = Node3D.new()
	_mast.add_child(mi)
	add_child(_mast)
	for n in RING_AT.size():                                             # the three rings (one shared mesh)
		var ring := Node3D.new()
		ring.position.y = RING_AT[n]
		var rm := MeshInstance3D.new()
		rm.mesh = _ring_mesh() if n == 0 else (_rings[0].get_child(0) as MeshInstance3D).mesh
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rm.scale = Vector3.ONE * (1.0 - 0.18 * float(n))
		ring.add_child(rm)
		_mast.add_child(ring)
		_rings.append(ring)
	var bt := SurfaceTool.new()
	bt.begin(Mesh.PRIMITIVE_TRIANGLES)
	Twists._drum(bt, Vector3(0.0, TOP, 0.0), 0.7, 60.0, Color(0.85, 0.4, 1.0), 8, 0.2)
	var bm := Spectacle._light(false)
	bm.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	bt.set_material(bm)
	_beam = MeshInstance3D.new()
	var bmesh := bt.commit()
	_beam.mesh = bmesh
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.scale.y = 0.02
	_beam.position.y = 0.0
	add_child(_beam)


func _ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var a := TAU * float(i) / 14.0
		Twists._solid(st, Vector3(cos(a), 0.0, sin(a)) * 5.6, Vector3(0.45, 0.6, 2.0), Color(0.62, 0.25, 0.9) if i % 2 == 0 else Color(0.25, 0.22, 0.35), Vector2.ONE, -a)
		if i % 2 == 0:
			Twists._box(st, Vector3(cos(a), 0.0, sin(a)) * 5.95, Vector3(0.3, 0.3, 0.3), Color(1.0, 0.75, 1.0))
	st.set_material(Twists._light())
	return st.commit()


## A wide shot of the spire for `secs`, from the direction with the longest open street (side on to the fall).
func _look(secs: float) -> void:
	var pl := Game.player as Player
	if pl == null or not is_instance_valid(pl) or pl.camera_rig == null or pl.vehicle != null or Game.state == &"dead" or InteriorGameplay.active:
		return
	var space := get_world_3d().direct_space_state
	var top := global_position + Vector3(0.0, 11.0, 0.0)
	var best := -1.0
	for i in 24:
		var a := TAU * float(i) / 24.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var want := global_position + d * LOOK_R + Vector3(0.0, 3.2, 0.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, want, Game.L_WORLD))
		var low := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 3.2, 0.0), want, Game.L_WORLD))
		var free := LOOK_R
		for h: Dictionary in [hit, low]:
			if not h.is_empty():
				free = minf(free, Vector2(h["position"].x - global_position.x, h["position"].z - global_position.z).length() - 1.5)
		var score := free + 5.0 * absf(d.cross(fall_dir).y)
		if free >= LOOK_MIN and score > best:
			best = score
			_look_from = global_position + d * free + Vector3(0.0, 3.2, 0.0)
	if best < 0.0:
		return
	looks += 1
	add_to_group(&"wide_shot")
	_look_t = secs
	_look_len = secs
	pl.invuln = maxf(pl.invuln, secs + 0.6)


func looking() -> bool:
	return _look_t > 0.0


func _end_look(pl: Player) -> void:
	_look_t = 0.0
	if is_in_group(&"wide_shot"):
		remove_from_group(&"wide_shot")
	if pl != null:
		pl.camera_rig.cine_clear()


func _tick_look(delta: float) -> void:
	if _look_t <= 0.0:
		return
	_look_t -= delta
	var pl := Game.player as Player
	if pl == null or not is_instance_valid(pl) or pl.camera_rig == null:
		_end_look(null)
		return
	if Game.state != &"play" and state == &"stand":                   # a menu, a death: the view is not ours
		_look_t = 0.0
	if _look_t <= 0.0 or (_look_len - _look_t > LOOK_KEEP and (Input.is_action_just_pressed(&"fire") or Input.is_action_just_pressed(&"jump"))):
		_end_look(pl)
		return
	var away := _look_from - global_position
	away.y = 0.0
	var k := smoothstep(0.0, 1.0, 1.0 - _look_t / _look_len)
	var cam := _look_from - away.normalized() * 3.0 * k                  # a slow push in
	var at := global_position + Vector3(0.0, 11.0, 0.0)
	if state != &"stand":                                                # the view follows the mast down
		at = global_position + (fall_dir * 9.0 * angle + Vector3(0.0, 12.0 - 5.0 * angle, 0.0))
	pl.camera_rig.cine_set(Transform3D(Basis.looking_at(at - cam, Vector3.UP), cam), clampf(88.0 + (LOOK_R - away.length()) * 0.9, 88.0, 108.0))


## The Vael eye: a lidded iris of light, 15 m wide.
func _eye_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var band := func(rx: float, ry: float, ix: float, iy: float, a: float) -> void:
		for i in 36:
			var t0 := TAU * float(i) / 36.0
			var t1 := TAU * float(i + 1) / 36.0
			for q: Array in [[Vector3(cos(t0) * ix, sin(t0) * iy, 0), 0.25 * a], [Vector3(cos(t0) * rx, sin(t0) * ry, 0), a], [Vector3(cos(t1) * rx, sin(t1) * ry, 0), a],
					[Vector3(cos(t0) * ix, sin(t0) * iy, 0), 0.25 * a], [Vector3(cos(t1) * rx, sin(t1) * ry, 0), a], [Vector3(cos(t1) * ix, sin(t1) * iy, 0), 0.25 * a]]:
				st.set_color(Color(1, 1, 1, float(q[1])))
				st.add_vertex(q[0])
	band.call(8.0, 4.4, 7.2, 3.7, 1.0)          # the lid
	band.call(3.3, 3.3, 2.2, 2.2, 1.0)          # the iris
	band.call(2.2, 2.2, 1.1, 1.6, 0.35)
	band.call(0.7, 2.0, 0.05, 0.1, 1.0)         # the slit
	for i in 12:                                # rays
		var a := TAU * float(i) / 12.0
		var d := Vector3(cos(a), sin(a) * 0.62, 0.0)
		var s := Vector3(-sin(a), cos(a), 0.0) * 0.22
		for q: Array in [[d * 8.6 - s, 0.9], [d * 8.6 + s, 0.9], [d * 11.5, 0.0]]:
			st.set_color(Color(1, 1, 1, float(q[1])))
			st.add_vertex(q[0])
	return st.commit()


func _tick_eye(step: int) -> void:
	if _eye == null:
		if _eye_k <= 0.0:
			return
		_eye = MeshInstance3D.new()
		_eye_mat = Spectacle._light(false)
		_eye.mesh = _eye_mesh()
		_eye.material_override = _eye_mat
		_eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eye.top_level = true
		add_child(_eye)
		Sfx.play_at(&"boom", global_position + Vector3(0.0, EYE_AT, 0.0), 4.0, 0.35)
		FX.shake(0.5)
		Game.say("THE HIVE IS WATCHING YOU THROUGH THE SPIRE", 3.5)
	_eye.visible = _eye_k > 0.01
	var pl := Game.player as Node3D
	var at := global_position + Vector3(0.0, EYE_AT, 0.0)
	var yaw := 0.0
	var size := 0.9
	if _look_t > 0.0:                                             # in the wide shot it hangs high over the spire and looks into the lens
		yaw = atan2(_look_from.x - at.x, _look_from.z - at.z)
	elif pl != null and is_instance_valid(pl):
		var d := pl.global_position - at
		yaw = atan2(d.x, d.z)
		var away := Vector2(d.x, d.z).length()                # it hangs where the phone's camera can see it: lower and smaller the nearer the hero stands
		at.y = global_position.y + clampf(3.0 + away * 0.36, 8.0, EYE_AT)
		size = clampf(away / 30.0, 0.42, 0.9)
	var open := _eye_k * (1.0 if fmod(_t, 4.3) > 0.16 else 0.15)          # it blinks
	_eye.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(size, maxf(open, 0.05) * size, size)), at + Vector3(sin(yaw), 0.0, cos(yaw)) * 2.0)
	_eye_mat.albedo_color = (Color(1.0, 0.18, 0.2) if step >= 2 else Color(0.78, 0.4, 1.0)) * Color(1, 1, 1, 0.8 * _eye_k)


## The hijacked spire strikes a Vael near its foot.
func _zap(k: CampaignRunner) -> void:
	var best: Drone = null
	var bd := ZAP_R
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Drone
		if e == null or e.dead or not e.active or e.friendly or not e.aware:
			continue
		var d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if d < bd:
			bd = d
			best = e
	if best == null:
		_zap_t = 0.4
		return
	zapped += 1
	var to := best.center()
	_show_bolt(global_position + Vector3(0.0, RING_AT[0], 0.0), to)
	best.damage(best.max_hp * ZAP_SHARE)
	Spectacle.ring(Vector3(to.x, to.y - best.center_y + 0.15, to.z), 4.0, Color(0.8, 0.5, 1.0), 0.4)
	FX.burst(to, Color(0.85, 0.6, 1.0), 16, 9.0, 0.4, 4.0, 1.2)
	Sfx.play_at(&"hit", to, 4.0, 0.4)


func _show_bolt(a: Vector3, b: Vector3) -> void:
	if _bolt == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Twists._box(st, Vector3.ZERO, Vector3.ONE, Color(0.9, 0.75, 1.0))
		st.set_material(Spectacle._light(false))
		_bolt = MultiMesh.new()
		_bolt.transform_format = MultiMesh.TRANSFORM_3D
		_bolt.mesh = st.commit()
		_bolt.instance_count = BOLT_SEG
		_bolt_i = MultiMeshInstance3D.new()
		_bolt_i.multimesh = _bolt
		_bolt_i.top_level = true
		_bolt_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bolt_i.custom_aabb = AABB(Vector3(-6000, -200, -6000), Vector3(12000, 2000, 12000))
		add_child(_bolt_i)
	var prev := a
	for i in BOLT_SEG:
		var p := a.lerp(b, float(i + 1) / BOLT_SEG)
		if i < BOLT_SEG - 1:
			p += Vector3(randf_range(-1.4, 1.4), randf_range(-0.9, 0.9), randf_range(-1.4, 1.4))
		_bolt.set_instance_transform(i, SquadTactics._beam(prev, p, 0.28))
		prev = p
	_bolt_i.visible = true
	_bolt_t = 0.22


func _tick_bolt(delta: float) -> void:
	if _bolt_t > 0.0:
		_bolt_t -= delta
		_bolt_i.visible = _bolt_t > 0.0


## The mission is won: the spire overloads and comes down.
func overload() -> void:
	if state != &"stand":
		return
	state = &"falling"
	_t = 0.0
	angle = 0.0
	ResultCard.hold = FALL_AT + FALL_TIME + 1.2
	_look(FALL_AT + FALL_TIME + 0.9)
	Game.say("THE SPIRE OVERLOADS!", 2.5)


func _tick_fall(delta: float) -> void:
	if state == &"down":
		if _t > 14.0:
			queue_free()
		return
	var before := _t - delta
	var base := global_position
	var n := 0
	for c: Array in [[0.05, 8.0], [0.4, 13.0], [0.75, 17.0], [1.1, 24.0]]:
		if before < float(c[0]) and _t >= float(c[0]):
			var at := base + Vector3(0.0, float(c[1]), 0.0)
			FX.blast(at, 7.0, Color(0.75, 0.35, 1.0), 0.6, FX.ExplosionPool.STYLE_QUANTUM)
			Spectacle.shatter(at, Vector3.ZERO, Color(0.85, 0.55, 1.0), true, base.y)
			Sfx.play_at(&"boom", at, 2.0, 0.9)
			FX.shake(0.6)
		n += 1
	if _eye != null and _eye.visible and _t >= 1.0:
		var at := _eye.global_position
		for off: float in [-5.0, 0.0, 5.0]:
			Spectacle.shatter(at + _eye.global_basis.x.normalized() * off, Vector3.ZERO, Color(1.0, 0.3, 0.5), true, base.y)
		_eye.visible = false
	_beam.visible = _t < 0.8
	for r in _rings.size():                                       # the rings tear off and drop
		_rings[r].rotate_y(delta * 9.0)
		_rings[r].position.y = maxf(1.0, _rings[r].position.y - delta * delta * 0.0 - maxf(0.0, _t - 0.4 - 0.2 * r) * 22.0 * delta)
	if _t < FALL_AT:
		return
	var k := clampf((_t - FALL_AT) / FALL_TIME, 0.0, 1.0)
	angle = PI * 0.5 * 0.96 * k * k
	_mast.basis = Basis(Vector3.UP.cross(fall_dir).normalized(), angle)
	if k >= 1.0:
		state = &"down"
		_t = 0.0
		fallen += 1
		for s: float in [6.0, 14.0, 22.0]:
			var at := base + fall_dir * s + Vector3(0.0, 0.8, 0.0)
			FX.blast(at, 8.0, Color(0.75, 0.35, 1.0), 0.7, FX.ExplosionPool.STYLE_QUANTUM, 4.0)
			if Breakables.current != null:
				Breakables.current.blast(at, 8.0)
		Game.explode(base + fall_dir * 14.0 + Vector3(0.0, 1.0, 0.0), 14.0, {"enemy_dmg": 400.0, "car_dmg": 200.0, "player_dmg": 0.0, "color": Color(0.7, 0.4, 1.0)})
		Spectacle.ring(base + Vector3(0.0, 0.25, 0.0), 34.0, Color(0.8, 0.55, 1.0), 1.1)
		FX.shake(1.0)
		GameFeel.fire(&"slam")
		Sfx.play_at(&"boom", base, 6.0, 0.5)
