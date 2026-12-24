extends Node3D
## w149-play (preloaded by JobTwists as JobLandmarks): a job kind is told apart by one LARGE thing in the world, read without a word. All are extra (no goal changes), one or two draws each:
##   stealth   the guards' SIGHT ZONES lie lit on the street (the true radius they see, white; amber when one is looking; red when he searches), each with a sweeping beam
##   hack      a DISH on a mast over the node: it turns and its eight lamps light one by one with the upload, a beam at the top once all are lit
##   defend    THE CORE to be held: a tall turning crystal under a shield dome
##   arena     THE ARENA: a ring of twelve pylons closes round the ground, one lights for each twelfth of the fight
##   bounty    the MARK is under a hunter drone's spotlight: a ship hangs over him with a beam down, seen from far off
## W149P_OLD=1: none of it.

const Twists := preload("res://scripts/missions/job_twists.gd")
const ARENA_R := 20.0
const PYLONS := 12
const LAMPS := 8

var kind: StringName = &""              ## what stands now (tests): sight | dish | core | arena | spot
var lit := 0                            ## lamps / pylons lit (tests)
var zones := 0                          ## sight zones drawn (tests)
var _zones: MultiMesh
var _zones_i: MultiMeshInstance3D
var _main: MeshInstance3D
var _spin: Node3D
var _spin_mi: MeshInstance3D
var _lamps: MultiMesh
var _lamps_i: MultiMeshInstance3D
var _t := 0.0
static var _cache := {}


func _ready() -> void:
	top_level = true


func clear() -> void:
	kind = &""
	lit = 0
	zones = 0
	for n: Node3D in [_zones_i, _main, _spin, _lamps_i]:
		if n != null:
			n.visible = false


## Called every physics frame by JobTwists while a Mission Board job runs.
func tick(delta: float, t: StringName, k: CampaignRunner) -> void:
	_t += delta
	var want := &""
	if t == &"stealth" and k.kind == &"sneak":
		want = &"sight"
	elif t == &"hack" and k.kind == &"hack":
		want = &"dish"
	elif t == &"defend" and k.kind == &"defend":
		want = &"core"
	elif t == &"arena" and k.kind == &"survive":
		want = &"arena"
	elif t == &"bounty" and k.kind == &"kill_target" and is_instance_valid(k.target):
		want = &"spot"
	if want == &"":
		if kind != &"":
			clear()
		return
	if want != kind:
		clear()
		kind = want
		_stand(want, k)
	match kind:
		&"sight":
			_tick_sight(k)
		&"dish":
			_light(clampf(k.progress, 0.0, 1.0), LAMPS)
			_spin.rotate_y(delta * (0.4 + 2.6 * k.progress))
		&"core":
			_spin.rotate_y(delta * 1.2)
			_spin.position.y = 3.4 + sin(_t * 2.2) * 0.35
		&"arena":
			_light(clampf(k.progress, 0.0, 1.0), PYLONS)
		&"spot":
			var at := (k.target as Node3D).global_position
			_main.global_position = Vector3(at.x, k._ground(at.x, at.z), at.z)
			_main.rotation.y = _t * 0.5


func _light(f: float, n: int) -> void:
	var want := clampi(int(floor(f * n + 0.001)), 0, n)
	if want == lit and _lamps_i.visible:
		return
	lit = want
	_lamps_i.visible = true
	for i in n:
		_lamps.set_instance_color(i, Color(0.3, 1.0, 0.65) if i < want else Color(0.35, 0.10, 0.12))


func _mesh_node() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	return mi


func _multi(mesh: Mesh, n: int) -> Array:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.top_level = true
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-6000, -200, -6000), Vector3(12000, 2000, 12000))
	add_child(i)
	return [mm, i]


