class_name Spectacle
extends Node3D
## w149-play (design pillar "everything amped up"): what a HIT and a KILL look like at phone size. One pooled node for the whole game:
##   shards  glowing quantum splinters thrown out of a body (a kill: SHARDS_KILL, a hit: SHARDS_HIT), falling and fading
##   rings   a shock ring running out flat over the ground (a kill, a landing drop ship, a falling tower)
## Draws: one MultiMesh each, only while something of it is alive (nothing at rest). W149P_OLD=1: none of it (nor the rest of the w149-play combat changes).

const SHARDS := 96
const RINGS := 8
const SHARDS_KILL := 22
const SHARDS_HIT := 4
const GRAV := 16.0

static var on := OS.get_environment("W149P_OLD") != "1"
static var shatters := 0                  ## counters for the tests
static var hit_sprays := 0
static var rings_run := 0
static var _inst: Spectacle

var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _rmm: MultiMesh
var _rmmi: MultiMeshInstance3D
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _axis := PackedVector3Array()
var _life := PackedFloat32Array()
var _max := PackedFloat32Array()
var _size := PackedFloat32Array()
var _col := PackedColorArray()
var _floor := PackedFloat32Array()
var _next := 0
var _live := 0
var _rpos := PackedVector3Array()
var _rr := PackedFloat32Array()
var _rt := PackedFloat32Array()
var _rlife := PackedFloat32Array()
var _rcol := PackedColorArray()
var _rnext := 0
var _rlive := 0
var _rng := RandomNumberGenerator.new()


static func inst() -> Spectacle:
	if _inst == null or not is_instance_valid(_inst):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			return null
		_inst = Spectacle.new()
		_inst.name = "Spectacle"
		tree.root.add_child.call_deferred(_inst)
		_inst._build()
	return _inst


## A kill: the body bursts into shards flung along `dir`, and a ring runs out under it.
static func shatter(at: Vector3, dir: Vector3, color: Color, big := false, ground := INF) -> void:
	if not on:
		return
	var s := inst()
	if s == null:
		return
	shatters += 1
	var gy := ground if is_finite(ground) else at.y - 1.0
	s._spray(at, dir, color, SHARDS_KILL * (2 if big else 1), 9.0 if big else 7.0, 0.34 if big else 0.24, 0.85, gy)
	ring(Vector3(at.x, gy + 0.1, at.z), 5.5 if big else 3.2, color)


## A hit that did not kill: a few splinters knocked off along the shot.
static func spray(at: Vector3, dir: Vector3, color: Color) -> void:
	if not on:
		return
	var s := inst()
	if s == null:
		return
	hit_sprays += 1
	s._spray(at, dir, color, SHARDS_HIT, 6.0, 0.14, 0.35, at.y - 1.2)


static func ring(at: Vector3, radius: float, color: Color, life := 0.45) -> void:
	if not on:
		return
	var s := inst()
	if s == null:
		return
	rings_run += 1
	var i := s._rnext
	s._rnext = (i + 1) % RINGS
	s._rpos[i] = at
	s._rr[i] = radius
	s._rt[i] = life
	s._rlife[i] = life
	s._rcol[i] = color
	s._rlive = maxi(s._rlive, 1)
	s._tick(0.0)


func live() -> int:
	return _live + _rlive


