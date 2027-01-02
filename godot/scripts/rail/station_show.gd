class_name StationShow
extends Node3D
## w150: a real railway station round the platforms of RailKit (owner: stations with platforms, roofs, benches, boards, clocks, ticket gates and waiting people). Built in the station's own
## frame when the hero comes within BUILD_R, freed again beyond FREE_R. One merged mesh of detail_kit.gdshader, two clock hands, one MultiMesh of the street's people. Colliders stay RailKit's
## (slabs, hall, ramps); the benches, gates and posts stand at the back of the platform, clear of the edge the hero walks along.

const MB := preload("res://scripts/world/mesh_builder.gd")
const Kit := preload("res://scripts/world/detail_kit.gd")
const Arch := preload("res://scripts/world/arch_styles.gd")
const Txt := preload("res://scripts/rail/pixel_text.gd")
const People := preload("res://scripts/rail/ride_people.gd")
const BUILD_R := 300.0
const FREE_R := 420.0
const PEOPLE_R := 70.0
const PW := 4.2                         ## platform width (RailKit)
const PY := RailNet.PLATFORM_Y

static var on := OS.get_environment("W150T_OLD") != "1"
static var _mat: ShaderMaterial

var r: Dictionary
var st: Dictionary
var built := false
var tris := 0
var people_n := 0
var _mi: MeshInstance3D
var _hands: Array[MeshInstance3D] = []
var _people: People
var _benches: Array = []                ## [local position, yaw]
var _tier := -2


func setup(route: Dictionary, station: Dictionary) -> void:
	r = route
	st = station
	name = "Station_%s" % String(st["name"]).replace(" ", "_")
	var pa := RailNet.point_at(r, float(st["s"]))
	var t := Vector3((pa[1] as Vector3).x, 0.0, (pa[1] as Vector3).z).normalized()
	transform = Transform3D(Basis(RailNet.right_of(t), Vector3.UP, RailNet.right_of(t).cross(Vector3.UP)), pa[0])
	Game.quality_changed.connect(func(_q: int) -> void: _tier = -2)


func tick(hero: Vector3, delta: float) -> void:
	if not on or not hero.is_finite():
		return
	var d := Vector2(hero.x - global_position.x, hero.z - global_position.z).length()
	if built and (d > FREE_R or _tier != (3 if Ultra.on() else Game.quality)):
		for c in get_children():
			c.queue_free()
		_hands.clear()
		_people = null
		built = false
	if not built and d < BUILD_R:
		_build()
	if not built:
		return
	var near := d < PEOPLE_R + float(st["len"]) * 0.5
	if near and _people == null and InteriorPeople.available():
		_crowd()
	if _people != null:
		_people.visible = near
		if near:
			_people.tick(delta)
	if _hands.size() == 2 and d < 200.0 and DayNight.current != null:
		var h := DayNight.current.hour
		_hands[0].rotation.z = -TAU * fposmod(h, 1.0)
		_hands[1].rotation.z = -TAU * fposmod(h, 12.0) / 12.0


## The track's frame at `u` metres from the station's middle, in the station's own space; x is measured from the middle between the tracks.
func _frame(u: float) -> Transform3D:
	var pa := RailNet.point_at(r, clampf(float(st["s"]) + u, 0.5, float(r["len"]) - 0.5))
	var t := Vector3((pa[1] as Vector3).x, 0.0, (pa[1] as Vector3).z).normalized()
	var w := Transform3D(Basis(RailNet.right_of(t), Vector3.UP, RailNet.right_of(t).cross(Vector3.UP)), pa[0])
	return transform.affine_inverse() * w


func _inner(u: float) -> float:
	var pa := RailNet.point_at(r, clampf(float(st["s"]) + u, 0.5, float(r["len"]) - 0.5))
	return RailNet.HALF_SEP * float(pa[2]) + 1.62


func _build() -> void:
	built = true
	_tier = 3 if Ultra.on() else Game.quality
	var q := _tier
	if _mat == null:
		_mat = Kit.material(0.80)
		_mat.set_shader_parameter(&"day_gain", 1.15)
	var b := MB.new()
	_benches.clear()
	var under: bool = bool(st["underground"])
	var elevated := bool(r["elev"]) and TerrainHeight.city_distance(global_position.x, global_position.z) <= 0.0
	var half := float(st["len"]) * 0.5 + 4.0                     # RailKit's slabs run on to the next 8 m step of the track
	var n := int(round(half * 2.0 / 6.0))
	var dz := half * 2.0 / float(n)
	var steel := Kit.c(Kit.PAINT, Color(0.08, 0.26, 0.24) if not elevated else Color(0.82, 0.84, 0.86))
	for k in n:
		var u := -half + dz * (float(k) + 0.5)
		var fr := _frame(u)
		for sx in [-1.0, 1.0]:
			var s := b.verts.size()
			var inner := _inner(u)
			_slab(b, inner, dz, q, elevated, under)
			if not under:
				if elevated:
					_wing(b, inner, dz, steel, q, k)
				else:
					_shed(b, inner, dz, steel, q, k)
			else:
				_vault(b, inner, dz, q, k)
			_furniture(b, inner, dz, k, n, q, sx, fr, under, elevated)
			# the left platform is the right one turned round (x and z both change sign: no mirrored faces)
			b.xform_from(s, fr * (Transform3D.IDENTITY if sx > 0.0 else Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)))
	_gates(b, half, q, under)
	if not under and not elevated:
		_hall(b, q)
	_clock(b, half)
	_mi = MeshInstance3D.new()
	_mi.name = "StationMesh"
	_mi.mesh = b.build(_mat, false, true)
	_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Game.quality >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.visibility_range_end = BUILD_R + half
	add_child(_mi)
	tris = b.idx.size() / 3


# --- pieces: x = out from the track, y over the bed, z along; the platform runs from `inner` to inner + PW ----------------------------------

