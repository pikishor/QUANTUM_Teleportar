class_name InteriorArch
extends RefCounted
## w150-rooms (owner: "still just a box"): the architecture of a USE room on top of its plan: angled corner walls with their skirting and crown, ceiling beams on
## corbels, and in a double-height hall a gallery with a railing along both sides. All of it goes into the interior's surface mesh. W150R_OLD=1: none of it.

static var enabled := OS.get_environment("W150R_OLD") != "1"

const GALLERY_Y := 2.85
const GALLERY_MIN_H := 4.1


static func build(sb: RefCounted, plan: InteriorPlan) -> void:
	if not enabled:
		return
	var trim: Color = plan.pal["trim"]
	var wood := Color(trim.r * 0.75, trim.g * 0.6, trim.b * 0.5, 0.0)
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
		if h >= GALLERY_MIN_H and r.size.x >= 7.0:
			for side: float in [1.0, -1.0]:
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


## An upright slanted face from a to b (x/z), `out` metres proud of the wall.
static func _slant(sb: RefCounted, a: Vector2, b: Vector2, n: Vector3, y0: float, y1: float, out: float, col: Color, uv: Vector2) -> void:
	var o := n * out
	sb.uv = uv
	sb.quad(Vector3(a.x, y0, a.y) + o, Vector3(b.x, y0, b.y) + o, Vector3(b.x, y1, b.y) + o, Vector3(a.x, y1, a.y) + o, n, col)
