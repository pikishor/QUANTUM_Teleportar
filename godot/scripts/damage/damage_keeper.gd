class_name DamageKeeper
extends Node3D
## w150-fire: draws and keeps what DamageLedger recorded. The nearest marks of the record (the same shader as the fresh ones: ONE MultiMesh), the rubble lying at the foot of the breaches and round
## the craters (ONE MultiMesh of broken pieces, no collision, so it never blocks a door or an objective) and the burnt-out wrecks of the nearest places (each one merged mesh: one draw).
## It saves the record a few seconds after a change, on pause and on quit, puts the broken props back after NEW GAME / CONTINUE / a respawn reset them, and repairs the city on request.

const MARKS := [90, 180, 320, 700]     ## kept marks drawn per tier (LOW, MED, HIGH, ULTRA)
const RUBBLE := [60, 130, 240, 600]
const HUSKS := [2, 4, 6, 12]
const RANGE := 130.0
const HUSK_FAR := 38.0
const SMALL_RANGE := 55.0              ## bullet marks and chips are left out beyond this (the simplified far view)
const REFRESH := 0.5
const SAVE_AFTER := 4.0

static var current: DamageKeeper = null
static var _mesh_cache: Dictionary = {}
static var _husk_mat: ShaderMaterial
static var _rubble_mesh: ArrayMesh

var drawn_marks := 0
var drawn_rubble := 0
var husks: Array[Node3D] = []
var _husk_key: Array = []
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _rmm: MultiMesh
var _rnode: MultiMeshInstance3D
var _t := 0.0
var _seen := -1
var _dirty_t := -1.0
var _saved_rev := -1
var _was_paused := false
var _slots: Array[int] = []            ## TrafficField slots of the husks


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	flush()
	_release_slots()
	if current == self:
		current = null
		FireFx.drop()


func _ready() -> void:
	name = &"DamageKeeper"
	process_mode = Node.PROCESS_MODE_ALWAYS
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = BlastMarks.SHADER
	quad.material = mat
	_mm = _multi(quad, MARKS[3])
	_node = _inst(_mm, "Kept")
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.roughness = 0.95
	var mesh := rubble_mesh()
	mesh.surface_set_material(0, rm)
	_rmm = _multi(mesh, RUBBLE[3])
	_rnode = _inst(_rmm, "Rubble")
	DamageLedger.load_now()
	_saved_rev = DamageLedger.revision
	Game.new_game.connect(_restore_later)
	Game.respawn.connect(_restore_later)
	Game.next_sector.connect(_restore_later)


func _multi(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	return mm


func _inst(mm: MultiMesh, nm: String) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.name = nm
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-6000.0, -100.0, -6000.0), Vector3(12000.0, 800.0, 12000.0))
	n.visible = false
	add_child(n)
	return n