func _slab(b: MB, inner: float, dz: float, q: int, elevated: bool, under: bool) -> void:
	var l := dz + 0.02
	var stone := Kit.c(Arch.STONE, Color(0.62, 0.60, 0.56))
	b.box(Vector3(inner + PW * 0.5, PY + 0.008, 0), Vector3(PW + 0.02, 0.016, l), stone, false)
	b.box(Vector3(inner + 0.16, PY + 0.012, 0), Vector3(0.36, 0.05, l), Kit.c(Arch.GRANITE, Color(0.55, 0.54, 0.52)), false)         # the coping stone
	b.box(Vector3(inner + 0.52, PY + 0.03, 0), Vector3(0.12, 0.012, l), Kit.c(Kit.PAINT, Color(0.88, 0.66, 0.05)), false)
	b.box(Vector3(inner + 0.86, PY + 0.025, 0), Vector3(0.40, 0.02, l), Kit.c(Kit.PAINT, Color(0.80, 0.60, 0.08)), false)
	if q > 2:                                                                # studs of the tactile band
		var m := int(l / 0.16)
		for k in m:
			for c in 3:
				b.box(Vector3(inner + 0.74 + 0.12 * float(c), PY + 0.042, -l * 0.5 + l * (float(k) + 0.5) / float(m)), Vector3(0.05, 0.014, 0.05), Kit.c(Kit.PAINT, Color(0.92, 0.72, 0.12)), false, Vector2.ZERO, MB.F_NX | MB.F_PX)
	b.uv = Vector2(0.0, 0.25)
	b.box(Vector3(inner + 0.02, PY - 0.55, 0), Vector3(0.06, 1.08, l), Kit.c(Arch.DARK if not elevated else Arch.CONCRETE, Color(0.52, 0.40, 0.34) if not elevated else Color(0.5, 0.5, 0.5)), false)
	b.uv = Vector2.ZERO
	# the back of the platform: a low wall with a rail (a glass screen on the elevated ones)
	var xb := inner + PW
	if elevated:
		b.box(Vector3(xb + 0.05, PY - 0.35, 0), Vector3(0.18, 0.9, l), Kit.c(Kit.PAINT, Color(0.80, 0.82, 0.84)), true)
		b.box(Vector3(xb, PY + 0.66, 0), Vector3(0.03, 1.0, l - 0.12), Kit.c(Kit.GLASS, Color(0.5, 0.7, 0.8)), true)
		b.box(Vector3(xb, PY + 1.20, 0), Vector3(0.08, 0.06, l), Kit.c(Kit.STEEL, Color(0.65, 0.67, 0.68)), true)
		b.box(Vector3(xb, PY + 0.6, l * 0.5), Vector3(0.07, 1.25, 0.07), Kit.c(Kit.STEEL, Color(0.65, 0.67, 0.68)), true)
		b.uv = Vector2(0.3, 0.0)
		b.box(Vector3(xb - 0.02, PY + 0.10, 0), Vector3(0.05, 0.05, l - 0.2), Kit.c(Kit.LAMP, Color(0.25, 0.75, 1.0)), true)
		b.uv = Vector2.ZERO
	elif not under:
		for y in [0.45, 0.85, 1.15]:
			b.box(Vector3(xb - 0.02, PY + float(y), 0), Vector3(0.05, 0.05, l), Kit.c(Kit.PAINT, Color(0.08, 0.26, 0.24)), true)
		for z in [-0.25, 0.25]:
			b.box(Vector3(xb - 0.02, PY + 0.6, z * l), Vector3(0.07, 1.2, 0.07), Kit.c(Kit.PAINT, Color(0.08, 0.26, 0.24)), true)


