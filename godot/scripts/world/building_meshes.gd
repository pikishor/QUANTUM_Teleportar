extends RefCounted
## Unit facade meshes for the building classes. A building is a stack of boxes ("parts") in unit space (x, z in [-0.5, 0.5],
## y in [0, 1]) that the instance transform scales to (width, height, depth) metres. The vertex attributes carry the wall frame
## for the facade shader (see assets/shaders/building_core.gdshaderinc):
##   wall:  UV.x = 0 .. 1 along the wall, UV2 = (y0, y1) of the part, CUSTOM0 = the two ends of the wall (x, z, x, z) in unit space (w150: walls may stand at a slant)
##   roof / ledge (up faces): UV = (xmin, zmin), UV2 = (xmax, zmax); ledges store xmin - 100.
## The same part tables feed the colliders, so what you see is what you can stand on.

const MB := preload("res://scripts/world/mesh_builder.gd")

## Part rows: [x0, x1, z0, z1, y0, y1] in unit space, stacked bottom to top.
const CLASSES := {
	&"block": [[-0.5, 0.5, -0.5, 0.5, 0.0, 1.0]],
	&"stepped": [[-0.5, 0.5, -0.5, 0.5, 0.0, 0.80], [-0.36, 0.36, -0.36, 0.36, 0.80, 1.0]],
	&"offset": [[-0.5, 0.5, -0.5, 0.5, 0.0, 0.78], [-0.5, 0.14, -0.34, 0.34, 0.78, 1.0]],
	&"tiered": [[-0.5, 0.5, -0.5, 0.5, 0.0, 0.80], [-0.42, 0.42, -0.42, 0.42, 0.80, 0.92], [-0.30, 0.30, -0.30, 0.30, 0.92, 1.0]],
	&"podium": [[-0.5, 0.5, -0.5, 0.5, 0.0, 0.16], [-0.38, 0.38, -0.38, 0.38, 0.16, 1.0]],
	&"landmark": [[-0.5, 0.5, -0.5, 0.5, 0.0, 0.62], [-0.40, 0.40, -0.40, 0.40, 0.62, 0.84], [-0.26, 0.26, -0.26, 0.26, 0.84, 1.0]],
}

const ORDER: Array[StringName] = [&"block", &"stepped", &"offset", &"tiered", &"podium", &"landmark"]


## w150 (owner: "I still see just a box"): the setback parts of a class are not all boxes. Part index -> [kind, share]: "cut" = the four corners cut off at a slant, "round" = rounded corners,
## both over `share` of the part's half width and half depth. The part rows above stay the bounding boxes, so rooftops, doors and heights are where they were.
const PLAN := {
	&"stepped": {1: ["cut", 0.34]},
	&"tiered": {1: ["cut", 0.24], 2: ["round", 0.72]},
	&"podium": {1: ["round", 0.34]},
	&"landmark": {1: ["cut", 0.26], 2: ["cut", 0.50]},
}
static var shaped := OS.get_environment("W150S_OLD") != "1"
const ROUND_SEG := 3


## How much of each corner a part gives up, in unit space (x share, z share); zero for a plain box.
static func cut(cls: StringName, pi: int) -> Vector2:
	if not shaped or not PLAN.has(cls) or not (PLAN[cls] as Dictionary).has(pi):
		return Vector2.ZERO
	var k := float(PLAN[cls][pi][1]) * 0.5
	var p: Array = CLASSES[cls][pi]
	return Vector2((float(p[1]) - float(p[0])) * k, (float(p[3]) - float(p[2])) * k)


## The outline of a part in unit space, (x, z), starting at the +z end of the +x wall and running so that every wall reads left to right seen from outside.
static func outline(cls: StringName, pi: int) -> PackedVector2Array:
	var p: Array = CLASSES[cls][pi]
	var x0: float = p[0]
	var x1: float = p[1]
	var z0: float = p[2]
	var z1: float = p[3]
	var c := cut(cls, pi)
	if c == Vector2.ZERO:
		return PackedVector2Array([Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0), Vector2(x0, z1)])
	var out := PackedVector2Array()
	var seg := ROUND_SEG if String(PLAN[cls][pi][0]) == "round" else 1
	var corners := [[Vector2(x1, z0), Vector2(x1 - c.x, z0 + c.y), 0.0], [Vector2(x0, z0), Vector2(x0 + c.x, z0 + c.y), PI * 0.5], [Vector2(x0, z1), Vector2(x0 + c.x, z1 - c.y), PI], [Vector2(x1, z1), Vector2(x1 - c.x, z1 - c.y), PI * 1.5]]
	for e: Array in corners:
		var m: Vector2 = e[1]
		for k in seg + 1:
			var a := float(e[2]) + PI * 0.5 * float(k) / float(seg)
			out.append(m + Vector2(cos(a) * c.x, -sin(a) * c.y))
	# start with the +x wall: its +z end is the last point made
	var last := out[out.size() - 1]
	out.remove_at(out.size() - 1)
	out.insert(0, last)
	return out


## Is the unit point (x, z) inside the outline of a part (its box already holds it)?
static func in_plan(cls: StringName, pi: int, x: float, z: float) -> bool:
	var c := cut(cls, pi)
	if c == Vector2.ZERO:
		return true
	var p: Array = CLASSES[cls][pi]
	var dx := minf(x - float(p[0]), float(p[1]) - x)
	var dz := minf(z - float(p[2]), float(p[3]) - z)
	if dx >= c.x or dz >= c.y:
		return true
	var a := Vector2(1.0 - dx / c.x, 1.0 - dz / c.y)
	return a.length() <= 1.0 if String(PLAN[cls][pi][0]) == "round" else a.x + a.y <= 1.0


