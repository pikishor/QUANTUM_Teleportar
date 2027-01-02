class_name InteriorArch
extends RefCounted
## w150-rooms (owner: "still just a box"): the architecture of a USE room on top of its plan: angled corner walls with their skirting and crown, ceiling beams on
## corbels, and in a double-height hall a gallery with a railing along both sides. All of it goes into the interior's surface mesh. W150I_OLD=1: none of it.

static var enabled := OS.get_environment("W150I_OLD") != "1"

const GALLERY_Y := 2.85
const GALLERY_MIN_H := 4.1


## The colour of mouldings, frames, pilasters and beams: painted stone in the room's own wall colour where the public goes, grey steel in works, sheds and night rooms.
## (The palette's `trim` is a brass or a neon tint: at full strength on every edge it drew orange lines round each wall.)
static func joinery(plan: InteriorPlan) -> Color:
	var t: Color = plan.pal["trim"]
	if not enabled or InteriorDress.WOOD.has(plan.type):
		return t
	if not is_public(plan.type):
		var g := t.get_luminance()
		return t.lerp(Color(g, g * 1.02, g * 1.06), 0.7)
	var w: Color = plan.rooms[0]["wall"]
	var l := w.get_luminance()
	return w.lerp(Color(l, l * 0.98, l * 0.94), 0.35).lerp(Color(0.72, 0.7, 0.65), 0.42)


static func is_public(type: StringName) -> bool:
	return enabled and not (InteriorDress.INDUSTRIAL.has(type) or InteriorDress.WOOD.has(type) or type in [&"club", &"arcade"])


static func build(sb: RefCounted, plan: InteriorPlan) -> void:
	if not enabled:
		return
	var trim := joinery(plan)
	var wood := Color(0.17, 0.105, 0.065, 0.0)
	var light := Color(trim.r * 0.9, trim.g * 0.9, trim.b * 0.9, 0.0)
	for ch: Dictionary in plan.chamfers:
		var c: Vector2 = ch["pos"]
		var h: float = ch["h"]
		var col: Color = plan.rooms[int(ch["room"])]["wall"]
		col.a = float(plan.rooms[int(ch["room"])].get("style", 0)) * 0.25
		var a := Vector2(c.x + float(ch["dx"]) * InteriorPlan.CHAMFER, c.y)
		var b := Vector2(c.x, c.y + float(ch["dz"]) * InteriorPlan.CHAMFER)
		var n := Vector3(float(ch["dx"]), 0.0, float(ch["dz"])).normalized()
		_slant(sb, a, b, n, 0.0, h, 0.0, col, Vector2(0.0, h))
		_slant(sb, a, b, n, 0.0, 0.16, 0.035, wood, Vector2(3.0, 0.0))
		_slant(sb, a, b, n, h - 0.18, h, 0.06, light, Vector2(3.0, 0.0))
	for room: Dictionary in plan.rooms:
		var r: Rect2 = room["rect"]
		var h: float = room["h"]
		if r.size.x >= 5.0:
			var n := maxi(1, int(r.size.x / 3.2))
			for i in range(1, n + 1):
				var x := r.position.x + r.size.x * float(i) / float(n + 1)
				sb.uv = Vector2(3.0, 0.0)
				sb.box(Vector3(x, h - 0.14, r.get_center().y), Vector3(0.24, 0.28, r.size.y), wood, false)
				for end in [r.position.y + 0.12, r.end.y - 0.12]:
					sb.box(Vector3(x, h - 0.42, end), Vector3(0.18, 0.28, 0.24), wood, false)
		var walked := {}
		for g: Dictionary in plan.galleries:
			if plan.rooms[int(g["room"])] == room:
				walked[float(g["side"])] = true
				_deck(sb, g, wood, light, plan.seed_value)
		if h >= GALLERY_MIN_H and r.size.x >= 7.0:
			for side: float in [1.0, -1.0]:
				if walked.has(side):
					continue
				var x0: float = r.position.x if side > 0.0 else r.end.x
				var xm: float = x0 + side * 0.45
				sb.uv = Vector2(3.0, 0.0)
				sb.box(Vector3(xm, GALLERY_Y, r.get_center().y), Vector3(0.9, 0.18, r.size.y), light, false)
				sb.box(Vector3(x0 + side * 0.88, GALLERY_Y + 1.0, r.get_center().y), Vector3(0.07, 0.07, r.size.y), wood, false)
				var z := r.position.y + 0.3
				while z < r.end.y - 0.1:
					sb.box(Vector3(x0 + side * 0.88, GALLERY_Y + 0.54, z), Vector3(0.045, 0.9, 0.045), wood, false)
					z += 0.42
				z = r.position.y + 1.2
				while z < r.end.y - 0.8:
					sb.box(Vector3(x0 + side * 0.15, GALLERY_Y - 0.3, z), Vector3(0.3, 0.45, 0.18), wood, false)
					# doors and lamps on the gallery: the upper floor's rooms
					sb.box(Vector3(x0 + side * 0.02, GALLERY_Y + 0.95, z + 0.9), Vector3(0.03, 1.7, 0.85), Color(wood.r * 0.7, wood.g * 0.7, wood.b * 0.7, 0.0), false)
					z += 2.6


