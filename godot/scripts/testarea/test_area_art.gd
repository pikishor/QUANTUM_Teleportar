class_name TestAreaArt
extends RefCounted
## The look of the TEST GROUNDS (wave 131): own-made geometry, no imported assets. Built once when the hero comes near (TestArea), in LOCAL metres (the root node stands at the island's
## centre, y 0). Four meshes carry nearly everything: GROUND (testarea_ground.gdshader: concrete slabs, asphalt, gravel, dirt, paint, rubber, steel; one draw), PROPS (vertex colour,
## one draw: kiosks, signs, masts, barriers, tyre stacks, cones, target stands, dummies, pylons, hulks, ramps, hangar, tower, windsock), GLOW (unshaded lamps, runway lights, ring
## gates; one draw) and the air rings (two meshes). Colliders are boxes on the world layer (snake anchors, cover, the range berm). Label3D signs carry the names.

const D := preload("res://scripts/testarea/test_area_data.gd")
const C_CONC := Color(0.55, 0.555, 0.55)
const C_CONC_D := Color(0.46, 0.47, 0.47)
const C_ASPH := Color(0.16, 0.165, 0.17)
const C_GRAVEL := Color(0.48, 0.45, 0.4)
const C_DIRT := Color(0.33, 0.23, 0.14)
const C_GRASS := Color(0.15, 0.26, 0.085)
const C_WHITE := Color(0.92, 0.92, 0.88)
const C_YELLOW := Color(0.95, 0.72, 0.1)
const C_RED := Color(0.78, 0.12, 0.1)
const C_CYAN := Color(0.2, 0.85, 1.0)
const C_STEEL := Color(0.36, 0.38, 0.4)
const C_DARK := Color(0.12, 0.13, 0.14)
const C_RUBBER := Color(0.1, 0.1, 0.11)
const C_ORANGE := Color(0.95, 0.42, 0.08)
const C_OLIVE := Color(0.33, 0.36, 0.22)
const C_WOOD := Color(0.5, 0.34, 0.2)
const C_RUST := Color(0.45, 0.22, 0.12)

const K_CONC := 0.0
const K_ASPH := 1.0
const K_GRAVEL := 2.0
const K_DIRT := 3.0
const K_PAINT := 4.0
const K_RUBBER := 5.0
const K_STEEL := 6.0
const K_GRASS := 7.0

const LIFT := 0.08                    ## surfaces lie this far over the deck (the turf at half of it): no z-fight with the terrain far off


static func y_at(l: Vector2) -> float:
	return TestAreaData.DECK_Y + TestAreaData.bump(l.x, l.y)


# --- primitives -----------------------------------------------------------------------------------------------------------------------

## A flat quad on the ground (centre, size along its own x / z, yaw), lifted `up` over the deck.
static func gquad(st: SurfaceTool, c: Vector2, sx: float, sz: float, col: Color, kind: float, yaw := 0.0, up := LIFT) -> void:
	var b := Vector2(cos(yaw), -sin(yaw))
	var f := Vector2(sin(yaw), cos(yaw))
	var pts: Array[Vector2] = [c - b * sx * 0.5 - f * sz * 0.5, c + b * sx * 0.5 - f * sz * 0.5, c + b * sx * 0.5 + f * sz * 0.5, c - b * sx * 0.5 + f * sz * 0.5]
	var v: Array[Vector3] = []
	for p in pts:
		v.append(Vector3(p.x, y_at(p) + up, p.y))
	_tri4(st, v, col, kind)


static func _tri4(st: SurfaceTool, v: Array[Vector3], col: Color, kind: float) -> void:
	var n := (v[1] - v[0]).cross(v[3] - v[0]).normalized()
	if n.y < 0.0:
		n = -n
		v = [v[0], v[3], v[2], v[1]]
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(col)
		st.set_uv(Vector2(kind, 0.0))
		st.set_normal(n)
		st.add_vertex(v[i])


## A ribbon along a polyline on the ground (closed or open), width w, offset `off` sideways from the line.
static func gribbon(st: SurfaceTool, pts: Array[Vector2], w: float, col: Color, kind: float, closed: bool, up := LIFT, off := 0.0) -> void:
	var n := pts.size()
	var segs := n if closed else n - 1
	for i in segs:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var d := (b - a).normalized()
		var s := Vector2(-d.y, d.x)
		var a0 := a + s * (off - w * 0.5)
		var a1 := a + s * (off + w * 0.5)
		var b0 := b + s * (off - w * 0.5)
		var b1 := b + s * (off + w * 0.5)
		_tri4(st, [Vector3(a0.x, y_at(a0) + up, a0.y), Vector3(b0.x, y_at(b0) + up, b0.y), Vector3(b1.x, y_at(b1) + up, b1.y), Vector3(a1.x, y_at(a1) + up, a1.y)] as Array[Vector3], col, kind)


## A box (centre, size, yaw), shaded by face.
static func box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := size * 0.5
	var faces := [
		[Vector3.UP, Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3.DOWN, Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(-1, -1, -1)],
		[Vector3.BACK, Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, -1, 1)],
		[Vector3.FORWARD, Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)],
		[Vector3.RIGHT, Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, -1)],
		[Vector3.LEFT, Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(-1, -1, 1)],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var shade := 1.0 if n == Vector3.UP else (0.6 if n == Vector3.DOWN else (0.84 if absf(n.x) > 0.5 else 0.92))
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade, col.a))
		st.set_normal(b * n)
		for i: int in [1, 2, 3, 1, 3, 4]:
			st.add_vertex(c + b * ((f[i] as Vector3) * h))


## A vertical cylinder (bottom centre, radius, height, sides).
static func cyl(st: SurfaceTool, base: Vector3, r: float, h: float, col: Color, sides := 8, r_top := -1.0) -> void:
	var rt := r if r_top < 0.0 else r_top
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var shade := 0.8 + 0.2 * (0.5 + 0.5 * d0.x)
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
		var nm := ((d0 + d1) * 0.5).normalized()
		for v: Vector3 in [base + d0 * r, base + d1 * rt + Vector3(0, h, 0), base + d1 * r, base + d0 * r, base + d0 * rt + Vector3(0, h, 0), base + d1 * rt + Vector3(0, h, 0)]:
			st.set_normal(nm)
			st.add_vertex(v)
		st.set_color(col)
		st.set_normal(Vector3.UP)
		for v2: Vector3 in [base + Vector3(0, h, 0), base + d1 * rt + Vector3(0, h, 0), base + d0 * rt + Vector3(0, h, 0)]:
			st.add_vertex(v2)