func _build() -> void:
	var tet := SurfaceTool.new()
	tet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector3(0, 1.2, 0), Vector3(-0.5, -0.4, 0.45), Vector3(0.5, -0.4, 0.45), Vector3(0, -0.4, -0.6)]
	for f: Array in [[0, 1, 2, 1.0], [0, 2, 3, 0.75], [0, 3, 1, 0.55], [1, 3, 2, 0.4]]:
		for k in 3:
			var c := float(f[3])
			tet.set_color(Color(c, c, c))
			tet.add_vertex(v[int(f[k])])
	var m := _light(false)
	tet.set_material(m)
	_mm = _multi(tet.commit(), SHARDS)
	_mmi = _node(_mm)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 24
	for i in N:
		var a0 := TAU * float(i) / N
		var a1 := TAU * float(i + 1) / N
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		for q: Array in [[d0 * 0.7, 0.0], [d1 * 0.7, 0.0], [d1, 1.0], [d0 * 0.7, 0.0], [d1, 1.0], [d0, 1.0]]:
			st.set_color(Color(1, 1, 1, float(q[1])))
			st.add_vertex(q[0])
	st.set_material(_light(true))
	_rmm = _multi(st.commit(), RINGS)
	_rmmi = _node(_rmm)
	_pos.resize(SHARDS)
	_vel.resize(SHARDS)
	_axis.resize(SHARDS)
	_life.resize(SHARDS)
	_max.resize(SHARDS)
	_size.resize(SHARDS)
	_col.resize(SHARDS)
	_floor.resize(SHARDS)
	_rpos.resize(RINGS)
	_rr.resize(RINGS)
	_rt.resize(RINGS)
	_rlife.resize(RINGS)
	_rcol.resize(RINGS)


static func _light(ring_mesh: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ring_mesh:
		m.disable_receive_shadows = true
	return m


func _multi(mesh: ArrayMesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_color(i, Color(0, 0, 0, 0))
	return mm


func _node(mm: MultiMesh) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	n.custom_aabb = AABB(Vector3(-6000, -200, -6000), Vector3(12000, 2000, 12000))
	add_child(n)
	return n


func _spray(at: Vector3, dir: Vector3, color: Color, n: int, speed: float, size: float, life: float, ground: float) -> void:
	var d := dir
	d.y = 0.0
	d = d.normalized() if d.length() > 0.05 else Vector3.ZERO
	if Game.quality == 0:
		n = maxi(2, n * 2 / 3)
	for k in n:
		var i := _next
		_next = (i + 1) % SHARDS
		var r := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1.0), _rng.randf_range(-1, 1)).normalized()
		_pos[i] = at + r * 0.25
		_vel[i] = (r + d * 0.9 + Vector3(0, 0.45, 0)) * speed * _rng.randf_range(0.45, 1.0)
		_axis[i] = r.cross(Vector3.UP).normalized() if absf(r.y) < 0.99 else Vector3.RIGHT
		_max[i] = life * _rng.randf_range(0.65, 1.0)
		_life[i] = _max[i]
		_size[i] = size * _rng.randf_range(0.6, 1.4)
		_col[i] = color.lerp(Color(1, 1, 1), 0.6 if k % 3 == 0 else 0.0)
		_floor[i] = ground + 0.05
	_live = maxi(_live, 1)
	_tick(0.0)


func _process(delta: float) -> void:
	_tick(delta)


func _tick(delta: float) -> void:
	if _mm == null:
		return
	if _live > 0:
		_live = 0
		for i in SHARDS:
			if _life[i] <= 0.0:
				continue
			_life[i] -= delta
			if _life[i] <= 0.0:
				_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			_live += 1
			var v := _vel[i]
			v.y -= GRAV * delta
			var p := _pos[i] + v * delta
			if p.y < _floor[i]:
				p.y = _floor[i]
				v = Vector3(v.x * 0.5, absf(v.y) * 0.35, v.z * 0.5)
			_vel[i] = v
			_pos[i] = p
			var k := _life[i] / _max[i]
			_mm.set_instance_transform(i, Transform3D(Basis(_axis[i], (1.0 - k) * 11.0).scaled(Vector3.ONE * _size[i] * (0.35 + 0.65 * k)), p))
			_mm.set_instance_color(i, Color(_col[i].r, _col[i].g, _col[i].b, minf(1.0, k * 2.2)))
		_mmi.visible = _live > 0
	if _rlive > 0:
		_rlive = 0
		for i in RINGS:
			if _rt[i] <= 0.0:
				continue
			_rt[i] -= delta
			if _rt[i] <= 0.0:
				_rmm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			_rlive += 1
			var k := 1.0 - _rt[i] / _rlife[i]
			var r := lerpf(0.5, _rr[i], sqrt(k))
			_rmm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), _rpos[i]))
			_rmm.set_instance_color(i, Color(_rcol[i].r, _rcol[i].g, _rcol[i].b, 1.0 - k * k))
		_rmmi.visible = _rlive > 0
