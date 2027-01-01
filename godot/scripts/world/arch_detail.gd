class_name ArchDetail
extends Node3D
## w150: modelled architecture on the buildings near the player, in the style of each building (arch_styles.gd): street entrances with steps, columns, canopies and lamps, shop fronts with
## mullions and stall risers, cornices with brackets, quoins, balconies, bay windows, corner turrets, fire escapes, loading docks, sun shades, cross braces, pipes, air-conditioners, laundry,
## and what stands on the roof edge: stepped crowns, finials, screens, saw-tooth lights, tank towers, sign frames.
## One merged mesh per building, built on a worker thread, cached, shown within the tier's radius and dithered in and out. The pieces sit on the window grid of the facade shader
## (Arch.grid), in front of the real recesses of facade_relief.gd. No colliders: everything stands over the hero's head or less than his radius off the wall.

const Arch := preload("res://scripts/world/arch_styles.gd")
const Kit := preload("res://scripts/world/detail_kit.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const MB := preload("res://scripts/world/mesh_builder.gd")
const Districts := preload("res://scripts/world/city_districts.gd")
const Relief := preload("res://scripts/world/facade_relief.gd")

const RADIUS: Array[float] = [26.0, 40.0, 66.0]
const RADIUS_ULTRA := 150.0
const KEEP := 24                       ## built buildings kept in memory beyond the shown ones
const MAX_SHOWN: Array[int] = [2, 3, 6]
const MAX_ULTRA := 46

static var on := OS.get_environment("W150A_OLD") != "1"
static var instance: ArchDetail

var city: City
var relief: FacadeRelief
var radius := 0.0
var shown := 0
var triangles := 0
var builds := 0
var _nodes := {}                      ## lot -> {node, mat, tris, level, t}
var _jobs := {}                       ## lot -> [task id, result dictionary]
var _tick := 0.0


static func attach(c: City, r: FacadeRelief) -> ArchDetail:
	var a := ArchDetail.new()
	a.name = "ArchDetail"
	a.city = c
	a.relief = r
	instance = a
	c.add_child(a)
	return a


func _exit_tree() -> void:
	for i: int in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[i][0])
	_jobs.clear()
	if instance == self:
		instance = null


func set_tier(tier: int) -> void:
	radius = 0.0 if (not on or relief.radius <= 0.0) else Ultra.pick(RADIUS[clampi(tier, 0, 2)], RADIUS_ULTRA)
	for i: int in _nodes.keys():
		(_nodes[i]["node"] as Node).queue_free()
	_nodes.clear()
	Kit.retier()
	_tick = 0.0


func max_shown() -> int:
	return MAX_ULTRA if Ultra.on() else MAX_SHOWN[clampi(Game.quality, 0, 2)]


func _process(_d: float) -> void:
	if radius <= 0.0:
		visible = false
		return
	visible = true
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		update(cam.global_position)


## Build what is missing, show the nearest, fade at the edge.
func update(eye: Vector3, sync := false) -> void:
	_collect()
	var near: Array = []
	for i: int in relief.near_lots:
		var d := Relief.lot_distance(city.building_data[i].lot, eye)
		if d < radius:
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cap := max_shown()
	shown = 0
	triangles = 0
	var used := {}
	for k in near.size():
		if k >= cap:
			break
		var i: int = near[k][1]
		used[i] = true
		if _nodes.has(i):                                   # shadows of the pieces: every building on ULTRA, the nearest two on HIGH
			(_nodes[i]["node"] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (Ultra.on() or (Game.quality >= 2 and k < 2)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not _nodes.has(i):
			if not _jobs.has(i) and (_jobs.size() < 2 or sync):
				var res := {}
				var b = city.building_data[i]
				var door: Vector3 = city.doors[i]["wall"]
				var dn: Vector3 = city.doors[i]["normal"]
				var q := 3 if Ultra.on() else Game.quality
				if sync:
					build(b, door, dn, q, res)
					_place(i, res)
				else:
					_jobs[i] = [WorkerThreadPool.add_task(build.bind(b, door, dn, q, res), false, "arch detail"), res]
			if not _nodes.has(i):
				continue
		var e: Dictionary = _nodes[i]
		var f := 1.0 - smoothstep(radius * 0.82, radius * 0.98, float(near[k][0]))
		(e["mat"] as ShaderMaterial).set_shader_parameter(&"fade_out", f)
		(e["node"] as MeshInstance3D).visible = f > 0.01
		var cut := ShopFronts.cut_box if ShopFronts.open_lot == i else AABB()
		(e["mat"] as ShaderMaterial).set_shader_parameter(&"cut_min", cut.position)
		(e["mat"] as ShaderMaterial).set_shader_parameter(&"cut_max", cut.end)
		e["t"] = Time.get_ticks_msec()
		shown += 1
		triangles += int(e["tris"])
	for i: int in _nodes.keys():
		if not used.has(i):
			(_nodes[i]["node"] as MeshInstance3D).visible = false
	if _nodes.size() > cap + KEEP:
		var old := -1
		var ot := 1 << 60
		for i: int in _nodes:
			if not used.has(i) and int(_nodes[i]["t"]) < ot:
				ot = int(_nodes[i]["t"])
				old = i
		if old >= 0:
			(_nodes[old]["node"] as Node).queue_free()
			_nodes.erase(old)


func _collect() -> void:
	for i: int in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[i][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[i][0])
			var res: Dictionary = _jobs[i][1]
			_jobs.erase(i)
			_place(i, res)
			return                                          # one upload a frame


func _place(i: int, res: Dictionary) -> void:
	if not res.has("arrays"):
		return
	builds += 1
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, res["arrays"])
	var mi := MeshInstance3D.new()
	mi.name = "Arch%d" % i
	mi.mesh = mesh
	var m := Kit.material()
	mi.material_override = m
	m.set_shader_parameter(&"light_map", city._ground.light_texture)
	m.set_shader_parameter(&"night_dim", 0.42)
	var wt: Color = Districts.palette(Districts.look_at(city.building_data[i].lot.cx, city.building_data[i].lot.cz))["wall"]
	m.set_shader_parameter(&"warm", Vector3(wt.r, wt.g, wt.b))
	mi.position = Vector3(city.building_data[i].lot.cx, 0.0, city.building_data[i].lot.cz)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	_nodes[i] = {"node": mi, "mat": m, "tris": (res["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, "t": Time.get_ticks_msec()}


# --- one building ---------------------------------------------------------------------------------------------------------------

## The frame of one wall while its pieces are made: x = along the wall (0 .. fw), y = up, z = out of the wall. `xf` takes it to the building.
class W extends RefCounted:
	var b: MB
	var st := 0
	var fw := 0.0
	var y0 := 0.0
	var y1 := 0.0
	var gh := 0.0
	var fh := 3.5
	var cw := 3.0
	var nfl := 1
	var ncol := 2
	var win := Vector4.ZERO
	var street := false
	var grounded := false
	var top := false
	var q := 1
	var rng: RandomNumberGenerator
	var wall := Color.WHITE
	var trim := Color.WHITE
	var iron := Color.WHITE
	var accent := Color.WHITE
	var deep := 0.3
	var door_u := -1.0
	var corner := 0                       ## -1: the street corner is at u = 0, 1: at u = fw, 0: none
	var h_total := 0.0
	var shaped := false                   ## this storey has cut or rounded corners: nothing stands on them

	func floor_y(k: int) -> float:
		return y0 + gh + float(k) * fh

	func col_u(k: int) -> float:
		return (float(k) + 0.5) * cw


const PAL := [Color(0.72, 0.16, 0.12), Color(0.10, 0.34, 0.42), Color(0.80, 0.52, 0.10), Color(0.16, 0.38, 0.20), Color(0.55, 0.50, 0.42), Color(0.36, 0.16, 0.40)]


## Runs on a worker thread: pure data in, mesh arrays out (`res["arrays"]`). q: 0 LOW .. 2 HIGH, 3 ULTRA.
static func build(b, door: Vector3, door_n: Vector3, q: int, res: Dictionary) -> void:
	var mb := MB.new()
	var lot: CityLayout.Lot = b.lot
	var st: int = b.arch
	var t: Dictionary = Arch.TABLE[st]
	var rng := RandomNumberGenerator.new()
	rng.seed = 700001 + int(b.index) * 131
	var bx := -CityLayout.HALF + (lot.block_i + 0.5) * CityLayout.PITCH
	var bz := -CityLayout.HALF + (lot.block_j + 0.5) * CityLayout.PITCH
	var sx := 0 if lot.cx > bx else 1                                     # street faces
	var sz := 2 if lot.cz > bz else 3
	var tint: Color = b.tint
	var parts: Array = BM.CLASSES[b.cls]
	var mass := tint if not Arch.is_glass(st) else Color(0.40, 0.42, 0.45)
	var trim := (t["trim"] as Color)
	var accent: Color = PAL[int(b.index) % PAL.size()]
	for pi in parts.size():
		var p: Array = parts[pi]
		for f in 4:
			var street := f == sx or f == sz
			if q == 0 and not street:
				continue
			var w := W.new()
			w.b = mb
			w.st = st
			w.q = q
			w.rng = rng
			w.street = street
			w.top = pi == parts.size() - 1
			w.h_total = lot.h
			var x0: float = p[0] * lot.w
			var x1: float = p[1] * lot.w
			var z0: float = p[2] * lot.d
			var z1: float = p[3] * lot.d
			var cu := BM.cut(b.cls, pi)                                # cut or rounded corners: the wall runs between them
			if f < 2:
				z0 += cu.y * lot.d
				z1 -= cu.y * lot.d
			else:
				x0 += cu.x * lot.w
				x1 -= cu.x * lot.w
			w.shaped = cu != Vector2.ZERO
			w.fw = (z1 - z0) if f < 2 else (x1 - x0)
			w.y0 = p[4] * lot.h
			w.y1 = p[5] * lot.h
			w.grounded = w.y0 < 0.5
			var g := Arch.grid(st, w.fw, w.y1 - w.y0, w.grounded)
			w.gh = g["gh"]
			w.fh = g["fh"]
			w.cw = g["cw"]
			w.nfl = g["nfl"]
			w.ncol = g["ncol"]
			w.win = t["win"]
			w.deep = t["deep"]
			w.wall = Kit.c(int(t["wall"]), Color(mass.r, mass.g, mass.b))
			w.trim = Kit.c(Arch.ASHLAR if not Arch.is_glass(st) else Kit.PAINT, trim)
			if st == Arch.BRUTAL:
				w.trim = Kit.c(Arch.CONCRETE, Color(mass.r, mass.g, mass.b) * 1.05)
			elif st == Arch.FACTORY or st == Arch.EXO:
				w.trim = Kit.c(Kit.PAINT, trim)
			elif st == Arch.MODERN or st == Arch.TERRACE:
				w.trim = Kit.c(Arch.PLASTER, trim)
			w.iron = Kit.c(Kit.PAINT, Color(0.10, 0.11, 0.115))
			w.accent = accent
			var n: Vector3 = Relief.FACE_N[f]
			var tv: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][f]
			var o: Vector3 = [Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x1, 0, z0)][f]
			# which end is the street corner?
			if street:
				var other: Vector3 = Relief.FACE_N[sz if f == sx else sx]
				w.corner = (1 if tv.dot(other) > 0.5 else -1) if not w.shaped else 0
			if w.grounded and n.dot(door_n) > 0.9:
				w.door_u = (door - Vector3(lot.cx, 0.0, lot.cz) - o).dot(tv)
			var s := mb.verts.size()
			_wall(w, b, f)
			mb.xform_from(s, Transform3D(Basis(tv, Vector3.UP, n), o))
		_slants(mb, b, pi, st, trim, q)
	_roof(mb, b, st, q, rng, sx, sz)
	if mb.idx.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = mb.verts
	arr[Mesh.ARRAY_NORMAL] = mb.norms
	arr[Mesh.ARRAY_COLOR] = mb.cols
	arr[Mesh.ARRAY_TEX_UV] = mb.uvs
	arr[Mesh.ARRAY_INDEX] = mb.idx
	res["arrays"] = arr


## The cornice runs on round the cut and rounded corners of a setback part.
static func _slants(mb: MB, b, pi: int, st: int, trim: Color, q: int) -> void:
	if BM.cut(b.cls, pi) == Vector2.ZERO or q < 1:
		return
	var lot: CityLayout.Lot = b.lot
	var ol := BM.outline(b.cls, pi)
	var y: float = BM.CLASSES[b.cls][pi][5] * lot.h
	var col := Kit.c(Arch.ASHLAR if not Arch.is_glass(st) else Kit.PAINT, trim)
	for k in ol.size():
		var a := Vector3(ol[k].x * lot.w, 0.0, ol[k].y * lot.d)
		var e := Vector3(ol[(k + 1) % ol.size()].x * lot.w, 0.0, ol[(k + 1) % ol.size()].y * lot.d)
		var t := (e - a).normalized()
		if absf(t.x) > 0.999 or absf(t.z) > 0.999:
			continue
		var s := mb.verts.size()
		Kit.mould(mb, _profile(st), -0.06, a.distance_to(e) + 0.06, col, 0.35, 0.35, Vector3(0, y, 0))
		mb.xform_from(s, Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)), a))