## Ground stations: an old train shed: iron columns with arched brackets, a pitched roof of slate and glass with a ridge, a saw-tooth valance.
func _shed(b: MB, inner: float, dz: float, steel: Color, q: int, k: int) -> void:
	var l := dz + 0.02
	var x0 := inner - 0.35
	var x1 := inner + PW + 0.7
	var xm := inner + PW * 0.62
	var y := PY + 3.55
	var ridge := PY + 4.75
	if k % 2 == 0:
		Kit.column(b, Vector3(xm, PY, 0), 0.13, 3.3, steel, 10 if q > 0 else 6)
		for s in [-1.0, 1.0]:
			var last := Vector3(xm, PY + 2.35, 0)
			for j in 5 if q > 0 else 2:
				var a := PI * 0.5 * float(j + 1) / (5.0 if q > 0 else 2.0)
				var p := Vector3(xm + s * sin(a) * 1.25, PY + 2.35 + (1.0 - cos(a)) * 1.25, 0)
				b.strut(last, p, 0.07, steel, false)
				last = p
			if q > 0:
				var rr := PackedVector3Array()
				for j in 9:
					rr.append(Vector3(xm + s * (0.55 + 0.24 * cos(TAU * float(j) / 8.0)), PY + 3.12 + 0.24 * sin(TAU * float(j) / 8.0), 0))
				Kit.tube(b, rr, 0.022, steel, 4)
		b.box(Vector3((x0 + x1) * 0.5, y + 0.02, 0), Vector3(x1 - x0, 0.14, 0.14), steel, true)
		b.strut(Vector3(x0, y, 0), Vector3(xm, ridge - 0.1, 0), 0.10, steel, false)
		b.strut(Vector3(x1, y, 0), Vector3(xm, ridge - 0.1, 0), 0.10, steel, false)
		b.strut(Vector3(xm, y, 0), Vector3(xm, ridge, 0), 0.07, steel, false)
	# the roof: slate below, a glass strip by the ridge, both sides seen from under too
	for s in 2:
		var xe := x0 if s == 0 else x1
		var n := Vector3(-(ridge - y) if s == 0 else (ridge - y), absf(xm - xe), 0).normalized()
		var xa := lerpf(xe, xm, 0.62)
		var ya := lerpf(y, ridge, 0.62)
		for e in [[xe, y, xa, ya, Kit.c(Arch.METAL, Color(0.24, 0.27, 0.30))], [xa, ya, xm, ridge, Kit.c(Kit.GLASS, Color(0.6, 0.75, 0.8))]]:
			b.quad(Vector3(e[0], e[1], -l * 0.5), Vector3(e[0], e[1], l * 0.5), Vector3(e[2], e[3], l * 0.5), Vector3(e[2], e[3], -l * 0.5), n, e[4])
			b.uv = Vector2(0.30, 0.0)
			b.quad(Vector3(e[0], float(e[1]) - 0.06, -l * 0.5), Vector3(e[0], float(e[1]) - 0.06, l * 0.5), Vector3(e[2], float(e[3]) - 0.06, l * 0.5), Vector3(e[2], float(e[3]) - 0.06, -l * 0.5), -n, Kit.c(Kit.PAINT, Color(0.70, 0.68, 0.62)) if e[0] == xe else Kit.c(Kit.PAINT, Color(0.66, 0.78, 0.82)))
			b.uv = Vector2.ZERO
		if q > 0:
			for j in 4:                                                       # glazing bars
				var z := -l * 0.5 + l * (float(j) + 0.5) / 4.0
				b.strut(Vector3(xa, ya + 0.03, z), Vector3(xm, ridge + 0.03, z), 0.04, steel, false)
			var nt := int(l / 0.3)
			for j in nt:                                                      # the valance
				var z2 := -l * 0.5 + l * (float(j) + 0.5) / float(nt)
				b.quad(Vector3(xe, y + 0.06, z2 - 0.14), Vector3(xe, y + 0.06, z2 + 0.14), Vector3(xe, y - 0.20, z2 + 0.14), Vector3(xe, y - 0.20, z2 - 0.14), Vector3(-1.0 if s == 0 else 1.0, 0, 0), Kit.c(Kit.PAINT, Color(0.78, 0.74, 0.64)))
				b.quad(Vector3(xe, y - 0.20, z2 - 0.14), Vector3(xe, y - 0.20, z2 + 0.14), Vector3(xe, y - 0.36, z2), Vector3(xe, y - 0.36, z2), Vector3(-1.0 if s == 0 else 1.0, 0, 0), Kit.c(Kit.PAINT, Color(0.78, 0.74, 0.64)))
		b.box(Vector3(xe, y + 0.03, 0), Vector3(0.14, 0.12, l), steel, true)
	b.box(Vector3(xm, ridge + 0.05, 0), Vector3(0.24, 0.12, l), steel, true)
	# a hanging lamp
	b.cylinder(Vector3(inner + 1.5, PY + 2.95, 0), 0.02, 0.9, 5, steel, -1.0, false)
	b.cylinder(Vector3(inner + 1.5, PY + 2.80, 0), 0.24, 0.16, 10, steel, 0.06, false, false)
	b.uv = Vector2(0.55, 0.0)
	b.sphere(Vector3(inner + 1.5, PY + 2.76, 0), Vector3(0.14, 0.11, 0.14), 8, 5, Kit.c(Kit.LAMP, Color(1.0, 0.84, 0.58)))
	b.uv = Vector2.ZERO


## The maglev's stations: white Y columns and a curved wing with light lines in it.
func _wing(b: MB, inner: float, dz: float, steel: Color, q: int, k: int) -> void:
	var l := dz + 0.02
	var xc := inner + PW * 0.72
	var pts: Array[Vector2] = []
	var seg := 9 if q > 0 else 5
	for j in seg + 1:
		var t := float(j) / float(seg)
		pts.append(Vector2(lerpf(inner - 1.0, inner + PW + 1.0, t), PY + 4.25 + 0.95 * pow(absf(t - 0.58) * 1.7, 1.7)))
	for j in seg:
		var a := pts[j]
		var c := pts[j + 1]
		var n := Vector3(-(c.y - a.y), c.x - a.x, 0).normalized()
		var col := Kit.c(Kit.GLASS, Color(0.5, 0.7, 0.8)) if j == seg / 2 - 1 else Kit.c(Kit.COACH, Color(0.80, 0.82, 0.84))
		b.quad(Vector3(a.x, a.y + 0.16, -l * 0.5), Vector3(a.x, a.y + 0.16, l * 0.5), Vector3(c.x, c.y + 0.16, l * 0.5), Vector3(c.x, c.y + 0.16, -l * 0.5), n, col)
		b.uv = Vector2(0.32, 0.0)
		b.quad(Vector3(a.x, a.y, -l * 0.5), Vector3(a.x, a.y, l * 0.5), Vector3(c.x, c.y, l * 0.5), Vector3(c.x, c.y, -l * 0.5), -n, Kit.c(Kit.PAINT, Color(0.70, 0.73, 0.76)) if j != seg / 2 - 1 else col)
		b.uv = Vector2.ZERO
		if k % 2 == 0:
			b.strut(Vector3(a.x, a.y - 0.05, 0), Vector3(c.x, c.y - 0.05, 0), 0.16, steel, false)
	for e in [pts[0], pts[seg]]:
		b.box(Vector3(e.x, e.y + 0.08, 0), Vector3(0.10, 0.20, l), Kit.c(Kit.COACH, Color(0.05, 0.28, 0.56)), true)
	b.uv = Vector2(0.55, 0.0)
	for x in [inner + 0.7, inner + PW * 0.5]:
		b.box(Vector3(x, PY + 4.25 + 0.95 * pow(absf((x - inner + 1.0) / (PW + 2.0) - 0.58) * 1.7, 1.7) - 0.03, 0), Vector3(0.10, 0.05, l - 0.5), Kit.c(Kit.LAMP, Color(0.90, 0.96, 1.0)), true)
	b.uv = Vector2.ZERO
	if k % 2 == 0:
		b.cylinder(Vector3(xc, PY, 0), 0.24, 2.4, 12 if q > 0 else 7, steel, 0.16, false)
		b.cylinder(Vector3(xc, PY, 0), 0.34, 0.10, 12, Kit.c(Kit.STEEL, Color(0.6, 0.62, 0.64)))
		for x in [inner + 0.9, inner + PW + 0.3]:
			b.strut(Vector3(xc, PY + 2.3, 0), Vector3(x, PY + 4.25 + 0.95 * pow(absf((x - inner + 1.0) / (PW + 2.0) - 0.58) * 1.7, 1.7), 0), 0.20, steel, false)