## A broken lump: a cube with its corners pushed about, flat shaded.
static func rubble_mesh() -> ArrayMesh:
	if _rubble_mesh != null:
		return _rubble_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 150
	var v: Array[Vector3] = []
	for i in 8:
		v.append(Vector3((i & 1) - 0.5, ((i >> 1) & 1) - 0.5, ((i >> 2) & 1) - 0.5) + Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var n := (v[f[2]] - v[f[0]]).cross(v[f[1]] - v[f[0]]).normalized()
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_color(Color.WHITE)
			st.add_vertex(v[f[k]])
	_rubble_mesh = st.commit()
	return _rubble_mesh


func _process(delta: float) -> void:
	var paused := Game.state == &"paused" or Game.state == &"menu"
	if paused and not _was_paused:
		flush()
	_was_paused = paused
	if DamageLedger.revision != _saved_rev:
		_dirty_t = _dirty_t + delta if _dirty_t >= 0.0 else 0.0
		if _dirty_t >= SAVE_AFTER:
			flush()
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		_yield_to_jobs()
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			# the picture only changes when the record does, the eye has moved, or (every 2 s) a fresh mark has faded into its kept twin
			_idle += 1
			if DamageLedger.revision != _drawn_rev or cam.global_position.distance_squared_to(_drawn_at) > 9.0 or _idle >= 4:
				_idle = 0
				_drawn_rev = DamageLedger.revision
				_drawn_at = cam.global_position
				refresh(cam.global_position)


var _idle := 0
var _drawn_rev := -1
var _drawn_at := Vector3.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		flush()


func flush() -> void:
	_dirty_t = -1.0
	if DamageLedger.revision != _saved_rev:
		_saved_rev = DamageLedger.revision
		DamageLedger.save_now()


static func _twin_live(tw: Array) -> bool:
	if tw.size() < 3 or not is_instance_valid(tw[0]):
		return false
	return bool((tw[0] as Object).call(&"twin_live", tw[1], tw[2]))


## Redraws the kept damage round `p`.
func refresh(p: Vector3) -> void:
	var tier := 3 if Ultra.on() else clampi(Game.quality, 0, 2)
	var list := DamageLedger.near(p, RANGE, SMALL_RANGE) if DamageLedger.total > 0 else []
	var n := 0
	var r := 0
	var cap: int = MARKS[tier]
	var rcap: int = RUBBLE[tier]
	for m: Dictionary in list:
		var cls := int(m["c"])
		if (cls == DamageLedger.C_BULLET or cls == DamageLedger.C_CHIP) and float(m["d"]) > SMALL_RANGE * SMALL_RANGE:
			continue
		var x: Transform3D = m["x"]
		if n < cap and not _twin_live(m["tw"]):
			_mm.set_instance_transform(n, x)
			_mm.set_instance_color(n, m["col"])
			_mm.set_instance_custom_data(n, Color(-100.0, float(m["s"]), 1.0e6, float(m["k"])))
			n += 1
		if r < rcap and (cls == DamageLedger.C_BREACH or cls == DamageLedger.C_CRATER):
			r = _rubble_at(x, cls, float(m["s"]), r, rcap, tier)
	_apply_down()
	if r < rcap and not DamageLedger.down.is_empty():
		r = _fallen(p, r, rcap, tier)
	_mm.visible_instance_count = n
	_node.visible = n > 0
	_rmm.visible_instance_count = r
	_rnode.visible = r > 0
	drawn_marks = n
	drawn_rubble = r
	_place_husks(p, HUSKS[tier])
	_join(tier == 0)


var _down_for := []          ## what the record's fallen things were last applied to


## Lamp posts, trees and the rest of the record lie down in the city that is loaded now (once per city and per loaded record).
func _apply_down() -> void:
	var w = Game.world
	if w == null or not w.has_method(&"prop_colliders") or w.prop_colliders() == null:
		return
	var key := [w, w.prop_colliders().source_count, StreetDetail.instance, StreetDetail.instance != null and StreetDetail.instance.built]
	if key == _down_for:
		return
	_down_for = key
	w.prop_colliders().apply_ledger()
	if StreetDetail.instance != null:
		StreetDetail.instance.apply_ledger()


## What is left of the posts (a bent length of steel across the pavement and its stump) and of the other furniture (a heap), in the rubble's one MultiMesh.
func _fallen(p: Vector3, r: int, rcap: int, tier: int) -> int:
	var list: Array = []
	for k: Vector3i in DamageLedger.down:
		if k.z != DamageLedger.D_DETAIL:
			var d := Vector2(k.x / 20.0 - p.x, k.y / 20.0 - p.z).length()
			if d < RANGE * 0.7:
				list.append([d, k])
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e: Array in list:
		var k: Vector3i = e[1]
		var at := Vector3(k.x / 20.0, Dmg.ground_y(Vector3(k.x / 20.0, 1.0, k.y / 20.0)), k.y / 20.0)
		var yaw := float(DamageLedger.down[k])
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var rng := RandomNumberGenerator.new()
		rng.seed = k.x * 7919 + k.y
		var steel := Color(0.13, 0.14, 0.15)
		if k.z == DamageLedger.D_POLE:
			for q: Array in [[0.35, 0.3, Vector3(0.24, 0.7, 0.24)], [2.3, 0.13, Vector3(0.17, 0.17, 3.9)], [5.0, 0.16, Vector3(0.15, 0.15, 1.9)], [5.9, 0.2, Vector3(0.7, 0.16, 0.36)]]:
				if r >= rcap:
					return r
				var off: float = q[0]
				var bend := yaw + (0.28 if off > 4.0 else 0.0)
				_rmm.set_instance_transform(r, Transform3D(Basis(Vector3.UP, bend) * Basis.from_scale(q[2]), at + (dir * off if off > 1.0 else Vector3.ZERO) + Vector3(0.0, q[1], 0.0)))
				_rmm.set_instance_color(r, steel if off < 5.5 else Color(0.42, 0.4, 0.34))
				r += 1
		else:
			for i in [3, 5, 7, 10][tier]:
				if r >= rcap:
					return r
				var s := rng.randf_range(0.14, 0.42)
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3(s * 1.5, s * 0.5, s))
				_rmm.set_instance_transform(r, Transform3D(b, at + dir * rng.randf_range(0.0, 1.1) + Vector3(rng.randf_range(-0.6, 0.6), s * 0.2, rng.randf_range(-0.6, 0.6))))
				_rmm.set_instance_color(r, steel.lerp(Color(0.36, 0.34, 0.3), rng.randf()))
				r += 1
	return r