## A torus standing upright (centre, facing direction `dir` on the ground, ring radius R, tube r).
static func torus(st: SurfaceTool, c: Vector3, dir: Vector3, R: float, r: float, col: Color, seg := 28, tube := 6) -> void:
	var fwd := Vector3(dir.x, 0.0, dir.z).normalized()
	if fwd.length_squared() < 0.5:
		fwd = Vector3.FORWARD
	var side := fwd.cross(Vector3.UP).normalized()
	st.set_color(col)
	for i in seg:
		for j in tube:
			var q: Array[Vector3] = []
			var nq: Array[Vector3] = []
			for ij: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var u := TAU * float(ij.x) / float(seg)
				var v := TAU * float(ij.y) / float(tube)
				var ring := side * cos(u) + Vector3.UP * sin(u)
				var nrm := ring * cos(v) + fwd * sin(v)
				q.append(c + ring * R + nrm * r)
				nq.append(nrm)
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nq[k])
				st.add_vertex(q[k])


## A sign text: a Label3D under `root`, or (`root` an Array: the worker thread's half of the build) its data, made into a node later by TestArea._install.
static func label(root: Variant, text: String, at: Vector3, yaw: float, size := 96, px := 0.012, col := Color(0.97, 0.96, 0.9), see := 160.0) -> Label3D:
	if root is Array:
		(root as Array).append({"text": text, "at": at, "yaw": yaw, "size": size, "px": px, "col": col, "see": see})
		return null
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0, 0.7)
	l.modulate = col
	l.shaded = false
	l.double_sided = true
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = see
	(root as Node).add_child(l)
	return l


## A sign board on two posts (centre on the ground, width, top height, colour) facing yaw; its text is a Label3D on both faces.
static func sign_board(st: SurfaceTool, root: Variant, c: Vector2, text: String, w: float, top: float, col: Color, yaw := 0.0, sub := "") -> void:
	var y := y_at(c)
	var b := Basis(Vector3.UP, yaw)
	for sx: float in [-w * 0.5 + 0.25, w * 0.5 - 0.25]:
		box(st, Vector3(c.x, y, c.y) + b * Vector3(sx, top * 0.5 - 0.6, 0.0), Vector3(0.22, top - 1.2, 0.22), C_STEEL, yaw)
	box(st, Vector3(c.x, y, c.y) + b * Vector3(0.0, top - 0.95, 0.0), Vector3(w, 1.9, 0.18), col, yaw)
	box(st, Vector3(c.x, y, c.y) + b * Vector3(0.0, top - 0.02, 0.0), Vector3(w + 0.2, 0.12, 0.3), C_DARK, yaw)
	for side: float in [1.0, -1.0]:
		var at := Vector3(c.x, y, c.y) + b * Vector3(0.0, top - (0.72 if sub != "" else 0.95), 0.1 * side)
		label(root, text, at, yaw + (0.0 if side > 0.0 else PI), 96, _fit(text, w * 0.9, 96, 0.0105))
		if sub != "":
			label(root, sub, Vector3(c.x, y, c.y) + b * Vector3(0.0, top - 1.55, 0.1 * side), yaw + (0.0 if side > 0.0 else PI), 64, _fit(sub, w * 0.9, 64, 0.0095), Color(1.0, 0.9, 0.55))


## The pixel size that makes `text` at `font` px at most `width` m wide (a Label3D glyph of this font is up to 0.8 of its font size wide).
static func _fit(text: String, width: float, font: int, most: float) -> float:
	return minf(most, width / (float(text.length()) * 0.8 * float(font)))


## A kiosk: a booth with a slanted roof, a lit screen and a stripe in the station colour, facing yaw (the screen side).
static func kiosk(st: SurfaceTool, gl: SurfaceTool, c: Vector2, col: Color, yaw: float, body: Array = []) -> void:
	var y := y_at(c)
	var b := Basis(Vector3.UP, yaw)
	var o := Vector3(c.x, y, c.y)
	box(st, o + b * Vector3(0.0, 0.08, 0.0), Vector3(3.4, 0.16, 2.6), C_CONC_D, yaw)
	box(st, o + b * Vector3(0.0, 1.25, -0.6), Vector3(2.6, 2.2, 1.0), C_STEEL, yaw)
	box(st, o + b * Vector3(0.0, 2.45, -0.3), Vector3(3.2, 0.18, 2.0), C_DARK, yaw)
	box(st, o + b * Vector3(0.0, 2.25, 0.62), Vector3(3.2, 0.22, 0.08), col, yaw)
	box(st, o + b * Vector3(-1.35, 1.2, 0.5), Vector3(0.12, 2.3, 0.12), C_STEEL, yaw)
	box(st, o + b * Vector3(1.35, 1.2, 0.5), Vector3(0.12, 2.3, 0.12), C_STEEL, yaw)
	box(gl, o + b * Vector3(0.0, 1.45, -0.08), Vector3(1.7, 0.95, 0.04), col.lerp(Color.WHITE, 0.35), yaw)
	box(st, o + b * Vector3(0.0, 0.95, 0.05), Vector3(1.9, 0.12, 0.5), C_DARK, yaw)
	_wall(body, o + b * Vector3(0.0, 1.25, -0.6), Vector3(2.6, 2.5, 1.0), yaw)
	# the floor ring that opens the panel
	ring_flat(gl, c, TestAreaData.KIOSK_R - 0.4, TestAreaData.KIOSK_R - 0.1, col, 36, 0.09)


## A thin flat ring on the ground (for the glow mesh).
static func ring_flat(st: SurfaceTool, c: Vector2, r0: float, r1: float, col: Color, seg := 32, up := 0.08) -> void:
	st.set_color(col)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p := [Vector2(cos(a0), sin(a0)), Vector2(cos(a1), sin(a1))]
		var v: Array[Vector3] = []
		for pr: Vector2 in [p[0] * r0, p[1] * r0, p[1] * r1, p[0] * r1]:
			var q := c + pr
			v.append(Vector3(q.x, y_at(q) + up, q.y))
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v[k])


## A floodlight mast: a tapered pole, a crossbar, four lamp heads (lamps in the glow mesh).
static func mast(st: SurfaceTool, gl: SurfaceTool, c: Vector2, h: float, yaw: float) -> void:
	var y := y_at(c)
	var o := Vector3(c.x, y, c.y)
	box(st, o + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.2), C_CONC_D)
	cyl(st, o + Vector3(0, 0.6, 0), 0.28, h - 0.6, C_STEEL, 8, 0.16)
	var b := Basis(Vector3.UP, yaw)
	box(st, o + Vector3(0, h, 0), Vector3(3.2, 0.18, 0.2), C_STEEL, yaw)
	for i in 4:
		var x := -1.2 + 0.8 * float(i)
		box(st, o + b * Vector3(x, h + 0.25, 0.15), Vector3(0.6, 0.45, 0.3), C_DARK, yaw)
		box(gl, o + b * Vector3(x, h + 0.25, 0.32), Vector3(0.5, 0.36, 0.04), Color(1.0, 0.96, 0.82), yaw)


