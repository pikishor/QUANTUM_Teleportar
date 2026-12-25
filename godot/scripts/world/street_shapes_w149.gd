class_name StreetShapesW149
extends RefCounted
## w149-look: the round and curved shapes of the street furniture close to the camera (score_w147: "boxy props, umbrellas and furniture"). Pure mesh code on top of MeshBuilder, no texture and no
## extra draw: the parts go into the same merged mesh as before. StreetDetail uses them for the props within PROP_R of the camera (its third detail level), the city kit for its cafe umbrella.
## Own work. W149_OLD=1 = the wave 148 shapes.

const MB := preload("res://scripts/world/mesh_builder.gd")

const PROP_R := 20.0               ## m from the camera's last rebuild: a PROP nearer than this wears its round shapes and bevels. Per prop, not per cell: a 40 m cell carried them 56 m away
static var rich := false           ## set by CityKit while it builds a kind for that ring


static func near_enough(x: float, z: float, cam: Vector2) -> bool:
	return not DaylightW149.old() and (x - cam.x) * (x - cam.x) + (z - cam.y) * (z - cam.y) < PROP_R * PROP_R


## A rebuild key of the props inside the ring: `arr` holds them `stride` floats each, x and z at offsets 1 and `zo`.
static func ring_sig(arr: PackedFloat32Array, stride: int, zo: int, cam: Vector2, s: int) -> int:
	for o in range(0, arr.size(), stride):
		if near_enough(arr[o + 1], arr[o + zo], cam):
			s = s * 1000003 + o + 1
	return s


## Both faces of a triangle-pair with one normal per side.
static func sheet(b: MB, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, c: Color, back: Color) -> void:
	b.quad(p0, p1, p2, p3, n, c)
	b.quad(p0, p3, p2, p1, -n, back)


## Triangle seen from the side `n` points to (Godot: clockwise = front), a normal per corner.
static func tri(b: MB, p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, c: Color) -> void:
	var i0 := b.vertex(p0, n0, c)
	var i1 := b.vertex(p1, n1, c)
	var i2 := b.vertex(p2, n2, c)
	if (p1 - p0).cross(p2 - p0).dot(n0 + n1 + n2) > 0.0:
		b.tri(i0, i2, i1)
	else:
		b.tri(i0, i1, i2)


## A cloth umbrella: eight panels that curve from the crown to the rim and sag between the ribs, a scalloped valance, a shaded underside with the stretchers, a round pole with a finial.
## `full` false: no stretchers and a one-sided valance (the city kit's cafe set).
static func parasol(b: MB, foot: Vector3, r: float, y_rim: float, y_top: float, a: Color, c2: Color, metal: Color, full := true) -> void:
	var segs := 8
	var drop := y_top - y_rim
	var top := Vector3(foot.x, y_top, foot.z)
	b.uv2 = Vector2(0.0, 0.85)
	for k in segs:
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var am := (a0 + a1) * 0.5
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var dm := Vector3(cos(am), 0, sin(am))
		var col := a if k % 2 == 0 else c2
		var up := Vector3.UP
		var m0 := top + d0 * r * 0.58 - up * drop * 0.36
		var m1 := top + d1 * r * 0.58 - up * drop * 0.36
		var e0 := top + d0 * r - up * drop
		var e1 := top + d1 * r - up * drop
		var ni0 := (up * 1.0 + d0 * 0.22 + dm * 0.12).normalized()
		var ni1 := (up * 1.0 + d1 * 0.22 + dm * 0.12).normalized()
		var no0 := (up * 0.75 + d0 * 0.45 + dm * 0.35).normalized()
		var no1 := (up * 0.75 + d1 * 0.45 + dm * 0.35).normalized()
		tri(b, top, m0, m1, up, ni0, ni1, col)
		tri(b, m0, e0, e1, ni0, no0, no1, col)
		tri(b, m0, e1, m1, ni0, no1, ni1, col)
		# the valance: straight along the rim, a rounded tongue below
		var low := (e0 + e1) * 0.5 - up * 0.20 + dm * 0.01
		var l0 := e0.lerp(e1, 0.12) - up * 0.12
		var l1 := e0.lerp(e1, 0.88) - up * 0.12
		var vc := Color(col.r * 0.86, col.g * 0.86, col.b * 0.86, col.a)
		b.quad(e0, e1, l1, l0, dm, vc)
		tri(b, l0, l1, low, dm, dm, dm, vc)
		var inn := Color(col.r * 0.42, col.g * 0.42, col.b * 0.42, col.a)
		tri(b, top - up * drop * 0.30, e0, e1, -up, (-up - d0 * 0.3).normalized(), (-up - d1 * 0.3).normalized(), inn)
		if full:
			b.quad(e0, l0, l1, e1, -dm, inn)
	b.uv2 = Vector2(0.7, 0.4)
	b.cylinder(foot, 0.026, y_top - foot.y, 5, metal, -1.0, false)
	b.sphere(top + Vector3(0, 0.05, 0), Vector3(0.045, 0.07, 0.045), 5, 2, metal)
	if full:
		for k in 4:
			var ad := TAU * (float(k) + 0.0) / 4.0
			var dd := Vector3(cos(ad), 0, sin(ad))
			b.strut(top - Vector3(0, drop + 0.12, 0), top + dd * r * 0.62 - Vector3(0, drop * 0.62, 0), 0.018, metal, false)