static func _wall(w: W, b, f: int) -> void:
	_cornice(w)
	if w.grounded and w.street:
		_shops(w, b, f)
		if w.door_u > 0.0:
			_entrance(w)
	if not w.street and w.q < 2:
		return
	match w.st:
		Arch.WALKUP:
			_quoins(w)
			if w.street and w.q > 0 and (f < 2) == (int(b.index) % 2 == 0):
				_fire_escape(w)
			else:
				_bays(w, 1)
			_acs(w, 0.10)
		Arch.WAREHOUSE:
			_anchors(w)
			if w.grounded and w.street:
				_dock(w)
			_pipes(w)
		Arch.PALACE:
			_quoins(w)
			_balconies(w, 1, 0)
			_turret(w, b)
		Arch.DECO:
			_flutes(w)
		Arch.BRUTAL:
			_brutal(w)
		Arch.MODERN:
			_shades(w)
			_round_balconies(w)
		Arch.GLASS:
			_caps(w)
		Arch.FINS:
			_caps(w)
		Arch.FACTORY:
			_pipes(w)
			_ducts(w)
		Arch.TERRACE:
			_balconies(w, 2, 1)
			_shutters(w)
			_turret(w, b)
		Arch.TENEMENT:
			_acs(w, 0.45)
			_balconies(w, 3, 2)
			_pipes(w)
			_laundry(w)
		Arch.EXO:
			_braces(w)


# --- pieces -----------------------------------------------------------------------------------------------------------------------

static func _profile(st: int) -> PackedVector2Array:
	var prof := PackedVector2Array()
	match st:
		Arch.PALACE:
			prof = PackedVector2Array([Vector2(0.02, -1.25), Vector2(0.14, -1.25), Vector2(0.14, -1.05), Vector2(0.30, -0.85), Vector2(0.34, -0.55), Vector2(0.80, -0.35), Vector2(0.92, -0.10), Vector2(0.92, 0.02), Vector2(0.02, 0.10)])
		Arch.WALKUP, Arch.TERRACE:
			prof = PackedVector2Array([Vector2(0.02, -0.95), Vector2(0.12, -0.95), Vector2(0.12, -0.80), Vector2(0.26, -0.62), Vector2(0.58, -0.35), Vector2(0.62, -0.08), Vector2(0.62, 0.03), Vector2(0.02, 0.08)])
		Arch.WAREHOUSE:
			prof = PackedVector2Array([Vector2(0.02, -0.7), Vector2(0.22, -0.7), Vector2(0.22, -0.45), Vector2(0.42, -0.3), Vector2(0.42, 0.04), Vector2(0.02, 0.08)])
		Arch.DECO:
			prof = PackedVector2Array([Vector2(0.02, -0.5), Vector2(0.20, -0.5), Vector2(0.20, 0.06), Vector2(0.02, 0.10)])
		Arch.BRUTAL:
			prof = PackedVector2Array([Vector2(0.02, -1.5), Vector2(0.42, -1.3), Vector2(0.42, 0.10), Vector2(0.02, 0.12)])
		Arch.MODERN:
			prof = PackedVector2Array([Vector2(0.02, -0.32), Vector2(0.72, -0.24), Vector2(0.72, 0.05), Vector2(0.02, 0.08)])
		Arch.TENEMENT:
			prof = PackedVector2Array([Vector2(0.02, -0.4), Vector2(0.30, -0.3), Vector2(0.30, 0.04), Vector2(0.02, 0.07)])
		_:
			prof = PackedVector2Array([Vector2(0.02, -0.45), Vector2(0.22, -0.45), Vector2(0.22, 0.05), Vector2(0.02, 0.08)])
	return prof


