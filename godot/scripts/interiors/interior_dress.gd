class_name InteriorDress
extends RefCounted
## w149-freedom (owner: "improve much better inner buildings"): a second layer over every interior, appended to the SAME merged meshes (no extra draw call, no collider):
##   ceiling   beams, a duct run with collars, lit panels
##   walls     pilasters, framed panels, sconces, windows with the city outside on free runs
##   floor     an inlaid border, a centre inlay or lane lines
##   surfaces  bottles, glasses, plates, mugs, papers on every table, counter and desk
##   signature one large piece that only this kind of room has (a back bar, a gun wall, a map screen, a chandelier, specimen tubes, ...)
## Everything on a wall stays within 0.14 m of it or above head height, so nothing is walked through. W149R_OLD=1: none of it.

const MB := preload("res://scripts/world/mesh_builder.gd")
const C_METAL := 3.0
const C_SOFT := 4.0
const C_SCREEN := 7.0
const C_STRIP := 8.0

static var off := OS.get_environment("W149R_OLD") == "1"

## The families of rooms: what their ceiling and walls are made of.
const HOME: Array[StringName] = [&"apartment", &"penthouse", &"cottage", &"farmhouse", &"suburb_home", &"fisher_home", &"cabin_home", &"villa", &"outpost_home"]
const INDUSTRIAL: Array[StringName] = [&"warehouse", &"cargo_bay", &"garage", &"workshop", &"barn", &"server_room", &"control_room", &"checkpoint", &"corridor_lab", &"teleporter_hall", &"tech", &"weapons"]
const POSH: Array[StringName] = [&"lobby", &"penthouse", &"bank", &"hotel_lobby", &"villa", &"club"]
const WOOD: Array[StringName] = [&"cottage", &"farmhouse", &"cabin_home", &"fisher_home", &"barn", &"tavern", &"lodge_hall", &"chapel", &"lighthouse", &"bar", &"cafe"]
## Rooms with windows to the city on their free walls.
const VIEW: Array[StringName] = [&"penthouse", &"office", &"lobby", &"apartment", &"hotel_lobby", &"villa", &"suburb_home", &"bar", &"cafe", &"clinic"]


## What the plain walls of a kind are made of (the surface shader's `finish`): before this every kind had the same dark concrete.
const FINISH := {
	&"bank": 1.0, &"lobby": 1.0, &"hotel_lobby": 1.0,
	&"office": 2.0, &"clinic": 2.0, &"med_bay": 2.0, &"corridor_lab": 2.0, &"control_room": 2.0, &"clinic_village": 2.0, &"server_room": 2.0,
	&"penthouse": 3.0, &"villa": 3.0,
	&"arcade": 4.0,
}


static func finish_of(type: StringName) -> float:
	return 0.0 if off else float(FINISH.get(type, 0.0))


static func build(sb: RefCounted, gb: RefCounted, wb: RefCounted, plan: InteriorPlan, quality: int) -> void:
	if off:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed_value * 6151 + String(plan.type).hash()
	# what a room is recognised by comes first; the rest fills what is left of the room's triangles (LIMIT: the biggest rooms stay under the 14 000 of the furniture budget)
	_signature(sb, gb, wb, plan, quality, rng)
	for i in plan.rooms.size():
		if _left(sb):
			_floor(sb, plan, i, quality)
		if _left(sb):
			_ceiling(sb, gb, plan, i, quality, rng)
	for i in plan.rooms.size():
		_walls(sb, gb, wb, plan, i, quality, rng)
	_clutter(sb, plan, quality, rng)


const LIMIT := 12600


static func _left(sb: RefCounted) -> bool:
	return sb.idx.size() / 3 < LIMIT


static func _bx(sb: RefCounted, c: Vector3, s: Vector3, col: Color, cls := C_SOFT, em := 0.0) -> void:
	sb.uv = Vector2(cls, 0.0)
	sb.box(c, s, Color(col.r, col.g, col.b, em), false)


static func _lit(sb: RefCounted, c: Vector3, s: Vector3, col: Color, em := 1.4) -> void:
	_bx(sb, c, s, col, C_STRIP, em)


static func _cyl(sb: RefCounted, base: Vector3, r: float, h: float, col: Color, cls := C_METAL, em := 0.0, segs := 6, top := -1.0) -> void:
	sb.uv = Vector2(cls, 0.0)
	sb.cylinder(base, r, h, segs, Color(col.r, col.g, col.b, em), top, true, false)