func _rubble_at(x: Transform3D, cls: int, seed_v: float, r: int, rcap: int, tier: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_v * 100000.0) + 7
	var size := x.basis.x.length()
	var nrm := x.basis.z.normalized()
	var at := x.origin
	var gy := Dmg.ground_y(at) if cls == DamageLedger.C_BREACH else at.y
	var count: int = [6, 10, 16, 26][tier]
	for i in count:
		if r >= rcap:
			break
		var pos: Vector3
		var s: float
		if cls == DamageLedger.C_BREACH:               # a heap against the foot of the wall, the big pieces at the wall
			var side := nrm.cross(Vector3.UP).normalized()
			var out := rng.randf() * rng.randf()
			pos = at + nrm * (0.15 + out * size * 0.55) + side * rng.randf_range(-0.55, 0.55) * size
			s = rng.randf_range(0.12, 0.42) * clampf(size / 3.0, 0.7, 1.4) * (1.0 - out * 0.6)
			pos.y = gy + s * 0.28 + maxf(0.0, 0.28 - out) * rng.randf()
		else:                                          # a broken ring round the crater's lip
			var a := rng.randf() * TAU
			pos = at + Vector3(cos(a), 0.0, sin(a)) * size * rng.randf_range(0.22, 0.46)
			s = rng.randf_range(0.1, 0.34) * clampf(size / 5.0, 0.7, 1.4)
			pos.y = gy + s * 0.22
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))) * Basis.from_scale(Vector3(s, s * rng.randf_range(0.35, 0.8), s * rng.randf_range(0.6, 1.1)))
		_rmm.set_instance_transform(r, Transform3D(b, pos))
		var g := rng.randf_range(0.2, 0.46)
		_rmm.set_instance_color(r, Color(g, g * 0.95, g * 0.9) if cls == DamageLedger.C_BREACH and i % 4 != 0 else (Color(0.42, 0.2, 0.14) if cls == DamageLedger.C_BREACH else Color(g * 0.5, g * 0.47, g * 0.43)))
		r += 1
	return r


# --- one draw call for every wreck ------

var _joined: MeshInstance3D
var _join_key: Array = []
var _join_husks: Array = []            ## [vertices, normals, colours, custom] of the husks in the joined mesh