static func _cornice(w: W) -> void:
	var y := w.y1
	var col := w.trim
	var mi := 0.0 if w.shaped else 1.0
	Kit.mould(w.b, _profile(w.st), 0.0, w.fw, col, mi, mi, Vector3(0, y, 0))
	if w.grounded and not Arch.is_glass(w.st) and w.st != Arch.FACTORY:              # the band over the ground floor
		var g := w.y0 + w.gh
		Kit.mould(w.b, PackedVector2Array([Vector2(0.02, -0.12), Vector2(0.20, -0.06), Vector2(0.26, 0.10), Vector2(0.26, 0.18), Vector2(0.02, 0.24)]), 0.0, w.fw, col, 1.0, 1.0, Vector3(0, g, 0))
	if not (w.street or w.q >= 3):
		return
	var step := 0.0
	var sz := Vector3.ZERO
	match w.st:
		Arch.PALACE:
			step = 0.82
			sz = Vector3(0.22, 0.52, 0.55)
		Arch.WALKUP, Arch.TERRACE:
			step = 1.0
			sz = Vector3(0.18, 0.46, 0.40)
		Arch.WAREHOUSE:
			step = 0.52
			sz = Vector3(0.24, 0.30, 0.20)
	if step > 0.0 and w.q > 0:
		var n := int(w.fw / step)
		for k in n + 1:
			var u := w.fw * float(k) / float(n)
			w.b.box(Vector3(clampf(u, 0.12, w.fw - 0.12), y - 0.36 - sz.y * 0.5, sz.z * 0.5), sz, col, true, Vector2.ZERO, MB.F_NZ | MB.F_TOP)


## Stones set long and short up the corners.
static func _quoins(w: W) -> void:
	if w.q < 1 or w.nfl < 2 or w.shaped:
		return
	var y := w.y0 + w.gh + 0.3
	var k := 0
	var top := minf(w.y1 - 1.4, w.y0 + (26.0 if w.q < 3 else 90.0))
	while y < top:
		var l := 0.85 if k % 2 == 0 else 0.5
		for e in 2:
			w.b.box(Vector3(l * 0.5 if e == 0 else w.fw - l * 0.5, y + 0.19, 0.04), Vector3(l, 0.38, 0.1), w.trim, true, Vector2.ZERO, MB.F_NZ)
		y += 0.44
		k += 1


## The hash of the facade shader (common.gdshaderinc hash11), for the painted street door of a wall.
static func _hash11(p: float) -> float:
	p = fposmod(p * 0.1031, 1.0)
	p *= p + 33.33
	p *= p + p
	return fposmod(p, 1.0)


static func _shops(w: W, b, f: int) -> void:
	var nb := Arch.bays(w.fw)
	var bw := w.fw / float(nb)
	var fseed: float = float(b.seed) * 91.7 + float(f) * 17.31
	var painted := int(floor(_hash11(fseed + 5.5) * float(nb)))
	var dark := Kit.c(Kit.PAINT, [Color(0.12, 0.13, 0.14), Color(0.24, 0.14, 0.08), Color(0.10, 0.20, 0.18), Color(0.32, 0.30, 0.26)][int(b.index) % 4])
	var zf := -w.deep * 0.55
	for k in nb:
		var u0 := float(k) * bw + 0.24
		var u1 := float(k + 1) * bw - 0.24
		if w.door_u > 0.0 and w.door_u > u0 - 1.9 and w.door_u < u1 + 1.9:
			continue
		var mid := (u0 + u1) * 0.5
		var ln := u1 - u0
		var is_door := k == painted
		# the frame of the shop window: stall riser with a panel, a sill, two mullions, a transom bar, a head
		if not is_door:
			w.b.box(Vector3(mid, 0.31, zf), Vector3(ln, 0.62, 0.20), w.trim if w.st != Arch.FACTORY else dark, false, Vector2.ZERO, MB.F_NZ)
			w.b.box(Vector3(mid, 0.66, zf + 0.06), Vector3(ln, 0.07, 0.34), dark, true, Vector2.ZERO, MB.F_NZ)
			if w.q > 0:
				for s in 3:
					w.b.box(Vector3(u0 + ln * (float(s) + 0.5) / 3.0, 0.31, zf + 0.11), Vector3(ln / 3.0 - 0.22, 0.38, 0.03), dark, false, Vector2.ZERO, MB.F_NZ)
		for s in ([0.0, 0.5, 1.0] if not is_door else [0.0, 0.30, 0.70, 1.0]):
			w.b.box(Vector3(lerpf(u0 + 0.04, u1 - 0.04, s), 1.72, zf), Vector3(0.08, 3.3, 0.14), dark, false, Vector2.ZERO, MB.F_NZ | MB.F_TOP)
		w.b.box(Vector3(mid, 2.62, zf), Vector3(ln, 0.08, 0.12), dark, true, Vector2.ZERO, MB.F_NZ)
		w.b.box(Vector3(mid, 3.30, zf), Vector3(ln, 0.16, 0.16), dark, true, Vector2.ZERO, MB.F_NZ)
		if is_door and w.q > 0:                                           # steps, a push bar, a lamp over the door
			w.b.box(Vector3(mid, 0.05, 0.22), Vector3(bw * 0.5, 0.10, 0.75), w.trim, false)
			w.b.box(Vector3(mid, 1.05, zf + 0.12), Vector3(bw * 0.30, 0.06, 0.05), Kit.c(Kit.STEEL, Color(0.7, 0.66, 0.55)), true)
			w.b.box(Vector3(mid, 3.12, 0.10), Vector3(0.5, 0.08, 0.22), Kit.c(Kit.LAMP, Color(1.0, 0.82, 0.55)), true)