## A bistro chair at `at` whose back stands on the side `sg` (+1 / -1 along x): a round seat, four splayed legs, a bent hoop with a slat.
static func chair(b: MB, at: Vector3, sg: float, seat: Color, metal: Color) -> void:
	b.uv2 = Vector2(0.3, 0.5)
	b.cylinder(at + Vector3(0, 0.44, 0), 0.205, 0.045, 10, seat, 0.215)
	b.uv2 = Vector2(0.7, 0.4)
	for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		b.strut(at + Vector3(q.x * 0.19, 0.0, q.y * 0.19), at + Vector3(q.x * 0.13, 0.45, q.y * 0.13), 0.026, metal, false)
	var pts: Array[Vector3] = [Vector3(sg * 0.14, 0.45, -0.16), Vector3(sg * 0.225, 0.80, -0.185), Vector3(sg * 0.25, 0.93, -0.10), Vector3(sg * 0.25, 0.93, 0.10), Vector3(sg * 0.225, 0.80, 0.185), Vector3(sg * 0.14, 0.45, 0.16)]
	for i in 5:
		b.strut(at + pts[i], at + pts[i + 1], 0.026, metal, false)
	b.uv2 = Vector2(0.3, 0.5)
	var n := Vector3(sg, 0.12, 0).normalized()
	for i in 3:                                                                        # three upright slats, bent to the sitter's back
		var z := -0.10 + 0.10 * float(i)
		var bow := 0.02 * (1.0 - absf(z) * 6.0)
		sheet(b, at + Vector3(sg * (0.16 + bow), 0.50, z - 0.032), at + Vector3(sg * (0.16 + bow), 0.50, z + 0.032), at + Vector3(sg * 0.248, 0.92, z + 0.032), at + Vector3(sg * 0.248, 0.92, z - 0.032), n, seat, seat * 0.8)


## A round cafe table with what stands on it: two cups on saucers, a menu card, a little lamp that glows.
static func table(b: MB, wood: Color, metal: Color, glow: Color, variant: int) -> void:
	b.uv2 = Vector2(0.7, 0.4)
	b.cylinder(Vector3.ZERO, 0.25, 0.05, 10, metal, 0.05, false)
	b.cylinder(Vector3(0, 0.05, 0), 0.03, 0.67, 6, metal, -1.0, false)
	b.uv2 = Vector2(0.2, 0.35)
	b.cylinder(Vector3(0, 0.715, 0), 0.40, 0.04, 14, wood, 0.425, true)
	var china := Color(0.62, 0.60, 0.55, 0.0)
	for sg: float in [-1.0, 1.0]:
		var c := Vector3(sg * 0.24, 0.755, 0.06 * sg)
		b.cylinder(c, 0.045, 0.012, 7, china, 0.075)
		b.cylinder(c + Vector3(0, 0.012, 0), 0.028, 0.055, 6, china, 0.042, false)
		b.cylinder(c + Vector3(0, 0.05, 0), 0.036, 0.004, 6, Color(0.10, 0.045, 0.02, 0.0))
	var card := Color(0.55, 0.52, 0.44, 0.0) if variant % 2 == 0 else Color(0.10, 0.10, 0.11, 0.0)
	sheet(b, Vector3(-0.05, 0.755, 0.20), Vector3(0.05, 0.755, 0.20), Vector3(0.05, 0.90, 0.17), Vector3(-0.05, 0.90, 0.17), Vector3(0, 0.2, 1).normalized(), card, card * 0.7)
	b.cylinder(Vector3(0.0, 0.755, -0.16), 0.035, 0.05, 6, metal, 0.03, true)
	b.uv2 = Vector2(0.0, 0.3)
	b.cylinder(Vector3(0.0, 0.805, -0.16), 0.03, 0.07, 6, glow, 0.024, true)