static func tyres(st: SurfaceTool, c: Vector2, n: int) -> void:
	var y := y_at(c)
	for i in n:
		cyl(st, Vector3(c.x, y + 0.3 * float(i), c.y), 0.55, 0.28, C_RUBBER if i % 2 == 0 else Color(0.85, 0.85, 0.82), 10, 0.55)


static func cone(st: SurfaceTool, c: Vector2) -> void:
	var y := y_at(c)
	box(st, Vector3(c.x, y + 0.03, c.y), Vector3(0.5, 0.06, 0.5), C_DARK)
	cyl(st, Vector3(c.x, y + 0.06, c.y), 0.2, 0.62, C_ORANGE, 8, 0.03)


static func barrier(st: SurfaceTool, c: Vector2, yaw: float, len := 2.0) -> void:
	var y := y_at(c)
	var b := Basis(Vector3.UP, yaw)
	box(st, Vector3(c.x, y + 0.45, c.y), Vector3(len, 0.9, 0.5), C_CONC, yaw)
	for i in 4:
		var x := -len * 0.5 + len * (float(i) + 0.5) / 4.0
		box(st, Vector3(c.x, y, c.y) + b * Vector3(x, 0.7, 0.26), Vector3(len / 4.0 - 0.02, 0.18, 0.02), C_RED if i % 2 == 0 else C_WHITE, yaw)


## A practice dummy: a post, a torso, a head (bright orange so it reads at 40 m).
static func dummy(st: SurfaceTool, c: Vector2, col := C_ORANGE) -> void:
	var y := y_at(c)
	box(st, Vector3(c.x, y + 0.1, c.y), Vector3(0.8, 0.2, 0.8), C_DARK)
	cyl(st, Vector3(c.x, y + 0.2, c.y), 0.07, 0.9, C_STEEL, 6)
	box(st, Vector3(c.x, y + 1.35, c.y), Vector3(0.62, 0.8, 0.32), col)
	box(st, Vector3(c.x, y + 1.95, c.y), Vector3(0.3, 0.32, 0.3), col.lightened(0.2))
	box(st, Vector3(c.x - 0.42, y + 1.45, c.y), Vector3(0.16, 0.6, 0.16), col.darkened(0.15))
	box(st, Vector3(c.x + 0.42, y + 1.45, c.y), Vector3(0.16, 0.6, 0.16), col.darkened(0.15))


## A target plate on a stand (built into its own mesh so it can flash): plate faces -z (towards the firing line), rings painted on it.
static func target_mesh(plate_w: float, plate_h: float) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(st, Vector3(0, 0.05, 0.2), Vector3(1.6, 0.1, 1.0), C_DARK)
	box(st, Vector3(-plate_w * 0.5 + 0.05, 0.6, 0.06), Vector3(0.1, 1.1, 0.1), C_WOOD)
	box(st, Vector3(plate_w * 0.5 - 0.05, 0.6, 0.06), Vector3(0.1, 1.1, 0.1), C_WOOD)
	box(st, Vector3(0, 1.1 + plate_h * 0.5, 0.0), Vector3(plate_w, plate_h, 0.06), C_WHITE)
	# painted silhouette: body and head in dark, rings in red / white (on the -z face)
	var z := -0.035
	box(st, Vector3(0, 1.1 + plate_h * 0.38, z), Vector3(plate_w * 0.62, plate_h * 0.62, 0.01), C_DARK)
	box(st, Vector3(0, 1.1 + plate_h * 0.85, z), Vector3(plate_w * 0.3, plate_h * 0.2, 0.01), C_DARK)
	box(st, Vector3(0, 1.1 + plate_h * 0.40, z - 0.006), Vector3(plate_w * 0.36, plate_h * 0.26, 0.01), C_RED)
	box(st, Vector3(0, 1.1 + plate_h * 0.40, z - 0.012), Vector3(plate_w * 0.16, plate_h * 0.11, 0.01), C_WHITE)
	box(st, Vector3(0, 1.1 + plate_h * 0.85, z - 0.006), Vector3(plate_w * 0.12, plate_h * 0.08, 0.01), C_YELLOW)
	return st.commit_to_arrays()


# --- the whole grounds -------------------------------------------------------------------------------------------------------------