static func _entrance(w: W) -> void:
	var u := clampf(w.door_u, 1.9, w.fw - 1.9)
	var b := w.b
	var t := w.trim
	var lamp := Kit.c(Kit.LAMP, Color(1.0, 0.80, 0.50))
	var top := minf(w.gh + 0.2, 5.0)
	match w.st:
		Arch.PALACE, Arch.TERRACE, Arch.WALKUP:
			var r := 0.24 if w.st == Arch.PALACE else 0.17
			for s in [-1.0, 1.0]:
				Kit.column(b, Vector3(u + s * 1.62, 0.0, 0.42), r, 3.35, t, 10 if w.q > 0 else 7)
				b.box(Vector3(u + s * 1.62, 1.7, 0.03), Vector3(0.5, 3.4, 0.10), t, false, Vector2.ZERO, MB.F_NZ)
			Kit.mould(b, PackedVector2Array([Vector2(0.02, 3.35), Vector2(0.72, 3.35), Vector2(0.72, 3.72), Vector2(0.86, 3.84), Vector2(0.86, 3.96), Vector2(0.02, 4.02)]), u - 2.0, u + 2.0, t)
			if w.st != Arch.WALKUP:                                      # a pediment
				b.quad(Vector3(u - 2.0, 4.0, 0.80), Vector3(u + 2.0, 4.0, 0.80), Vector3(u, 4.95, 0.80), Vector3(u, 4.95, 0.80), Vector3.BACK, t)
				for s in [-1.0, 1.0]:
					b.quad(Vector3(u + s * 2.05, 3.98, 0.0), Vector3(u + s * 2.05, 3.98, 0.9), Vector3(u, 5.0, 0.9), Vector3(u, 5.0, 0.0), Vector3(s * 0.42, 0.9, 0.0).normalized(), t)
			b.box(Vector3(u, 0.045, 0.45), Vector3(3.9, 0.09, 1.1), t, false)
		Arch.DECO:
			for s in [-1.0, 1.0]:
				for k in 3:
					b.box(Vector3(u + s * (1.45 + 0.28 * float(k)), (4.6 - 0.45 * float(k)) * 0.5, 0.10 + 0.0 * float(k)), Vector3(0.24, 4.6 - 0.45 * float(k), 0.42 - 0.10 * float(k)), t if k != 1 else Kit.c(Kit.PAINT, Color(0.70, 0.52, 0.20)), false, Vector2.ZERO, MB.F_NZ)
			b.box(Vector3(u, 3.5, 0.75), Vector3(3.6, 0.34, 1.6), Kit.c(Kit.PAINT, Color(0.16, 0.16, 0.17)), true)
			b.box(Vector3(u, 3.30, 0.75), Vector3(3.3, 0.05, 1.4), lamp, true)
			b.box(Vector3(u, 3.5, 1.56), Vector3(3.64, 0.16, 0.04), Kit.c(Kit.PAINT, Color(0.72, 0.55, 0.22)), true)
			for k in 7:                                                   # the sunburst over the canopy
				var a := PI * (0.14 + 0.12 * float(k))
				b.strut(Vector3(u, 3.7, 0.16), Vector3(u + cos(a) * 1.25, 3.7 + sin(a) * 1.1, 0.16), 0.09, Kit.c(Kit.PAINT, Color(0.72, 0.55, 0.22)), false)
		Arch.BRUTAL:
			b.box(Vector3(u, 3.55, 1.0), Vector3(5.2, 0.5, 2.1), t, true)
			for s in [-1.0, 1.0]:
				b.box(Vector3(u + s * 2.2, 1.65, 0.28), Vector3(0.5, 3.3, 0.6), t, false, Vector2.ZERO, MB.F_NZ)
			for k in 5:
				b.box(Vector3(u - 1.6 + 0.8 * float(k), 3.285, 1.2), Vector3(0.10, 0.04, 1.3), lamp, true)
		Arch.FACTORY, Arch.WAREHOUSE, Arch.TENEMENT:
			var steel := w.iron
			b.box(Vector3(u, 3.42, 0.95), Vector3(4.0, 0.10, 1.9), Kit.c(Arch.METAL, Color(0.34, 0.36, 0.36)), true)
			for s in [-1.0, 1.0]:
				b.strut(Vector3(u + s * 1.8, 4.5, 0.05), Vector3(u + s * 1.8, 3.46, 1.75), 0.05, steel, false)
				b.box(Vector3(u + s * 1.62, 1.7, 0.05), Vector3(0.24, 3.4, 0.22), steel, false, Vector2.ZERO, MB.F_NZ)
			b.box(Vector3(u, 3.42, 1.92), Vector3(4.06, 0.22, 0.06), Kit.c(Kit.PAINT, w.accent), true)
			b.box(Vector3(u, 3.28, 0.5), Vector3(1.1, 0.07, 0.16), lamp, true)
		_:
			# a glass canopy on steel arms, slim posts, light under it
			var steel2 := Kit.c(Kit.STEEL, Color(0.62, 0.64, 0.66))
			b.box(Vector3(u, 3.62, 1.15), Vector3(5.4, 0.07, 2.3), Kit.c(Kit.GLASS, Color(0.5, 0.7, 0.8)), true)
			for k in 4:
				var x := u - 2.55 + 1.7 * float(k)
				b.box(Vector3(x, 3.50, 1.15), Vector3(0.09, 0.18, 2.3), steel2, true)
				b.strut(Vector3(x, 4.7, 0.06), Vector3(x, 3.66, 1.9), 0.035, steel2, false)
			b.box(Vector3(u, 3.60, 2.30), Vector3(5.5, 0.18, 0.08), steel2, true)
			for s in [-1.0, 1.0]:
				b.cylinder(Vector3(u + s * 2.0, 0.0, 1.75), 0.11, 3.5, 10, steel2, -1.0, false)
				b.box(Vector3(u + s * 1.7, 1.72, 0.03), Vector3(0.14, 3.44, 0.16), steel2, false, Vector2.ZERO, MB.F_NZ)
			b.box(Vector3(u, 3.39, 1.15), Vector3(4.6, 0.03, 0.10), lamp, true)
	if w.q > 0 and w.st != Arch.BRUTAL:                                # two lanterns on brackets
		for s in [-1.0, 1.0]:
			var x2: float = u + s * (2.15 if w.st != Arch.DECO else 2.4)
			b.box(Vector3(x2, 2.62, 0.16), Vector3(0.05, 0.05, 0.3), w.iron, true)
			b.box(Vector3(x2, 2.45, 0.30), Vector3(0.20, 0.32, 0.20), lamp, true)
			b.box(Vector3(x2, 2.64, 0.30), Vector3(0.28, 0.06, 0.28), w.iron, true)


## Balconies on the window grid. how 1: some on the second floor and under the roof (stone, balusters), 2: a run on every floor (iron rails, plants), 3: odd ones (sheet rails).
static func _balconies(w: W, how: int, look: int) -> void:
	if not w.street or w.nfl < 2:
		return
	var b := w.b
	var limit: int = [4, 7, 9, 40][clampi(w.q, 0, 3)]
	var d := 1.05
	for k in range(1 if how != 2 else 0, mini(w.nfl, limit)):
		var y := w.floor_y(k) + w.win.y * w.fh - 0.10
		if how == 2:
			y = w.floor_y(k) + 0.02
			if k == 0:
				continue
		var spans: Array[Vector2] = []
		if how == 1:
			if k == 1 or k == w.nfl - 1:
				for c in range(1, w.ncol - 1):
					if (c + k) % 2 == 0:
						spans.append(Vector2(w.col_u(c) - w.cw * 0.46, w.col_u(c) + w.cw * 0.46))
		elif how == 2:
			var a := 0
			while a < w.ncol:
				var n := 2 if (a / 2 + k) % 3 != 0 or w.ncol < 5 else 1
				if (a + k * 2) % 5 != 4:
					spans.append(Vector2(float(a) * w.cw + 0.15, minf(float(a + n) * w.cw, w.fw) - 0.15))
				a += n
		else:
			var c2 := (k * 3 + int(w.fw)) % maxi(w.ncol, 1)
			spans.append(Vector2(w.col_u(c2) - w.cw * 0.48, w.col_u(c2) + w.cw * 0.48))
		for s in spans:
			if s.y - s.x < 0.8 or s.x < 0.0 or s.y > w.fw:
				continue
			_balcony(w, s.x, s.y, y, d, look)


static func _balcony(w: W, u0: float, u1: float, y: float, d: float, look: int) -> void:
	var b := w.b
	var mid := (u0 + u1) * 0.5
	var ln := u1 - u0
	b.box(Vector3(mid, y, d * 0.5), Vector3(ln, 0.16, d), w.trim, true, Vector2.ZERO, MB.F_NZ)
	if look == 0:
		for s in [-1.0, 1.0]:
			b.box(Vector3(mid + s * (ln * 0.5 - 0.25), y - 0.28, d * 0.32), Vector3(0.2, 0.4, d * 0.62), w.trim, true, Vector2.ZERO, MB.F_NZ)
		b.box(Vector3(mid, y + 1.0, d - 0.1), Vector3(ln, 0.12, 0.2), w.trim, true)
		var n := int(ln / 0.27)
		for k in n + 1:
			var u := u0 + 0.06 + (ln - 0.12) * float(k) / float(n)
			b.cylinder(Vector3(u, y + 0.08, d - 0.1), 0.075, 0.88, 5 if w.q > 1 else 4, w.trim, 0.045, false)
		for s in [u0 + 0.06, u1 - 0.06]:
			b.box(Vector3(s, y + 0.55, d * 0.5), Vector3(0.12, 1.0, d - 0.1), w.trim, true, Vector2.ZERO, MB.F_NZ)
	elif look == 1:
		b.box(Vector3(mid, y + 1.02, d - 0.04), Vector3(ln, 0.05, 0.05), w.iron, true)
		b.box(Vector3(mid, y + 0.18, d - 0.04), Vector3(ln, 0.04, 0.04), w.iron, true)
		var n2 := int(ln / [1.2, 0.5, 0.26, 0.2][clampi(w.q, 0, 3)])
		for k in n2 + 1:
			b.box(Vector3(u0 + ln * float(k) / float(n2), y + 0.55, d - 0.04), Vector3(0.025, 0.95, 0.025), w.iron, false, Vector2.ZERO, MB.F_TOP)
		for s in [u0, u1]:
			b.box(Vector3(s, y + 1.02, d * 0.5), Vector3(0.05, 0.05, d), w.iron, true)
			b.box(Vector3(s, y + 0.55, d * 0.5), Vector3(0.025, 0.9, 0.025), w.iron, false)
		if w.rng.randf() < 0.65 and w.q > 0:                                     # flower boxes
			var x := lerpf(u0 + 0.5, u1 - 0.5, w.rng.randf())
			b.box(Vector3(x, y + 0.72, d + 0.06), Vector3(0.8, 0.2, 0.22), Kit.c(Kit.PAINT, Color(0.45, 0.22, 0.12)), true)
			b.sphere(Vector3(x, y + 0.90, d + 0.06), Vector3(0.44, 0.20, 0.17), 6, 3, Kit.c(Kit.PLANT, Color(0.10, 0.30, 0.08)))
			b.sphere(Vector3(x - 0.15, y + 0.98, d + 0.12), Vector3(0.16, 0.10, 0.10), 4, 2, Kit.c(Kit.PLANT, [Color(0.75, 0.12, 0.20), Color(0.85, 0.55, 0.10), Color(0.70, 0.25, 0.60)][w.rng.randi() % 3]))
	else:
		b.box(Vector3(mid, y + 0.58, d - 0.03), Vector3(ln, 0.95, 0.04), Kit.c(Arch.METAL, [Color(0.30, 0.42, 0.40), Color(0.52, 0.34, 0.20), Color(0.40, 0.42, 0.44)][w.rng.randi() % 3]), true)
		for s in [u0, u1]:
			b.box(Vector3(s, y + 0.58, d * 0.5), Vector3(0.04, 0.95, d), Kit.c(Arch.METAL, Color(0.36, 0.38, 0.38)), true)
		b.box(Vector3(mid - ln * 0.2, y + 0.4, d * 0.4), Vector3(0.5, 0.65, 0.4), Kit.c(Kit.PAINT, Color(0.5, 0.5, 0.48)), true)