static func _glow(gb: RefCounted, c: Vector3, along: Vector3, up: Vector3, col: Color, inten: float) -> void:
	var a := along * 0.5
	var u := up * 0.5
	var n := a.cross(u).normalized()
	gb.quad(c - a - u, c + a - u, c + a + u, c - a + u, n, Color(col.r, col.g, col.b, inten), Vector2.ZERO, Vector2.ZERO, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


# --- wall frame helpers: `a` metres along the wall, `d` metres out of it into the room ------------------------------------

static func _w(g: Dictionary, a: float, y: float, d: float) -> Vector3:
	var inward: Vector2 = g["inward"]
	var face := float(g["face"])
	if int(g["axis"]) == 0:
		return Vector3(a, y, face + inward.y * d)
	return Vector3(face + inward.x * d, y, a)


static func _ws(g: Dictionary, along: float, h: float, thick: float) -> Vector3:
	return Vector3(along, h, thick) if int(g["axis"]) == 0 else Vector3(thick, h, along)


static func _wbox(sb: RefCounted, g: Dictionary, a: float, y: float, d: float, along: float, h: float, thick: float, col: Color, cls := C_SOFT, em := 0.0) -> void:
	_bx(sb, _w(g, a, y, d), _ws(g, along, h, thick), col, cls, em)


static func _inward(g: Dictionary) -> Vector3:
	var i: Vector2 = g["inward"]
	return Vector3(i.x, 0.0, i.y)


static func _alongv(g: Dictionary) -> Vector3:
	return Vector3.RIGHT if int(g["axis"]) == 0 else Vector3.BACK


## A window to the city at night on a wall: the street-view pane, a deep frame, a sill and two mullions.
static func _city_window(sb: RefCounted, wb: RefCounted, g: Dictionary, a: float, w: float, y0: float, y1: float, trim: Color) -> void:
	var p0 := _w(g, a - w * 0.5, y0, 0.03)
	var p1 := _w(g, a + w * 0.5, y0, 0.03)
	var p2 := _w(g, a + w * 0.5, y1, 0.03)
	var p3 := _w(g, a - w * 0.5, y1, 0.03)
	wb.uv = Vector2(y1 - y0, fposmod(a * 1.7 + float(g["face"]) * 0.9, 9.0))
	wb.quad(p0, p1, p2, p3, _inward(g), Color.WHITE)
	var fc := Color(trim.r * 0.55, trim.g * 0.55, trim.b * 0.55)
	_wbox(sb, g, a, y0 - 0.03, 0.08, w + 0.14, 0.07, 0.16, fc)
	_wbox(sb, g, a, y1 + 0.03, 0.05, w + 0.14, 0.07, 0.08, fc)
	for x: float in [-w * 0.5 - 0.04, 0.0, w * 0.5 + 0.04]:
		_wbox(sb, g, a + x, (y0 + y1) * 0.5, 0.05, 0.06, y1 - y0, 0.07, fc)


# --- ceiling -------------------------------------------------------------------------------------------------------------

static func _ceiling(sb: RefCounted, gb: RefCounted, plan: InteriorPlan, room: int, quality: int, rng: RandomNumberGenerator) -> void:
	var r: Rect2 = plan.rooms[room]["rect"]
	var h: float = plan.rooms[room]["h"]
	var type := plan.type
	var trim := InteriorArch.joinery(plan)
	var key: Color = plan.pal["key"]
	var neon: Array = plan.pal["neon"]
	var c := r.get_center()
	var beam_col := Color(0.2, 0.13, 0.08) if WOOD.has(type) else trim * (0.8 if InteriorArch.is_public(type) else 0.35)
	var step := 2.2 if quality > 0 else 2.8
	var n := int(r.size.y / step)
	for k in n:
		var z := r.position.y + (float(k) + 0.5) * r.size.y / float(n)
		_bx(sb, Vector3(c.x, h - 0.09, z), Vector3(r.size.x, 0.18, 0.16), beam_col, C_METAL if InteriorArch.is_public(type) else C_SOFT)
		if quality > 0 and INDUSTRIAL.has(type):
			for x in range(int(r.size.x / 1.6)):
				_bx(sb, Vector3(r.position.x + 0.8 + float(x) * 1.6, h - 0.21, z), Vector3(0.05, 0.08, 0.2), Color(0.3, 0.3, 0.32), C_METAL)
	# light panels between the beams
	var lights_x := maxi(1, int(r.size.x / 3.2))
	for k in n + 1:
		var z := r.position.y + float(k) * r.size.y / float(maxi(n, 1))
		z = clampf(z, r.position.y + 0.5, r.end.y - 0.5)
		if k % 2 == 1:
			continue
		for x in lights_x:
			var at := Vector3(r.position.x + (float(x) + 0.5) * r.size.x / float(lights_x), h - 0.03, z)
			if type == &"club":
				_lit(sb, at, Vector3(0.2, 0.05, 0.2), neon[(x + k) % neon.size()], 2.0)
			elif HOME.has(type) or WOOD.has(type):
				_cyl(sb, at - Vector3(0, 0.05, 0), 0.17, 0.05, key.lerp(Color(1.0, 0.85, 0.6), 0.5), C_STRIP, 1.2, 8)
			else:
				_bx(sb, at, Vector3(1.15, 0.05, 0.42), Color(0.12, 0.12, 0.13), C_METAL)
				_lit(sb, at - Vector3(0, 0.035, 0), Vector3(1.0, 0.03, 0.3), key.lerp(Color(0.85, 0.95, 1.0), 0.4), 1.1)
	# a duct along one side, with collars and hangers
	if INDUSTRIAL.has(type) or type in [&"bodega", &"club", &"arcade", &"general_store", &"petrol_shop"]:
		var x := r.position.x + 0.55 if rng.randf() < 0.5 else r.end.x - 0.55
		var y := h - 0.42
		_bx(sb, Vector3(x, y, c.y), Vector3(0.42, 0.34, r.size.y - 0.2), Color(0.28, 0.29, 0.31), C_METAL)
		var collars := int(r.size.y / 1.5)
		for k in collars:
			var z := r.position.y + 0.8 + float(k) * 1.5
			_bx(sb, Vector3(x, y, z), Vector3(0.47, 0.39, 0.07), Color(0.17, 0.17, 0.19), C_METAL)
			if k % 2 == 0:
				_bx(sb, Vector3(x, y + 0.3, z), Vector3(0.03, 0.26, 0.03), Color(0.14, 0.14, 0.15), C_METAL)
	# a soft ring of light round the room where walls meet the ceiling
	if POSH.has(type):
		var cove: Color = (neon[0] as Color).lerp(key, 0.5)
		_lit(sb, Vector3(c.x, h - 0.24, r.position.y + 0.07), Vector3(r.size.x - 0.2, 0.04, 0.04), cove, 1.5)
		_lit(sb, Vector3(r.position.x + 0.07, h - 0.24, c.y), Vector3(0.04, 0.04, r.size.y - 0.2), cove, 1.5)
		_lit(sb, Vector3(r.end.x - 0.07, h - 0.24, c.y), Vector3(0.04, 0.04, r.size.y - 0.2), cove, 1.5)


# --- walls ----------------------------------------------------------------------------------------------------------------

static func _walls(sb: RefCounted, gb: RefCounted, wb: RefCounted, plan: InteriorPlan, room: int, quality: int, rng: RandomNumberGenerator) -> void:
	var h: float = plan.rooms[room]["h"]
	var type := plan.type
	var trim := InteriorArch.joinery(plan)
	var key: Color = plan.pal["key"]
	var neon: Array = plan.pal["neon"]
	var wall: Color = plan.rooms[room]["wall"]
	var pil := trim * 0.9 if InteriorArch.is_public(type) else Color(wall.r * 0.55, wall.g * 0.55, wall.b * 0.55)
	var moulding := Color(trim.r * 0.75, trim.g * 0.75, trim.b * 0.75)
	var sconces := 0
	var windows := 0
	for side in 4:
		var g := plan._side_geom(room, side)
		for gp: Array in plan._wall_gaps(room, side):
			if not _left(sb):
				return
			var a0 := float(gp[0])
			var a1 := float(gp[1])
			var len := a1 - a0
			if len < 0.7:
				continue
			var bays := maxi(1, int(len / 2.4))
			var bw := len / float(bays)
			for k in bays + 1:                                             # pilasters between the bays
				var a := clampf(a0 + float(k) * bw, a0 + 0.1, a1 - 0.1)
				_wbox(sb, g, a, h * 0.5, 0.04, 0.16, h, 0.08, pil, C_METAL if InteriorArch.enabled else C_SOFT)
				_wbox(sb, g, a, h - 0.14, 0.05, 0.24, 0.1, 0.1, moulding, C_METAL if InteriorArch.enabled else C_SOFT)
				_wbox(sb, g, a, 0.12, 0.05, 0.24, 0.24, 0.1, moulding, C_METAL if InteriorArch.enabled else C_SOFT)
			for k in bays:
				var a := a0 + (float(k) + 0.5) * bw
				var w := bw - (0.24 if type == &"penthouse" else 0.5)
				if w < 0.6:
					continue
				if VIEW.has(type) and room == 0 and w >= 1.2 and side != InteriorPlan.SIDE_FRONT and windows < (5 if type == &"penthouse" else 2):
					windows += 1
					_city_window(sb, wb, g, a, minf(w, 2.3), 0.55 if type == &"penthouse" else 1.05, minf(h - 0.45, 2.75), trim)
					if HOME.has(type):                                    # curtains either side
						var cc: Color = (neon[1 % neon.size()] as Color) * 0.28
						for sx: float in [-1.0, 1.0]:
							_wbox(sb, g, a + sx * (minf(w, 2.3) * 0.5 + 0.05), 1.55, 0.09, 0.24, 2.3, 0.08, cc)
					continue
				# a framed panel: four mouldings
				var y0 := 1.28
				var y1 := minf(h - 0.45, 2.45)
				if y1 - y0 > 0.4:
					_wbox(sb, g, a, y0, 0.02, w, 0.035, 0.04, moulding)
					_wbox(sb, g, a, y1, 0.02, w, 0.035, 0.04, moulding)
					_wbox(sb, g, a - w * 0.5, (y0 + y1) * 0.5, 0.02, 0.035, y1 - y0, 0.04, moulding)
					_wbox(sb, g, a + w * 0.5, (y0 + y1) * 0.5, 0.02, 0.035, y1 - y0, 0.04, moulding)
				if sconces < (6 if quality > 0 else 3) and (k + side) % 2 == 0:
					sconces += 1
					var sc: Color = key.lerp(neon[sconces % neon.size()], 0.45)
					_wbox(sb, g, a, 2.0, 0.06, 0.12, 0.26, 0.1, Color(0.1, 0.1, 0.11), C_METAL)
					_wbox(sb, g, a, 2.0, 0.12, 0.08, 0.2, 0.05, sc, C_STRIP, 1.8)
					_glow(gb, _w(g, a, 2.05, 0.14), _alongv(g) * 0.9, Vector3(0, 1.2, 0), sc, 0.22)
		# a lit skirting line on one side wall of the night places
		if type in [&"club", &"arcade", &"teleporter_hall", &"server_room", &"corridor_lab"] and side >= 2:
			var len2 := float(g["hi"]) - float(g["lo"]) - 0.6
			_wbox(sb, g, (float(g["lo"]) + float(g["hi"])) * 0.5, 0.17, 0.1, len2, 0.03, 0.02, neon[side % neon.size()], C_STRIP, 1.6)


# --- floor -----------------------------------------------------------------------------------------------------------------

static func _flat(sb: RefCounted, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	sb.uv = Vector2(C_SOFT, 0.0)
	sb.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP, Color(col.r, col.g, col.b, 0.0))


static func _floor(sb: RefCounted, plan: InteriorPlan, room: int, quality: int) -> void:
	var r: Rect2 = plan.rooms[room]["rect"]
	var type := plan.type
	var trim: Color = plan.pal["trim"]
	var neon: Array = plan.pal["neon"]
	var fl: Color = plan.rooms[room]["floor"]
	var c := r.get_center()
	var inlay := Color(trim.r * 0.55, trim.g * 0.55, trim.b * 0.55)
	if type in [&"warehouse", &"cargo_bay", &"garage", &"workshop"]:
		var yellow := Color(0.55, 0.42, 0.04)
		for sx: float in [-1.3, 1.3]:
			_flat(sb, c.x + sx - 0.05, r.position.y + 0.3, c.x + sx + 0.05, r.end.y - 0.3, 0.012, yellow)
		if quality > 0:
			for k in int(r.size.y / 0.9):
				var z := r.position.y + 0.4 + float(k) * 0.9
				_flat(sb, c.x - 0.06, z, c.x + 0.06, z + 0.4, 0.012, yellow)
		return
	var m := 0.3
	for b: Array in [[r.position.x + m, r.position.y + m, r.end.x - m, r.position.y + m + 0.09], [r.position.x + m, r.end.y - m - 0.09, r.end.x - m, r.end.y - m],
			[r.position.x + m, r.position.y + m, r.position.x + m + 0.09, r.end.y - m], [r.end.x - m - 0.09, r.position.y + m, r.end.x - m, r.end.y - m]]:
		_flat(sb, b[0], b[1], b[2], b[3], 0.011, inlay)
	if room != 0 or (plan.rooms[room]["dance"] as Rect2).size != Vector2.ZERO:
		return
	if type in [&"lobby", &"bank", &"hotel_lobby", &"penthouse", &"office", &"police"]:
		# a centre medallion: two squares turned against each other
		var s := minf(r.size.x, r.size.y) * 0.22
		for k in 2:
			var col := inlay if k == 0 else Color(fl.r * 1.7, fl.g * 1.7, fl.b * 1.7)
			var rad := s * (1.0 if k == 0 else 0.72)
			var rot := 0.0 if k == 0 else PI * 0.25
			var pts: Array = []
			for i in 4:
				var an := rot + PI * 0.25 + float(i) * PI * 0.5
				pts.append(Vector3(c.x + cos(an) * rad * 1.4, 0.013 + 0.002 * float(k), c.y + sin(an) * rad * 1.4))
			sb.uv = Vector2(C_SOFT, 0.0)
			sb.quad(pts[0], pts[1], pts[2], pts[3], Vector3.UP, Color(col.r, col.g, col.b, 0.0))
	elif type in [&"bar", &"cafe", &"tavern", &"clinic", &"arcade", &"weapons", &"tech"]:
		# a runner from the door to the counter
		var run: Color = (neon[0] as Color) * 0.2
		_flat(sb, c.x - 0.7, r.position.y + 1.3, c.x + 0.7, r.end.y - 0.3, 0.012, run)
		for sx: float in [-0.7, 0.66]:
			_flat(sb, c.x + sx, r.position.y + 1.3, c.x + sx + 0.04, r.end.y - 0.3, 0.014, inlay)


# --- things on things ---------------------------------------------------------------------------------------------------------

const TOPS := {"table": 0.78, "table_round": 0.78, "counter": 1.0, "bar": 1.1, "desk": 0.8, "coffee_table": 0.46, "side_table": 0.78, "reception": 1.1, "workbench": 1.0, "bar_cart": 0.9, "meeting_table": 0.78}


static func _clutter(sb: RefCounted, plan: InteriorPlan, quality: int, rng: RandomNumberGenerator) -> void:
	var type := plan.type
	var drink := type in [&"bar", &"club", &"tavern", &"cafe", &"penthouse", &"lodge_hall"]
	var paper := type in [&"office", &"police", &"bank", &"lobby", &"checkpoint", &"control_room", &"corridor_lab"]
	var tool := type in [&"garage", &"workshop", &"tech", &"weapons", &"warehouse"]
	var idx := 0
	for p: Dictionary in plan.props:
		var k: String = p["kind"]
		if not TOPS.has(k):
			continue
		var size: Vector3 = p["size"]
		var b := Basis(Vector3.UP, float(p["yaw"]))
		var top := float(TOPS[k])
		var n := clampi(int(size.x * (2.6 if quality > 0 else 1.4)), 1, 12)
		for j in n:
			if not _left(sb):
				return
			idx += 1
			var lx := (float(j) + 0.5) / float(n) * size.x * 0.82 - size.x * 0.41
			var at: Vector3 = p["pos"] + b * Vector3(lx + rng.randf_range(-0.05, 0.05), top, rng.randf_range(-size.z * 0.25, size.z * 0.25))
			var pick := rng.randi() % 4
			var bright := Color.from_hsv(rng.randf(), 0.65, 0.55)
			if drink and pick < 2:
				_cyl(sb, at, 0.045, 0.24, bright, C_METAL, 0.25)
				_cyl(sb, at + Vector3(0, 0.24, 0), 0.018, 0.08, bright, C_METAL, 0.25, 5)
			elif paper and pick < 2:
				_bx(sb, at + Vector3(0, 0.008, 0), Vector3(0.21, 0.012, 0.28), Color(0.55, 0.55, 0.52))
				_bx(sb, at + Vector3(0.02, 0.02, 0.01), Vector3(0.19, 0.01, 0.26), Color(0.45, 0.47, 0.5))
			elif tool and pick < 2:
				_bx(sb, at + Vector3(0, 0.02, 0), Vector3(0.28, 0.035, 0.05), Color(0.35, 0.36, 0.38), C_METAL)
				_bx(sb, at + Vector3(0.1, 0.03, 0.06), Vector3(0.08, 0.05, 0.1), bright, C_METAL)
			elif pick == 2:
				_cyl(sb, at, 0.13, 0.016, Color(0.6, 0.6, 0.57), C_SOFT, 0.0, 8)        # a plate with something on it
				_bx(sb, at + Vector3(0, 0.04, 0), Vector3(0.1, 0.045, 0.09), bright.darkened(0.25))
			else:
				_cyl(sb, at, 0.038, 0.1, bright.lerp(Color.WHITE, 0.3), C_SOFT)          # a mug
				_bx(sb, at + Vector3(0.05, 0.05, 0), Vector3(0.025, 0.05, 0.012), bright)


# --- the signature of each kind --------------------------------------------------------------------------------------------------

## The widest free run of the room's walls, the back wall first: {g, a0, a1} or {}.
static func widest(plan: InteriorPlan, room: int, sides: Array = [1, 2, 3], min_w := 1.6) -> Dictionary:
	for side: int in sides:
		var best := {}
		var bw := min_w
		for gp: Array in plan._wall_gaps(room, side):
			var w := float(gp[1]) - float(gp[0])
			if w >= bw:
				bw = w
				best = {"g": plan._side_geom(room, side), "a0": float(gp[0]), "a1": float(gp[1]), "side": side}
		if not best.is_empty():
			return best
	return {}


## A band above head height on a wall: {g, a, w, y0, y1}; used when no free run is wide enough (nothing below is covered).
static func header(plan: InteriorPlan, room: int, side: int) -> Dictionary:
	var g := plan._side_geom(room, side)
	var h: float = plan.rooms[room]["h"]
	var w := minf(float(g["hi"]) - float(g["lo"]) - 1.2, 5.0)
	return {"g": g, "a": (float(g["lo"]) + float(g["hi"])) * 0.5, "w": w, "y0": 2.35, "y1": h - 0.3}


static func _board(sb: RefCounted, g: Dictionary, a: float, y: float, w: float, h: float, back: Color) -> void:
	_wbox(sb, g, a, y, 0.05, w + 0.1, h + 0.1, 0.05, Color(0.09, 0.09, 0.1), C_METAL)
	_wbox(sb, g, a, y, 0.085, w, h, 0.02, back)


static func _signature(sb: RefCounted, gb: RefCounted, wb: RefCounted, plan: InteriorPlan, quality: int, rng: RandomNumberGenerator) -> void:
	var type := plan.type
	var r: Rect2 = plan.rooms[0]["rect"]
	var h: float = plan.rooms[0]["h"]
	var c := r.get_center()
	var neon: Array = plan.pal["neon"]
	var trim: Color = plan.pal["trim"]
	var key: Color = plan.pal["key"]
	var free := widest(plan, 0)
	var head := header(plan, 0, InteriorPlan.SIDE_LEFT if rng.randf() < 0.5 else InteriorPlan.SIDE_RIGHT)
	var g: Dictionary = free.get("g", head["g"])
	var a: float = (float(free["a0"]) + float(free["a1"])) * 0.5 if not free.is_empty() else float(head["a"])
	var w: float = minf(float(free["a1"]) - float(free["a0"]) - 0.3, 4.2) if not free.is_empty() else float(head["w"])
	var yb: float = 1.15 if not free.is_empty() else float(head["y0"])
	var yt: float = minf(h - 0.35, 2.75) if not free.is_empty() else float(head["y1"])
	var yc := (yb + yt) * 0.5
	var ht := maxf(yt - yb, 0.45)
	match type:
		&"bar", &"tavern", &"cafe", &"lodge_hall", &"penthouse":
			# a back bar: lit shelves of bottles
			_board(sb, g, a, yc, w, ht, Color(0.05, 0.03, 0.04))
			for s in 3:
				var y := yb + 0.08 + float(s) * ht / 3.0
				_wbox(sb, g, a, y, 0.16, w - 0.1, 0.03, 0.16, trim * 0.6)
				_wbox(sb, g, a, y + 0.03, 0.1, w - 0.1, 0.012, 0.015, neon[s % neon.size()], C_STRIP, 1.8)
				for b in int((w - 0.3) / (0.14 if quality > 0 else 0.24)):
					var x := a - w * 0.5 + 0.2 + float(b) * (0.14 if quality > 0 else 0.24)
					var bh := 0.17 + 0.1 * fposmod(float(b * 7 + s * 3) * 0.37, 1.0)
					var col := Color.from_hsv(fposmod(float(b) * 0.21 + float(s) * 0.4, 1.0), 0.75, 0.7)
					_cyl(sb, _w(g, x, y + 0.015, 0.17), 0.04, bh, col, C_METAL, 0.55, 5)
			_glow(gb, _w(g, a, yc, 0.25), _alongv(g) * w, Vector3(0, ht, 0), neon[0], 0.12)
		&"club":
			# equaliser wall and a mirror ball
			var bars := int(w / 0.22)
			for b in bars:
				var bh := 0.15 + ht * fposmod(sin(float(b) * 2.3) * 13.7, 1.0)
				_wbox(sb, g, a - w * 0.5 + 0.11 + float(b) * 0.22, yb + bh * 0.5, 0.08, 0.15, bh, 0.04, neon[b % neon.size()], C_STRIP, 1.6)
			var ball := Vector3(c.x, h - 0.55, c.y)
			_bx(sb, ball + Vector3(0, 0.34, 0), Vector3(0.03, 0.42, 0.03), Color(0.2, 0.2, 0.22), C_METAL)
			sb.uv = Vector2(C_SCREEN, 0.0)
			sb.sphere(ball, Vector3.ONE * 0.28, 10, 7, Color(0.75, 0.8, 0.9, 0.8))
			for k in 8:
				var an := float(k) * TAU / 8.0
				gb.funnel(ball, 0.05, 0.45, 6, 0.04, Color((neon[k % neon.size()] as Color).r, (neon[k % neon.size()] as Color).g, (neon[k % neon.size()] as Color).b, 0.07))
				_lit(sb, ball + Vector3(cos(an) * 0.3, -0.05, sin(an) * 0.3), Vector3(0.05, 0.05, 0.05), neon[k % neon.size()], 2.5)
		&"clinic", &"med_bay", &"clinic_village":
			_board(sb, g, a, yc, minf(w, 1.8), ht, Color(0.5, 0.55, 0.55))
			_wbox(sb, g, a, yc, 0.11, 0.22, ht * 0.75, 0.02, Color(0.2, 1.0, 0.6), C_STRIP, 2.0)
			_wbox(sb, g, a, yc, 0.11, ht * 0.75, 0.22, 0.02, Color(0.2, 1.0, 0.6), C_STRIP, 2.0)
			_glow(gb, _w(g, a, yc, 0.2), _alongv(g) * 1.6, Vector3(0, ht * 1.3, 0), Color(0.2, 1.0, 0.6), 0.2)
			# curtain rails from the ceiling with half-drawn curtains
			for s in 2:
				var x := c.x + (-1.0 if s == 0 else 1.0) * r.size.x * 0.22
				_bx(sb, Vector3(x, 2.35, r.position.y + 1.6), Vector3(0.04, 0.04, 2.2), Color(0.5, 0.52, 0.55), C_METAL)
				for k in 4:
					_bx(sb, Vector3(x + (0.04 if k % 2 == 0 else -0.04), 1.45, r.position.y + 0.7 + float(k) * 0.16), Vector3(0.05, 1.75, 0.17), Color(0.16, 0.42, 0.42))
				_bx(sb, Vector3(x, h - (h - 2.35) * 0.5, r.position.y + 1.6), Vector3(0.03, h - 2.35, 0.03), Color(0.3, 0.3, 0.32), C_METAL)
		&"lobby", &"hotel_lobby", &"bank", &"villa":
			# a chandelier over the hall
			var at := Vector3(c.x, h - 0.75, c.y)
			_bx(sb, at + Vector3(0, 0.42, 0), Vector3(0.04, 0.65, 0.04), trim, C_METAL)
			for ring in 2:
				var rad := 0.75 - 0.33 * float(ring)
				var y := at.y - 0.02 + 0.22 * float(ring)
				for k in 12:
					var an := float(k) * TAU / 12.0
					var p := Vector3(at.x + cos(an) * rad, y, at.z + sin(an) * rad)
					var q := Vector3(at.x + cos(an + TAU / 12.0) * rad, y, at.z + sin(an + TAU / 12.0) * rad)
					sb.uv = Vector2(C_METAL, 0.0)
					sb.strut(p, q, 0.035, Color(0.65, 0.5, 0.2, 0.0))
					_lit(sb, p - Vector3(0, 0.1, 0), Vector3(0.05, 0.14, 0.05), Color(1.0, 0.85, 0.55), 2.0)
			_glow(gb, at, Vector3(2.0, 0, 0), Vector3(0, 0.9, 0), Color(1.0, 0.8, 0.5), 0.22)
			if type == &"bank":
				_clock_row(sb, g, a, yt - 0.28, w)
			else:
				_art(sb, g, a, yc, w, ht, neon, rng)
		&"apartment", &"cottage", &"farmhouse", &"suburb_home", &"fisher_home", &"cabin_home", &"outpost_home":
			# a gallery of framed pictures
			_art(sb, g, a, yc, minf(w, 3.0), ht, neon, rng)
		&"checkpoint", &"control_room":
			# a wall of monitors and a map
			_board(sb, g, a, yc, w, ht, Color(0.02, 0.05, 0.07))
			var nx := maxi(2, int(w / 0.75))
			for x in nx:
				for y in 2:
					var px := a - w * 0.5 + (float(x) + 0.5) * w / float(nx)
					var py := yb + (float(y) + 0.5) * ht / 2.0
					_wbox(sb, g, px, py, 0.11, w / float(nx) - 0.08, ht / 2.0 - 0.08, 0.02, (neon[(x + y) % neon.size()] as Color) * 0.35, C_SCREEN, 1.0)
					for d in 3:
						_wbox(sb, g, px - 0.18 + 0.18 * float(d), py - 0.05 + 0.12 * fposmod(float(x + d * 3) * 0.37, 1.0), 0.125, 0.05, 0.05, 0.01, neon[d % neon.size()], C_STRIP, 2.0)
			if type == &"checkpoint":
				for k in int(r.size.x / 0.5):
					_bx(sb, Vector3(r.position.x + 0.3 + float(k) * 0.5, 0.013, c.y + 0.6), Vector3(0.25, 0.006, 0.3), Color(0.6, 0.45, 0.02) if k % 2 == 0 else Color(0.04, 0.04, 0.04))
		&"weapons", &"police":
			# a gun rack wall behind a grille
			_board(sb, g, a, yc, w, ht, Color(0.1, 0.07, 0.05) if type == &"weapons" else Color(0.06, 0.08, 0.12))
			var rows := maxi(2, int(ht / 0.4))
			for row in rows:
				for k in maxi(1, int(w / 1.05)):
					var px := a - w * 0.5 + 0.55 + float(k) * 1.05
					var py := yb + 0.2 + float(row) * (ht - 0.3) / float(maxi(rows - 1, 1))
					_wbox(sb, g, px, py, 0.13, 0.62, 0.09, 0.05, Color(0.16, 0.17, 0.2), C_METAL)
					_wbox(sb, g, px + 0.4, py + 0.015, 0.13, 0.22, 0.035, 0.035, Color(0.3, 0.31, 0.34), C_METAL)
					_wbox(sb, g, px - 0.14, py - 0.11, 0.13, 0.09, 0.16, 0.05, Color(0.22, 0.14, 0.08))
					_wbox(sb, g, px + 0.08, py - 0.09, 0.13, 0.07, 0.11, 0.045, Color(0.1, 0.1, 0.12), C_METAL)
					_wbox(sb, g, px, py + 0.06, 0.16, 0.14, 0.02, 0.01, neon[(row + k) % neon.size()], C_STRIP, 1.6)
			for k in int(w / 0.28):
				_wbox(sb, g, a - w * 0.5 + 0.14 + float(k) * 0.28, yc, 0.21, 0.018, ht, 0.018, Color(0.35, 0.36, 0.4), C_METAL)
			if type == &"police":
				_wbox(sb, g, a, yt + 0.12, 0.1, minf(w, 1.6), 0.2, 0.03, Color(0.15, 0.4, 1.0), C_STRIP, 2.0)
				_glow(gb, _w(g, a, yt + 0.1, 0.2), _alongv(g) * 2.2, Vector3(0, 0.8, 0), Color(0.2, 0.45, 1.0), 0.25)
		&"tech", &"workshop", &"garage":
			# a pegboard of tools and parts
			_board(sb, g, a, yc, w, ht, Color(0.2, 0.15, 0.08))
			for k in int(w * (9.0 if quality > 0 else 5.0)):
				var px := a + rng.randf_range(-w * 0.45, w * 0.45)
				var py := yc + rng.randf_range(-ht * 0.4, ht * 0.4)
				var col := Color.from_hsv(rng.randf(), 0.5, 0.45)
				match rng.randi() % 3:
					0: _wbox(sb, g, px, py, 0.12, 0.05, 0.3, 0.03, Color(0.4, 0.42, 0.45), C_METAL)
					1: _wbox(sb, g, px, py, 0.12, 0.2, 0.12, 0.05, col, C_METAL)
					_:
						sb.uv = Vector2(C_METAL, 0.0)
						sb.sphere(_w(g, px, py, 0.13), Vector3(0.09, 0.09, 0.04), 7, 4, Color(col.r, col.g, col.b, 0.0))
			if type == &"garage":
				for s in 2:                                                  # stacks of tyres in the back corners
					var tx := r.position.x + 0.55 if s == 0 else r.end.x - 0.55
					for k in 4:
						_cyl(sb, Vector3(tx, 0.02 + float(k) * 0.24, r.position.y + 0.55), 0.38, 0.21, Color(0.03, 0.03, 0.035), C_SOFT, 0.0, 10)
						_cyl(sb, Vector3(tx, 0.04 + float(k) * 0.24, r.position.y + 0.55), 0.17, 0.2, Color(0.3, 0.3, 0.33), C_METAL, 0.0, 8)
		&"bodega", &"general_store", &"petrol_shop", &"fish_market", &"arcade":
			# a lit fascia of signs over the shelves
			var n := maxi(2, int(w / 1.0))
			for k in n:
				var px := a - w * 0.5 + (float(k) + 0.5) * w / float(n)
				_board(sb, g, px, yt - 0.18, w / float(n) - 0.14, 0.34, (neon[k % neon.size()] as Color) * 0.25)
				for d in 4:
					_wbox(sb, g, px - 0.24 + 0.16 * float(d), yt - 0.18 + (0.04 if d % 2 == 0 else -0.04), 0.11, 0.09, 0.14, 0.01, neon[k % neon.size()], C_STRIP, 2.0)
				_glow(gb, _w(g, px, yt - 0.18, 0.2), _alongv(g) * (w / float(n)), Vector3(0, 0.6, 0), neon[k % neon.size()], 0.14)
		&"warehouse", &"cargo_bay", &"barn":
			# a gantry crane with its hook over the floor
			var y := h - 0.55
			for sx: float in [r.position.x + 0.25, r.end.x - 0.25]:
				_bx(sb, Vector3(sx, y + 0.1, c.y), Vector3(0.18, 0.16, r.size.y - 0.2), Color(0.5, 0.36, 0.03), C_METAL)
			_bx(sb, Vector3(c.x, y, c.y - 0.6), Vector3(r.size.x - 0.4, 0.22, 0.3), Color(0.6, 0.44, 0.03), C_METAL)
			_bx(sb, Vector3(c.x + 0.8, y - 0.35, c.y - 0.6), Vector3(0.035, 0.6, 0.035), Color(0.1, 0.1, 0.1), C_METAL)
			_bx(sb, Vector3(c.x + 0.8, y - 0.72, c.y - 0.6), Vector3(0.34, 0.16, 0.24), Color(0.55, 0.12, 0.08), C_METAL)
		&"corridor_lab", &"server_room", &"teleporter_hall":
			if type == &"server_room":
				_board(sb, g, a, yc, w, ht, Color(0.02, 0.03, 0.035))
				for k in int(w * (22.0 if quality > 0 else 10.0)):
					var col: Color = neon[rng.randi() % neon.size()]
					_wbox(sb, g, a + rng.randf_range(-w * 0.47, w * 0.47), yb + 0.06 + 0.1 * float(rng.randi() % maxi(int(ht / 0.1) - 1, 1)), 0.11, 0.06, 0.025, 0.008, col, C_STRIP, 2.2)
			elif type == &"corridor_lab":
				var n := maxi(1, int(w / 0.8))
				for k in n:                                                   # specimen tubes, lit from below
					var px := a - w * 0.5 + (float(k) + 0.5) * w / float(n)
					var col: Color = neon[k % neon.size()]
					_cyl(sb, _w(g, px, yb - 0.1, 0.22), 0.17, 0.1, Color(0.3, 0.32, 0.35))
					_cyl(sb, _w(g, px, yb, 0.22), 0.14, ht - 0.1, col * 0.45, C_SCREEN, 0.9, 8)
					_cyl(sb, _w(g, px, yt - 0.1, 0.22), 0.17, 0.1, Color(0.3, 0.32, 0.35))
					sb.uv = Vector2(C_SOFT, 0.0)
					sb.sphere(_w(g, px, yc + 0.12 * sin(float(k) * 2.0), 0.36), Vector3(0.05, 0.11, 0.05), 6, 4, Color(col.r, col.g, col.b, 1.4))
					_glow(gb, _w(g, px, yc, 0.4), _alongv(g) * 0.55, Vector3(0, ht, 0), col, 0.2)
			else:
				for ring in 2:                                                # rings of light on the floor and overhead
					var y := 0.02 if ring == 0 else h - 0.4
					var rad := minf(r.size.x, r.size.y) * 0.24
					for k in 24:
						var an := float(k) * TAU / 24.0
						var p := Vector3(c.x + cos(an) * rad, y, c.y + sin(an) * rad)
						var q := Vector3(c.x + cos(an + TAU / 24.0) * rad, y, c.y + sin(an + TAU / 24.0) * rad)
						sb.uv = Vector2(C_STRIP, 0.0)
						var col: Color = neon[1 % neon.size()]
						sb.strut(p, q, 0.035, Color(col.r, col.g, col.b, 1.8))
		&"chapel", &"lighthouse":
			for k in 3:
				var col := Color.from_hsv(0.08 + 0.3 * float(k), 0.8, 0.8)
				_wbox(sb, g, a - 0.8 + 0.8 * float(k), yc, 0.08, 0.45, ht, 0.03, col, C_SCREEN, 1.2)
				_glow(gb, _w(g, a - 0.8 + 0.8 * float(k), yc, 0.2), _alongv(g) * 0.8, Vector3(0, ht * 1.2, 0), col, 0.18)


static func _art(sb: RefCounted, g: Dictionary, a: float, yc: float, w: float, ht: float, neon: Array, rng: RandomNumberGenerator) -> void:
	var n := maxi(2, int(w / 0.75))
	for k in n:
		var px := a - w * 0.5 + (float(k) + 0.5) * w / float(n)
		var fw := rng.randf_range(0.34, 0.6)
		var fh := minf(ht * rng.randf_range(0.55, 0.95), 0.9)
		var y := yc + (0.12 if k % 2 == 0 else -0.1)
		_wbox(sb, g, px, y, 0.045, fw + 0.07, fh + 0.07, 0.035, Color(0.35, 0.27, 0.12), C_METAL)
		var sky := Color.from_hsv(rng.randf(), 0.5, 0.45)
		_wbox(sb, g, px, y, 0.07, fw, fh, 0.01, sky)
		_wbox(sb, g, px, y - fh * 0.22, 0.078, fw, fh * 0.45, 0.008, sky.darkened(0.55))
		_wbox(sb, g, px + fw * 0.18, y + fh * 0.18, 0.08, fw * 0.2, fw * 0.2, 0.006, neon[k % neon.size()], C_STRIP, 1.2)


## The four clocks of a bank's wall.
static func _clock_row(sb: RefCounted, g: Dictionary, a: float, y: float, w: float) -> void:
	var n := clampi(int(w / 0.7), 2, 4)
	for k in n:
		var px := a - w * 0.5 + (float(k) + 0.5) * w / float(n)
		sb.uv = Vector2(C_METAL, 0.0)
		sb.sphere(_w(g, px, y, 0.06), Vector3(0.27, 0.27, 0.04) if int(g["axis"]) == 0 else Vector3(0.04, 0.27, 0.27), 10, 6, Color(0.08, 0.06, 0.03, 0.0))
		sb.uv = Vector2(C_STRIP, 0.0)
		sb.sphere(_w(g, px, y, 0.08), Vector3(0.22, 0.22, 0.04) if int(g["axis"]) == 0 else Vector3(0.04, 0.22, 0.22), 10, 6, Color(0.8, 0.82, 0.8, 0.9))
		_wbox(sb, g, px, y + 0.06, 0.13, 0.025, 0.14, 0.01, Color(0.03, 0.03, 0.03))
		_wbox(sb, g, px + 0.045, y, 0.13, 0.1, 0.025, 0.01, Color(0.03, 0.03, 0.03))