## All the husks are ONE mesh (each was a draw call of its own), and on LOW, whose budget has two draws to spare, the rubble is baked into it as well.
func _join(with_rubble: bool) -> void:
	if husks.is_empty():
		if _joined != null:
			_joined.visible = false
		_join_key = []
		return
	var n := _rmm.visible_instance_count if with_rubble else 0
	var key := [_husk_key, n, _rmm.get_instance_transform(0) if n > 0 else null, _rmm.get_instance_transform(n - 1) if n > 0 else null]
	if n > 0:
		_rnode.visible = false
	if key == _join_key and _joined != null:
		_joined.visible = true
		return
	var o: Vector3 = husks[0].global_position
	if _join_key.is_empty() or _join_key[0] != _husk_key:
		_join_husks = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedFloat32Array()]
		for h in husks:
			var mi := h as MeshInstance3D
			mi.layers = 0                                                  # drawn by the joined mesh
			for s in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if not ix.is_empty():
					var v2 := PackedVector3Array()
					var n2 := PackedVector3Array()
					v2.resize(ix.size())
					n2.resize(ix.size())
					for i in ix.size():
						v2[i] = v[ix[i]]
						n2[i] = nr[ix[i]]
					v = v2
					nr = n2
				_join_part(_join_husks, v, nr, Transform3D(mi.basis, mi.global_position - o), Color.WHITE, 0.0)
	_join_key = key
	var all: Array = [_join_husks[0].duplicate(), _join_husks[1].duplicate(), _join_husks[2].duplicate(), _join_husks[3].duplicate()]
	if n > 0:
		var ra := rubble_mesh().surface_get_arrays(0)
		for i in n:
			var x := _rmm.get_instance_transform(i)
			x.origin -= o
			_join_part(all, ra[Mesh.ARRAY_VERTEX], ra[Mesh.ARRAY_NORMAL], x, _rmm.get_instance_color(i), 1.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = all[0]
	arr[Mesh.ARRAY_NORMAL] = all[1]
	arr[Mesh.ARRAY_COLOR] = all[2]
	arr[Mesh.ARRAY_CUSTOM0] = all[3]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if _joined == null:
		_joined = MeshInstance3D.new()
		_joined.name = "Wrecks"
		_joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := husk_material().duplicate() as ShaderMaterial
		m.set_shader_parameter(&"joined", 1.0)
		_joined.material_override = m
		add_child(_joined)
	_joined.mesh = am
	_joined.global_position = o
	_joined.visible = true


static func _join_part(to: Array, v: PackedVector3Array, nr: PackedVector3Array, x: Transform3D, col: Color, lump: float) -> void:
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(col)
	var cu := PackedFloat32Array()
	cu.resize(v.size() * 4)
	for i in v.size():
		cu[i * 4] = v[i].x
		cu[i * 4 + 1] = v[i].y
		cu[i * 4 + 2] = v[i].z
		cu[i * 4 + 3] = lump
	to[0] = (to[0] as PackedVector3Array) + x * v
	to[1] = (to[1] as PackedVector3Array) + Transform3D(x.basis.inverse().transposed(), Vector3.ZERO) * nr
	to[2] = (to[2] as PackedColorArray) + c
	to[3] = (to[3] as PackedFloat32Array) + cu


## Draw calls the kept damage costs now.
func draws() -> int:
	return int(_node.visible) + int(_rnode.visible) + int(_joined != null and _joined.visible)


# --- wrecks ---------------------------------------------------------------------------------------------------------------------

## One mesh of a kind's whole body (its far LOD parts left out), cached: a husk costs one draw call.
## `far`: the body of the far level of detail, for a wreck more than HUSK_FAR m away.
static func husk_mesh(kind: StringName, far := false) -> Mesh:
	var ck := StringName(String(kind) + "|far") if far else kind
	if _mesh_cache.has(ck):
		return _mesh_cache[ck]
	if not VehicleSpecs.SPECS.has(kind):
		return null
	var vis := VehicleVisual.new()
	var root := vis.build(kind, Color(0.1, 0.1, 0.1))
	if root == null:
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lod1 := root.find_child("Body_LOD1", true, false) as MeshInstance3D
	var lod2 := root.find_child("Body_LOD2", true, false) as MeshInstance3D if far else null
	var parts: Array = [lod2] if lod2 != null else [lod1] if lod1 != null else root.find_children("*", "MeshInstance3D", true, false)
	var used := 0
	for mi: MeshInstance3D in parts:
		var nm := String(mi.name).to_lower()
		if mi.mesh == null or not mi.visible or (nm.contains("lod2") and mi != lod2) or nm.contains("shadow") or nm.contains("disc") or nm.contains("glow") or nm.contains("flame") or nm.contains("blur"):
			continue
		var x := Transform3D.IDENTITY
		var q: Node = mi
		while q != null and q != root:
			if q is Node3D:
				x = (q as Node3D).transform * x
			q = q.get_parent()
		var blur := Vehicle._blur_surfaces(mi.mesh)
		for s in mi.mesh.get_surface_count():
			if blur.has(s):
				continue
			st.append_from(mi.mesh, s, x)
			used += 1
	root.free()
	if used == 0:
		return null
	st.set_material(husk_material())          # (the kind's own materials go away with `root`)
	var mesh := st.commit()
	_mesh_cache[ck] = mesh
	return mesh


static var _nothing: ShaderMaterial


## Draws nothing (the blurred rotor of a craft that is a wreck).
static func nothing_material() -> ShaderMaterial:
	if _nothing == null:
		_nothing = ShaderMaterial.new()
		_nothing.shader = Shader.new()
		_nothing.shader.code = "shader_type spatial;\nrender_mode unshaded;\nvoid vertex() { VERTEX = vec3(0.0); }\nvoid fragment() { discard; }\n"
	return _nothing


static func husk_material() -> ShaderMaterial:
	if _husk_mat == null:
		_husk_mat = ShaderMaterial.new()
		_husk_mat.shader = load("res://assets/shaders/fx_husk.gdshader")
	return _husk_mat


func _release_slots() -> void:
	for i in _slots:
		TrafficField.release(TrafficField.WRECK, i)
	_slots.clear()


func _place_husks(p: Vector3, cap: int) -> void:
	var want: Array = []
	for w: Dictionary in DamageLedger.wrecks:
		var tw: Array = w["tw"]
		if tw.size() == 1 and is_instance_valid(tw[0]) and bool(tw[0].get(&"wreck")) and (tw[0] as Node3D).visible and (tw[0] as Node3D).global_position.distance_to(w["p"]) < 3.0:
			continue                                 # the live husk is still there (burning)
		var d := (w["p"] as Vector3).distance_to(p)
		if d < RANGE:
			want.append([d, w])
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	want.resize(mini(want.size(), cap))
	var key: Array = []
	for e: Array in want:
		key.append((e[1] as Dictionary)["p"])
		key.append(float(e[0]) > HUSK_FAR)
	if key == _husk_key:
		_publish()
		return
	_husk_key = key
	for h in husks:
		h.queue_free()
	husks.clear()
	_release_slots()
	for e: Array in want:
		var w: Dictionary = e[1]
		var mesh := husk_mesh(w["k"], float(e[0]) > HUSK_FAR)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = husk_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = (w["p"] as Vector3) - Vector3(0.0, 0.07, 0.0)          # sunk on its flat tyres
		mi.rotation = Vector3(0.03, float(w["h"]), 0.07)
		mi.set_meta(&"wreck", w)
		husks.append(mi)
		var box := mesh.get_aabb()
		if not _blocks_something(w["p"]):
			var body := StaticBody3D.new()
			body.collision_layer = Game.L_WORLD
			body.collision_mask = 0
			body.set_meta(&"surface", &"metal")
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = box.size * Vector3(0.92, 0.85, 0.94)
			cs.shape = bs
			cs.position = box.get_center()
			body.add_child(cs)
			mi.add_child(body)
		var slot := TrafficField.alloc(TrafficField.WRECK)
		if slot >= 0:
			_slots.append(slot)
			mi.set_meta(&"hull", [slot, box.size.z * 0.5, box.size.x * 0.5])
	_publish()
	_tell_walkers()


const Dodge := preload("res://scripts/ambient/crowd_dodge.gd")


## People walk round the husks.
func _tell_walkers() -> void:
	if Dodge.built_for != Game.world and Game.world is City:
		Dodge.build(Game.world)
	var list: Array = []
	for h in husks:
		if h.has_meta(&"hull"):
			var a: Array = h.get_meta(&"hull")
			list.append([h.global_position, h.rotation.y, a[1], a[2]])
	Dodge.wrecks(list)


## Traffic goes round the husks (the same hull registry as every other car).
func _publish() -> void:
	for h in husks:
		if h.has_meta(&"hull") and not h.has_meta(&"yields"):
			var a: Array = h.get_meta(&"hull")
			TrafficField.put_yaw(TrafficField.WRECK, a[0], h.global_position.x, h.global_position.z, h.rotation.y, a[1], a[2], 0.0, TrafficField.F_STATIC)


const YIELD_R := 45.0


## w150 integration: a wreck that stays must not stop a job for good (the CONVOY ESCORT stood for minutes before the tanks its own fight had burnt): while a job's vehicle drives near it (the convoy, a chase,
## the foes that come for them) it keeps its picture and is no obstacle. A tank rolls over it.
func _yield_to_jobs() -> void:
	if husks.is_empty() or not is_instance_valid(Game.vehicles):
		return
	var at: Array[Vector3] = []
	for v: Variant in Game.vehicles.get(&"list"):
		if is_instance_valid(v) and v.active and not v.dead and (v.scripted or v.has_meta(&"tank_puppet") or v.cls == &"tank"):
			at.append((v as Node3D).global_position)
	var changed := false
	for h in husks:
		if not is_instance_valid(h):
			continue
		var near := at.any(func(p: Vector3) -> bool: return p.distance_to(h.global_position) < YIELD_R)
		if near == h.has_meta(&"yields"):
			continue
		changed = true
		if near:
			h.set_meta(&"yields", true)
			if h.has_meta(&"hull"):
				TrafficField.remove(TrafficField.WRECK, int((h.get_meta(&"hull") as Array)[0]))
		else:
			h.remove_meta(&"yields")
		for b in h.get_children():
			if b is StaticBody3D:
				(b as StaticBody3D).collision_layer = 0 if near else Game.L_WORLD
	if changed:
		_publish()


## A wreck that lies on a marked place (a job, an event) or on the hero keeps its picture and loses its collision: it never blocks an objective.
func _blocks_something(at: Vector3) -> bool:
	if is_instance_valid(Game.player) and Game.player.global_position.distance_to(at) < 5.0:
		return true
	var w = Game.world
	if w != null and w.get(&"doors") is Array:                       # (w150-fire checker) nor a street door
		for d: Dictionary in w.get(&"doors"):
			var dp: Vector3 = d.get("pos", Vector3.INF)
			if absf(dp.x - at.x) < 4.0 and absf(dp.z - at.z) < 4.0:
				return true
	var host := get_parent()
	for n in host.get_children() if host != null else []:
		if n.has_method(&"markers"):
			for mk: Variant in n.call(&"markers"):
				if mk is Dictionary and (mk as Dictionary).has("pos"):
					var mp: Vector3 = (mk as Dictionary)["pos"]
					if Vector2(mp.x - at.x, mp.z - at.z).length() < 6.0:
						return true
	return false


# --- restore and repair ------------------------------------------------------------------------------------------------------------

func _restore_later() -> void:
	restore.call_deferred()


## After every reset of the city: the record of this profile is read (CONTINUE, the demo's copy) and the broken things are broken again.
func restore() -> void:
	if DamageLedger.disk and DamageLedger.loaded_path != ProfileFiles.path(DamageLedger.SAVE):
		DamageLedger.load_now()
		_saved_rev = DamageLedger.revision
	if Breakables.current != null:
		Breakables.current.apply_ledger()
	_husk_key = [null]
	_down_for = []
	_t = 0.0
	_drawn_rev = -1


## OPTIONS and the DEMO menu, REPAIR CITY: everything stands again.
static func repair_city() -> void:
	DamageLedger.wipe()
	StructureDamage.reset()
	if Breakables.current != null:
		Breakables.current.reset()
	if FX != null and FX.marks != null:
		FX.marks.clear()
	if is_instance_valid(Game.player) and Game.player.get(&"decals") != null:
		(Game.player.get(&"decals") as ImpactDecals).clear()
	FireFx.clear_all()
	if TowerFloors.instance != null:
		TowerFloors.instance.mend()                     # lamps, screens and bottles of the building he stands in
	if current != null:
		current._husk_key = [null]
		current._down_for = []
		current._saved_rev = DamageLedger.revision
		var cam := current.get_viewport().get_camera_3d()
		current.refresh(cam.global_position if cam != null else Vector3.ZERO)