static func _shutters(w: W) -> void:
	if w.q < 1 or not w.street:
		return
	var col := Kit.c(Kit.PAINT, [Color(0.12, 0.34, 0.32), Color(0.16, 0.26, 0.42), Color(0.42, 0.16, 0.12), Color(0.22, 0.34, 0.16)][int(w.fw * 7.0 + w.h_total) % 4])
	var sw := (w.win.x) * w.cw * 0.85
	var wh := (w.win.w - w.win.y) * w.fh
	for k in mini(w.nfl, 8 if w.q < 3 else 30):
		for c in w.ncol:
			if w.rng.randf() < 0.25:
				continue
			var y := w.floor_y(k) + (w.win.y + w.win.w) * 0.5 * w.fh
			for s in [-1.0, 1.0]:
				var x: float = w.col_u(c) + s * ((w.win.z - w.win.x) * 0.5 * w.cw + sw * 0.5)
				w.b.box(Vector3(x, y, 0.045), Vector3(sw, wh, 0.07), col, true, Vector2.ZERO, MB.F_NZ)
				if w.q >= 2 and k < 4:
					for l in 5:
						w.b.box(Vector3(x, y - wh * 0.4 + wh * 0.2 * float(l), 0.085), Vector3(sw * 0.72, 0.05, 0.02), col, true, Vector2.ZERO, MB.F_NZ)


## Three-sided bay windows running up a column of windows.
static func _bays(w: W, every: int) -> void:
	if not w.street or w.nfl < 3 or w.ncol < 4 or w.q < 1:
		return
	var b := w.b
	var y0 := w.floor_y(0) + 0.25
	var y1 := w.floor_y(mini(w.nfl, 8 if w.q < 3 else 30)) - 0.35
	if y1 > w.y1 - 1.6:
		y1 = w.y1 - 1.6
	for c in range(1, w.ncol - 1, 2 + every):
		_bay(b, w, w.col_u(c), w.cw * 0.50, y0, y1, 0.9)


static func _bay(b: MB, w: W, u: float, hw: float, y0: float, y1: float, d: float) -> void:
	var gl := Kit.c(Kit.ROOM, Color(0.4, 0.5, 0.6))
	var pts := [Vector2(u - hw, 0.0), Vector2(u - hw * 0.55, d), Vector2(u + hw * 0.55, d), Vector2(u + hw, 0.0)]
	var nf := maxi(1, int(round((y1 - y0) / w.fh)))
	var fh := (y1 - y0) / float(nf)
	for s in 3:
		var p: Vector2 = pts[s]
		var q: Vector2 = pts[s + 1]
		var dir := (q - p).normalized()
		var n := Vector3(-dir.y, 0.0, dir.x)
		if n.z < 0.0:
			n = -n
		var l := p.distance_to(q)
		for k in nf:
			var ya := y0 + float(k) * fh
			var quad := func(a: float, c: float, h0: float, h1: float, dep: float, col: Color) -> void:
				var A := p + dir * a * l
				var C := p + dir * c * l
				var o2 := n * dep
				b.quad(Vector3(A.x, h0, A.y) + o2, Vector3(C.x, h0, C.y) + o2, Vector3(C.x, h1, C.y) + o2, Vector3(A.x, h1, A.y) + o2, n, col)
			quad.call(0.0, 1.0, ya, ya + 0.85, 0.0, w.wall if w.st != Arch.PALACE else w.trim)
			quad.call(0.0, 1.0, ya + fh - 0.45, ya + fh, 0.0, w.wall if w.st != Arch.PALACE else w.trim)
			quad.call(0.0, 0.13, ya + 0.85, ya + fh - 0.45, 0.0, w.trim)
			quad.call(0.87, 1.0, ya + 0.85, ya + fh - 0.45, 0.0, w.trim)
			quad.call(0.10, 0.90, ya + 0.80, ya + fh - 0.40, -0.10, gl)
			quad.call(0.47, 0.53, ya + 0.85, ya + fh - 0.45, -0.05, w.trim)
			quad.call(0.10, 0.90, ya + fh - 1.05, ya + fh - 0.98, -0.05, w.trim)
			quad.call(-0.02, 1.02, ya + 0.78, ya + 0.90, 0.07, w.trim)
	# foot and hood
	for e in 2:
		var yy := y0 if e == 0 else y1
		var tip := yy - 0.8 if e == 0 else yy + 0.55
		for s in 3:
			var p3: Vector2 = pts[s]
			var q3: Vector2 = pts[s + 1]
			var n3 := Vector3(-(q3 - p3).y, 0.0, (q3 - p3).x).normalized()
			if n3.z < 0.0:
				n3 = -n3
			b.quad(Vector3(p3.x, yy, p3.y), Vector3(q3.x, yy, q3.y), Vector3(u, tip, 0.02), Vector3(u, tip, 0.02), (n3 + Vector3(0, -0.6 if e == 0 else 1.0, 0)).normalized(), w.trim if e == 0 else Kit.c(Kit.PAINT, Color(0.18, 0.30, 0.27)))


static func _fire_escape(w: W) -> void:
	var b := w.b
	var it := Kit.c(Kit.PAINT, Color(0.13, 0.12, 0.12))
	var c := clampi(w.ncol / 2 - 1, 0, maxi(w.ncol - 2, 0))
	var u0 := float(c) * w.cw + 0.1
	var u1 := minf(u0 + w.cw * 2.0 - 0.2, w.fw - 0.3)
	var d := 1.15
	var nf := mini(w.nfl, 9 if w.q < 3 else 24)
	for k in nf:
		var y := w.floor_y(k) + w.win.y * w.fh - 0.16
		b.box(Vector3((u0 + u1) * 0.5, y, d * 0.5), Vector3(u1 - u0, 0.06, d), it, true)
		for h in [0.5, 1.0]:
			b.box(Vector3((u0 + u1) * 0.5, y + h, d), Vector3(u1 - u0, 0.04, 0.04), it, true)
			for s in [u0, u1]:
				b.box(Vector3(s, y + h, d * 0.5), Vector3(0.04, 0.04, d), it, true)
		var np := int((u1 - u0) / (0.28 if w.q >= 2 else 0.7))
		for j in np + 1:
			b.box(Vector3(lerpf(u0, u1, float(j) / float(np)), y + 0.5, d), Vector3(0.022, 1.0, 0.022), it, false, Vector2.ZERO, MB.F_TOP)
		for s in [u0 + 0.2, u1 - 0.2]:
			b.strut(Vector3(s, y - 0.75, 0.02), Vector3(s, y - 0.05, d - 0.1), 0.05, it, false)
		if k + 1 < nf:                                               # the stair to the next landing
			var flip := k % 2 == 0
			var a := Vector3(u0 + 0.5 if flip else u1 - 0.5, y, d * 0.55)
			var e := Vector3(u1 - 0.5 if flip else u0 + 0.5, y + w.fh, d * 0.55)
			for z in [-0.3, 0.3]:
				b.strut(a + Vector3(0, 0, z), e + Vector3(0, 0, z), 0.05, it, false)
			var nt := 9 if w.q >= 2 else 5
			for j in nt:
				b.box(a.lerp(e, (float(j) + 0.5) / float(nt)), Vector3(0.24, 0.03, 0.6), it, true)
	# the drop ladder
	var yl := w.floor_y(0) + w.win.y * w.fh - 0.16
	for z in [-0.2, 0.2]:
		b.box(Vector3(u0 + 0.5 + z, yl - 1.0, d + 0.05), Vector3(0.04, 2.1, 0.04), it, true)
	for j in 6:
		b.box(Vector3(u0 + 0.5, yl - 1.9 + 0.34 * float(j), d + 0.05), Vector3(0.4, 0.03, 0.03), it, true)