## The ground mesh (one surface), as surface arrays.
static func ground() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the turf over the whole deck (cells of 40 m that stay inside the deck; the mounds are under the dirt of the tank course)
	var cell := 40.0
	var gx := -D.HX
	while gx < D.HX:
		var gz := -D.HZ
		while gz < D.HZ:
			var inside := true
			for o: Vector2 in [Vector2(0, 0), Vector2(cell, 0), Vector2(cell, cell), Vector2(0, cell)]:
				inside = inside and D.deck_sd(gx + o.x, gz + o.y) < -3.0
			if inside:
				gquad(st, Vector2(gx + cell * 0.5, gz + cell * 0.5), cell, cell, C_GRASS, K_GRASS, 0.0, LIFT * 0.6)
			gz += cell
		gx += cell
	# the landing strip: asphalt, edge lines, threshold bars, centre dashes, numbers as bars
	gquad(st, D.STRIP_C, D.STRIP_LEN, D.STRIP_W, C_ASPH, K_ASPH)
	gquad(st, D.STRIP_C, D.STRIP_LEN + 24.0, D.STRIP_W + 16.0, C_CONC_D, K_CONC, 0.0, LIFT * 0.8)
	for side: float in [-1.0, 1.0]:
		gquad(st, D.STRIP_C + Vector2(0, side * (D.STRIP_W * 0.5 - 1.0)), D.STRIP_LEN - 4.0, 0.6, C_WHITE, K_PAINT, 0.0, LIFT * 1.6)
		for i in 8:
			var x := side * (D.STRIP_LEN * 0.5 - 12.0)
			gquad(st, D.STRIP_C + Vector2(x, -D.STRIP_W * 0.5 + 4.0 + 4.4 * float(i)), 18.0, 1.8, C_WHITE, K_PAINT, 0.0, LIFT * 1.6)
		gquad(st, D.STRIP_C + Vector2(side * (D.STRIP_LEN * 0.5 - 60.0), 0.0), 4.0, 22.0, C_WHITE, K_PAINT, 0.0, LIFT * 1.6)
	var x0 := -D.STRIP_LEN * 0.5 + 80.0
	while x0 < D.STRIP_LEN * 0.5 - 80.0:
		gquad(st, D.STRIP_C + Vector2(x0, 0.0), 14.0, 0.8, C_WHITE, K_PAINT, 0.0, LIFT * 1.6)
		x0 += 28.0
	# the hub plaza, the pad, the spawn yard, the taxi lane to the strip
	gquad(st, Vector2(0.0, -238.0), 70.0, 46.0, C_CONC, K_CONC)
	gquad(st, Vector2(-40.0, -276.0), 160.0, 14.0, C_ASPH, K_ASPH)
	gquad(st, Vector2(110.0, -290.0), 18.0, 80.0, C_ASPH, K_ASPH)
	gquad(st, D.HELI_PAD, 26.0, 26.0, C_CONC_D, K_CONC, 0.0, LIFT * 1.3)
	gquad(st, D.HELI_PAD + Vector2(-3.0, 0.0), 1.2, 8.0, C_WHITE, K_PAINT, 0.0, LIFT * 2.0)
	gquad(st, D.HELI_PAD + Vector2(3.0, 0.0), 1.2, 8.0, C_WHITE, K_PAINT, 0.0, LIFT * 2.0)
	gquad(st, D.HELI_PAD, 6.0, 1.2, C_WHITE, K_PAINT, 0.0, LIFT * 2.0)
	gquad(st, D.SPAWN_YARD, D.SPAWN_YARD_SIZE.x, D.SPAWN_YARD_SIZE.y, C_CONC_D, K_CONC)
	for i in 6:
		gquad(st, D.SPAWN_YARD + Vector2(-D.SPAWN_YARD_SIZE.x * 0.5 + 6.0 + 12.8 * float(i), 0.0), 0.4, D.SPAWN_YARD_SIZE.y - 6.0, C_YELLOW, K_PAINT, 0.0, LIFT * 1.6)
	gquad(st, Vector2(-60.0, -214.0), 40.0, 10.0, C_CONC, K_CONC)
	# the weapons range: gravel lanes, the firing line, distance boards on the ground
	var rl := D.RANGE_LINE
	gquad(st, rl + Vector2(0.0, 112.0), 46.0, 236.0, C_GRAVEL, K_GRAVEL)
	gquad(st, rl + Vector2(0.0, -6.0), 52.0, 12.0, C_CONC, K_CONC, 0.0, LIFT * 1.4)
	gquad(st, rl + Vector2(0.0, 0.2), 46.0, 0.5, C_YELLOW, K_PAINT, 0.0, LIFT * 2.0)
	for d: float in D.RANGE_DISTS:
		gquad(st, rl + Vector2(0.0, d), 44.0, 0.35, C_WHITE, K_PAINT, 0.0, LIFT * 1.7)
	gquad(st, rl + Vector2(-14.0, -6.0), 6.0, 10.0, C_RUBBER, K_RUBBER, 0.0, LIFT * 2.0)
	# the blast pad: a big concrete disc, scorched rings and distance circles
	var bp := D.BLAST_PAD
	_disc(st, bp, D.BLAST_R + 4.0, C_CONC_D, K_CONC, LIFT)
	_disc(st, bp, 6.0, Color(0.2, 0.19, 0.18), K_CONC, LIFT * 1.4)
	for r: float in D.BLAST_DUMMIES:
		_ring_g(st, bp, r - 0.18, r + 0.18, C_YELLOW, LIFT * 1.8)
	gquad(st, (bp + D.BLAST_KIOSK) * 0.5, 6.0, (bp - D.BLAST_KIOSK).length() - D.BLAST_R - 4.0, C_CONC, K_CONC)
	# the vehicle track: asphalt ribbon, kerbs red / white, the start grid, the ramps' approach paint
	var pts: Array[Vector2] = []
	for i in 96:
		pts.append(D.track_point(float(i) / 96.0))
	gribbon(st, pts, D.TRACK_W, C_ASPH, K_ASPH, true)
	for i in 96:
		var a := pts[i]
		var b := pts[(i + 1) % 96]
		var kc := C_RED if i % 2 == 0 else C_WHITE
		gribbon(st, [a, b] as Array[Vector2], 1.2, kc, K_PAINT, false, LIFT * 1.5, D.TRACK_W * 0.5 + 0.4)
		gribbon(st, [a, b] as Array[Vector2], 1.2, kc, K_PAINT, false, LIFT * 1.5, -D.TRACK_W * 0.5 - 0.4)
	var s0 := D.track_point(D.START_U)
	for k in 8:
		gquad(st, s0 + Vector2(0.0, -D.TRACK_W * 0.5 + 1.0 + 2.0 * float(k)), 1.0, 1.0, C_WHITE if k % 2 == 0 else C_DARK, K_PAINT, 0.0, LIFT * 2.0)
		gquad(st, s0 + Vector2(1.0, -D.TRACK_W * 0.5 + 1.0 + 2.0 * float(k)), 1.0, 1.0, C_DARK if k % 2 == 0 else C_WHITE, K_PAINT, 0.0, LIFT * 2.0)
	for u: float in D.TRACK_JUMPS:
		var p0 := D.track_point(u)
		var p1 := D.track_point(u + 0.004)
		var yaw := atan2((p1 - p0).x, (p1 - p0).y)
		for c in 3:
			gquad(st, p0 - (p1 - p0).normalized() * (6.0 + 4.0 * float(c)), 6.0, 0.8, C_YELLOW, K_PAINT, yaw + 0.5, LIFT * 2.0)
	# the tank course: dirt infield over the mounds (a fine grid so it follows them)
	var tc := D.TRACK_C
	var step := 6.0
	var zx := -D.TRACK_A - D.TRACK_R + D.TRACK_W
	while zx < D.TRACK_A + D.TRACK_R - D.TRACK_W:
		var zz := -D.TRACK_R + D.TRACK_W
		while zz < D.TRACK_R - D.TRACK_W:
			var l := tc + Vector2(zx + step * 0.5, zz + step * 0.5)
			if D.track_dist(l) > D.TRACK_W * 0.5 + 6.0 and Vector2(maxf(absf(l.x - tc.x) - D.TRACK_A, 0.0), l.y - tc.y).length() < D.TRACK_R - D.TRACK_W * 0.5 - 6.0:
				var q: Array[Vector3] = []
				for o: Vector2 in [Vector2(0, 0), Vector2(step, 0), Vector2(step, step), Vector2(0, step)]:
					var w := tc + Vector2(zx, zz) + o
					q.append(Vector3(w.x, y_at(w) + LIFT + 0.22 * D.bump(w.x, w.y), w.y))       # over a mound the terrain's coarser cells bulge through a flat cell: lift it with the mound
				_tri4(st, q, C_DIRT, K_DIRT)
			zz += step
		zx += step
	for f: Vector2 in D.TANK_FLAGS:
		_ring_g(st, f, D.FLAG_R - 0.5, D.FLAG_R, C_YELLOW, LIFT * 2.0)
	# the snake course: a gravel path under the pylons, steel pads at their feet
	gquad(st, Vector2(-80.0, 300.0), 300.0, 92.0, C_GRAVEL, K_GRAVEL)
	for p in D.PYLONS:
		gquad(st, Vector2(p.x, p.y), 9.0, 9.0, C_STEEL, K_STEEL, 0.0, LIFT * 1.5)
	# paths between the stations
	for pair: Array in [[Vector2(-30.0, -214.0), Vector2(-320.0, -186.0)], [Vector2(-330.0, -150.0), D.BLAST_KIOSK + Vector2(10.0, 0.0)], [Vector2(-320.0, 130.0), D.SNAKE_KIOSK + Vector2(0.0, -8.0)],
			[Vector2(30.0, -220.0), D.TRACK_KIOSK + Vector2(-6.0, -6.0)], [Vector2(20.0, -250.0), D.AIR_KIOSK + Vector2(-6.0, 4.0)], [D.TRACK_KIOSK + Vector2(0.0, 8.0), D.TANK_KIOSK]]:
		gribbon(st, [pair[0], pair[1]] as Array[Vector2], 5.0, C_CONC, K_CONC, false, LIFT * 0.8)
	st.generate_tangents()
	return st.commit_to_arrays()