static func build(cls: StringName) -> ArrayMesh:
	var parts: Array = CLASSES[cls]
	var b := MB.new()
	var ends := PackedFloat32Array()                       # CUSTOM0: the two ends of a wall (x, z, x, z), unit space
	for i in parts.size():
		var p: Array = parts[i]
		var ol := outline(cls, i)
		for k in ol.size():
			_wall(b, ends, ol[k], ol[(k + 1) % ol.size()], float(p[4]), float(p[5]))
		if i == parts.size() - 1:
			_roof(b, ol, p, p[5], false)
		else:
			_roof(b, ol, p, p[5], true)
		while ends.size() < b.verts.size() * 4:
			ends.append(0.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.verts
	arrays[Mesh.ARRAY_NORMAL] = b.norms
	arrays[Mesh.ARRAY_TEX_UV] = b.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = b.uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = ends
	arrays[Mesh.ARRAY_INDEX] = b.idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


static func _wall(b, ends: PackedFloat32Array, a: Vector2, e: Vector2, y0: float, y1: float) -> void:
	var d := e - a
	if d.length() < 1.0e-5:
		return
	var n := Vector3(-d.y, 0.0, d.x).normalized()
	b.quad(Vector3(a.x, y0, a.y), Vector3(e.x, y0, e.y), Vector3(e.x, y1, e.y), Vector3(a.x, y1, a.y), n, Color.WHITE, Vector2.ZERO, Vector2(y0, y1),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 0), Vector2(0, 0)]))
	for k in 4:
		ends.append_array(PackedFloat32Array([a.x, a.y, e.x, e.y]))


## The top of a part: a fan over its outline. A ledge (the roof of a lower part) runs on under the part standing on it.
static func _roof(b, ol: PackedVector2Array, p: Array, y: float, ledge: bool) -> void:
	var ux := float(p[0]) - (100.0 if ledge else 0.0)
	var lo := Vector2(ux, p[2])
	var hi := Vector2(p[1], p[3])
	if ol.size() == 4:
		b.quad(Vector3(p[0], y, p[3]), Vector3(p[1], y, p[3]), Vector3(p[1], y, p[2]), Vector3(p[0], y, p[2]), Vector3.UP, Color.WHITE, lo, hi)
		return
	var first: int = b.verts.size()
	for q in ol:
		b.vertex(Vector3(q.x, y, q.y), Vector3.UP, Color.WHITE, lo, hi)
	for k in range(1, ol.size() - 1):
		b.tri(first, first + k + 1, first + k) if _ccw_up(ol[0], ol[k], ol[k + 1]) else b.tri(first, first + k, first + k + 1)


## Godot fronts are clockwise seen from outside: for a face that looks up, is a-b-c counter-clockwise from above?
static func _ccw_up(a: Vector2, c: Vector2, e: Vector2) -> bool:
	var n := Vector3(c.x - a.x, 0, c.y - a.y).cross(Vector3(e.x - a.x, 0, e.y - a.y))
	return n.y > 0.0


## The outline of a part as the eight or more corners of its solid (world metres), for a convex collider.
static func hull(cls: StringName, pi: int, cx: float, cz: float, w: float, d: float, h: float) -> PackedVector3Array:
	var p: Array = CLASSES[cls][pi]
	var out := PackedVector3Array()
	for q in outline(cls, pi):
		out.append(Vector3(cx + q.x * w, float(p[4]) * h, cz + q.y * d))
		out.append(Vector3(cx + q.x * w, float(p[5]) * h, cz + q.y * d))
	return out


## Collision boxes (center, size) of a building of footprint (w, d) and height h centred at (cx, cz).
static func collision_boxes(cls: StringName, cx: float, cz: float, w: float, d: float, h: float) -> Array[Array]:
	var out: Array[Array] = []
	for pi in (CLASSES[cls] as Array).size():
		var p: Array = CLASSES[cls][pi]
		var size := Vector3((p[1] - p[0]) * w, (p[5] - p[4]) * h, (p[3] - p[2]) * d)
		var center := Vector3(cx + (p[0] + p[1]) * 0.5 * w, (p[4] + p[5]) * 0.5 * h, cz + (p[2] + p[3]) * 0.5 * d)
		out.append([center, size])
		if cut(cls, pi) != Vector2.ZERO:                 # w150: a third entry: the corners of the solid round its centre (a convex collider instead of the box)
			var pts := PackedVector3Array()
			for q in hull(cls, pi, cx, cz, w, d, h):
				pts.append(q - center)
			(out[out.size() - 1] as Array).append(pts)
	return out


## Is the world point inside any part of a building of this class? (p relative: dx, dy, dz from the footprint centre, y from the ground)
static func contains(cls: StringName, dx: float, y: float, dz: float, w: float, d: float, h: float) -> bool:
	for pi in (CLASSES[cls] as Array).size():
		var p: Array = CLASSES[cls][pi]
		if y >= p[4] * h and y < p[5] * h and dx > p[0] * w and dx < p[1] * w and dz > p[2] * d and dz < p[3] * d:
			return in_plan(cls, pi, dx / w, dz / d)
	return false


## Parts of a class as unit rows (for rooftop placement: the topmost part holds the roof clutter).
static func top_part(cls: StringName) -> Array:
	var parts: Array = CLASSES[cls]
	return parts[parts.size() - 1]