static func _acs(w: W, share: float) -> void:
	if w.q < 1:
		return
	var b := w.b
	for k in mini(w.nfl, 8 if w.q < 3 else 24):
		for c in w.ncol:
			if w.rng.randf() > share:
				continue
			var x := w.col_u(c)
			var y := w.floor_y(k) + w.win.y * w.fh + 0.28
			b.box(Vector3(x, y, 0.12), Vector3(0.78, 0.50, 0.62), Kit.c(Kit.PAINT, Color(0.60, 0.60, 0.56)), true, Vector2.ZERO, MB.F_NZ)
			b.box(Vector3(x, y, 0.435), Vector3(0.66, 0.38, 0.02), Kit.c(Kit.RUBBER, Color(0.10, 0.10, 0.10)), true)
			if w.q >= 2:
				for l in 4:
					b.box(Vector3(x, y - 0.14 + 0.09 * float(l), 0.45), Vector3(0.66, 0.02, 0.02), Kit.c(Kit.PAINT, Color(0.45, 0.45, 0.43)), true)
				b.strut(Vector3(x - 0.3, y - 0.55, 0.02), Vector3(x - 0.3, y - 0.26, 0.38), 0.035, w.iron, false)
				b.strut(Vector3(x + 0.3, y - 0.55, 0.02), Vector3(x + 0.3, y - 0.26, 0.38), 0.035, w.iron, false)


static func _pipes(w: W) -> void:
	var b := w.b
	var pc := Kit.c(Kit.PAINT, Color(0.30, 0.20, 0.15) if w.st != Arch.FACTORY else Color(0.55, 0.52, 0.30))
	for s in [0.42, w.fw - 0.42]:
		if w.rng.randf() < 0.3:
			continue
		var y0 := w.y0 + 0.2
		b.cylinder(Vector3(s, y0, 0.40), 0.085, w.y1 - 0.7 - y0, 7, pc, -1.0, false)
		b.box(Vector3(s, w.y1 - 0.62, 0.34), Vector3(0.42, 0.34, 0.36), pc, true)
		var y := y0 + 2.0
		while y < w.y1 - 1.5:
			b.box(Vector3(s, y, 0.28), Vector3(0.26, 0.07, 0.34), pc, true)
			y += 3.5
	if w.st == Arch.FACTORY and w.street:
		for k in 2:
			var y2 := w.y0 + w.gh + 0.9 + 0.34 * float(k)
			b.box(Vector3(w.fw * 0.5, y2, 0.36), Vector3(w.fw - 1.2, 0.16, 0.16), Kit.c(Kit.PAINT, Color(0.50, 0.46, 0.18) if k == 0 else Color(0.34, 0.36, 0.38)), true)


static func _anchors(w: W) -> void:
	if w.q < 1:
		return
	for k in range(1, mini(w.nfl, 8)):
		for c in range(0, w.ncol + 1, 2):
			var x := clampf(float(c) * w.cw, 0.5, w.fw - 0.5)
			var y := w.floor_y(k)
			for a in 2:
				var s := w.b.verts.size()
				w.b.box(Vector3.ZERO, Vector3(0.62, 0.10, 0.06), w.iron, true)
				w.b.xform_from(s, Transform3D(Basis(Vector3.BACK, PI * 0.25 + PI * 0.5 * float(a)), Vector3(x, y, 0.28)))


## A loading dock with a corrugated canopy, a hoist beam over the top doors.
static func _dock(w: W) -> void:
	var b := w.b
	var nb := Arch.bays(w.fw)
	var bw := w.fw / float(nb)
	var k := (int(w.fw) + w.nfl) % nb
	var u := (float(k) + 0.5) * bw
	if w.door_u > 0.0 and absf(w.door_u - u) < bw + 0.8:
		u = (float((k + 2) % nb) + 0.5) * bw
		if absf(w.door_u - u) < bw * 0.5 + 2.0:
			return
	b.box(Vector3(u, 3.55, 1.0), Vector3(bw + 1.0, 0.08, 2.0), Kit.c(Arch.METAL, Color(0.42, 0.26, 0.18)), true)
	for s in [-1.0, 1.0]:
		b.strut(Vector3(u + s * bw * 0.45, 4.8, 0.05), Vector3(u + s * bw * 0.45, 3.6, 1.8), 0.06, w.iron, false)
		b.cylinder(Vector3(u + s * (bw * 0.5 - 0.1), 0.0, 0.34), 0.11, 1.0, 8, Kit.c(Kit.PAINT, Color(0.75, 0.55, 0.08)))
	for l in 9:
		b.box(Vector3(u, 0.35 + 0.33 * float(l), 0.02), Vector3(bw - 0.7, 0.27, 0.06), Kit.c(Kit.PAINT, Color(0.36, 0.40, 0.40)), true, Vector2.ZERO, MB.F_NZ)
	var y := w.y1 - 1.0
	b.box(Vector3(u, y, 1.0), Vector3(0.22, 0.34, 2.2), w.iron, true)
	b.strut(Vector3(u, y - 0.15, 1.8), Vector3(u, y - 2.2, 1.8), 0.035, w.iron, false)
	b.box(Vector3(u, y - 2.4, 1.8), Vector3(0.3, 0.4, 0.2), Kit.c(Kit.PAINT, Color(0.75, 0.55, 0.08)), true)


static func _flutes(w: W) -> void:
	# gold bands in the spandrels and stepped caps on the piers that rise over the roof line
	var b := w.b
	var gold := Kit.c(Kit.PAINT, Color(0.66, 0.48, 0.18))
	var lim := mini(w.nfl, 7 if w.q < 3 else 40)
	if w.q > 0:
		for k in range(1, lim):
			for c in w.ncol:
				var u := w.col_u(c)
				var y := w.floor_y(k)
				for z in 3:                                            # a chevron
					var yy := y - 0.18 + 0.15 * float(z)
					b.strut(Vector3(u - w.cw * 0.20, yy - 0.16, -w.deep * 0.45 + 0.06), Vector3(u, yy + 0.10, -w.deep * 0.45 + 0.06), 0.05, gold, false)
					b.strut(Vector3(u, yy + 0.10, -w.deep * 0.45 + 0.06), Vector3(u + w.cw * 0.20, yy - 0.16, -w.deep * 0.45 + 0.06), 0.05, gold, false)
	for c in w.ncol + 1:
		var x := clampf(float(c) * w.cw, 0.3, w.fw - 0.3)
		var big := c == 0 or c == w.ncol or c == w.ncol / 2
		b.box(Vector3(x, w.y1 + (0.5 if big else 0.25), 0.16), Vector3(0.52, 1.7 if big else 1.1, 0.5), w.trim, true)
		b.box(Vector3(x, w.y1 + (1.5 if big else 0.95), 0.16), Vector3(0.34, 0.5, 0.34), w.trim, true)
		if big:
			b.box(Vector3(x, w.y1 + 1.95, 0.16), Vector3(0.18, 0.6, 0.18), gold, true)


static func _brutal(w: W) -> void:
	var b := w.b
	if w.q < 1:
		return
	# deep hoods over the windows and, on one end, a blind stair tower standing out of the wall
	for k in mini(w.nfl, 9 if w.q < 3 else 30):
		for c in w.ncol:
			if (c + k) % 2 == 0:
				var y := w.floor_y(k) + w.win.w * w.fh + 0.1
				b.quad(Vector3(w.col_u(c) - w.cw * 0.40, y, 0.0), Vector3(w.col_u(c) + w.cw * 0.40, y, 0.0), Vector3(w.col_u(c) + w.cw * 0.40, y - 0.35, 0.85), Vector3(w.col_u(c) - w.cw * 0.40, y - 0.35, 0.85), Vector3(0, 0.92, 0.38), w.trim)
				b.quad(Vector3(w.col_u(c) - w.cw * 0.40, y - 0.18, 0.0), Vector3(w.col_u(c) + w.cw * 0.40, y - 0.18, 0.0), Vector3(w.col_u(c) + w.cw * 0.40, y - 0.47, 0.85), Vector3(w.col_u(c) - w.cw * 0.40, y - 0.47, 0.85), Vector3(0, -0.92, -0.38), w.trim)
				b.box(Vector3(w.col_u(c), y - 0.41, 0.85), Vector3(w.cw * 0.80, 0.13, 0.04), w.trim, true)
	if w.street and w.nfl >= 3 and w.corner != 0:
		var u := 1.5 if w.corner > 0 else w.fw - 1.5
		var rows: Array = []
		for yy in [w.y0 + w.gh, w.y1 + 2.4]:
			var r := PackedVector3Array()
			for j in 9:
				var a := PI * float(j) / 8.0
				r.append(Vector3(u - cos(a) * 1.45, yy, sin(a) * 1.25))
			rows.append(r)
		Kit.loft(b, rows, w.trim)
		var cap := PackedVector3Array(rows[1])
		for j in 8:
			b.quad(cap[j], cap[j + 1], Vector3(u, w.y1 + 2.4, 0.0), Vector3(u, w.y1 + 2.4, 0.0), Vector3.UP, w.trim)
		for k in w.nfl:
			b.box(Vector3(u, w.floor_y(k) + w.fh * 0.5, 1.22), Vector3(0.34, w.fh * 0.5, 0.10), Kit.c(Kit.ROOM, Color(0.5, 0.5, 0.5)), true)