## A leafy crown: dark cores with single leaf sprays standing out of them in every direction, so the outline is ragged and the inside has depth.
static func crown(b: MB, c: Vector3, radii: Vector3, leaf: Color, sprays: int, seed_i: int) -> void:
	var core := Color(leaf.r * 0.42, leaf.g * 0.42, leaf.b * 0.42, 0.0)
	b.uv2 = Vector2(0.0, 0.95)
	b.sphere(c, radii * 0.86, 6, 3, core)
	var gold := PI * (3.0 - sqrt(5.0))
	for i in sprays:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / float(sprays)
		var rr := sqrt(maxf(1.0 - y * y, 0.0))
		var th := gold * float(i) + float(seed_i) * 1.7
		var n := Vector3(cos(th) * rr, y, sin(th) * rr)
		var h1 := _h(i, seed_i)
		var h2 := _h(i + 91, seed_i)
		var h3 := _h(i + 173, seed_i)
		var p := c + n * radii * (0.80 + 0.14 * h1)
		var axis := (n * 0.75 + Vector3(h2 - 0.5, h3 - 0.62, h1 - 0.5) * 1.5).normalized()       # where the spray points
		var face := (n + Vector3(h3 - 0.5, 0.35, h2 - 0.5) * 0.9).normalized()
		var side := axis.cross(face).normalized()
		if side.length_squared() < 0.5:
			continue
		var ln := (0.50 + 0.34 * h2) * radii.x * 0.62
		var wd := ln * (0.36 + 0.14 * h3)
		var shade := (0.62 + 0.62 * h1) * (0.78 + 0.34 * (n.y * 0.5 + 0.5))
		var col := Color(leaf.r * shade * (1.0 + 0.35 * h3), leaf.g * shade, leaf.b * shade * 0.9, 0.0)
		var ns := (n + Vector3.UP * 0.25).normalized()
		var mid := p + axis * ln * 0.45
		tri(b, p, mid + side * wd, p + axis * ln, ns, ns, ns, col)
		tri(b, p, p + axis * ln, mid - side * wd, ns, ns, ns, Color(col.r * 0.82, col.g * 0.82, col.b * 0.82, 0.0))


static func _h(a: int, s: int) -> float:
	return fposmod(sin(float(a) * 12.9898 + float(s) * 78.233) * 43758.5453, 1.0)


## A shop awning of cloth: it sags between wall and bar, the stripes end in rounded tongues, two arms carry it.
static func awning(b: MB, hw: float, a: Color, c2: Color, metal: Color, phase: int) -> void:
	b.uv2 = Vector2(0.0, 0.85)
	var y0 := 3.45
	var y1 := 2.95
	var z1 := 1.35
	var stripes := 8
	for k in stripes:
		var x0 := -hw + 2.0 * hw * float(k) / float(stripes)
		var x1 := -hw + 2.0 * hw * float(k + 1) / float(stripes)
		var c := a if (k + phase) % 2 == 0 else c2
		var ym := lerpf(y0, y1, 0.55) - 0.05
		var zm := z1 * 0.55
		var n0 := Vector3(0, 0.93, 0.36).normalized()
		var n1 := Vector3(0, 0.97, 0.22).normalized()
		b.quad(Vector3(x0, y0, 0.02), Vector3(x1, y0, 0.02), Vector3(x1, ym, zm), Vector3(x0, ym, zm), n0, c)
		b.quad(Vector3(x0, ym, zm), Vector3(x1, ym, zm), Vector3(x1, y1, z1), Vector3(x0, y1, z1), n1, c)
		var u := Color(c.r * 0.45, c.g * 0.45, c.b * 0.45, 0.0)
		b.quad(Vector3(x0, y0, 0.02), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, 0.02), -n0, u)
		var v := Color(c.r * 0.88, c.g * 0.88, c.b * 0.88, 0.0)
		var xm := (x0 + x1) * 0.5
		var w := (x1 - x0) * 0.5
		sheet(b, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1 - 0.15, z1), Vector3(x0, y1 - 0.15, z1), Vector3.BACK, v, u)
		var t0 := Vector3(xm - w, y1 - 0.15, z1)
		var t1 := Vector3(xm + w, y1 - 0.15, z1)
		var q0 := Vector3(xm - w * 0.55, y1 - 0.25, z1)
		var q1 := Vector3(xm + w * 0.55, y1 - 0.25, z1)
		b.quad(t0, t1, q1, q0, Vector3.BACK, v)
	b.uv2 = Vector2(0.8, 0.4)
	b.box(Vector3(0, 3.46, 0.06), Vector3(2.0 * hw + 0.1, 0.09, 0.12), metal)
	b.strut(Vector3(-hw, y1 - 0.01, z1), Vector3(hw, y1 - 0.01, z1), 0.035, metal)
	for sx: float in [-hw + 0.05, hw - 0.05]:
		b.strut(Vector3(sx, 2.72, 0.04), Vector3(sx, y1 - 0.03, z1 - 0.04), 0.03, metal, false)


