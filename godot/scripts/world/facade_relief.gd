class_name FacadeRelief
extends RefCounted
## w150: real relief on the facades near the player (owner: "Buildings are not detailed", boxes with painted windows). One MultiMesh of ONE box (ten triangles, no back), one draw call,
## every tier. Near the camera the facade shader sets the glass of a building back by the depth of its style (building_core.gdshaderinc relief_k) and this family puts piers, floor bands,
## lintels, shop posts and sign boxes where the wall was: windows are holes with real sides. Every box paints itself with the same facade code at the same place, so the relief grows out of
## the painted wall between 97 % and 80 % of the radius and nothing pops. Only walls that face the camera and lie in its view are submitted.
## Colliders do not change: the front of the boxes is the old wall plane (floor lines and piers stand out by less than the hero's radius).
## Boxes of a wall are made once and kept (`_faces`), a new window only joins them.

const Arch := preload("res://scripts/world/arch_styles.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const MB := preload("res://scripts/world/mesh_builder.gd")
const SHADER := preload("res://assets/shaders/building_relief.gdshader")

## Radius (metres from the camera to the building) per tier: LOW+ off.
const RADIUS: Array[float] = [44.0, 56.0, 78.0]
const RADIUS_ULTRA := 135.0
const CAP := 9000
const STEP := 2.5
const TURN := 0.14                                  ## radians the view may turn before the window is joined again
const FACE_N: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const STRIDE := 20

static var on := OS.get_environment("W150R_OLD") != "1"

var node: MultiMeshInstance3D
var mm: MultiMesh
var material: ShaderMaterial
var radius := 0.0
var shown := 0
var windows := WindowUnits.new()                     ## frames, mullions, sills in the recesses (window_units.gd)
var near_lots: Array[int] = []                       ## lots inside the radius (arch_detail.gd builds its pieces for the nearest of them)
var rebuilds := 0
var _city: City
var _faces := {}                                    ## lot index * 4 + face -> PackedFloat32Array of instances
var _door_at := {}
var _cells := {}                                    ## Vector2i(80 m cell) -> lot indices
var _eye := Vector3(1e9, 0, 0)
var _dir := Vector2.ZERO
var _sig := 0
var _rings := false                                 ## round window heads are cut out (MED and up: the stone ring of window_units.gd covers the edge)


static func box_mesh() -> ArrayMesh:
	var b := MB.new()
	b.box(Vector3.ZERO, Vector3.ONE, Color.WHITE, true, Vector2.ZERO, MB.F_NZ)          # +Z is the front; the back never shows
	return b.build(null, false, false)


static func data_texture(buildings: Array) -> ImageTexture:
	var rows := int(ceil(float(buildings.size()) / 64.0))
	var img := Image.create_empty(256, maxi(rows, 1), false, Image.FORMAT_RGBAF)
	for i in buildings.size():
		var b = buildings[i]
		var x := (i % 64) * 4
		var y := i / 64
		img.set_pixel(x, y, Color(b.lot.cx, b.lot.cz, b.lot.w, b.lot.d))
		img.set_pixel(x + 1, y, Color(b.lot.h, b.seed, float(b.lot.neon), float(b.arch)))
		img.set_pixel(x + 2, y, b.tint)
		img.set_pixel(x + 3, y, Color(float(b.flags), 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


func setup(city: City, parent: Node3D, base: ShaderMaterial) -> void:
	_city = city
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = box_mesh()
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	material = base.duplicate() as ShaderMaterial
	material.shader = SHADER
	var data := data_texture(city.building_data)
	material.set_shader_parameter(&"relief_data", data)
	windows.setup(city, parent, data)
	node = MultiMeshInstance3D.new()
	node.name = "FacadeRelief"
	node.multimesh = mm
	node.material_override = material
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-City.AABB_R, -4.0, -City.AABB_R), Vector3(2.0 * City.AABB_R, 140.0, 2.0 * City.AABB_R))
	node.visible = false
	parent.add_child(node)
	for i in city.building_data.size():
		var lot: CityLayout.Lot = city.building_data[i].lot
		var c := Vector2i(int(floor((lot.cx + CityLayout.HALF) / CityLayout.PITCH)), int(floor((lot.cz + CityLayout.HALF) / CityLayout.PITCH)))
		if not _cells.has(c):
			_cells[c] = PackedInt32Array()
		var arr: PackedInt32Array = _cells[c]
		arr.append(i)
		_cells[c] = arr


func set_tier(tier: int) -> void:
	radius = 0.0 if (not on or (tier == 0 and LowPlus.on())) else Ultra.pick(RADIUS[clampi(tier, 0, 2)], RADIUS_ULTRA)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Ultra.on() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sig = 0
	_eye = Vector3(1e9, 0, 0)
	node.visible = radius > 0.0
	_rings = tier >= 1
	_faces.clear()
	windows.set_tier(tier, radius)


## The boxes paint with every setting of the wall they stand in front of (tier changes set them on the facade material).
func sync(base: ShaderMaterial) -> void:
	if material == null or base.shader == null:
		return
	for u: Dictionary in base.shader.get_shader_uniform_list():
		var k := StringName(u["name"])
		if k != &"relief_eye" and k != &"relief_data" and k != &"shop_hide":
			material.set_shader_parameter(k, base.get_shader_parameter(k))


## Every frame: the radius and the eye go to the facade materials, the window follows the camera.
func update(eye: Vector3, dir: Vector2, half: float, mats: Array) -> void:
	var r := radius
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(&"relief_eye", Vector4(eye.x, eye.y, eye.z, r))
	material.set_shader_parameter(&"relief_eye", Vector4(eye.x, eye.y, eye.z, r))
	for m: ShaderMaterial in windows.materials:
		m.set_shader_parameter(&"relief_eye", Vector4(eye.x, eye.y, eye.z, r))
	if r <= 0.0:
		return
	var cut := ShopFronts.cut_box if ShopFronts.open_lot >= 0 else AABB()
	material.set_shader_parameter(&"cut_min", cut.position)
	material.set_shader_parameter(&"cut_max", cut.end)
	if eye.distance_to(_eye) < STEP and (half < 0.0 or absf(dir.angle_to(_dir)) < TURN):
		return
	_eye = eye
	_dir = dir
	_rebuild(eye, dir, half)


static func lot_distance(lot: CityLayout.Lot, eye: Vector3) -> float:
	return Vector3(maxf(absf(eye.x - lot.cx) - lot.w * 0.5, 0.0), maxf(eye.y - lot.h, 0.0), maxf(absf(eye.z - lot.cz) - lot.d * 0.5, 0.0)).length()


func _rebuild(eye: Vector3, dir: Vector2, half: float) -> void:
	near_lots.clear()
	var reach := radius + STEP
	var c0 := Vector2i(int(floor((eye.x - reach + CityLayout.HALF) / CityLayout.PITCH)), int(floor((eye.z - reach + CityLayout.HALF) / CityLayout.PITCH)))
	var c1 := Vector2i(int(floor((eye.x + reach + CityLayout.HALF) / CityLayout.PITCH)), int(floor((eye.z + reach + CityLayout.HALF) / CityLayout.PITCH)))
	var picks: Array = []
	var sig := 17
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for i: int in _cells.get(Vector2i(cx, cz), PackedInt32Array()):
				var lot: CityLayout.Lot = _city.building_data[i].lot
				var d := lot_distance(lot, eye)
				if d > reach:
					continue
				near_lots.append(i)
				if half > 0.0 and d > 4.0 and not _in_view(lot, eye, dir, half + TURN + 0.05):
					continue
				var faces := 0
				for f in 4:
					var n := FACE_N[f]
					var plane := (lot.w if f < 2 else lot.d) * 0.5
					if (eye.x - lot.cx) * n.x + (eye.z - lot.cz) * n.z > plane * (1.0 if BM.CLASSES[_city.building_data[i].cls].size() == 1 else 0.3) - STEP - 0.6:
						faces |= 1 << f
				picks.append([d, i, faces])
				sig = sig * 31 + i * 16 + faces
	if sig == _sig:
		return
	_sig = sig
	rebuilds += 1
	picks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var buf := PackedFloat32Array()
	for p: Array in picks:
		if buf.size() > (CAP - 700) * STRIDE:
			break
		for f in 4:
			if int(p[2]) & (1 << f):
				buf.append_array(face_boxes(int(p[1]), f))
	shown = mini(buf.size() / STRIDE, CAP)
	buf.resize(CAP * STRIDE)
	mm.buffer = buf
	mm.visible_instance_count = shown
	windows.rebuild(picks)


static func _in_view(lot: CityLayout.Lot, eye: Vector3, dir: Vector2, half: float) -> bool:
	for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2.ZERO]:
		var v := Vector2(lot.cx + c.x * lot.w - eye.x, lot.cz + c.y * lot.d - eye.z)
		if absf(dir.angle_to(v)) < half:
			return true
	# a wall the view looks along: the ray of the view itself goes through the footprint
	var r := lot.rect.grow(0.5)
	for k in [0.0, -half * 0.5, half * 0.5]:
		var d := dir.rotated(k)
		for t in [6.0, 12.0, 20.0, 30.0]:
			if r.has_point(Vector2(eye.x, eye.z) + d * float(t)):
				return true
	return false