static func _shades(w: W) -> void:
	if w.q < 1:
		return
	var b := w.b
	var m := Kit.c(Kit.PAINT, Color(0.80, 0.80, 0.78))
	for k in mini(w.nfl, 9 if w.q < 3 else 30):
		var y := w.floor_y(k) + w.win.w * w.fh + 0.02
		for s in 3:
			b.box(Vector3(w.fw * 0.5, y, 0.16 + 0.22 * float(s)), Vector3(w.fw - 0.5, 0.035, 0.13), m, true)
		for c in range(0, w.ncol + 1, 2):
			b.box(Vector3(clampf(float(c) * w.cw, 0.3, w.fw - 0.3), y, 0.35), Vector3(0.05, 0.07, 0.72), m, true)


## The street corner of a modern block: rounded balconies with glass rails.
static func _round_balconies(w: W) -> void:
	if w.corner == 0 or w.nfl < 2 or w.q < 1:
		return
	var b := w.b
	var gl := Kit.c(Kit.GLASS, Color(0.5, 0.7, 0.75))
	var cu := w.fw if w.corner > 0 else 0.0
	var inw := -1.0 if w.corner > 0 else 1.0
	for k in range(1, mini(w.nfl, 10 if w.q < 3 else 30)):
		var y := w.floor_y(k) + 0.04
		var ring := PackedVector3Array()
		var ring2 := PackedVector3Array()
		for j in 7:                                                      # a quarter bow from 4.2 m along the wall to the corner's diagonal
			var a := PI * 0.5 * float(j) / 6.0
			ring.append(Vector3(cu + inw * (4.2 - 4.2 * sin(a) * 1.0), y, 0.05 + 1.35 * sin(a * 2.0 if false else a)))
		for p in ring:
			ring2.append(p + Vector3(0, 0.22, 0))
		for j in 6:
			var n := Vector3((ring[j + 1] - ring[j]).z, 0.0, -(ring[j + 1] - ring[j]).x).normalized()
			if n.z < 0.0:
				n = -n
			b.quad(ring[j], ring[j + 1], ring2[j + 1], ring2[j], n, w.trim)
			b.quad(ring2[j], ring2[j + 1], ring2[j + 1] + Vector3(0, 0.95, 0), ring2[j] + Vector3(0, 0.95, 0), n, gl)
			b.quad(ring2[j], ring2[j + 1], Vector3(ring2[j + 1].x, y + 0.22, 0), Vector3(ring2[j].x, y + 0.22, 0), Vector3.UP, w.trim)
			b.quad(ring[j], ring[j + 1], Vector3(ring[j + 1].x, y, 0), Vector3(ring[j].x, y, 0), Vector3.DOWN, w.trim)
			b.strut(ring2[j] + Vector3(0, 0.97, 0), ring2[j + 1] + Vector3(0, 0.97, 0), 0.06, Kit.c(Kit.STEEL, Color(0.7, 0.7, 0.7)), false)


static func _caps(w: W) -> void:
	# the top of a glass tower: a screen of blades over the roof, a lit edge; on the street a floor of stone fins
	var b := w.b
	if not w.top:
		return
	var m := Kit.c(Kit.STEEL, Color(0.62, 0.65, 0.68))
	var n := int(w.fw / (1.7 if w.st == Arch.FINS else 2.6))
	var hh := 2.6 if w.st == Arch.FINS else 1.7
	for k in n + 1:
		b.box(Vector3(w.fw * float(k) / float(n), w.y1 + hh * 0.5, 0.12), Vector3(0.10, hh, 0.55), m, true)
	b.box(Vector3(w.fw * 0.5, w.y1 + hh, 0.12), Vector3(w.fw + 0.3, 0.14, 0.60), m, true)
	if w.st == Arch.GLASS:
		for k in n:
			b.box(Vector3(w.fw * (float(k) + 0.5) / float(n), w.y1 + hh * 0.52, 0.10), Vector3(w.fw / float(n) - 0.2, hh * 0.86, 0.04), Kit.c(Kit.GLASS, Color(0.4, 0.6, 0.7)), false)


static func _ducts(w: W) -> void:
	if not w.street or w.q < 1 or w.nfl < 2:
		return
	var b := w.b
	var m := Kit.c(Kit.STEEL, Color(0.55, 0.57, 0.58))
	var u := w.fw * (0.22 if w.corner > 0 else 0.78)
	var y0 := w.y0 + w.gh + 0.6
	b.box(Vector3(u, (y0 + w.y1 + 1.2) * 0.5, 0.55), Vector3(0.9, w.y1 + 1.2 - y0, 0.7), m, true)
	var y := y0 + 1.2
	while y < w.y1:
		b.box(Vector3(u, y, 0.55), Vector3(0.98, 0.07, 0.78), m, true)
		y += 1.5
	b.box(Vector3(u, w.y1 + 1.2, 0.2), Vector3(1.1, 0.5, 1.7), m, true)
	# a caged ladder
	var x := w.fw - u
	for s in [-0.22, 0.22]:
		b.box(Vector3(x + s, (3.0 + w.y1 + 1.0) * 0.5, 0.34), Vector3(0.04, w.y1 - 2.0, 0.04), w.iron, true)
	y = 3.2
	while y < w.y1 + 0.9:
		b.box(Vector3(x, y, 0.34), Vector3(0.44, 0.03, 0.03), w.iron, true)
		y += 0.36 if w.q >= 2 else 0.8


static func _laundry(w: W) -> void:
	if not w.street or w.q < 1:
		return
	var b := w.b
	for k in range(1, mini(w.nfl, 7)):
		if w.rng.randf() < 0.45:
			continue
		var u := w.rng.randf_range(1.0, maxf(w.fw - 5.0, 1.2))
		var y := w.floor_y(k) + w.fh * 0.72
		for s in [0.0, 3.2]:
			b.strut(Vector3(u + s, y, 0.0), Vector3(u + s, y + 0.06, 0.95), 0.035, w.iron, false)
		for z in [0.4, 0.9]:
			b.box(Vector3(u + 1.6, y + 0.04, z), Vector3(3.2, 0.012, 0.012), w.iron, false)
			var x := u + 0.15
			while x < u + 2.8:
				var lw := w.rng.randf_range(0.35, 0.6)
				var lh := w.rng.randf_range(0.5, 0.95)
				if w.rng.randf() < 0.75:
					b.box(Vector3(x + lw * 0.5, y - lh * 0.5, z), Vector3(lw, lh, 0.02), Kit.c(Kit.CLOTH, [Color(0.75, 0.73, 0.68), Color(0.22, 0.34, 0.55), Color(0.62, 0.20, 0.16), Color(0.70, 0.58, 0.22), Color(0.24, 0.42, 0.34)][w.rng.randi() % 5]), false)
				x += lw + 0.08