## A slatted fruit crate: a dark inside, boards with gaps between them, four corner posts, a brace. About 60 triangles.
static func crate(b: MB, c: Vector3, size: Vector3, yaw: float, wood: Color) -> void:
	var start := b.verts.size()
	var h := size * 0.5
	b.uv2 = Vector2(0.0, 0.85)
	var gap := Color(wood.r * 0.22, wood.g * 0.20, wood.b * 0.18, 0.0)
	b.box(Vector3.ZERO, size - Vector3(0.05, 0.05, 0.05), gap, false)
	var post := Color(wood.r * 0.72, wood.g * 0.70, wood.b * 0.66, 0.0)
	for f in 4:                                                                        # the four sides: x runs along the side, `d` out of it
		var a := TAU * float(f) / 4.0
		var d := Vector3(sin(a), 0, cos(a))
		var r := Vector3(cos(a), 0, -sin(a))
		var hw := h.x if f % 2 == 0 else h.z
		var hd := h.z if f % 2 == 0 else h.x
		for i in 3:
			var y0 := -h.y + size.y * (float(i) + 0.08) / 3.0
			var y1 := -h.y + size.y * (float(i) + 0.86) / 3.0
			var tone := 0.86 + 0.28 * _h(i + f * 3, int(size.x * 100.0))
			b.quad(d * hd - r * hw + Vector3(0, y0, 0), d * hd + r * hw + Vector3(0, y0, 0), d * hd + r * hw + Vector3(0, y1, 0), d * hd - r * hw + Vector3(0, y1, 0), d, Color(wood.r * tone, wood.g * tone, wood.b * tone, 0.0))
		for sg: float in [-1.0, 1.0]:                                                    # the posts stand a little proud of the boards
			var x := sg * (hw - 0.03)
			var q := d * (hd + 0.012) + r * x
			b.quad(q - r * 0.03 + Vector3(0, -h.y, 0), q + r * 0.03 + Vector3(0, -h.y, 0), q + r * 0.03 + Vector3(0, h.y, 0), q - r * 0.03 + Vector3(0, h.y, 0), d, post)
	for i in 4:                                                                        # the lid boards
		var x0 := -h.x + size.x * (float(i) + 0.05) / 4.0
		var x1 := -h.x + size.x * (float(i) + 0.90) / 4.0
		var t2 := 0.95 + 0.25 * _h(i + 40, int(size.z * 100.0))
		b.quad(Vector3(x0, h.y, h.z), Vector3(x1, h.y, h.z), Vector3(x1, h.y, -h.z), Vector3(x0, h.y, -h.z), Vector3.UP, Color(wood.r * t2, wood.g * t2, wood.b * t2, 0.0))
	b.xform_from(start, Transform3D(Basis(Vector3.UP, yaw), c))