## The underground station: tiled walls behind the platforms with ribs, a dado, framed posters, a light cornice.
func _vault(b: MB, inner: float, dz: float, q: int, k: int) -> void:
	var l := dz + 0.02
	var xb := inner + PW - 0.05
	var tile := Kit.c(Arch.STONE, Color(0.74, 0.74, 0.70))
	b.quad(Vector3(xb, PY, -l * 0.5), Vector3(xb, PY, l * 0.5), Vector3(xb, PY + 3.1, l * 0.5), Vector3(xb, PY + 3.1, -l * 0.5), Vector3(-1, 0, 0), tile)
	b.box(Vector3(xb - 0.03, PY + 0.42, 0), Vector3(0.06, 0.84, l), Kit.c(Kit.COACH, Color(0.05, 0.24, 0.20)), true)
	b.box(Vector3(xb - 0.05, PY + 2.55, 0), Vector3(0.05, 0.16, l), Kit.c(Kit.COACH, Color(0.62, 0.42, 0.08)), true)
	b.box(Vector3(xb - 0.16, PY + 3.1, 0), Vector3(0.34, 0.14, l), Kit.c(Kit.PAINT, Color(0.30, 0.31, 0.32)), true)
	b.uv = Vector2(0.8, 0.0)
	b.box(Vector3(xb - 0.24, PY + 3.00, 0), Vector3(0.14, 0.05, l - 0.3), Kit.c(Kit.LAMP, Color(1.0, 0.92, 0.78)), true)
	b.uv = Vector2.ZERO
	b.box(Vector3(xb - 0.08, PY + 1.55, l * 0.5), Vector3(0.16, 3.1, 0.34), Kit.c(Arch.GRANITE, Color(0.50, 0.48, 0.46)), false)
	if k % 2 == 1:
		_poster(b, Vector3(xb - 0.07, PY + 1.62, 0), k)


func _poster(b: MB, at: Vector3, k: int) -> void:
	b.box(at, Vector3(0.08, 1.5, 2.3), Kit.c(Kit.STEEL, Color(0.55, 0.56, 0.58)), true)
	b.uv = Vector2(fposmod(float(k) * 0.37, 1.0), 0.0)
	b.box(at - Vector3(0.045, 0, 0), Vector3(0.02, 1.34, 2.14), Kit.c(Kit.PAINT, [Color(0.55, 0.10, 0.12), Color(0.08, 0.28, 0.42), Color(0.60, 0.42, 0.08), Color(0.10, 0.34, 0.24)][k % 4]), true)
	b.uv = Vector2(0.7, 0.0)
	Txt.put(b, ["VAEL COLA", "RIDE THE LINE", "NEON NIGHTS", "FLY EASTFIELD"][k % 4], at - Vector3(0.062, -0.35, 0), Vector3(0, 0, -1), 0.17, Kit.c(Kit.LAMP, Color(1.0, 0.95, 0.85)))
	b.sphere(at - Vector3(0.03, 0.22, 0), Vector3(0.03, 0.34, 0.34), 12, 8, Kit.c(Kit.LAMP, [Color(1.0, 0.6, 0.2), Color(0.3, 0.9, 1.0), Color(1.0, 0.25, 0.6), Color(0.9, 0.9, 0.4)][k % 4]))
	b.uv = Vector2.ZERO