static func _braces(w: W) -> void:
	# the steel frame outside the glass: crosses over four floors, round nodes
	var b := w.b
	var m := Kit.c(Kit.PAINT, Color(0.44, 0.17, 0.09) if int(w.h_total + w.fw) % 2 == 0 else Color(0.30, 0.33, 0.37))
	var y := w.y0 + w.gh
	var step := w.fh * 4.0
	var half := w.fw * 0.5
	var z := 0.62
	while y < w.y1 - 2.0:
		var y2 := minf(y + step, w.y1 - 0.3)
		for s in 2:
			var a := Vector3(half * float(s), y, z)
			var c := Vector3(half * float(s + 1), y2, z)
			b.strut(a, c, 0.34, m, false)
			b.strut(Vector3(c.x, a.y, z), Vector3(a.x, c.y, z), 0.30, m, false)
		for s in 3:
			var at := Vector3(half * float(s), y, z)
			b.box(at, Vector3(0.62, 0.62, 0.42), m, true)
			b.box(at - Vector3(0, 0, 0.35), Vector3(0.26, 0.26, 0.6), m, true)
		y = y2
	b.box(Vector3(half, w.y1 + 0.1, z), Vector3(w.fw + 1.0, 0.45, 0.45), m, true)


## A round oriel on the street corner with a domed or pointed roof. Made once, by the x face.
static func _turret(w: W, b2) -> void:
	if w.corner == 0 or not w.grounded or w.nfl < 2 or int(b2.index) % 3 == 0 or w.q < 1:
		return
	var b := w.b
	var cu := w.fw if w.corner > 0 else 0.0
	var made_here: bool = (w.corner > 0)                     # the two street walls meet at one corner: one of them has it at fw, the other at 0
	if not made_here:
		return
	var r := 1.55
	var at := Vector3(cu, 0.0, 0.0)
	var y0 := w.y0 + w.gh + 0.2
	var y1 := w.y1 + (1.4 if w.h_total < 30.0 else 0.6)
	var seg := 12
	var gl := Kit.c(Kit.ROOM, Color(0.4, 0.5, 0.6))
	b.cylinder(at + Vector3(0, y0 - 1.3, 0), 0.25, 1.3, seg, w.trim, r, false)
	var nf := maxi(1, int(round((y1 - y0) / w.fh)))
	var fh := (y1 - y0) / float(nf)
	for k in nf:
		var y := y0 + float(k) * fh
		b.cylinder(at + Vector3(0, y, 0), r, 0.9, seg, w.wall, -1.0, false)
		b.cylinder(at + Vector3(0, y + 0.86, 0), r + 0.08, 0.12, seg, w.trim, -1.0, true, true)
		b.cylinder(at + Vector3(0, y + 0.95, 0), r - 0.16, fh - 1.5, seg, gl, -1.0, false)
		b.cylinder(at + Vector3(0, y + fh - 0.56, 0), r, 0.56, seg, w.wall, -1.0, false)
		for s in 6:
			var a := TAU * (float(s) + 0.5) / 6.0
			b.box(at + Vector3(cos(a) * (r - 0.06), y + 0.95 + (fh - 1.5) * 0.5, sin(a) * (r - 0.06)), Vector3(0.24, fh - 1.5, 0.24), w.trim, false, Vector2.ZERO, MB.F_TOP)
	b.cylinder(at + Vector3(0, y1, 0), r + 0.05, 0.2, seg, w.trim, r + 0.35, false)
	b.cylinder(at + Vector3(0, y1 + 0.2, 0), r + 0.35, 0.12, seg, w.trim)
	var roof := Kit.c(Kit.PAINT, Color(0.16, 0.34, 0.30) if w.st == Arch.PALACE else Color(0.46, 0.20, 0.12))
	if w.st == Arch.PALACE:
		b.sphere(at + Vector3(0, y1 + 0.3, 0), Vector3(r + 0.1, 1.9, r + 0.1), seg, 8, roof)
		b.cylinder(at + Vector3(0, y1 + 2.1, 0), 0.16, 0.9, 6, w.trim, 0.1)
		b.sphere(at + Vector3(0, y1 + 3.1, 0), Vector3(0.2, 0.2, 0.2), 6, 4, Kit.c(Kit.PAINT, Color(0.75, 0.55, 0.15)))
	else:
		b.cylinder(at + Vector3(0, y1 + 0.3, 0), r + 0.3, 3.2, seg, roof, 0.04, false)
		b.cylinder(at + Vector3(0, y1 + 3.3, 0), 0.05, 1.0, 5, w.iron)


# --- the roof edge ------------------------------------------------------------------------------------------------------------------

static func _roof(mb: MB, b, st: int, q: int, rng: RandomNumberGenerator, sx: int, sz: int) -> void:
	if q < 1:
		return
	var lot: CityLayout.Lot = b.lot
	var p: Array = BM.top_part(b.cls)
	var x0: float = p[0] * lot.w
	var x1: float = p[1] * lot.w
	var z0: float = p[2] * lot.d
	var z1: float = p[3] * lot.d
	var y := lot.h
	match st:
		Arch.FACTORY:                                        # saw-tooth roof lights along the back half
			var n := int((x1 - x0) / 3.2)
			var zb := z0 + 0.8 if sz == 2 else z1 - 0.8 - (z1 - z0) * 0.34
			var ze := zb + (z1 - z0) * 0.34
			for k in n:
				var a := x0 + 0.6 + (x1 - x0 - 1.2) * float(k) / float(n)
				var e := x0 + 0.6 + (x1 - x0 - 1.2) * float(k + 1) / float(n)
				mb.quad(Vector3(a, y, zb), Vector3(a, y, ze), Vector3(a, y + 1.5, ze), Vector3(a, y + 1.5, zb), Vector3.LEFT, Kit.c(Kit.ROOM, Color(0.5, 0.6, 0.6)))
				mb.quad(Vector3(a, y + 1.5, zb), Vector3(a, y + 1.5, ze), Vector3(e, y, ze), Vector3(e, y, zb), Vector3((1.5), e - a, 0).normalized(), Kit.c(Arch.METAL, Color(0.42, 0.44, 0.45)))
				for zz in [zb, ze]:
					mb.quad(Vector3(a, y, zz), Vector3(e, y, zz), Vector3(a, y + 1.5, zz), Vector3(a, y + 1.5, zz), Vector3(0, 0, -1 if zz == zb else 1), Kit.c(Arch.METAL, Color(0.36, 0.38, 0.40)))
		Arch.WAREHOUSE, Arch.WALKUP:                       # a water tank on legs over the back corner
			if int(b.index) % 2 == 0:
				var at := Vector3(x0 + 2.4 if sx == 0 else x1 - 2.4, y, z0 + 2.4 if sz == 2 else z1 - 2.4)
				var wood := Kit.c(Kit.PAINT, Color(0.36, 0.22, 0.13))
				for s in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
					mb.strut(at + s * 1.05, at + s * 0.85 + Vector3(0, 2.6, 0), 0.14, Kit.c(Kit.PAINT, Color(0.14, 0.14, 0.14)), false)
				mb.cylinder(at + Vector3(0, 2.6, 0), 1.4, 2.7, 14, wood, 1.3, false, true)
				for k in 4:
					mb.cylinder(at + Vector3(0, 2.8 + 0.65 * float(k), 0), 1.43, 0.06, 14, Kit.c(Kit.PAINT, Color(0.12, 0.12, 0.12)), -1.0, false)
				mb.cylinder(at + Vector3(0, 5.3, 0), 1.55, 1.0, 14, Kit.c(Kit.PAINT, Color(0.24, 0.24, 0.24)), 0.05, false)
		Arch.EXO, Arch.GLASS:
			if lot.h >= 60.0 and int(b.index) % 2 == 1:    # a lattice mast at the back corner
				var at2 := Vector3(x0 + 1.2 if sx == 0 else x1 - 1.2, y, z0 + 1.2 if sz == 2 else z1 - 1.2)
				var m := Kit.c(Kit.PAINT, Color(0.62, 0.14, 0.10))
				var mw := Kit.c(Kit.PAINT, Color(0.75, 0.75, 0.73))
				for s in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
					mb.strut(at2 + s, at2 + s * 0.3 + Vector3(0, 13.0, 0), 0.08, m, false)
				for k in 8:
					var f0 := 1.0 - 0.7 * float(k) / 8.0
					var yy := y + 13.0 * float(k) / 8.0
					mb.strut(Vector3(at2.x - 0.5 * f0, yy, at2.z - 0.5 * f0), Vector3(at2.x + 0.5 * f0, yy + 1.6, at2.z - 0.5 * f0), 0.05, mw, false)
					mb.strut(Vector3(at2.x + 0.5 * f0, yy, at2.z + 0.5 * f0), Vector3(at2.x - 0.5 * f0, yy + 1.6, at2.z + 0.5 * f0), 0.05, mw, false)
				mb.box(at2 + Vector3(0, 13.1, 0), Vector3(0.3, 0.3, 0.3), Kit.c(Kit.LAMP, Color(1.0, 0.1, 0.08)), true)