func _stand(want: StringName, k: CampaignRunner) -> void:
	var at := Vector3(k.pos.x, k._ground(k.pos.x, k.pos.z), k.pos.z) if k.pos.is_finite() else Vector3.ZERO
	if _main == null:
		_main = _mesh_node()
		add_child(_main)
		_spin = Node3D.new()
		_spin.top_level = true
		add_child(_spin)
		_spin_mi = MeshInstance3D.new()
		_spin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spin.add_child(_spin_mi)
	if _lamps_i != null:
		_lamps_i.queue_free()
		_lamps_i = null
	match want:
		&"sight":
			if _zones == null:
				var m := _multi(_cached(&"zone"), 6)
				_zones = m[0]
				_zones_i = m[1]
		&"dish":
			_main.mesh = _cached(&"mast")
			_main.global_position = at
			_main.visible = true
			_spin_mi.mesh = _cached(&"dish")
			_spin.global_position = at + Vector3(0.0, 5.9, 0.0)
			_spin.visible = true
			_make_lamps(_cached(&"lamp"), LAMPS, at, 2.6, 0.0)
		&"core":
			_main.mesh = _cached(&"dome")
			_main.global_position = at
			_main.visible = true
			_spin_mi.mesh = _cached(&"crystal")
			_spin.global_position = at + Vector3(0.0, 3.4, 0.0)
			_spin.visible = true
		&"arena":
			_main.mesh = _cached(&"posts")
			_main.global_position = at
			_main.rotation = Vector3.ZERO
			_main.visible = true
			_make_lamps(_cached(&"flame"), PYLONS, at, ARENA_R, 4.6)
		&"spot":
			_main.mesh = _cached(&"spot")
			_main.visible = true
	Spectacle.ring(at + Vector3(0.0, 0.2, 0.0), ARENA_R if want == &"arena" else 8.0, Color(0.4, 0.9, 1.0), 0.8)


func _make_lamps(mesh: Mesh, n: int, at: Vector3, r: float, h: float) -> void:
	var m := _multi(mesh, n)
	_lamps = m[0]
	_lamps_i = m[1]
	lit = -1
	for i in n:
		var a := TAU * float(i) / float(n)
		_lamps.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a), at + Vector3(cos(a) * r, h, sin(a) * r)))


func _tick_sight(k: CampaignRunner) -> void:
	var n := 0
	var mult := Weather.sight_mult()
	for d: Drone in k._sneak_foes:
		if n >= _zones.instance_count or not is_instance_valid(d) or d.dead or not d.active:
			continue
		var r := d.aware_dist * mult
		var at := d.global_position
		at.y = k._ground(at.x, at.z) + 0.12
		_zones.set_instance_transform(n, Transform3D(Basis(Vector3.UP, _t * 1.6 + float(n) * 2.1).scaled(Vector3(r, 1.0, r)), at))
		var col := Color(1.0, 0.12, 0.08) if d.aware or d.search_t > 0.0 else (Color(1.0, 0.45, 0.05) if d.suspicion > 0.05 else Color(1.0, 0.82, 0.12))
		_zones.set_instance_color(n, col)
		n += 1
	zones = n
	_zones.visible_instance_count = n
	_zones_i.visible = n > 0