func _furniture(b: MB, inner: float, dz: float, k: int, n: int, q: int, sx: float, fr: Transform3D, under: bool, elevated: bool) -> void:
	var xb := inner + PW
	var iron := Kit.c(Kit.PAINT, Color(0.09, 0.10, 0.10))
	var wood := Kit.c(Kit.PAINT, Color(0.42, 0.25, 0.13))
	var turn := fr * (Transform3D.IDENTITY if sx > 0.0 else Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	if k % 4 == 1:                                                               # a bench: slats on cast legs, facing the track
		var x := xb - 0.75
		for j in 4:
			b.box(Vector3(x - 0.20 + 0.13 * float(j), PY + 0.46, 0), Vector3(0.10, 0.04, 2.0), wood, true)
		for j in 3:
			b.box(Vector3(x + 0.30 + 0.03 * float(j), PY + 0.62 + 0.14 * float(j), 0), Vector3(0.035, 0.11, 2.0), wood, true)
		for z in [-0.85, 0.0, 0.85]:
			b.box(Vector3(x, PY + 0.22, z), Vector3(0.50, 0.44, 0.06), iron, false)
			b.strut(Vector3(x + 0.25, PY + 0.44, z), Vector3(x + 0.38, PY + 1.0, z), 0.05, iron, false)
		_benches.append([turn * Vector3(x, PY, 0.5), turn * Vector3(x, PY, -0.5), turn.basis])
	if k % 4 == 3:                                                               # a bin, a vending machine, a ticket machine
		b.cylinder(Vector3(xb - 0.5, PY, -1.6), 0.24, 0.85, 10, iron, 0.27, false)
		b.cylinder(Vector3(xb - 0.5, PY + 0.85, -1.6), 0.29, 0.07, 10, Kit.c(Kit.STEEL, Color(0.5, 0.5, 0.5)), 0.20)
		var vc: Color = [Color(0.60, 0.05, 0.06), Color(0.04, 0.22, 0.50)][(k / 4) % 2]
		b.box(Vector3(xb - 0.5, PY + 0.95, 0.2), Vector3(0.75, 1.9, 1.0), Kit.c(Kit.COACH, vc), true)
		for s in [-1.0, 1.0]:                                                    # w150 check: its sides are seen from along the platform: a framed side panel, a lit sign, a kick plate
			var zs := 0.2 + float(s) * 0.505
			b.box(Vector3(xb - 0.5, PY + 1.05, zs), Vector3(0.60, 1.35, 0.015), Kit.c(Kit.STEEL, Color(0.55, 0.56, 0.58)), true)
			b.box(Vector3(xb - 0.5, PY + 0.14, zs), Vector3(0.75, 0.22, 0.015), iron, true)
			b.box(Vector3(xb - 0.5, PY + 0.98, zs + float(s) * 0.01), Vector3(0.52, 1.10, 0.01), Kit.c(Kit.RUBBER, Color(0.015, 0.02, 0.03)), true)    # the dark window
			for row in 3:
				var yy := PY + 0.58 + 0.34 * float(row)
				b.box(Vector3(xb - 0.5, yy - 0.115, zs + float(s) * 0.025), Vector3(0.50, 0.02, 0.03), Kit.c(Kit.STEEL, Color(0.6, 0.62, 0.64)), true)
				for j in 4:
					b.cylinder(Vector3(xb - 0.68 + 0.12 * float(j), yy - 0.10, zs + float(s) * 0.025), 0.035, 0.19, 5, Kit.c(Kit.COACH, [Color(0.55, 0.06, 0.06), Color(0.06, 0.34, 0.14), Color(0.62, 0.38, 0.04), Color(0.08, 0.18, 0.52)][(j + row + k) % 4]))
			b.uv = Vector2(0.45, 0.0)
			Txt.put(b, "ICE COLD", Vector3(xb - 0.5, PY + 1.74, zs + float(s) * 0.012), Vector3(s, 0, 0), 0.10, Kit.c(Kit.LAMP, Color(0.75, 0.9, 1.0)))
			b.uv = Vector2.ZERO
		b.uv = Vector2(0.7, 0.0)
		b.box(Vector3(xb - 0.885, PY + 1.20, 0.10), Vector3(0.03, 1.2, 0.68), Kit.c(Kit.LAMP, Color(0.75, 0.85, 0.95)), true)
		for j in (12 if q > 0 else 0):
			b.cylinder(Vector3(xb - 0.91, PY + 0.72 + 0.38 * float(j / 4), -0.16 + 0.17 * float(j % 4)), 0.05, 0.22, 6, Kit.c(Kit.COACH, [Color(0.7, 0.1, 0.1), Color(0.1, 0.5, 0.2), Color(0.8, 0.5, 0.05), Color(0.15, 0.25, 0.7)][(j * 7 + k) % 4]))
		b.uv = Vector2.ZERO
		b.box(Vector3(xb - 0.89, PY + 0.95, 0.56), Vector3(0.03, 0.5, 0.18), iron, true)
	if k == n / 4 or k == n - 1 - n / 4:                                          # the departure board over the platform
		var y := PY + 2.75
		for z in [-1.3, 1.3]:
			b.cylinder(Vector3(inner + 2.2, y + 0.4, z), 0.03, 1.1, 5, iron, -1.0, false)
		b.box(Vector3(inner + 2.2, y, 0), Vector3(3.2, 0.95, 0.22), iron, true)
		var names := PackedStringArray()
		for other: Dictionary in r["stations"]:
			if other["name"] != st["name"]:
				names.append(String(other["name"]).substr(0, 14))
		for face in [-1.0, 1.0]:
			b.box(Vector3(inner + 2.2, y, face * 0.115), Vector3(3.04, 0.82, 0.01), Kit.c(Kit.RUBBER, Color(0.01, 0.012, 0.015)), true)
			if q > 0:
				for j in mini(names.size(), 3):
					b.uv = Vector2(0.85, 0.0)
					var line := "%-14s %2d MIN" % [names[(j + int(sx > 0.0)) % names.size()], 2 + j * 7 + k % 3]
					Txt.put(b, line, Vector3(inner + 2.2, y + 0.26 - 0.26 * float(j), face * 0.125), Vector3(face, 0, 0), 0.155, Kit.c(Kit.LAMP, Color(1.0, 0.56, 0.08)))
					b.uv = Vector2.ZERO
	if k % 5 == 2:                                                               # the station's name on the back wall, a number over the edge
		var title := String(st["name"])
		var h := 0.34
		var w := Txt.width(title, h) + 0.7
		var nx := xb - 0.14 if under else xb - 0.05
		b.box(Vector3(nx, PY + 2.05, 0), Vector3(0.07, 0.62, w), Kit.c(Kit.COACH, Color(0.04, 0.16, 0.34)), true)
		if not under:
			for z in [-w * 0.5 + 0.2, w * 0.5 - 0.2]:
				b.box(Vector3(nx + 0.05, PY + 1.15, z), Vector3(0.07, 2.3, 0.07), iron, true)
		b.uv = Vector2(0.5, 0.0)
		Txt.put(b, title, Vector3(nx - 0.042, PY + 2.05, 0), Vector3(0, 0, -1), h, Kit.c(Kit.LAMP, Color(0.95, 0.96, 1.0)))
		if not under:
			Txt.put(b, title, Vector3(nx + 0.042, PY + 2.05, 0), Vector3(0, 0, 1), h, Kit.c(Kit.LAMP, Color(0.95, 0.96, 1.0)))
		b.uv = Vector2.ZERO
		b.box(Vector3(inner + 1.0, PY + 3.0, 2.4), Vector3(0.5, 0.5, 0.06), Kit.c(Kit.COACH, Color(0.80, 0.55, 0.04)), true)
		for face in [-1.0, 1.0]:
			Txt.put(b, "1" if sx > 0.0 else "2", Vector3(inner + 1.0, PY + 3.0, 2.4 + face * 0.035), Vector3(face, 0, 0), 0.34, Kit.c(Kit.PAINT, Color(0.05, 0.05, 0.05)))
		b.cylinder(Vector3(inner + 1.0, PY + 3.25, 2.4), 0.02, 0.7, 5, iron, -1.0, false)
	if k % 6 == 5 and not under:
		_poster(b, Vector3(xb - 0.12, PY + 1.55, 1.2), k + int(sx))
	if q > 0 and k % 4 == 2 and not under:                                       # a planter
		b.box(Vector3(xb - 0.55, PY + 0.25, -0.8), Vector3(0.6, 0.5, 1.5), Kit.c(Arch.CONCRETE, Color(0.55, 0.54, 0.50)), false)
		for j in 3:
			b.sphere(Vector3(xb - 0.55, PY + 0.66, -1.25 + 0.45 * float(j)), Vector3(0.32, 0.30, 0.30), 7, 5, Kit.c(Kit.PLANT, Color(0.10, 0.30, 0.09)))


## Ticket gates at the ends of both platforms, where the ramps and the hall come in.
func _gates(b: MB, half: float, q: int, under: bool) -> void:
	for e in [-1.0, 1.0]:
		var u: float = e * (half - 7.0)
		var fr := _frame(u)
		var inner := _inner(u)
		for sx in [-1.0, 1.0]:
			var s := b.verts.size()
			for g in 3:                                                         # three cabinets leave two gates; the edge side stays open
				var x := inner + 2.15 + 0.85 * float(g)
				b.box(Vector3(x, PY + 0.50, 0), Vector3(0.20, 1.0, 1.5), Kit.c(Kit.STEEL, Color(0.58, 0.60, 0.62)), true)
				b.box(Vector3(x, PY + 1.02, 0), Vector3(0.24, 0.05, 1.56), Kit.c(Kit.PAINT, Color(0.10, 0.12, 0.14)), true)
				b.uv = Vector2(0.9, 0.0)
				for z in [-0.76, 0.76]:
					b.box(Vector3(x, PY + 0.80, z), Vector3(0.13, 0.13, 0.02), Kit.c(Kit.LAMP, Color(0.1, 1.0, 0.35) if g < 2 else Color(1.0, 0.1, 0.1)), true)
				b.uv = Vector2(0.4, 0.0)
				b.box(Vector3(x, PY + 1.06, -0.4), Vector3(0.17, 0.02, 0.28), Kit.c(Kit.SCREEN, Color(0.2, 0.8, 1.0)), true)
				b.uv = Vector2.ZERO
				if g < 2:
					for w in [-1.0, 1.0]:                                       # the flaps
						b.box(Vector3(x + 0.425 + w * 0.20, PY + 0.62, 0), Vector3(0.30, 0.62, 0.03), Kit.c(Kit.GLASS, Color(0.9, 0.3, 0.2)), true)
			b.box(Vector3(inner + 3.0, PY + 2.72, 0), Vector3(2.3, 0.40, 0.14), Kit.c(Kit.COACH, Color(0.04, 0.16, 0.34)), true)
			for x2 in [inner + 1.95, inner + 4.05]:
				b.box(Vector3(x2, PY + 1.45, 0), Vector3(0.09, 2.9, 0.09), Kit.c(Kit.STEEL, Color(0.58, 0.60, 0.62)), true)
			if q > 0:
				b.uv = Vector2(0.6, 0.0)
				for face in [-1.0, 1.0]:
					Txt.put(b, "TICKETS", Vector3(inner + 3.0, PY + 2.72, face * 0.078), Vector3(face, 0, 0), 0.24, Kit.c(Kit.LAMP, Color(0.95, 0.96, 1.0)))
				b.uv = Vector2.ZERO
			b.xform_from(s, fr * (Transform3D.IDENTITY if sx > 0.0 else Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)))