## The gallery one can walk on: the stair with treads and a handrail, the deck on brackets, its railing, doors and a seat up there.
static func _deck(sb: RefCounted, g: Dictionary, wood: Color, light: Color, seed_v: int) -> void:
	var s: float = g["side"]
	var x0: float = g["x"]
	var z0: float = g["z0"]
	var z1: float = g["z1"]
	var top := InteriorPlan.DECK_Y
	var w := InteriorPlan.STAIR_W
	var n := 16
	var dz := (z1 - z0) / n
	var steel := Color(0.16, 0.17, 0.18, 0.0)
	for i in n:
		var y := top * float(i + 1) / n
		var z := z0 + dz * (i + 0.5)
		sb.uv = Vector2(3.0, 0.0)
		sb.box(Vector3(x0 + s * w * 0.5, y - 0.03, z), Vector3(w, 0.06, absf(dz) + 0.05), wood, true)
		sb.box(Vector3(x0 + s * w * 0.5, y - 0.11, z - signf(dz) * absf(dz) * 0.5), Vector3(w, 0.16, 0.02), light, false)
		if i % 2 == 0:
			sb.box(Vector3(x0 + s * (w - 0.04), y + 0.45, z), Vector3(0.035, 0.95, 0.035), steel, false)
	sb.strut(Vector3(x0 + s * (w - 0.04), 1.0, z0 + dz * 0.5), Vector3(x0 + s * (w - 0.04), top + 0.95, z1), 0.06, wood)
	sb.strut(Vector3(x0 + s * (w - 0.01), 0.0, z0), Vector3(x0 + s * (w - 0.01), top - 0.12, z1), 0.14, steel)
	var a: float = g["a"]
	var b: float = g["b"]
	var dw := InteriorPlan.DECK_W
	sb.box(Vector3(x0 + s * dw * 0.5, top - 0.09, (a + b) * 0.5), Vector3(dw, 0.16, b - a), wood, true)
	sb.box(Vector3(x0 + s * (dw + 0.01), top - 0.14, (a + b) * 0.5), Vector3(0.05, 0.3, b - a), light, true)
	sb.box(Vector3(x0 + s * (dw - 0.06), top + 1.0, (a + b) * 0.5), Vector3(0.08, 0.07, b - a), wood, true)
	var z := a + 0.1
	while z < b:
		sb.box(Vector3(x0 + s * (dw - 0.06), top + 0.5, z), Vector3(0.035, 1.0, 0.035), steel, false)
		z += 0.3
	z = a + 0.5
	while z < b:
		sb.box(Vector3(x0 + s * 0.3, top - 0.42, z), Vector3(0.6, 0.5, 0.1), steel, true)
		z += 2.0
	var mid := (a + b) * 0.5
	sb.box(Vector3(x0 + s * 0.03, top + 1.0, mid - 0.7), Vector3(0.05, 2.0, 0.95), wood, false)                                  # a door, a bench with a cushion, a wall lamp
	sb.box(Vector3(x0 + s * 0.07, top + 1.0, mid - 0.4), Vector3(0.05, 0.05, 0.12), Color(0.5, 0.42, 0.2, 0.0), false)
	if b - a > 2.6:
		sb.box(Vector3(x0 + s * 0.28, top + 0.22, mid + 0.75), Vector3(0.5, 0.36, 1.1), wood, false)
		sb.uv = Vector2(4.0, 0.0)
		var c: Color = [Color(0.3, 0.07, 0.06, 0.0), Color(0.07, 0.15, 0.25, 0.0), Color(0.09, 0.2, 0.12, 0.0)][absi(seed_v) % 3]
		sb.box(Vector3(x0 + s * 0.28, top + 0.44, mid + 0.75), Vector3(0.48, 0.1, 1.06), c, false)
	sb.uv = Vector2(8.0, 0.0)
	sb.box(Vector3(x0 + s * 0.06, top + 1.75, mid + 0.1), Vector3(0.08, 0.22, 0.12), Color(1.0, 0.8, 0.5, 0.9), false)
	sb.uv = Vector2(3.0, 0.0)


## An upright slanted face from a to b (x/z), `out` metres proud of the wall.
static func _slant(sb: RefCounted, a: Vector2, b: Vector2, n: Vector3, y0: float, y1: float, out: float, col: Color, uv: Vector2) -> void:
	var o := n * out
	sb.uv = uv
	sb.quad(Vector3(a.x, y0, a.y) + o, Vector3(b.x, y0, b.y) + o, Vector3(b.x, y1, b.y) + o, Vector3(a.x, y1, a.y) + o, n, col)