## The boxes of one wall side of a building (all its storeys and setbacks), made once.
func face_boxes(i: int, f: int) -> PackedFloat32Array:
	var key := i * 4 + f
	var at: Vector3 = _city.doors[i]["wall"] if i < _city.doors.size() else Vector3.ZERO      # a walk-in building moves its door to another wall after the start (TowerFloors)
	if _faces.has(key) and _door_at[key] == at:
		return _faces[key]
	if _faces.size() > 700:                                 # a walk across the whole city: start again rather than keep 24 MB
		_faces.clear()
	_door_at[key] = at
	var out := PackedFloat32Array()
	var b = _city.building_data[i]
	var parts: Array = BM.CLASSES[b.cls]
	for pi in parts.size():
		_part(out, b, parts[pi], f, pi)
	_faces[key] = out
	return out


class Wall extends RefCounted:
	var out: PackedFloat32Array
	var idx := 0
	var f := 0
	var n := Vector3.ZERO
	var t := Vector3.ZERO                       ## direction of u
	var o := Vector3.ZERO                       ## the wall's start at the ground of the part's frame (u = 0)
	var plane := 0.0
	var frame := Color.WHITE
	var deep := 0.3

	## a box of the wall: u0..u1 along it, y0..y1 over the street, `front` metres out of the old wall plane, painted as plain wall (code 0) or as the full facade (1)
	func box(u0: float, u1: float, y0: float, y1: float, front := 0.0, code := 0, back := 1.0) -> void:
		if u1 - u0 < 0.015 or y1 - y0 < 0.015:
			return
		var d0 := -deep * back - 0.03
		var c := o + t * (u0 + u1) * 0.5 + n * (front + d0) * 0.5
		var a := t * (u1 - u0)
		var z := n * (front - d0)
		out.append_array(PackedFloat32Array([a.x, 0.0, z.x, c.x, 0.0, y1 - y0, 0.0, (y0 + y1) * 0.5, a.z, 0.0, z.z, c.z, frame.r, frame.g, frame.b, frame.a, float(idx), float(f + 10 * code), plane, 0.0]))