## The station building beside the right platform (RailKit's collider box: 9 x 5.6 x 22 m, its middle 6 m behind the platform).
func _hall(b: MB, q: int) -> void:
	var fr := _frame(0.0)
	var cx := _inner(0.0) + PW + 6.0
	var s := b.verts.size()
	var brick := Kit.c(Arch.BRICK, Color(0.56, 0.44, 0.38))
	var stone := Kit.c(Arch.ASHLAR, Color(0.70, 0.64, 0.52))
	var slate := Kit.c(Kit.PAINT, Color(0.17, 0.20, 0.23))
	var hx := 4.5
	var hz := 11.0
	var h := 5.6
	b.box(Vector3(cx, -4.0, 0), Vector3(hx * 2.0 + 0.5, 8.1, hz * 2.0 + 0.5), Kit.c(Arch.RUSTIC, Color(0.56, 0.52, 0.45)), false)          # the foundation: the plot falls away on some stations and the hall hung in the air
	for f in 4:
		var s2 := b.verts.size()
		var fw := 22.0 if f < 2 else 9.0
		var nb := 7 if f < 2 else 3
		var bw := fw / float(nb)
		# wall frame: x along, y up, z out
		for k in nb:
			var u := (float(k) + 0.5) * bw
			var door := f == 0 and k == nb / 2 or f == 1 and k == nb / 2
			var ww := bw * 0.56
			var y0 := 0.0 if door else 1.05
			var y1 := 2.75
			var rise := ww * 0.5
			b.quad(Vector3(u - bw * 0.5, 0, 0), Vector3(u - ww * 0.5, 0, 0), Vector3(u - ww * 0.5, h, 0), Vector3(u - bw * 0.5, h, 0), Vector3.BACK, brick)
			b.quad(Vector3(u + ww * 0.5, 0, 0), Vector3(u + bw * 0.5, 0, 0), Vector3(u + bw * 0.5, h, 0), Vector3(u + ww * 0.5, h, 0), Vector3.BACK, brick)
			if y0 > 0.0:
				b.quad(Vector3(u - ww * 0.5, 0, 0), Vector3(u + ww * 0.5, 0, 0), Vector3(u + ww * 0.5, y0, 0), Vector3(u - ww * 0.5, y0, 0), Vector3.BACK, brick)
				b.box(Vector3(u, y0, 0.06), Vector3(ww + 0.3, 0.14, 0.26), stone, true)
			var seg := 8 if q > 0 else 4
			for j in seg:                                                  # the arch: wall over it, its stones, the reveal
				var a0 := PI * float(j) / float(seg)
				var a1 := PI * float(j + 1) / float(seg)
				var p0 := Vector2(u + cos(a0) * ww * 0.5, y1 + sin(a0) * rise)
				var p1 := Vector2(u + cos(a1) * ww * 0.5, y1 + sin(a1) * rise)
				b.quad(Vector3(p0.x, p0.y, 0), Vector3(p1.x, p1.y, 0), Vector3(p1.x, h, 0), Vector3(p0.x, h, 0), Vector3.BACK, brick)
				var o0 := Vector2(u + cos(a0) * (ww * 0.5 + 0.24), y1 + sin(a0) * (rise + 0.24))
				var o1 := Vector2(u + cos(a1) * (ww * 0.5 + 0.24), y1 + sin(a1) * (rise + 0.24))
				b.quad(Vector3(p0.x, p0.y, 0.07), Vector3(p1.x, p1.y, 0.07), Vector3(o1.x, o1.y, 0.07), Vector3(o0.x, o0.y, 0.07), Vector3.BACK, stone)
				var m := (p0 + p1) * 0.5 - Vector2(u, y1)
				b.quad(Vector3(p0.x, p0.y, 0.07), Vector3(p1.x, p1.y, 0.07), Vector3(p1.x, p1.y, -0.35), Vector3(p0.x, p0.y, -0.35), Vector3(-m.x, -m.y, 0).normalized(), stone)
			for e in [-1.0, 1.0]:
				b.quad(Vector3(u + e * ww * 0.5, y0, 0), Vector3(u + e * ww * 0.5, y1, 0), Vector3(u + e * ww * 0.5, y1, -0.35), Vector3(u + e * ww * 0.5, y0, -0.35), Vector3(-e, 0, 0), stone)
			b.quad(Vector3(u - ww * 0.5, y0, -0.35), Vector3(u + ww * 0.5, y0, -0.35), Vector3(u + ww * 0.5, y1 + rise, -0.35), Vector3(u - ww * 0.5, y1 + rise, -0.35), Vector3.BACK, Kit.c(Kit.ROOM, Color(0.5, 0.6, 0.7)))
			var fc := Kit.c(Kit.PAINT, Color(0.08, 0.26, 0.24))
			for x in [u - ww * 0.5 + 0.05, u, u + ww * 0.5 - 0.05]:
				b.box(Vector3(x, (y0 + y1) * 0.5 + 0.2, -0.30), Vector3(0.08, y1 - y0 + 0.4, 0.08), fc, false)
			for y in ([y1, 1.9] if not door else [y1, 1.0]):
				b.box(Vector3(u, y, -0.30), Vector3(ww, 0.08, 0.08), fc, true)
			b.box(Vector3(u - bw * 0.5 + (0.22 if k == 0 else 0.0), h * 0.5, 0.06), Vector3(0.44, h, 0.16), stone, false)          # pilasters
			if door:
				b.box(Vector3(u, 0.08, 0.5), Vector3(ww + 1.0, 0.16, 1.1), stone, false)
				b.uv = Vector2(0.6, 0.0)
				b.box(Vector3(u, 4.55, 0.10), Vector3(ww + 1.6, 0.56, 0.08), Kit.c(Kit.COACH, Color(0.04, 0.16, 0.34)), true)
				if q > 0:
					Txt.put(b, String(st["name"]), Vector3(u, 4.55, 0.145), Vector3(1, 0, 0), 0.26, Kit.c(Kit.LAMP, Color(1.0, 0.95, 0.85)))
				b.uv = Vector2.ZERO
		b.box(Vector3(fw - 0.22, h * 0.5, 0.06), Vector3(0.44, h, 0.16), stone, false)
		b.box(Vector3(fw * 0.5, 0.30, 0.05), Vector3(fw, 0.60, 0.14), stone, true)
		Kit.mould(b, PackedVector2Array([Vector2(0.02, -0.7), Vector2(0.14, -0.7), Vector2(0.18, -0.45), Vector2(0.46, -0.22), Vector2(0.52, 0.02), Vector2(0.02, 0.08)]), 0.0, fw, stone, 1.0, 1.0, Vector3(0, h, 0))
		var n: Vector3 = [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][f]
		var tv: Vector3 = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][f]
		var o: Vector3 = [Vector3(cx - hx, 0, -hz), Vector3(cx + hx, 0, hz), Vector3(cx - hx, 0, hz), Vector3(cx + hx, 0, -hz)][f]
		b.xform_from(s2, Transform3D(Basis(tv, Vector3.UP, n), o))
	# the roof: four slopes, a ridge, chimneys, a little clock gable over the platform side
	var ry := h + 2.6
	var rz := hz - 3.4
	for sx in [-1.0, 1.0]:
		b.quad(Vector3(cx + sx * (hx + 0.6), h, -hz - 0.6), Vector3(cx + sx * (hx + 0.6), h, hz + 0.6), Vector3(cx, ry, rz), Vector3(cx, ry, -rz), Vector3(sx * 0.47, 0.88, 0).normalized(), slate)
		b.quad(Vector3(cx - hx - 0.6, h, sx * (hz + 0.6)), Vector3(cx + hx + 0.6, h, sx * (hz + 0.6)), Vector3(cx, ry, sx * rz), Vector3(cx, ry, sx * rz), Vector3(0, 0.84, sx * 0.54).normalized(), slate)
		for z in [-6.0, 6.0]:
			if sx > 0.0:
				b.box(Vector3(cx + 1.4, ry - 0.2, z), Vector3(0.8, 2.4, 1.1), brick, false)
				b.box(Vector3(cx + 1.4, ry + 1.05, z), Vector3(1.0, 0.2, 1.3), stone, true)
				for j in 3:
					b.cylinder(Vector3(cx + 1.4, ry + 1.15, z - 0.34 + 0.34 * float(j)), 0.12, 0.45, 7, Kit.c(Kit.PAINT, Color(0.55, 0.24, 0.12)))
	b.box(Vector3(cx, ry + 0.05, 0), Vector3(0.3, 0.16, rz * 2.0), Kit.c(Kit.PAINT, Color(0.40, 0.18, 0.11)), true)
	for side in [-1.0, 1.0]:
		var gx: float = cx + side * (hx + 0.1)
		b.box(Vector3(gx, h + 1.2, 0), Vector3(0.5, 2.5, 3.6), brick, false)
		b.quad(Vector3(gx + side * 0.25, h + 2.45, -1.8), Vector3(gx + side * 0.25, h + 2.45, 1.8), Vector3(gx + side * 0.25, h + 3.7, 0), Vector3(gx + side * 0.25, h + 3.7, 0), Vector3(side, 0, 0), stone)
		for e in [-1.0, 1.0]:
			b.quad(Vector3(gx - 0.45, h + 2.40, e * 2.0), Vector3(gx + 0.45, h + 2.40, e * 2.0), Vector3(gx + 0.45, h + 3.85, 0), Vector3(gx - 0.45, h + 3.85, 0), Vector3(0, 0.82, e * 0.58), slate)
		var s3 := b.verts.size()
		_dial(b, 0.85)
		b.xform_from(s3, Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3(gx + side * 0.27, h + 1.45, 0)))
	b.xform_from(s, fr)