static func _glow(alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	return m


static func _quad(st: SurfaceTool, v: Array, al: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(1.0, 1.0, 1.0, float(al[i])))
		st.add_vertex(v[i])


static func _cached(key: StringName) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := Twists._light()
	var steel := Color(0.34, 0.38, 0.46)
	match key:
		&"zone":                                    # radius 1: a faint floor, a bright rim, a sweeping wedge and its upright blade of light
			const N := 40
			for i in N:
				var t0 := TAU * float(i) / N
				var t1 := TAU * float(i + 1) / N
				var a := Vector3(cos(t0), 0.0, sin(t0))
				var b := Vector3(cos(t1), 0.0, sin(t1))
				_quad(st, [Vector3.ZERO, a * 0.86, b * 0.86, Vector3.ZERO], [0.1, 0.3, 0.3, 0.1])
				_quad(st, [a * 0.86, a, b, b * 0.86], [1.0, 1.0, 1.0, 1.0])
				_quad(st, [a, b, b + Vector3(0.0, 1.5, 0.0), a + Vector3(0.0, 1.5, 0.0)], [0.6, 0.6, 0.0, 0.0])          # a low wall of light: a flat ring is a sliver at the camera's height
				if i < 6:
					_quad(st, [Vector3.ZERO, a, b, Vector3.ZERO], [0.3, 0.32, 0.32 if i > 0 else 0.6, 0.3])
			_quad(st, [Vector3.ZERO, Vector3(1.0, 0.0, 0.0), Vector3(1.0, 0.55, 0.0), Vector3(0.0, 2.6, 0.0)], [0.5, 0.35, 0.0, 0.0])
			mat = Spectacle._light(false)
		&"mast":
			Twists._solid(st, Vector3(0.0, 0.3, 0.0), Vector3(2.2, 0.6, 2.2), Color(0.14, 0.16, 0.2), Vector2(0.7, 0.7))
			Twists._drum(st, Vector3(0.0, 0.6, 0.0), 0.4, 5.1, steel, 10, 0.24)
			for h: float in [1.6, 3.0, 4.4]:
				Twists._drum(st, Vector3(0.0, h, 0.0), 0.62 - h * 0.04, 0.22, Color(0.2, 1.0, 0.6), 10)
		&"dish":                                    # a bowl tipped up, its feed on three struts
			const N := 18
			var tilt := Basis(Vector3.RIGHT, -0.85)
			for i in N:
				var t0 := TAU * float(i) / N
				var t1 := TAU * float(i + 1) / N
				for band: Array in [[0.0, 0.0, 1.8, 0.45, 0.5], [1.8, 0.45, 3.2, 1.35, 0.85]]:
					var p := [Vector3(cos(t0) * float(band[0]), float(band[1]), sin(t0) * float(band[0])), Vector3(cos(t0) * float(band[2]), float(band[3]), sin(t0) * float(band[2])),
							Vector3(cos(t1) * float(band[2]), float(band[3]), sin(t1) * float(band[2])), Vector3(cos(t1) * float(band[0]), float(band[1]), sin(t1) * float(band[0]))]
					var shade := float(band[4]) * (0.75 + 0.25 * cos(t0))
					for q: int in [0, 1, 2, 0, 2, 3]:
						st.set_color(Color(shade * 0.75, shade * 0.85, shade))
						st.add_vertex(tilt * p[q])
				Twists._box(st, tilt * Vector3(cos(t0) * 3.2, 1.38, sin(t0) * 3.2), Vector3(0.22, 0.22, 0.22), Color(0.25, 1.0, 0.65))
			Twists._box(st, tilt * Vector3(0.0, 1.9, 0.0), Vector3(0.5, 0.5, 0.5), Color(1.0, 0.85, 0.3))
			for i in 3:
				var a := TAU * float(i) / 3.0
				load("res://scripts/missions/fuel_tower.gd")._strut(st, tilt * Vector3(cos(a) * 2.6, 1.0, sin(a) * 2.6), tilt * Vector3(0.0, 1.9, 0.0), 0.1, steel)
		&"lamp":
			Twists._solid(st, Vector3(0.0, 0.25, 0.0), Vector3(0.6, 0.5, 0.6), Color.WHITE, Vector2(0.7, 0.7))
			Twists._solid(st, Vector3(0.0, 1.25, 0.0), Vector3(0.28, 1.5, 0.28), Color.WHITE, Vector2(0.4, 0.4))
		&"crystal":
			var top := Vector3(0.0, 2.6, 0.0)
			var bot := Vector3(0.0, -2.2, 0.0)
			for i in 6:
				var a := TAU * float(i) / 6.0
				var b := TAU * float(i + 1) / 6.0
				var p := Vector3(cos(a), 0.0, sin(a)) * 1.25
				var q := Vector3(cos(b), 0.0, sin(b)) * 1.25
				var k := 0.55 + 0.45 * float(i % 3) * 0.5
				for v: Array in [[top, p, q, 1.0], [bot, q, p, 0.6]]:
					for j in 3:
						st.set_color(Color(0.25, 0.95, 1.0) * (float(v[3]) * k + (0.45 if j == 0 else 0.0)))
						st.add_vertex(v[j])
			for i in 3:                                 # three shards in orbit
				var a := TAU * float(i) / 3.0
				Twists._solid(st, Vector3(cos(a) * 2.3, -0.4, sin(a) * 2.3), Vector3(0.4, 1.3, 0.4), Color(0.6, 1.0, 1.0), Vector2(0.15, 0.15), -a)
		&"dome":
			const S := 28
			var rings := [[5.0, 0.0], [4.7, 1.9], [3.6, 3.6], [1.9, 4.8], [0.05, 5.2]]
			for i in S:
				var t0 := TAU * float(i) / S
				var t1 := TAU * float(i + 1) / S
				for j in rings.size() - 1:
					var p := func(r: Array, t: float) -> Vector3: return Vector3(cos(t) * float(r[0]), float(r[1]) * 1.35, sin(t) * float(r[0]))
					var al := 0.42 if i % 4 == 0 else 0.1
					_quad(st, [p.call(rings[j], t0), p.call(rings[j], t1), p.call(rings[j + 1], t1), p.call(rings[j + 1], t0)], [al if j > 0 else 0.6, al if j > 0 else 0.6, al, al])
			mat = Spectacle._light(false)
			mat.albedo_color = Color(0.3, 0.85, 1.0, 0.8)
		&"posts":
			for i in PYLONS:
				var a := TAU * float(i) / PYLONS
				var p := Vector3(cos(a) * ARENA_R, 0.0, sin(a) * ARENA_R)
				Twists._solid(st, p + Vector3(0.0, 2.2, 0.0), Vector3(1.0, 4.4, 1.0), Color(0.30, 0.20, 0.42), Vector2(0.5, 0.5), -a)
				Twists._box(st, p + Vector3(0.0, 0.2, 0.0), Vector3(1.6, 0.4, 1.6), Color(0.12, 0.10, 0.18))
				var b := TAU * float(i + 1) / PYLONS                       # the rail of light to the next post
				var q := Vector3(cos(b) * ARENA_R, 0.0, sin(b) * ARENA_R)
				for h: float in [0.9, 2.6]:
					load("res://scripts/missions/fuel_tower.gd")._strut(st, p + Vector3(0.0, h, 0.0), q + Vector3(0.0, h, 0.0), 0.09, Color(0.95, 0.3, 0.85))
		&"flame":
			Twists._solid(st, Vector3(0.0, 0.5, 0.0), Vector3(0.9, 1.1, 0.9), Color.WHITE, Vector2(0.1, 0.1))
		&"spot":                                    # over the mark: a hunter ship high up, its cone of light down to him
			const S := 16
			for i in S:
				var t0 := TAU * float(i) / S
				var t1 := TAU * float(i + 1) / S
				var a := Vector3(cos(t0), 0.0, sin(t0))
				var b := Vector3(cos(t1), 0.0, sin(t1))
				_quad(st, [a * 3.0, b * 3.0, b * 0.6 + Vector3(0, 18, 0), a * 0.6 + Vector3(0, 18, 0)], [0.55, 0.55, 0.08, 0.08])
				_quad(st, [a * 2.6, a * 3.2, b * 3.2, b * 2.6], [0.9, 0.9, 0.9, 0.9])
				_quad(st, [a * 2.4 + Vector3(0, 18.6, 0), b * 2.4 + Vector3(0, 18.6, 0), Vector3(0, 19.6, 0), Vector3(0, 19.6, 0)], [1.0, 1.0, 1.0, 1.0])
			mat = Spectacle._light(false)
			mat.albedo_color = Color(1.0, 0.75, 0.2, 0.8)
	st.set_material(mat)
	var mesh := st.commit()
	if key == &"zone" or key == &"lamp" or key == &"flame":
		(mat as StandardMaterial3D).vertex_color_use_as_albedo = true
	_cache[key] = mesh
	return mesh