static func _disc(st: SurfaceTool, c: Vector2, r: float, col: Color, kind: float, up: float) -> void:
	for i in 40:
		var a0 := TAU * float(i) / 40.0
		var a1 := TAU * float(i + 1) / 40.0
		var v: Array[Vector3] = []
		for p: Vector2 in [c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r]:
			v.append(Vector3(p.x, y_at(p) + up, p.y))
		for k: int in [0, 2, 1]:
			st.set_color(col)
			st.set_uv(Vector2(kind, 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[k])


static func _ring_g(st: SurfaceTool, c: Vector2, r0: float, r1: float, col: Color, up: float) -> void:
	for i in 40:
		var a0 := TAU * float(i) / 40.0
		var a1 := TAU * float(i + 1) / 40.0
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var v: Array[Vector3] = []
		for p: Vector2 in [c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1]:
			v.append(Vector3(p.x, y_at(p) + up, p.y))
		_tri4(st, v, col, K_PAINT)


## The props (st) and the lamps / gates (gl) of every station, the sign labels (under root), the collider boxes (under body).
static func props(st: SurfaceTool, gl: SurfaceTool, root: Array, body: Array) -> void:
	# --- hub: the pad, the station board, the kiosks
	ring_flat(gl, D.PAD, 3.2, 4.0, C_CYAN, 40)
	ring_flat(gl, D.PAD, 5.6, 6.0, C_CYAN, 40)
	kiosk(st, gl, D.HUB, C_CYAN, PI, body)
	sign_board(st, root, D.HUB + Vector2(0.0, 9.0), "TEST GROUNDS", 12.0, 6.4, Color(0.05, 0.25, 0.32), PI, "WEAPONS  BLASTS  TRACK  AIR  SNAKE  SPAWN")
	kiosk(st, gl, D.SPAWN_KIOSK, C_YELLOW, PI, body)
	sign_board(st, root, D.SPAWN_KIOSK + Vector2(0.0, 8.0), "SPAWN YARD", 9.0, 5.2, Color(0.35, 0.28, 0.05), PI)
	for m: Vector2 in [Vector2(-36.0, -260.0), Vector2(36.0, -260.0), Vector2(-36.0, -216.0), Vector2(36.0, -216.0)]:
		mast(st, gl, m, 12.0, 0.0)
	for i in 6:
		barrier(st, D.SPAWN_YARD + Vector2(-35.0 + 14.0 * float(i), D.SPAWN_YARD_SIZE.y * 0.5 + 1.0), 0.0, 3.0)
	# a hangar and a control tower by the strip, a windsock
	var hg := Vector2(-160.0, -296.0)
	box(st, Vector3(hg.x, y_at(hg) + 6.0, hg.y), Vector3(40.0, 12.0, 26.0), Color(0.55, 0.57, 0.58))
	box(st, Vector3(hg.x, y_at(hg) + 12.4, hg.y), Vector3(41.0, 0.8, 27.0), C_DARK)
	box(st, Vector3(hg.x, y_at(hg) + 5.0, hg.y - 13.05), Vector3(30.0, 10.0, 0.2), Color(0.3, 0.34, 0.38))
	_wall(body, Vector3(hg.x, y_at(hg) + 6.0, hg.y), Vector3(40.0, 12.0, 26.0))
	label(root, "HANGAR 1", Vector3(hg.x, y_at(hg) + 10.8, hg.y - 13.2), PI, 160, 0.02, C_WHITE, 400.0)
	var tw := Vector2(60.0, -262.0)
	box(st, Vector3(tw.x, y_at(tw) + 7.0, tw.y), Vector3(5.0, 14.0, 5.0), C_CONC)
	box(st, Vector3(tw.x, y_at(tw) + 15.5, tw.y), Vector3(7.5, 3.0, 7.5), C_DARK)
	box(gl, Vector3(tw.x, y_at(tw) + 15.5, tw.y), Vector3(7.6, 1.6, 7.6), Color(0.45, 0.85, 1.0))
	box(st, Vector3(tw.x, y_at(tw) + 17.2, tw.y), Vector3(8.2, 0.4, 8.2), C_STEEL)
	_wall(body, Vector3(tw.x, y_at(tw) + 8.5, tw.y), Vector3(7.5, 17.0, 7.5))
	var ws := Vector2(220.0, -362.0)
	cyl(st, Vector3(ws.x, y_at(ws), ws.y), 0.08, 7.0, C_STEEL, 6)
	for i in 4:
		box(st, Vector3(ws.x + 0.6 + 0.9 * float(i), y_at(ws) + 6.6 - 0.1 * float(i), ws.y), Vector3(0.9, 0.7 - 0.1 * float(i), 0.7 - 0.1 * float(i)), C_ORANGE if i % 2 == 0 else C_WHITE)
	# runway edge lights
	for side: float in [-1.0, 1.0]:
		var x := -D.STRIP_LEN * 0.5
		while x <= D.STRIP_LEN * 0.5:
			var l := D.STRIP_C + Vector2(x, side * (D.STRIP_W * 0.5 + 1.5))
			box(gl, Vector3(l.x, y_at(l) + 0.25, l.y), Vector3(0.35, 0.3, 0.35), Color(1.0, 0.9, 0.55) if absf(x) < D.STRIP_LEN * 0.5 - 20.0 else Color(0.2, 1.0, 0.4))
			x += 40.0
	kiosk(st, gl, D.AIR_KIOSK, Color(0.3, 0.6, 1.0), PI, body)
	sign_board(st, root, D.AIR_KIOSK + Vector2(0.0, 8.0), "AIR COURSE", 9.0, 5.2, Color(0.08, 0.18, 0.42), PI, "RINGS  HELI AND PLANE  LANDING STRIP")
	# --- weapons range: the firing line booth, benches, the berm, distance boards
	var rl := D.RANGE_LINE
	kiosk(st, gl, D.RANGE_KIOSK, C_RED, PI, body)
	sign_board(st, root, rl + Vector2(-34.0, 8.0), "WEAPONS RANGE", 10.0, 5.6, Color(0.42, 0.08, 0.06), PI * 0.5, "10  25  50  100  200 M")
	for i in 4:
		box(st, Vector3(rl.x - 15.0 + 10.0 * float(i), y_at(rl) + 0.5, rl.y - 3.0), Vector3(3.0, 1.0, 1.0), C_WOOD)
	box(st, Vector3(rl.x, y_at(rl) + 3.4, rl.y - 4.0), Vector3(50.0, 0.3, 8.0), C_DARK)
	for x: float in [-24.0, -8.0, 8.0, 24.0]:
		box(st, Vector3(rl.x + x, y_at(rl) + 1.7, rl.y - 4.0), Vector3(0.3, 3.4, 0.3), C_STEEL)
	var bz := rl.y + 226.0
	box(st, Vector3(rl.x, y_at(rl) + 4.0, bz), Vector3(60.0, 8.0, 6.0), Color(0.36, 0.3, 0.2))
	box(st, Vector3(rl.x, y_at(rl) + 8.2, bz), Vector3(60.0, 0.5, 6.4), Color(0.25, 0.4, 0.18))
	_wall(body, Vector3(rl.x, y_at(rl) + 4.0, bz), Vector3(60.0, 8.0, 6.0))
	for side: float in [-1.0, 1.0]:
		box(st, Vector3(rl.x + side * 25.0, y_at(rl) + 1.5, rl.y + 112.0), Vector3(1.0, 3.0, 232.0), Color(0.36, 0.3, 0.2))
		_wall(body, Vector3(rl.x + side * 25.0, y_at(rl) + 1.5, rl.y + 112.0), Vector3(1.0, 3.0, 232.0))
	for i in D.RANGE_DISTS.size():
		var d: float = D.RANGE_DISTS[i]
		var p := rl + Vector2(-21.0, d)
		box(st, Vector3(p.x, y_at(p) + 1.3, p.y), Vector3(2.4, 1.4, 0.12), C_YELLOW)
		cyl(st, Vector3(p.x, y_at(p), p.y), 0.06, 0.7, C_STEEL, 6)
		label(root, "%d M" % int(d), Vector3(p.x, y_at(p) + 1.3, p.y - 0.08), PI, 96, 0.012, C_DARK, 260.0)
	mast(st, gl, rl + Vector2(-26.0, -8.0), 10.0, 0.0)
	mast(st, gl, rl + Vector2(26.0, -8.0), 10.0, 0.0)
	# --- blast pad: a bunker by the kiosk, dummies, blast walls
	var bp := D.BLAST_PAD
	kiosk(st, gl, D.BLAST_KIOSK, C_ORANGE, 0.0, body)
	sign_board(st, root, D.BLAST_KIOSK + Vector2(-9.0, -2.0), "BLAST PAD", 9.0, 5.2, Color(0.45, 0.2, 0.03), 0.0, "EVERY BLAST OF THE TABLE")
	var wh := 2.4 if TestArea.CRITIC_OLD else 1.1                    # w131-critic: a parapet the camera sees over (2.4 m hid the pad from the kiosk: no blast was seen)
	for i in 5:
		var x := -10.0 + 5.0 * float(i)
		box(st, Vector3(D.BLAST_KIOSK.x + x, y_at(D.BLAST_KIOSK) + wh * 0.5, D.BLAST_KIOSK.y + 6.0), Vector3(4.6, wh, 1.2), C_CONC)
	_wall(body, Vector3(D.BLAST_KIOSK.x, y_at(D.BLAST_KIOSK) + wh * 0.5, D.BLAST_KIOSK.y + 6.0), Vector3(24.6, wh, 1.2))
	for i in D.BLAST_DUMMIES.size():
		var r: float = D.BLAST_DUMMIES[i]
		var a := -0.9 + 0.45 * float(i)
		dummy(st, bp + Vector2(cos(a), sin(a)) * r)
		label(root, "%d M" % int(r), Vector3(bp.x + cos(a) * r, y_at(bp) + 2.6, bp.y + sin(a) * r), 0.0, 72, 0.012, C_YELLOW, 200.0)
	for i in 12:
		var a2 := TAU * float(i) / 12.0
		if absf(wrapf(a2 + PI * 0.5, -PI, PI)) < 0.4:
			continue
		var w := bp + Vector2(cos(a2), sin(a2)) * (D.BLAST_R + 6.0)
		box(st, Vector3(w.x, y_at(w) + 1.5, w.y), Vector3(6.0, 3.0, 1.0), C_CONC_D, -a2 + PI * 0.5)
	# --- vehicle track: start gantry, ramps, tyre walls at the curves, the pit kiosk
	kiosk(st, gl, D.TRACK_KIOSK, Color(0.2, 0.9, 0.3), PI, body)
	sign_board(st, root, D.TRACK_KIOSK + Vector2(-10.0, 4.0), "VEHICLE TRACK", 10.0, 5.6, Color(0.06, 0.32, 0.1), PI, "LAPS  TIMER  JUMPS")
	var s0 := D.track_point(D.START_U)
	for side: float in [-1.0, 1.0]:
		box(st, Vector3(s0.x, y_at(s0) + 3.5, s0.y + side * (D.TRACK_W * 0.5 + 1.5)), Vector3(0.6, 7.0, 0.6), C_STEEL)
	box(st, Vector3(s0.x, y_at(s0) + 7.2, s0.y), Vector3(0.8, 1.4, D.TRACK_W + 3.6), C_DARK)
	for k in 5:
		box(gl, Vector3(s0.x - 0.42, y_at(s0) + 7.2, s0.y - 4.0 + 2.0 * float(k)), Vector3(0.05, 0.6, 0.6), Color(1.0, 0.15, 0.1))
	label(root, "START  FINISH", Vector3(s0.x - 0.45, y_at(s0) + 8.4, s0.y), -PI * 0.5, 120, 0.016, C_WHITE, 300.0)
	label(root, "START  FINISH", Vector3(s0.x + 0.45, y_at(s0) + 8.4, s0.y), PI * 0.5, 120, 0.016, C_WHITE, 300.0)
	for u: float in D.TRACK_JUMPS:
		_ramp(st, body, u)
	for i in 48:
		var u := float(i) / 48.0
		var p := D.track_point(u)
		var q := p - D.TRACK_C
		if absf(q.x) <= D.TRACK_A:
			continue
		var out := Vector2(q.x - signf(q.x) * D.TRACK_A, q.y).normalized()
		tyres(st, p + out * (D.TRACK_W * 0.5 + 3.2), 3)
	for i in 6:
		cone(st, D.track_point(D.START_U + 0.006 + 0.003 * float(i)) + Vector2(0.0, -D.TRACK_W * 0.5 - 1.6))
	# --- tank course: flags, concrete blocks, hulks
	kiosk(st, gl, D.TANK_KIOSK, C_OLIVE.lightened(0.3), PI, body)
	sign_board(st, root, D.TANK_KIOSK + Vector2(-9.0, 2.0), "TANK COURSE", 9.0, 5.2, Color(0.2, 0.24, 0.1), PI, "FLAGS IN ORDER  SHOOT THE HULKS")
	for i in D.TANK_FLAGS.size():
		var f: Vector2 = D.TANK_FLAGS[i]
		cyl(st, Vector3(f.x, y_at(f), f.y), 0.09, 6.0, C_STEEL, 6)
		box(st, Vector3(f.x + 0.9, y_at(f) + 5.3, f.y), Vector3(1.8, 1.1, 0.05), C_YELLOW if i > 0 else Color(0.2, 0.9, 0.3))
		label(root, str(i + 1), Vector3(f.x + 0.9, y_at(f) + 5.3, f.y - 0.06), PI, 96, 0.012, C_DARK, 220.0)
	for b: Vector2 in D.TANK_BLOCKS:
		box(st, Vector3(b.x, y_at(b) + 0.75, b.y), Vector3(3.0, 1.5, 1.5), C_CONC, 0.3)
		_wall(body, Vector3(b.x, y_at(b) + 0.75, b.y), Vector3(3.0, 1.5, 1.5), 0.3)
	for h: Vector2 in D.TANK_HULKS:
		box(st, Vector3(h.x, y_at(h) + 0.9, h.y), Vector3(4.6, 1.2, 2.0), C_RUST, 0.6)
		box(st, Vector3(h.x, y_at(h) + 1.8, h.y), Vector3(2.4, 0.8, 1.8), C_RUST.darkened(0.2), 0.6)
		box(st, Vector3(h.x, y_at(h) + 0.35, h.y), Vector3(4.8, 0.7, 2.1), C_DARK, 0.6)
		_wall(body, Vector3(h.x, y_at(h) + 1.1, h.y), Vector3(4.6, 2.2, 2.0), 0.6)
	# --- the perimeter: a fence 8 m inside the deck edge, masts every 12th post; a control building at the hub; a grandstand and pit garages at the track
	var per: Array[Vector2] = []
	var n := 220
	for i in n:
		var a := TAU * float(i) / float(n)
		var dir := Vector2(cos(a), sin(a))
		var lo := 0.0
		var hi := maxf(D.HX, D.HZ) * 1.5
		for k in 22:
			var mid := (lo + hi) * 0.5
			if D.deck_sd(dir.x * mid, dir.y * mid) < -8.0:
				lo = mid
			else:
				hi = mid
		per.append(dir * lo)
	for i in n:
		var a2 := per[i]
		var b2 := per[(i + 1) % n]
		var d := b2 - a2
		var yaw := atan2(d.x, d.y) + PI * 0.5
		var mid2 := (a2 + b2) * 0.5
		box(st, Vector3(a2.x, y_at(a2) + 0.9, a2.y), Vector3(0.12, 1.8, 0.12), C_STEEL)
		box(st, Vector3(mid2.x, y_at(mid2) + 1.6, mid2.y), Vector3(d.length(), 0.07, 0.07), C_STEEL, yaw)
		box(st, Vector3(mid2.x, y_at(mid2) + 0.9, mid2.y), Vector3(d.length(), 0.05, 0.05), C_STEEL, yaw)
		_wall(body, Vector3(mid2.x, y_at(mid2) + 0.9, mid2.y), Vector3(d.length(), 1.8, 0.2), yaw)
		if i % 22 == 0 and absf(a2.y - D.STRIP_C.y) > D.STRIP_W:
			mast(st, gl, a2 * 0.985, 11.0, yaw)
	var cb := Vector2(46.0, -244.0)
	box(st, Vector3(cb.x, y_at(cb) + 2.6, cb.y), Vector3(16.0, 5.2, 10.0), Color(0.82, 0.83, 0.8))
	box(st, Vector3(cb.x, y_at(cb) + 5.35, cb.y), Vector3(16.8, 0.3, 10.8), C_DARK)
	box(gl, Vector3(cb.x, y_at(cb) + 3.2, cb.y - 5.02), Vector3(13.0, 1.2, 0.05), Color(0.55, 0.85, 1.0))
	box(st, Vector3(cb.x - 5.0, y_at(cb) + 1.2, cb.y - 5.03), Vector3(1.6, 2.4, 0.05), C_DARK)
	box(st, Vector3(cb.x, y_at(cb) + 4.4, cb.y - 5.1), Vector3(16.0, 0.3, 0.2), C_CYAN)
	_wall(body, Vector3(cb.x, y_at(cb) + 2.6, cb.y), Vector3(16.0, 5.2, 10.0))
	label(root, "CONTROL", Vector3(cb.x, y_at(cb) + 4.6, cb.y - 5.12), PI, 96, 0.012, C_WHITE, 200.0)
	var gs := Vector2(340.0, -104.0)
	for t in 5:
		box(st, Vector3(gs.x, y_at(gs) + 0.4 + 0.8 * float(t), gs.y - 1.2 * float(t)), Vector3(56.0, 0.8 + 1.6 * float(t), 1.2), C_CONC if t % 2 == 0 else C_CONC_D)
	for i in 9:
		var x := -27.0 + 6.75 * float(i)
		box(st, Vector3(gs.x + x, y_at(gs) + 4.5, gs.y - 6.0), Vector3(0.25, 9.0, 0.25), C_STEEL)
	box(st, Vector3(gs.x, y_at(gs) + 9.1, gs.y - 3.5), Vector3(58.0, 0.3, 8.0), Color(0.12, 0.3, 0.42))
	for i in 14:
		box(st, Vector3(gs.x - 26.0 + 4.0 * float(i), y_at(gs) + 0.9 + 0.8 * float(i % 5), gs.y - 1.2 * float(i % 5) - 0.1), Vector3(3.2, 0.12, 0.6), [C_RED, C_YELLOW, C_CYAN, C_WHITE][i % 4])
	_wall(body, Vector3(gs.x, y_at(gs) + 2.5, gs.y - 2.4), Vector3(56.0, 5.0, 6.0))
	label(root, "GRANDSTAND", Vector3(gs.x, y_at(gs) + 8.2, gs.y + 0.7), 0.0, 120, 0.02, C_WHITE, 300.0)
	for i in 4:
		var pg := Vector2(190.0 + 40.0 * float(i), 186.0)
		box(st, Vector3(pg.x, y_at(pg) + 2.5, pg.y), Vector3(14.0, 5.0, 10.0), Color(0.7, 0.72, 0.74))
		box(st, Vector3(pg.x, y_at(pg) + 2.0, pg.y - 5.02), Vector3(10.0, 4.0, 0.06), [C_RED, Color(0.15, 0.35, 0.8), C_YELLOW, Color(0.2, 0.6, 0.25)][i])
		box(st, Vector3(pg.x, y_at(pg) + 5.15, pg.y), Vector3(14.6, 0.3, 10.6), C_DARK)
		_wall(body, Vector3(pg.x, y_at(pg) + 2.5, pg.y), Vector3(14.0, 5.0, 10.0))
		label(root, "PIT %d" % (i + 1), Vector3(pg.x, y_at(pg) + 4.5, pg.y - 5.1), PI, 96, 0.012, C_WHITE, 200.0)
	# --- snake course: lattice pylons (anchors), gates, the start kiosk
	kiosk(st, gl, D.SNAKE_KIOSK, Color(0.6, 0.3, 1.0), PI * 0.5, body)
	sign_board(st, root, D.SNAKE_KIOSK + Vector2(0.0, -10.0), "SNAKE COURSE", 10.0, 5.6, Color(0.24, 0.1, 0.42), PI * 0.5, "SWING  ZIP  FLY THROUGH THE GATES")
	for p in D.PYLONS:
		_pylon(st, gl, body, Vector2(p.x, p.y), p.z)
	for g in D.snake_gates():
		torus(gl, Vector3(g.x, TestAreaData.DECK_Y + g.z, g.y), Vector3(1.0, 0.0, 0.0), g.w, 0.35, Color(0.7, 0.35, 1.0), 24, 5)


## A collider box (data: TestArea._install makes it a shape of the one static body).
static func _wall(body: Array, c: Vector3, size: Vector3, yaw := 0.0) -> void:
	body.append({"c": c, "size": size, "yaw": yaw})


## A jump ramp on the track at u: a wedge RAMP_LEN long rising RAMP_H in the driving direction (no collider: the car is lifted by TestArea as on the stunt ramps).
static func _ramp(st: SurfaceTool, _body: Array, u: float) -> void:
	var p0 := D.track_point(u)
	var p1 := D.track_point(u + 0.004)
	var f := (p1 - p0).normalized()
	var s := Vector2(-f.y, f.x)
	var y := y_at(p0) + 0.05
	var hw := D.RAMP_W * 0.5
	var a := p0 - s * hw
	var b := p0 + s * hw
	var c := p0 + f * D.RAMP_LEN + s * hw
	var d := p0 + f * D.RAMP_LEN - s * hw
	var top: Array[Vector3] = [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y + D.RAMP_H, c.y), Vector3(d.x, y + D.RAMP_H, d.y)]
	var n := (top[1] - top[0]).cross(top[3] - top[0]).normalized()
	if n.y < 0.0:
		n = -n
	for k in 4:
		var stripe := C_YELLOW if k % 2 == 0 else C_DARK
		var t0 := float(k) / 4.0
		var t1 := float(k + 1) / 4.0
		var q: Array[Vector3] = [top[0].lerp(top[3], t0), top[1].lerp(top[2], t0), top[1].lerp(top[2], t1), top[0].lerp(top[3], t1)]
		st.set_color(stripe)
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.add_vertex(q[i])
	# the sides and the back face
	st.set_color(C_STEEL)
	for tri: Array in [[top[0], top[3], Vector3(d.x, y, d.y)], [top[1], Vector3(c.x, y, c.y), top[2]], [top[3], top[2], Vector3(c.x, y, c.y)], [top[3], Vector3(c.x, y, c.y), Vector3(d.x, y, d.y)]]:
		var nn := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
		for v: Vector3 in tri:
			st.set_normal(nn)
			st.add_vertex(v)