## Wall spans (u0, u1, height) that stay closed up to the sign band: the street doors (USE doors, walk-in towers, walk-in shops), whose frames stand on the old wall plane.
static func door_spans(city: City, i: int, f: int, start: Vector2, t: Vector3) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var pts: Array = []
	if i < city.doors.size():
		pts.append([city.doors[i]["wall"], city.doors[i]["normal"], 1.9])
	for p: Array in pts:
		if (p[1] as Vector3).dot(FACE_N[f]) < 0.9:
			continue
		var w: Vector3 = p[0]
		var u := (w.x - start.x) * t.x + (w.z - start.y) * t.z
		out.append(Vector2(u - float(p[2]), u + float(p[2])))
	return out


func _part(out: PackedFloat32Array, b, p: Array, f: int, pi: int) -> void:
	var lot: CityLayout.Lot = b.lot
	var w := Wall.new()
	w.out = out
	w.idx = b.index
	w.f = f
	w.n = FACE_N[f]
	w.t = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][f]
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
	var y0: float = p[4] * lot.h
	var y1: float = p[5] * lot.h
	var fw := (z1 - z0) if f < 2 else (x1 - x0)
	w.plane = [x1, -x0, z1, -z0][f]
	w.o = Vector3(lot.cx, 0.0, lot.cz) + [Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x1, 0, z0)][f]
	var start: float = [-z1, z0, x0, -x1][f]
	w.frame = Color(start, fw, y0, y1 - y0)
	var st: Dictionary = Arch.TABLE[b.arch]
	w.deep = st["deep"]
	var ph := y1 - y0
	var grounded := y0 < 0.5
	var g := Arch.grid(b.arch, fw, ph, grounded)
	var gh: float = g["gh"]
	var fh: float = g["fh"]
	var cw: float = g["cw"]
	var nfl: int = g["nfl"]
	var ncol: int = g["ncol"]
	var win: Vector4 = st["win"]
	var span_a: float = (st["span"] as Color).a
	var sp_front := -w.deep * 0.45 if span_a > 0.5 else 0.0          # dark spandrels lie a little behind the piers
	var base := y0 + gh
	var roof := y1
	# floor bands: from the head of one window to the foot of the next
	for k in nfl + 1:
		var a := base if k == 0 else base + (float(k - 1) + win.w) * fh
		var c := roof if k == nfl else base + (float(k) + win.y) * fh
		w.box(0.0, fw, a, c, sp_front if (k > 0 and k < nfl) else 0.0)
	# piers between the windows
	var screen := (int(b.flags) & 8) != 0 and f == 2 and fw > 14.0
	for k in ncol + 1:
		var a2 := 0.0 if k == 0 else (float(k - 1) + win.z) * cw
		var c2 := fw if k == ncol else (float(k) + win.x) * cw
		w.box(a2, c2, base, roof - Arch.PARAPET_H, 0.0)
	if _rings and float(st["arch"]) > 0.5:                                  # the wall over a round window head: a panel the shader cuts to the arch (code 2)
		var hw := (win.z - win.x) * cw * 0.5
		var rise := minf(hw * 0.85, (win.w - win.y) * fh * 0.42)
		for k in nfl:
			for c in ncol:
				var ye := base + (float(k) + win.w) * fh
				w.box((float(c) + win.x) * cw, (float(c) + win.z) * cw, ye - rise, ye, 0.0, 2)
	# piers and floor lines that stand out
	var pier := int(st["pier"])
	var pw: float = st["pw"]
	if float(st["out"]) > 0.02:
		for k in ncol + 1:
			var corner := k == 0 or k == ncol
			if not corner and k % pier != 0:
				continue
			var half := pw * (2.0 if corner else 1.0)
			w.box(maxf(float(k) * cw - half, 0.0), minf(float(k) * cw + half, fw), base - 0.2 if grounded else base, roof - 0.35, float(st["out"]), 0, 0.0)
	var every := int(st["every"])
	for k in range(0, nfl + 1):
		if k % every == 0:
			var yl := base + float(k) * fh
			if yl < roof - 0.5:
				w.box(0.0, fw, yl - 0.17, yl + 0.17, float(st["band"]), 0, 0.0)
	w.box(0.0, fw, roof - 0.32, roof, 0.14, 0, 0.0)                     # the coping
	if screen:                                                            # the big LED screen is a box on the wall: the relief would cut through its picture
		var sy0 := maxf(gh + 3.0, ph * 0.34)
		var sy1 := sy0 + minf(ph * 0.26, 14.0)
		w.box(fw * 0.125, fw * 0.875, y0 + sy0 - 0.3, y0 + sy1 + 0.3, 0.42, 1)
	if not grounded:
		return
	# the ground floor: posts between the shop bays, the sign band, whole panels at the street doors
	var nb := Arch.bays(fw)
	var bw := fw / float(nb)
	var doors := door_spans(_city, b.index, f, Vector2(w.o.x, w.o.z), w.t)
	for d in doors:
		w.box(maxf(d.x, 0.0), minf(d.y, fw), 0.0, 3.4, 0.0, 1)
	for k in nb + 1:
		var half2 := 0.24 if k > 0 and k < nb else 0.5
		var u := float(k) * bw
		var hit := false
		for d in doors:
			hit = hit or (u > d.x - 0.2 and u < d.y + 0.2)
		if not hit:
			w.box(maxf(u - half2, 0.0), minf(u + half2, fw), 0.0, 3.4, 0.06, 0)
	w.box(0.0, fw, 3.38, base, 0.0, 1)
	w.box(0.0, fw, 3.78, 4.80 if gh > 4.7 else 4.58, 0.10, 1, 0.0)
	out = w.out


## Triangles submitted now (tests, budget notes).
func triangles() -> int:
	return shown * 10