## A wheelie bin: a body that widens upwards, a lid that slopes to the front with a grip, two wheels on an axle.
static func wheelie(b: MB, at: Vector3, c: Color) -> void:
	b.uv2 = Vector2(0.1, 0.55)
	var y0 := 0.10
	var y1 := 0.95
	var p := [Vector3(-0.21, y0, 0.24), Vector3(0.21, y0, 0.24), Vector3(0.21, y0, -0.18), Vector3(-0.21, y0, -0.18)]
	var t := [Vector3(-0.29, y1, 0.35), Vector3(0.29, y1, 0.35), Vector3(0.29, y1 + 0.08, -0.33), Vector3(-0.29, y1 + 0.08, -0.33)]
	var ns := [Vector3(0, -0.12, 1).normalized(), Vector3(1, -0.1, 0).normalized(), Vector3(0, -0.12, -1).normalized(), Vector3(-1, -0.1, 0).normalized()]
	for i in 4:
		var j := (i + 1) % 4
		b.quad(at + p[i], at + p[j], at + t[j], at + t[i], ns[i], c * (1.0 if i == 0 else 0.8))
	var lid := Color(minf(c.r * 1.7, 1.0), minf(c.g * 1.7, 1.0), minf(c.b * 1.7, 1.0), 0.0)
	var l0 := at + Vector3(-0.32, y1 + 0.03, 0.41)
	var l1 := at + Vector3(0.32, y1 + 0.03, 0.41)
	var m0 := at + Vector3(-0.30, y1 + 0.14, 0.02)
	var m1 := at + Vector3(0.30, y1 + 0.14, 0.02)
	var k0 := at + Vector3(-0.32, y1 + 0.13, -0.38)
	var k1 := at + Vector3(0.32, y1 + 0.13, -0.38)
	b.quad(l0, l1, m1, m0, Vector3(0, 0.96, 0.27), lid)                                 # the lid is bowed
	b.quad(m0, m1, k1, k0, Vector3.UP, lid)
	b.quad(l0 - Vector3(0, 0.05, 0), l1 - Vector3(0, 0.05, 0), l1, l0, Vector3.BACK, lid * 0.7)
	for sg: float in [-1.0, 1.0]:
		var e := Vector3(sg, 0, 0)
		tri(b, at + Vector3(sg * 0.32, y1 + 0.03, 0.41), at + Vector3(sg * 0.32, y1 - 0.02, 0.41), at + Vector3(sg * 0.32, y1 + 0.13, -0.38), e, e, e, lid * 0.7)
		var start := b.verts.size()
		b.uv2 = Vector2(0.2, 0.7)
		b.cylinder(Vector3(0, -0.03, 0), 0.11, 0.06, 8, Color(0.02, 0.02, 0.022, 0.0), -1.0, true)
		b.xform_from(start, Transform3D(Basis(Vector3.BACK, -sg * PI * 0.5), at + Vector3(sg * 0.24, 0.11, -0.24)))
		b.uv2 = Vector2(0.1, 0.55)
	b.strut(at + Vector3(-0.26, y1 + 0.06, -0.43), at + Vector3(0.26, y1 + 0.06, -0.43), 0.035, c * 0.8, false)


## A tray of fruit on a market stall: a low slanted box, heaped with fruit (each a little faceted ball of 6 triangles).
static func fruit_tray(b: MB, c: Vector3, w: float, d: float, fruit: Color, wood: Color, seed_i: int) -> void:
	b.uv2 = Vector2(0.0, 0.8)
	var y := c.y
	b.quad(c + Vector3(-w * 0.5, 0, d * 0.5), c + Vector3(w * 0.5, 0, d * 0.5), c + Vector3(w * 0.5, 0.11, d * 0.5), c + Vector3(-w * 0.5, 0.11, d * 0.5), Vector3.BACK, wood)
	for sg: float in [-1.0, 1.0]:
		var x := sg * w * 0.5
		sheet(b, c + Vector3(x, 0, -d * 0.5), c + Vector3(x, 0, d * 0.5), c + Vector3(x, 0.11, d * 0.5), c + Vector3(x, 0.22, -d * 0.5), Vector3(sg, 0, 0), wood * 0.85, wood * 0.4)
	b.quad(c + Vector3(-w * 0.5, 0.05, d * 0.5), c + Vector3(w * 0.5, 0.05, d * 0.5), c + Vector3(w * 0.5, 0.16, -d * 0.5), c + Vector3(-w * 0.5, 0.16, -d * 0.5), Vector3(0, 0.96, 0.25), fruit * 0.35)
	b.uv2 = Vector2(0.0, 0.35)
	var nx := maxi(2, int(w / 0.13))
	for iz in 3:
		for ix in nx:
			var jx := (_h(ix + iz * 9, seed_i) - 0.5) * 0.03
			var fx := -w * 0.5 + w * (float(ix) + (0.5 if iz % 2 == 0 else 0.62)) / (float(nx) + 0.15) + jx
			var fz := d * (0.33 - 0.33 * float(iz))
			var fy := 0.10 + 0.055 * float(iz) + 0.02 * _h(ix + 31, seed_i + iz)
			var tone := 0.75 + 0.5 * _h(ix * 3 + iz, seed_i + 5)
			var r := 0.062
			var o := c + Vector3(fx, fy, fz)
			var col := Color(fruit.r * tone, fruit.g * tone, fruit.b * tone, 0.0)
			var tp := o + Vector3(0, r, 0)
			var e := [o + Vector3(-r, 0, r * 0.7), o + Vector3(r, 0, r * 0.7), o + Vector3(r, 0, -r * 0.7), o + Vector3(-r, 0, -r * 0.7)]
			var en := [Vector3(-0.7, 0.25, 0.6).normalized(), Vector3(0.7, 0.25, 0.6).normalized(), Vector3(0.7, 0.25, -0.6).normalized(), Vector3(-0.7, 0.25, -0.6).normalized()]
			for q in [0, 1, 3]:                                                      # front, right, left (the back is against the next row)
				tri(b, e[q], e[(q + 1) % 4], tp, en[q], en[(q + 1) % 4], Vector3.UP, col)