## A lattice pylon (h m high) with a lamp on top: four legs, cross braces every 4 m, a platform. Collider: one box (the snakes anchor on it).
static func _pylon(st: SurfaceTool, gl: SurfaceTool, body: Array, c: Vector2, h: float) -> void:
	var y := y_at(c)
	var base := 2.4
	var tip := 0.9
	for k in 4:
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sz := 1.0 if k < 2 else -1.0
		var steps := int(h / 4.0)
		for i in steps:
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			var w0 := lerpf(base, tip, t0)
			var w1 := lerpf(base, tip, t1)
			var a := Vector3(c.x + sx * w0, y + h * t0, c.y + sz * w0)
			var b := Vector3(c.x + sx * w1, y + h * t1, c.y + sz * w1)
			box(st, (a + b) * 0.5, Vector3(0.22, (b - a).length(), 0.22), Color(0.75, 0.2, 0.15) if i % 2 == 0 else C_WHITE)
	var steps2 := int(h / 4.0)
	for i in steps2:
		var t := float(i + 1) / float(steps2)
		var w := lerpf(base, tip, t)
		box(st, Vector3(c.x, y + h * t, c.y + w), Vector3(w * 2.0, 0.14, 0.14), C_STEEL)
		box(st, Vector3(c.x, y + h * t, c.y - w), Vector3(w * 2.0, 0.14, 0.14), C_STEEL)
		box(st, Vector3(c.x + w, y + h * t, c.y), Vector3(0.14, 0.14, w * 2.0), C_STEEL)
		box(st, Vector3(c.x - w, y + h * t, c.y), Vector3(0.14, 0.14, w * 2.0), C_STEEL)
	box(st, Vector3(c.x, y + h + 0.15, c.y), Vector3(3.2, 0.3, 3.2), C_DARK)
	box(gl, Vector3(c.x, y + h + 0.6, c.y), Vector3(0.6, 0.6, 0.6), Color(0.75, 0.4, 1.0))
	_wall(body, Vector3(c.x, y + h * 0.5, c.y), Vector3(base * 1.4, h, base * 1.4))
	_wall(body, Vector3(c.x, y + h + 0.15, c.y), Vector3(3.2, 0.3, 3.2))