## A clock face: white glass lit from behind, a ring, twelve marks. Faces +Z.
func _dial(b: MB, rad: float) -> void:
	var s := b.verts.size()
	b.cylinder(Vector3.ZERO, rad, 0.08, 20, Kit.c(Kit.PAINT, Color(0.08, 0.09, 0.10)))
	b.uv = Vector2(0.55, 0.0)
	b.cylinder(Vector3(0, 0.08, 0), rad * 0.88, 0.01, 20, Kit.c(Kit.LAMP, Color(0.95, 0.94, 0.86)))
	b.uv = Vector2.ZERO
	b.xform_from(s, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	for k in 12:
		var a := TAU * float(k) / 12.0
		var s2 := b.verts.size()
		b.box(Vector3(0, rad * 0.74, 0.10), Vector3(0.05 if k % 3 else 0.09, rad * 0.16, 0.01), Kit.c(Kit.PAINT, Color(0.03, 0.03, 0.03)), true)
		b.xform_from(s2, Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO))


## A double-faced clock hanging over the right platform; its hands are two small nodes that follow the game's hour.
func _clock(b: MB, half: float) -> void:
	var u := half * 0.18
	var fr := _frame(u)
	var at := Vector3(_inner(u) + 1.7, PY + 2.85, 0)
	var s := b.verts.size()
	for side in 2:
		var s2 := b.verts.size()
		_dial(b, 0.46)
		b.xform_from(s2, Transform3D(Basis(Vector3.UP, PI * float(side)), Vector3(0, 0, 0.06 if side == 0 else -0.06)))
	b.cylinder(Vector3(0, 0.44, 0), 0.03, 0.8, 6, Kit.c(Kit.PAINT, Color(0.08, 0.09, 0.10)), -1.0, false)
	b.xform_from(s, fr * Transform3D(Basis.IDENTITY, at))
	for k in 2:
		var hb := MB.new()
		var l := 0.34 if k == 0 else 0.22
		for z in [0.165, -0.165]:
			hb.box(Vector3(0, l * 0.45, z), Vector3(0.03 if k == 0 else 0.045, l, 0.012), Kit.c(Kit.PAINT, Color(0.02, 0.02, 0.02)), true)
		var mi := MeshInstance3D.new()
		mi.mesh = hb.build(_mat, false, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 70.0
		var holder := Node3D.new()
		holder.transform = fr * Transform3D(Basis.IDENTITY, at)
		add_child(holder)
		holder.add_child(mi)
		_hands.append(mi)


## Travellers: on the benches, in twos talking, along the edge looking at their phones.
func _crowd() -> void:
	_people = People.new()
	_people.setup(1 if _tier == 3 else 0, Color(1.0, 0.95, 0.88))            # the lighter mesh of the street crowd: they stand 5 m and more from the lens
	_people.layers = 1
	_people.custom_aabb = AABB(Vector3(-20, -2, -110), Vector3(40, 10, 220))
	add_child(_people)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(st["name"]))
	var cap := [10, 15, 20, 20][clampi(_tier, 0, 3)] as int
	var n := 0
	for e: Array in _benches:
		for j in 2:
			if n < cap / 2 and rng.randf() < 0.62:
				var yaw := (e[2] as Basis).get_euler().y + PI * 0.5            # towards the track (local -x)
				_people.add_patron(e[j], yaw, [&"sit", &"sit_drink", &"sit"][rng.randi() % 3], rng.randi())
				n += 1
	var half := float(st["len"]) * 0.5
	while n < cap:
		var u := rng.randf_range(-half * 0.7, half * 0.7)
		var fr := _frame(u)
		var sx := 1.0 if rng.randf() < 0.5 else -1.0
		var x := sx * (_inner(u) + rng.randf_range(1.5, 2.6))
		var pair := rng.randf() < 0.4 and n + 1 < cap
		var base := fr.basis.get_euler().y
		if pair:
			_people.add_patron(fr * Vector3(x, PY, -0.45), base + PI, &"talk", rng.randi())
			_people.add_patron(fr * Vector3(x, PY, 0.45), base, &"talk", rng.randi())
			n += 2
		else:
			_people.add_patron(fr * Vector3(x, PY, 0.0), base + (PI * 0.5 if sx > 0.0 else -PI * 0.5) + rng.randf_range(-0.7, 0.7), [&"phone", &"stand", &"stand"][rng.randi() % 3], rng.randi())
			n += 1
	people_n = n
