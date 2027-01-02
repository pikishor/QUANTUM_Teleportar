class_name TowerRooms
extends RefCounted
## w150-rooms, checker pass (owner: "going in a building I still see just a box"). The first pass gave a walk-in tower textures, but its floors stayed ONE open hall with a few
## pieces of furniture in it. This lays the plan out: a stair hall, corridors, rooms on both sides of them, each room with its own use, wallpaper, floor and furniture, and on the
## street floor a raised lounge, a desk with a wall behind it and rooms behind that wall. What is where follows the lot, so two buildings of one kind differ.
## Everything is a box of TowerFloors' list ([u0, v0, y0, u1, v1, y1, solid, colour, glow, tag, piece, face]); TowerDress draws it. `seats` are the places people use:
## [u, v, height, face (u, v), mode of InteriorPeople].
##
## Lanes kept clear on every floor: the stair hall (v up to HALL_V over the whole width), the middle lane at the street door's u on the street floor, the line from the street
## door to the stairs, the middle of every doorway through the room.

const HALL_V := 5.5
const TOP := 2.2                     ## door height over the floor (TowerFloors.DOOR_H - 0.6)
const OAK := Color(0.3, 0.19, 0.1)
const WALNUT := Color(0.13, 0.075, 0.045)
const WHITE := Color(0.66, 0.65, 0.61)
const BLACK := Color(0.03, 0.032, 0.036)
const STEEL := Color(0.24, 0.26, 0.28)

## per kind: papers [upper wall, lower wall] of the rooms, fabrics, the corridor's runner
const PAPERS := {
	&"hotel": [[Color(0.16, 0.05, 0.07), Color(0.1, 0.06, 0.04)], [Color(0.05, 0.13, 0.15), Color(0.5, 0.46, 0.38)], [Color(0.36, 0.28, 0.16), Color(0.1, 0.06, 0.04)], [Color(0.07, 0.07, 0.16), Color(0.42, 0.4, 0.36)]],
	&"office": [[Color(0.5, 0.52, 0.53), Color(0.2, 0.23, 0.26)], [Color(0.08, 0.2, 0.26), Color(0.4, 0.42, 0.43)], [Color(0.5, 0.46, 0.38), Color(0.14, 0.15, 0.16)], [Color(0.13, 0.22, 0.14), Color(0.45, 0.45, 0.42)]],
	&"flat": [[Color(0.44, 0.38, 0.26), Color(0.58, 0.56, 0.5)], [Color(0.12, 0.24, 0.2), Color(0.55, 0.53, 0.48)], [Color(0.42, 0.19, 0.13), Color(0.55, 0.5, 0.44)], [Color(0.16, 0.24, 0.36), Color(0.56, 0.55, 0.52)], [Color(0.48, 0.34, 0.1), Color(0.5, 0.48, 0.44)]],
}
const FABRICS: Array[Color] = [Color(0.1, 0.2, 0.3), Color(0.3, 0.08, 0.07), Color(0.1, 0.22, 0.16), Color(0.36, 0.3, 0.2), Color(0.34, 0.2, 0.06), Color(0.16, 0.12, 0.24)]
const RUNNERS: Array[Color] = [Color(0.22, 0.05, 0.05), Color(0.06, 0.12, 0.2), Color(0.1, 0.16, 0.1), Color(0.24, 0.17, 0.07)]

var out: Array
var seats: Array = []
var y := 0.0
var cy := 0.0
var rng := RandomNumberGenerator.new()
var _u := 0.0          ## the wall a zone stands against
var _s := 1.0          ## +1: the room lies toward +u of it
var _f := Color()      ## fabric of the room


# --- building blocks -----------------------------------------------------------------------------------------------------

func _box(u0: float, v0: float, h0: float, u1: float, v1: float, h1: float, solid: bool, col: Color, tag: StringName, glow := false) -> void:
	TowerFloors._bx(out, u0, v0, y + h0, u1, v1, y + h1, solid, col, tag, glow)


## Zone box: x is the distance from the zone's wall.
func _z(x0: float, v0: float, h0: float, x1: float, v1: float, h1: float, solid: bool, col: Color, tag: StringName, glow := false) -> void:
	_box(_u + _s * x0, v0, h0, _u + _s * x1, v1, h1, solid, col, tag, glow)


## Zone furniture model, its front toward `face` (x, v).
func _p(piece: String, tag: StringName, x0: float, v0: float, x1: float, v1: float, h: float, face: Vector2, solid := true, col := Color(0.3, 0.25, 0.2), h0 := 0.0) -> void:
	_z(x0, v0, h0, x1, v1, h0 + h, solid, col, tag)
	out[out.size() - 1].append_array([piece, Vector2(face.x * _s, face.y)])


func _seat(x: float, v: float, face: Vector2, mode: StringName, h := 0.0) -> void:
	seats.append([_u + _s * x, v, h, Vector2(face.x * _s, face.y), mode])


func _chair(x: float, v: float, face: Vector2, mode := &"", col := Color(0.2, 0.22, 0.26)) -> void:
	_p("chair_cushion", &"chair", x - 0.25, v - 0.25, x + 0.25, v + 0.25, 0.92, face, true, col)
	if mode != &"":
		_seat(x, v, face, mode)


func _monitor(x0: float, x1: float, v: float, h: float, face_v: bool) -> void:
	if face_v:
		_z(x0, v - 0.025, h, x1, v + 0.025, h + 0.4, false, [TowerFloors.SCREEN, Color(0.5, 1.0, 0.7), Color(1.0, 0.75, 0.4)][rng.randi() % 3], &"screen", true)
	else:
		_z(x0, v - 0.32, h, x0 + 0.05, v + 0.32, h + 0.4, false, TowerFloors.SCREEN, &"screen", true)


func _lamp(x: float, v: float) -> void:
	_z(x - 0.14, v - 0.14, 0.0, x + 0.14, v + 0.14, 1.65, true, Color(1.0, 0.8, 0.48), &"lamp")


func _rug(x0: float, v0: float, x1: float, v1: float, col: Color) -> void:
	_z(x0, v0, 0.004, x1, v1, 0.02, false, col * 0.55, &"rug")
	_z(x0 + 0.14, v0 + 0.14, 0.02, x1 - 0.14, v1 - 0.14, 0.026, false, col, &"rug")
	_z(x0 + 0.3, v0 + 0.3, 0.026, x1 - 0.3, v1 - 0.3, 0.03, false, col.lerp(Color(0.5, 0.44, 0.3), 0.45), &"rug")


## A picture on the zone's wall.
func _art(v0: float, v1: float, h0: float, h1: float) -> void:
	var c: Color = [Color(0.5, 0.12, 0.08), Color(0.06, 0.2, 0.36), Color(0.5, 0.32, 0.06), Color(0.08, 0.26, 0.14)][rng.randi() % 4]
	_z(0.01, v0, h0, 0.05, v1, h1, false, c, &"art")


func _bookcase(v0: float, v1: float) -> void:
	_p("bookcase_wide", &"shelf", 0.02, v0, 0.42, v1, 1.95, Vector2(1, 0), true, OAK)


# --- zones: a piece of a room against its side wall, v0..v1 deep (2.2 m or more), up to w wide ---------------------------------

func _zone(what: StringName, u: float, s: float, w: float, v0: float, v1: float) -> void:
	_u = u
	_s = s
	var vc := (v0 + v1) * 0.5
	match what:
		&"sofa":
			_rug(0.75, vc - 1.15, minf(2.9, w), vc + 1.15, _f.lerp(Color(0.3, 0.2, 0.12), 0.35))
			_p("sofa", &"sofa", 0.08, vc - 1.05, 0.98, vc + 1.05, 0.85, Vector2(1, 0), true, _f)
			_seat(0.5, vc - 0.45, Vector2(1, 0), &"watch")
			_p("table_coffee", &"table", 1.35, vc - 0.6, 1.95, vc + 0.6, 0.42, Vector2(1, 0), true, WALNUT)
			if w > 2.9:
				_p("armchair", &"armchair", 2.15, vc + 0.3, 2.95, vc + 1.1, 0.88, Vector2(-1, -0.2), true, _f.lerp(OAK, 0.5))
			_lamp(0.35, v1 - 0.2)
			_art(vc - 0.7, vc + 0.7, 1.25, 2.15)
		&"media":
			_p("tv_cabinet", &"tv", 0.05, vc - 0.95, 0.5, vc + 0.95, 0.5, Vector2(1, 0), true, WALNUT)
			_z(0.12, vc - 0.75, 0.56, 0.17, vc + 0.75, 1.42, false, TowerFloors.SCREEN * 0.75, &"tv", true)
			_p("speaker", &"speaker", 0.08, v0 + 0.02, 0.42, v0 + 0.36, 1.0, Vector2(1, 0), true, BLACK)
			_plant(0.4, v1 - 0.35)
			_p("armchair", &"armchair", 2.0, vc - 0.42, 2.8, vc + 0.42, 0.88, Vector2(-1, 0), true, _f)
			_seat(2.42, vc, Vector2(-1, 0), &"watch")
		&"dining":
			var x := minf(1.5, w * 0.5)
			_rug(x - 1.25, vc - 1.1, x + 1.25, vc + 1.1, _f)
			_p("table", &"table", x - 0.75, vc - 0.45, x + 0.75, vc + 0.45, 0.75, Vector2(0, 1), true, OAK)
			_chair(x - 0.38, vc - 0.72, Vector2(0, 1), &"sit_drink", _f)
			_chair(x + 0.38, vc - 0.72, Vector2(0, 1), &"", _f)
			_chair(x - 0.38, vc + 0.72, Vector2(0, -1), &"", _f)
			_chair(x + 0.38, vc + 0.72, Vector2(0, -1), &"sit", _f)
			_pendant(x, vc)
			_art(vc - 0.5, vc + 0.5, 1.3, 2.1)
		&"kitchen":
			_z(0.02, v0 + 0.1, 0.0, 0.64, v1 - 0.85, 0.9, true, WHITE, &"kitchen")
			if _s < 0.0:
				out[out.size() - 1].append_array(["", Vector2(-1, 0)])
			_z(0.02, v0 + 0.1, 0.9, 0.67, v1 - 0.85, 0.94, false, Color(0.07, 0.07, 0.08), &"kitchen")
			_p("fridge", &"fridge", 0.02, v1 - 0.78, 0.7, v1 - 0.06, 1.85, Vector2(1, 0), true, WHITE)
			if w > 2.6:                                        # an island with two stools
				_z(1.75, vc - 0.85, 0.0, 2.35, vc + 0.75, 0.92, true, _f.lerp(WHITE, 0.3), &"counter")
				_stool(2.68, vc - 0.45, Vector2(-1, 0), &"sit_drink")
				_stool(2.68, vc + 0.35, Vector2(-1, 0))
				_pendant(2.05, vc)
		&"bed":
			_rug(0.5, vc - 1.35, 2.6, vc + 1.35, _f.lerp(Color(0.35, 0.3, 0.24), 0.5))
			_p("bed_double", &"bed", 0.06, vc - 0.85, 2.15, vc + 0.85, 0.95, Vector2(1, 0), true, _f)
			_z(0.02, vc - 1.35, 0.0, 0.06, vc + 1.35, 1.35, false, WALNUT, &"panel")
			_nightstand(vc - 1.12)
			_nightstand(vc + 1.12)
			_art(vc - 0.6, vc + 0.6, 1.5, 2.15)
		&"wardrobe":
			_z(0.02, v0 + 0.25, 0.0, 0.6, v1 - 0.25, 2.15, true, OAK if rng.randf() < 0.5 else WHITE, &"wardrobe")
			_p("box_closed", &"crate", 0.1, vc - 0.3, 0.5, vc + 0.3, 0.3, Vector2(1, 0), false, OAK, 2.15)
			_p("coat_rack", &"rack", 1.0, v1 - 0.55, 1.45, v1 - 0.1, 1.75, Vector2(0, -1), true, OAK)
		&"bunk":
			_rug(1.1, vc - 0.9, 2.7, vc + 0.9, Color(0.4, 0.26, 0.05))
			for h in [0.0, 1.15]:
				_p("bed_single", &"bed", 0.05, vc - 1.0, 1.0, vc + 1.0, 0.6, Vector2(0, -1), h < 0.5, Color(0.1, 0.26, 0.42) if h < 0.5 else Color(0.5, 0.15, 0.1), h)
			for q: Vector2 in [Vector2(0.03, -1.03), Vector2(0.03, 1.0), Vector2(0.99, -1.03), Vector2(0.99, 1.0)]:
				_z(q.x, vc + q.y, 0.0, q.x + 0.05, vc + q.y + 0.05, 1.85, false, OAK, &"post")
			for i in 5:
				var c: Color = [Color(0.55, 0.06, 0.05), Color(0.05, 0.2, 0.5), Color(0.6, 0.42, 0.04), Color(0.08, 0.36, 0.12)][i % 4]
				var bx := 1.3 + rng.randf() * 1.1
				var bv := vc - 0.8 + rng.randf() * 1.6
				_z(bx, bv, 0.03, bx + 0.16, bv + 0.16, 0.19, false, c, &"toy")
		&"desk":
			_p("desk", &"desk", 0.05, vc - 0.75, 0.75, vc + 0.75, 0.75, Vector2(1, 0), true, OAK)
			_z(0.2, vc - 0.34, 0.8, 0.25, vc + 0.34, 1.2, false, TowerFloors.SCREEN, &"screen", true)
			_z(0.2, vc - 0.05, 0.74, 0.25, vc + 0.05, 0.82, false, STEEL, &"screen")
			_chair(1.1, vc, Vector2(-1, 0), &"sit")
			_bookcase(v1 - 0.85, v1 - 0.05)
			_p("trashcan", &"bin", 0.1, v0 + 0.02, 0.4, v0 + 0.32, 0.4, Vector2(1, 0), true, STEEL)
			_art(vc - 0.55, vc + 0.55, 1.45, 2.1)
		&"exec":
			_rug(0.5, vc - 1.2, minf(3.1, w), vc + 1.2, Color(0.2, 0.06, 0.05))
			_z(1.35, vc - 1.0, 0.0, 2.15, vc + 1.0, 0.76, true, WALNUT, &"counter")
			_z(1.5, vc + 0.1, 0.8, 1.55, vc + 0.78, 1.22, false, TowerFloors.SCREEN, &"screen", true)
			_chair(0.85, vc, Vector2(1, 0), &"sit", BLACK)
			_bookcase(vc - 1.1, vc + 1.1)
			if w > 2.9:
				_chair(2.6, vc - 0.5, Vector2(-1, 0))
				_chair(2.6, vc + 0.5, Vector2(-1, 0))
		&"cubicle":
			for k in 2:
				var v := v0 + 0.05 + (v1 - v0) * 0.5 * k
				var d := (v1 - v0) * 0.5 - 0.1
				_z(0.02, v, 0.0, 1.75, v + 0.05, 1.3, true, _f.lerp(Color(0.4, 0.42, 0.44), 0.5), &"partition")
				_z(0.1, v + 0.08, 0.7, 1.7, v + 0.68, 0.75, true, WHITE, &"desk")
				_z(0.1, v + 0.1, 0.0, 0.5, v + 0.62, 0.68, true, STEEL, &"wardrobe")
				_z(1.64, v + 0.1, 0.0, 1.69, v + 0.62, 0.7, false, STEEL, &"post")
				_z(0.75, v + 0.16, 0.8, 1.35, v + 0.2, 1.18, false, [TowerFloors.SCREEN, Color(0.5, 1.0, 0.7), Color(1.0, 0.7, 0.35)][rng.randi() % 3], &"screen", true)
				_z(1.0, v + 0.14, 0.74, 1.1, v + 0.2, 0.82, false, STEEL, &"screen")
				if d > 1.05:
					_chair(1.05, v + 0.98, Vector2(0, -1), &"sit" if k == 0 else &"")
		&"server":
			var v := v0 + 0.1
			while v + 0.7 < v1:
				_z(0.05, v, 0.0, 0.85, v + 0.62, 2.1, true, BLACK, &"rack_it")
				v += 0.68
			if w > 2.7:
				v = v0 + 0.5
				while v + 0.7 < v1 - 0.3:
					_z(2.0, v, 0.0, 2.7, v + 0.62, 2.1, true, BLACK, &"rack_it")
					v += 0.68
		&"break":
			_z(0.02, v0 + 0.1, 0.0, 0.62, vc + 0.3, 0.9, true, WHITE, &"kitchen")
			if _s < 0.0:
				out[out.size() - 1].append_array(["", Vector2(-1, 0)])
			_vending(vc + 0.45)
			_p("table_round", &"table", 1.7, vc - 0.45, 2.6, vc + 0.45, 0.75, Vector2(1, 0), true, WHITE)
			_chair(2.15, vc - 0.75, Vector2(0, 1), &"sit_drink", _f)
			_chair(2.15, vc + 0.75, Vector2(0, -1), &"", _f)
			_pendant(2.15, vc)
		&"lounge":
			_rug(0.5, vc - 1.05, 2.6, vc + 1.05, _f)
			_p("armchair", &"armchair", 0.3, vc - 1.05, 1.15, vc - 0.2, 0.88, Vector2(1, 0.4), true, _f)
			_p("armchair", &"armchair", 0.3, vc + 0.2, 1.15, vc + 1.05, 0.88, Vector2(1, -0.4), true, _f)
			_seat(0.7, vc - 0.62, Vector2(1, 0), &"sit_drink")
			_p("table_round", &"table", 1.45, vc - 0.35, 2.15, vc + 0.35, 0.5, Vector2(1, 0), true, WALNUT)
			_plant(0.4, v1 - 0.2 if v1 - vc > 1.35 else vc)
			_art(vc - 0.8, vc + 0.8, 1.3, 2.15)
		&"library":
			_bookcase(v0 + 0.05, vc - 0.02)
			_bookcase(vc + 0.02, v1 - 0.05)
			_p("armchair", &"armchair", 1.6, vc - 0.42, 2.4, vc + 0.42, 0.88, Vector2(-1, 0), true, _f)
			_lamp(1.45, v1 - 0.4)
		&"storage":
			var bu := _u + _s * 0.05
			var far := _u + _s * minf(w, 2.6)
			TowerFloors._shelf(out, minf(bu, far), maxf(bu, far), v0 + 0.1, v0 + 0.6, y, 2.1)
			_p("box_closed", &"crate", 0.15, vc + 0.2, 0.85, vc + 0.9, 0.6, Vector2(1, 0), true, OAK)
			_p("box_open", &"crate", 1.05, vc + 0.35, 1.6, vc + 0.9, 0.45, Vector2(1, 0), true, OAK)
			_p("box_closed", &"crate", 0.25, vc + 0.3, 0.75, vc + 0.8, 0.45, Vector2(1, 0), false, OAK, 0.6)
		&"laundry":
			var v := v0 + 0.1
			while v + 0.66 < v1:
				_z(0.03, v, 0.0, 0.66, v + 0.62, 0.88, true, WHITE, &"washer")
				_z(0.03, v, 0.9, 0.66, v + 0.62, 1.76, true, WHITE * 0.9, &"washer")
				if _s < 0.0:
					out[out.size() - 1].append_array(["", Vector2(-1, 0)])
					out[out.size() - 2].append_array(["", Vector2(-1, 0)])
				else:
					out[out.size() - 1].append_array(["", Vector2(1, 0)])
					out[out.size() - 2].append_array(["", Vector2(1, 0)])
				v += 0.66
			_z(1.7, vc - 0.8, 0.0, 2.2, vc + 0.8, 0.46, true, _f, &"bench")
			_seat(1.95, vc - 0.3, Vector2(-1, 0), &"sit")
		&"gym":
			for k in 2:                                           # treadmills facing the mirror wall
				var v := vc - 0.95 + 1.15 * k
				_z(0.5, v, 0.0, 2.1, v + 0.75, 0.16, true, BLACK, &"partition")
				_z(0.62, v + 0.08, 0.16, 2.05, v + 0.67, 0.18, false, Color(0.1, 0.1, 0.11), &"rug")
				_z(0.5, v + 0.04, 0.16, 0.56, v + 0.1, 1.2, false, STEEL, &"post")
				_z(0.5, v + 0.65, 0.16, 0.56, v + 0.71, 1.2, false, STEEL, &"post")
				_z(0.46, v + 0.12, 1.1, 0.52, v + 0.63, 1.42, false, Color(0.4, 1.0, 0.8), &"screen", true)
			_z(0.01, v0 + 0.2, 0.3, 0.03, v1 - 0.2, 2.2, false, Color(0.42, 0.5, 0.54), &"mirror")
		&"weights":
			_z(0.05, v0 + 0.2, 0.0, 0.55, v1 - 0.2, 0.08, true, BLACK, &"partition")
			for r in 2:
				_z(0.1, v0 + 0.2, 0.45 + 0.4 * r, 0.5, v1 - 0.2, 0.5 + 0.4 * r, true, STEEL, &"partition")
				var v := v0 + 0.3
				while v + 0.3 < v1 - 0.2:
					for e in [0.12, 0.34]:
						_z(e, v, 0.52 + 0.4 * r, e + 0.13, v + 0.2, 0.7 + 0.4 * r, false, [Color(0.5, 0.06, 0.05), BLACK, Color(0.06, 0.2, 0.4)][r + int(v) % 2], &"toy")
					_z(0.25, v + 0.08, 0.59 + 0.4 * r, 0.34, v + 0.12, 0.63 + 0.4 * r, false, STEEL, &"post")
					v += 0.34
			_z(1.4, vc - 0.2, 0.3, 2.6, vc + 0.2, 0.46, true, _f, &"bench")
			_z(1.5, vc - 0.85, 1.05, 1.56, vc + 0.85, 1.11, false, STEEL, &"post")
			for e in [-0.8, 0.62]:
				_z(1.44, vc + e, 0.86, 1.62, vc + e + 0.14, 1.3, false, BLACK, &"toy")
				_z(1.5, vc + e * 0.72 + 0.04, 0.0, 1.56, vc + e * 0.72 + 0.1, 1.12, true, STEEL, &"post")
		&"bar":                                                  # bottles on a lit back wall, a counter along it, stools
			_z(0.02, v0 + 0.15, 0.0, 0.35, v1 - 0.15, 0.95, true, WALNUT, &"wardrobe")
			_z(0.01, v0 + 0.15, 0.95, 0.03, v1 - 0.15, 2.3, false, Color(1.0, 0.55, 0.2) * 0.8, &"backlight", true)
			for r in 3:
				_z(0.03, v0 + 0.15, 1.0 + 0.42 * r, 0.3, v1 - 0.15, 1.03 + 0.42 * r, false, WALNUT, &"partition")
				_z(0.08, v0 + 0.25, 1.03 + 0.42 * r, 0.26, v1 - 0.25, 1.35 + 0.42 * r, false, _f, &"bottles")
			_z(1.3, v0 + 0.5, 0.0, 1.9, v1 - 0.15, 1.08, true, WALNUT, &"counter")
			var v := v0 + 0.9
			var i := 0
			while v < v1 - 0.4:
				_stool(2.25, v, Vector2(-1, 0), &"sit_drink" if i % 2 == 0 else &"")
				v += 0.75
				i += 1
			_seat(0.85, vc, Vector2(1, 0), &"stand")
		&"cafe":
			for k in 2:
				var v := v0 + (v1 - v0) * (0.27 + 0.48 * k)
				_p("table_round", &"table", 1.05, v - 0.4, 1.85, v + 0.4, 0.75, Vector2(1, 0), true, WALNUT)
				_chair(0.65, v, Vector2(1, 0), &"sit_drink" if k == 0 else &"", _f)
				_chair(2.25, v, Vector2(-1, 0), &"sit" if k == 1 else &"", _f)
				_pendant(1.45, v)
			_art(vc - 0.8, vc + 0.8, 1.35, 2.15)
		&"monitors":                                             # the guards' wall of screens
			_z(0.02, vc - 1.1, 0.75, 0.06, vc + 1.1, 2.25, false, BLACK, &"partition")
			for r in 2:
				for c in 3:
					_z(0.07, vc - 1.03 + 0.7 * c, 1.2 + 0.52 * r, 0.11, vc - 0.38 + 0.7 * c, 1.66 + 0.52 * r, false, [TowerFloors.SCREEN, Color(0.5, 1.0, 0.7), Color(0.9, 0.9, 1.0)][(r + c) % 3] * 0.8, &"screen", true)
			_z(0.35, vc - 1.1, 0.0, 1.0, vc + 1.1, 0.78, true, STEEL, &"counter")
			_chair(1.45, vc - 0.45, Vector2(-1, 0), &"sit", BLACK)
			_chair(1.45, vc + 0.5, Vector2(-1, 0), &"", BLACK)
		&"lockers":
			_z(0.02, v0 + 0.1, 0.0, 0.5, v1 - 0.1, 1.95, true, _f.lerp(STEEL, 0.5), &"lockers")
			_z(1.2, vc - 0.8, 0.0, 1.6, vc + 0.8, 0.46, true, OAK, &"bench")
			_seat(1.4, vc + 0.3, Vector2(-1, 0), &"sit_phone")
		&"bath":
			_z(0.05, v0 + 0.1, 0.0, 0.85, v0 + 1.8, 0.55, true, Color(0.72, 0.73, 0.74), &"tub")
			_z(0.01, v0 + 0.05, 0.0, 0.03, v1 - 0.05, 1.9, false, Color(0.5, 0.6, 0.62), &"tilewall")
			_z(0.08, v1 - 0.55, 0.0, 0.6, v1 - 0.05, 0.85, true, WHITE, &"wardrobe")
			_z(0.035, v1 - 0.6, 1.1, 0.06, v1 - 0.0, 1.95, false, Color(0.42, 0.5, 0.54), &"mirror")
		&"copy":
			_z(0.05, v0 + 0.2, 0.0, 0.75, v0 + 1.3, 1.05, true, WHITE, &"copier")
			_z(0.02, vc + 0.1, 0.0, 0.5, v1 - 0.1, 1.9, true, STEEL, &"lockers")
			_p("box_closed", &"crate", 1.0, v0 + 0.2, 1.5, v0 + 0.7, 0.4, Vector2(1, 0), true, OAK)
			_seat(1.25, v0 + 1.1, Vector2(-1, 0), &"stand")
		&"workbench":
			_z(0.05, v0 + 0.15, 0.8, 0.75, v1 - 0.15, 0.88, true, OAK, &"desk")
			_z(0.1, v0 + 0.2, 0.0, 0.7, v0 + 0.9, 0.78, true, Color(0.4, 0.05, 0.04), &"wardrobe")
			_z(0.1, v1 - 0.3, 0.0, 0.7, v1 - 0.2, 0.8, true, STEEL, &"partition")
			_z(0.01, v0 + 0.15, 1.15, 0.04, v1 - 0.15, 2.1, false, Color(0.24, 0.26, 0.25), &"toolboard")
			_z(1.5, vc - 0.3, 0.0, 2.1, vc + 0.3, 0.9, true, Color(0.06, 0.2, 0.3), &"barrel")
			_seat(1.15, vc, Vector2(-1, 0), &"stand")


func _plant(x: float, v: float) -> void:
	TowerFloors._plant(out, _u + _s * x, v, y)


func _stool(x: float, v: float, face: Vector2, mode := &"") -> void:
	_p("stool", &"stool", x - 0.2, v - 0.2, x + 0.2, v + 0.2, 0.74, face, true, _f)
	if mode != &"":
		_seat(x, v, face, mode, 0.25)


func _nightstand(v: float) -> void:
	_z(0.06, v - 0.22, 0.0, 0.5, v + 0.22, 0.5, true, WALNUT, &"nightstand")


func _vending(v: float) -> void:
	_z(0.03, v, 0.0, 0.8, v + 0.9, 1.9, true, Color(0.3, 0.04, 0.05), &"vending")
	out[out.size() - 1].append_array(["", Vector2(_s, 0)])


func _pendant(x: float, v: float) -> void:
	_z(x - 0.2, v - 0.2, 1.75, x + 0.2, v + 0.2, cy - y, false, Color(1.0, 0.78, 0.45), &"pendant")


# --- rooms -----------------------------------------------------------------------------------------------------------------

## what stands where in a room: [left side zones from the door inward], [right side zones], floor tag, paper index offset
const THEMES := {
	&"living": [[&"sofa", &"library"], [&"media", &"dining"], &"floor_wood"],
	&"living2": [[&"dining", &"sofa"], [&"library", &"media"], &"floor_wood"],
	&"eatin": [[&"kitchen", &"storage"], [&"dining", &"lounge"], &"floor_tile"],
	&"sleep": [[&"wardrobe", &"bed"], [&"desk", &"lounge"], &"floor_carpet"],
	&"sleep2": [[&"bed", &"desk"], [&"wardrobe", &"media"], &"floor_wood"],
	&"kids": [[&"bunk", &"wardrobe"], [&"desk", &"bunk"], &"floor_carpet"],
	&"suite": [[&"wardrobe", &"bed"], [&"lounge", &"media"], &"floor_carpet"],
	&"suite2": [[&"bed", &"desk"], [&"bath", &"sofa"], &"floor_carpet"],
	&"parlour": [[&"sofa", &"bar"], [&"media", &"library"], &"floor_carpet"],
	&"desks": [[&"cubicle", &"cubicle", &"cubicle"], [&"cubicle", &"cubicle", &"copy"], &"floor_carpet"],
	&"boss": [[&"lounge", &"exec"], [&"library", &"sofa"], &"floor_wood"],
	&"breakroom": [[&"break", &"cafe"], [&"lounge", &"cafe"], &"floor_tile"],
	&"servers": [[&"server", &"server"], [&"server", &"monitors"], &"floor_tile"],
	&"guards": [[&"monitors", &"lockers"], [&"lockers", &"desk"], &"floor_tile"],
	&"gymroom": [[&"gym", &"weights"], [&"weights", &"gym"], &"floor_carpet"],
	&"laundromat": [[&"laundry", &"laundry"], [&"laundry", &"storage"], &"floor_tile"],
	&"barroom": [[&"bar", &"lounge"], [&"cafe", &"sofa"], &"floor_wood"],
	&"diner": [[&"cafe", &"cafe"], [&"kitchen", &"cafe"], &"floor_tile"],
	&"archive": [[&"library", &"copy"], [&"lockers", &"library"], &"floor_tile"],
	&"store": [[&"storage", &"storage"], [&"storage", &"lockers"], &"floor_tile"],
	&"shop_floor": [[&"workbench", &"storage"], [&"lockers", &"workbench"], &"floor_tile"],
	&"bathroom": [[&"bath", &"wardrobe"], [&"bath", &"laundry"], &"floor_tile"],
}

const FRONT := {        ## the rooms with the facade's windows
	&"hotel": [&"suite", &"suite2", &"parlour", &"suite"],
	&"office": [&"desks", &"boss", &"desks", &"breakroom"],
	&"apartment": [&"sleep", &"living", &"sleep2", &"kids"],
	&"house": [&"sleep2", &"kids", &"living2", &"sleep"],
	&"shopflat": [&"sleep", &"living2", &"kids", &"sleep2"],
}
const MID := {          ## the rooms between the corridors
	&"hotel": [&"parlour", &"suite2", &"gymroom", &"laundromat", &"barroom", &"suite"],
	&"office": [&"desks", &"breakroom", &"servers", &"archive", &"boss", &"guards"],
	&"apartment": [&"eatin", &"living2", &"bathroom", &"living", &"gymroom", &"laundromat"],
	&"house": [&"eatin", &"living", &"bathroom", &"store"],
	&"shopflat": [&"eatin", &"living", &"store", &"bathroom"],
}
const LOBBY := {        ## the rooms behind the desk on the street floor
	&"hotel": [&"barroom", &"diner", &"parlour"],
	&"office": [&"breakroom", &"guards", &"diner"],
	&"apartment": [&"laundromat", &"gymroom", &"archive"],
}


## Fills a room u0..u1, v0..v1 (inner faces) whose doorway lane runs along v at `gap` (the whole depth when `through`), its door on the low-v side. `far`: what its far wall is (0 the facade, 1 a wall with a doorway at `gap`, 2 a plain wall).
func _room(what: StringName, kind: StringName, u0: float, v0: float, u1: float, v1: float, gap: float, far := 0) -> void:
	var t: Array = THEMES[what]
	_f = FABRICS[rng.randi() % FABRICS.size()]
	var tone: Color = {&"floor_wood": [OAK, WALNUT * 1.6, Color(0.36, 0.26, 0.16)][rng.randi() % 3], &"floor_tile": [Color(0.42, 0.42, 0.4), Color(0.16, 0.2, 0.22), Color(0.46, 0.38, 0.3)][rng.randi() % 3],
		&"floor_carpet": _f.lerp(Color(0.28, 0.27, 0.26), 0.55)}[t[2]]
	_box(u0, v0, 0.0, u1, v1, 0.004, false, tone, t[2])
	_paper(kind, u0, v0, u1, v1, gap, far)
	var d := v1 - v0
	var n := clampi(int(d / 2.35), 1, 3)
	var step := d / n
	for side in 2:
		var zs: Array = t[side]
		var w := (gap - 0.75 - u0) if side == 0 else (u1 - gap - 0.75)
		if w < 1.9:
			continue
		for i in n:
			var k := i
			_zone(zs[i % zs.size()], u0 if side == 0 else u1, 1.0 if side == 0 else -1.0, w, v0 + step * k + 0.05, v0 + step * (k + 1) - 0.05)


## Wallpaper over a panelled lower wall on the two side walls of a room (and beside its doorway).
func _paper(kind: StringName, u0: float, v0: float, u1: float, v1: float, gap: float, far := 0) -> void:
	var key := kind if PAPERS.has(kind) else &"flat"
	var ps: Array = PAPERS[key]
	var p: Array = ps[rng.randi() % ps.size()]
	for e: Array in [[u0, v0, u0 + 0.012, v1], [u1 - 0.012, v0, u1, v1]]:
		_box(e[0], e[1], 1.07, e[2], e[3], cy - y - 0.15, false, p[0], &"paper")
		_box(e[0], e[1], 0.17, e[2], e[3], 1.02, false, p[1], &"paper")
	_box(u0, v0, 1.07, gap - 0.72, v0 + 0.012, cy - y - 0.15, false, p[0], &"paper")
	_box(gap + 0.72, v0, 1.07, u1, v0 + 0.012, cy - y - 0.15, false, p[0], &"paper")
	_box(u0, v0, 0.17, gap - 0.72, v0 + 0.012, 1.02, false, p[1], &"paper")
	_box(gap + 0.72, v0, 0.17, u1, v0 + 0.012, 1.02, false, p[1], &"paper")
	if far == 0:
		return
	for e: Array in ([[u0, gap - 0.72], [gap + 0.72, u1]] if far == 1 else [[u0, u1]]):
		_box(e[0], v1 - 0.012, 1.07, e[1], v1, cy - y - 0.15, false, p[0], &"paper")
		_box(e[0], v1 - 0.012, 0.17, e[1], v1, 1.02, false, p[1], &"paper")


## A wall along u at v with doorways (their middle u) 1.2 m wide.
func _wall_u(u0: float, u1: float, v: float, doors: Array, col: Color, glass := false) -> void:
	var at := u0
	for g: float in doors:
		_wall_piece(at, g - 0.6, v, col, glass)
		_box(g - 0.6, v - 0.08, TOP, g + 0.6, v + 0.08, cy - y, true, col, &"wall")
		_box(g - 0.6, v - 0.08, 0.0, g + 0.6, v + 0.08, TOP, false, col, &"door")
		at = g + 0.6
	_wall_piece(at, u1, v, col, glass)


func _wall_piece(a: float, b: float, v: float, col: Color, glass: bool) -> void:
	if b - a < 0.05:
		return
	if glass and b - a > 1.0:
		_box(a, v - 0.05, 0.0, b, v + 0.05, 0.9, true, col, &"wall")
		_box(a, v - 0.03, 0.9, b, v + 0.03, 2.5, true, STEEL, &"glazing")
		_box(a, v - 0.05, 2.5, b, v + 0.05, cy - y, true, col, &"wall")
	else:
		_box(a, v - 0.08, 0.0, b, v + 0.08, cy - y, true, col, &"wall")


func _wall_v(u: float, v0: float, v1: float, col: Color) -> void:
	_box(u - 0.08, v0, 0.0, u + 0.08, v1, cy - y, true, col, &"wall")


## A portal across a corridor along u: two pilasters and a header. Breaks a long corridor into parts.
func _portal(u: float, v0: float, v1: float, col: Color) -> void:
	_box(u - 0.12, v0, 0.0, u + 0.12, v0 + 0.16, 2.55, false, col, &"trim")
	_box(u - 0.12, v1 - 0.16, 0.0, u + 0.12, v1, 2.55, false, col, &"trim")
	_box(u - 0.12, v0, 2.55, u + 0.12, v1, cy - y, false, col, &"trim")


# --- plans -----------------------------------------------------------------------------------------------------------------

## The rooms of an upper floor (or of a house's street floor) between the stair hall and the rooms on the street side, whose wall stands at cv (TowerFloors._room_boxes_w122).
## `doors` are the u of that wall's doorways.
func middle(kind: StringName, k: int, iu: float, cv: float, du: float, doors: Array, wall_c: Color) -> void:
	var trim := WALNUT if kind == &"hotel" else (Color(0.55, 0.53, 0.48) if kind != &"office" else STEEL)
	var run: Color = RUNNERS[rng.randi() % RUNNERS.size()]
	var deep := cv - HALL_V > 9.0
	var u_from := 0.0
	if k == 0:                                     # a house: the way from the street door to the stairs stays open, the rooms lie on its far side
		u_from = du + 1.5
		if iu - u_from < 3.4:
			return
	var kinds: Array = MID[kind]
	var flat := kind != &"hotel" and kind != &"office"
	var pick := 0 if flat else rng.randi() % kinds.size()          # a flat always has its kitchen
	var front0 := HALL_V
	if deep:
		# two rows of rooms with a corridor between them; a cross corridor joins it to the stair hall
		var c0 := HALL_V + 5.4
		front0 = c0 + 2.5
		var x0 := clampf(iu * (0.36 + 0.28 * rng.randf()), 4.6, iu - 4.6)
		var mids: Array = [[u_from, x0 - 1.1], [x0 + 1.1, iu]] if k > 0 else [[u_from, iu]]
		for m: Array in mids:
			var a: float = m[0]
			var b: float = m[1]
			if b - a > 11.5:
				var h := (a + b) * 0.5 + rng.randf_range(-0.8, 0.8)
				mids.append([h, b])
				b = h
			var g := clampf((a + b) * 0.5 + rng.randf_range(-0.6, 0.6), a + 1.0, b - 1.0)
			var glass := kind == &"office" and rng.randf() < 0.7
			_wall_u(a, b, HALL_V, [g], wall_c, glass)
			var g2 := g if rng.randf() < 0.5 else -1.0
			_wall_u(a, b, c0, [g2] if g2 > 0.0 else [], wall_c, glass)
			if a > 0.1:
				_wall_v(a, HALL_V, c0, wall_c)
			if b < iu - 0.1:
				_wall_v(b, HALL_V, c0, wall_c)
			_room(kinds[pick % kinds.size()], kind, a + 0.09, HALL_V + 0.09, b - 0.09, c0 - 0.081, g, 1 if g2 > 0.0 else 2)
			pick += 1
		if k > 0:
			_box(x0 - 0.6, HALL_V - 1.9, 0.0, x0 + 0.6, c0, 0.006, false, run, &"runner")
		_box(u_from, c0 + 0.5, 0.0, iu - 0.4, front0 - 0.5, 0.006, false, run, &"runner")
		var pu := 4.0
		while pu < iu - 2.0:
			if pu > u_from + 1.0:
				_portal(pu, c0 + 0.08, front0 - 0.08, trim)
			pu += 6.5
		for s in [u_from + 0.6, iu - 0.5]:                                 # something at the corridor's ends
			if s > 0.5 and k > 0:
				_u = 0.0
				_s = 1.0
				_plant(s, c0 + 0.5)
	# the front row: a room before each street-side room, its door in line with that room's door (a flat, a suite, an open office before its glass offices)
	var gaps: Array = doors.filter(func(g: float) -> bool: return g > u_from + 0.9)
	var edge := u_from
	for i in gaps.size():
		var g: float = gaps[i]
		var b: float = iu if i == gaps.size() - 1 else (g + float(gaps[i + 1])) * 0.5 + rng.randf_range(0.9, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		_wall_u(edge, b, front0, [g], wall_c, kind == &"office" and rng.randf() < 0.6)
		if edge > 0.1:
			_wall_v(edge, front0, cv, wall_c)
		_room(kinds[pick % kinds.size()], kind, edge + 0.09, front0 + 0.09, b - 0.09, cv - 0.081, g, 1)
		pick += 1
		edge = b
	_hall_dress(kind, iu, du, k, trim, run)


## What fills the middle of a lobby: a seat island round a planted column, papered and panelled walls, a stone border in the floor, a big picture.
func _lobby_middle(kind: StringName, iu: float, iv: float, du: float, a: float, b_v: float, lv: float) -> void:
	var ps: Array = PAPERS[kind if PAPERS.has(kind) else &"flat"]
	var p: Array = ps[rng.randi() % ps.size()]
	if iu - a > 4.5 and b_v - HALL_V > 3.5:
		for e: Array in [[a - 0.094, HALL_V, a - 0.08, b_v], [a - 0.08, b_v + 0.08, su_min(a, du), b_v + 0.094]]:
			_box(e[0], e[1], 1.07, e[2], e[3], cy - y - 0.2, false, p[0], &"paper")
			_box(e[0], e[1], 0.17, e[2], e[3], 1.02, false, p[1], &"paper")
		var v := HALL_V + 1.2
		while v + 2.2 < b_v:                               # tall panels and pictures down the long wall
			_box(a - 0.13, v, 1.25, a - 0.09, v + 1.5, 2.7, false, [Color(0.5, 0.12, 0.08), Color(0.06, 0.2, 0.36), Color(0.5, 0.32, 0.06)][rng.randi() % 3], &"art")
			_box(a - 0.16, v + 2.0, 1.9, a - 0.09, v + 2.14, 2.25, false, Color(1.0, 0.8, 0.5), &"sconce", true)
			v += 3.4
	# the floor: a darker border round the hall
	for e: Array in [[0.0, HALL_V, 0.35, iv], [0.0, HALL_V - 0.2, iu if k_open(iu, a) else a, HALL_V + 0.12], [0.35, iv - 0.5, iu, iv - 0.15]]:
		_box(e[0], e[1], 0.0, e[2], e[3], 0.005, false, Color(0.1, 0.1, 0.11), &"stone")
	# the island: clear of the way from the door to the stairs
	var c := Vector2(du - 3.0, clampf(iv * 0.42, HALL_V + 2.2, iv - 7.0))
	var s0 := Vector2(du, iv - 1.0)
	var s1 := Vector2(TowerFloors.LAND * 0.5, TowerFloors.SHAFT_W + 1.2)
	if c.x > 2.4 and c.distance_to(Geometry2D.get_closest_point_to_segment(c, s0, s1)) > 2.6:
		_u = 0.0
		_s = 1.0
		_box(c.x - 0.35, c.y - 0.35, 0.0, c.x + 0.35, c.y + 0.35, cy - y, true, Color(0.5, 0.48, 0.43), &"column")
		_box(c.x - 1.15, c.y - 1.15, 0.0, c.x + 1.15, c.y + 1.15, 0.16, true, WALNUT, &"plinth")
		for q: Array in [[-1.1, -1.1, 1.1, -0.55], [-1.1, 0.55, 1.1, 1.1], [-1.1, -0.5, -0.55, 0.5], [0.55, -0.5, 1.1, 0.5]]:
			_box(c.x + q[0], c.y + q[1], 0.16, c.x + q[2], c.y + q[3], 0.48, true, _f, &"pad")
		seats.append([c.x - 0.5, c.y - 0.85, 0.02, Vector2(0, -1), &"sit_phone"])
		seats.append([c.x + 0.4, c.y + 0.85, 0.02, Vector2(0, 1), &"sit"])
		seats.append([c.x - 0.85, c.y + 0.2, 0.02, Vector2(-1, 0), &"sit_drink"])


static func su_min(a: float, du: float) -> float:
	return maxf(a, du + 1.69)


static func k_open(iu: float, a: float) -> bool:
	return iu - a <= 4.5


## The long plain wall of the stairs and the lift toward the hall: papered, panelled, a picture and a lamp on it.
func _stair_wall(kind: StringName) -> void:
	var ps: Array = PAPERS[kind if PAPERS.has(kind) else &"flat"]
	var p: Array = ps[rng.randi() % ps.size()]
	var v := TowerFloors.SHAFT_W + TowerFloors.SW_T
	var u0 := TowerFloors.LAND + 0.1
	var u1 := TowerFloors.SHAFT_L
	_box(u0, v, 1.07, u1, v + 0.014, cy - y - 0.15, false, p[0], &"paper")
	_box(u0, v, 0.17, u1, v + 0.014, 1.02, false, p[1], &"paper")
	_box(u0, v, 1.0, u1, v + 0.05, 1.07, false, WALNUT, &"trim")
	_box(u0, v, 0.0, u1, v + 0.04, 0.17, false, WALNUT, &"trim")
	_box(3.4, v + 0.014, 1.35, 4.9, v + 0.05, 2.25, false, [Color(0.5, 0.12, 0.08), Color(0.06, 0.2, 0.36), Color(0.5, 0.32, 0.06)][rng.randi() % 3], &"art_u")


## The stair hall: a runner, portals, wall lamps, a bench and what stands in a hall.
func _hall_dress(kind: StringName, iu: float, du: float, k: int, trim: Color, run: Color) -> void:
	_stair_wall(kind)
	var v0 := TowerFloors.SHAFT_W + TowerFloors.SW_T
	_box(0.5, v0 + 0.65, 0.0, iu - 0.5, HALL_V - 0.6, 0.006, false, run, &"runner")
	var u := TowerFloors.SHAFT_L + 3.3
	while u < iu - 2.5:
		_portal(u, 2.8 if u > TowerFloors.SHAFT_L + 3.0 else v0, HALL_V - 0.08, trim)
		u += 6.0
	u = 3.0
	while u < iu - 1.0:
		_box(u - 0.07, HALL_V - 0.2, 1.75, u + 0.07, HALL_V - 0.08, 2.05, false, Color(1.0, 0.8, 0.5), &"sconce", true)
		u += 4.3


	# the alcove between the lift and the back rooms, under the windows
	var al := TowerFloors.LIFT_BAY.end.x + 0.75
	if iu - 6.6 - al > 3.0 and k > 0:
		_f = FABRICS[rng.randi() % FABRICS.size()]
		_box(al + 0.9, 0.12, 0.0, al + 3.1, 0.62, 0.46, true, _f, &"bench")
		seats.append([al + 1.5, 0.42, 0.0, Vector2(0, 1), &"sit_phone"])
		_u = al
		_s = 1.0
		_plant(0.35, 0.5)
		if kind == &"hotel" or kind == &"office":
			_box(iu - 7.6, 0.05, 0.0, iu - 6.7, 0.8, 1.9, true, Color(0.3, 0.04, 0.05), &"vending")
			out[out.size() - 1].append_array(["", Vector2(0, 1)])


## The street floor of a tower: a raised lounge in the front corner, a wall with the building's sign behind the desk, rooms behind that wall.
func lobby(kind: StringName, iu: float, iv: float, du: float, wall_c: Color) -> void:
	_f = FABRICS[rng.randi() % FABRICS.size()]
	# rooms behind the desk
	var a := du + 1.7
	var b_v := iv - 6.0
	if iu - a > 4.5 and b_v - HALL_V > 3.5:
		var kinds: Array = LOBBY[kind]
		var pick := rng.randi() % kinds.size()
		var rows := 2 if b_v - HALL_V > 9.0 else 1
		var d := (b_v - HALL_V) / rows
		for r in rows:
			var v0 := HALL_V + d * r
			var v1 := v0 + d
			var g := (a + iu) * 0.5
			# the row by the stairs opens onto the stair hall; the one behind the desk opens onto it through that one
			_wall_u(a, iu, v0, [g], wall_c, kind == &"office" or r == 0)
			_room(kinds[(pick + r) % kinds.size()], kind, a + 0.09, v0 + 0.09, iu - 0.01, v1 - 0.081, g, 1 if r < rows - 1 else 2)
		_wall_v(a, HALL_V, b_v, wall_c)
		_wall_u(a, iu, b_v, [], wall_c)
	# the sign on the wall behind the desk
	var su := du + 3.4
	_box(su - 1.7, b_v + 0.09, 0.0, su + 1.7, b_v + 0.16, 3.4, false, WALNUT, &"slats")
	_box(su - 1.0, b_v + 0.17, 2.1, su + 1.0, b_v + 0.2, 2.65, false, Color(0.35, 0.95, 1.0) if kind == &"office" else Color(1.0, 0.75, 0.35), &"logo", true)
	_u = 0.0
	_s = 1.0
	_pendant(du + 2.8, iv - 3.8)
	_pendant(du + 4.0, iv - 3.8)
	# the raised lounge: two steps up (a ramp for the feet), sofas round a table, lamp and plants
	var w := clampf(du - 4.3, 0.0, 6.5)
	var lv := iv - 5.6
	if w > 3.0:
		var h := 0.34
		_box(0.0, lv, 0.0, w, iv, h, true, WALNUT, &"stage")
		_box(w, lv, 0.0, w + 0.7, iv, h, true, WALNUT, &"steps")
		_box(0.0, lv - 0.05, h, w - 0.1, lv, h + 0.95, true, STEEL, &"rail")
		y += h
		_zone(&"sofa", 0.0, 1.0, w, lv + 0.3, iv - 2.7)
		_zone(&"lounge", 0.0, 1.0, w, iv - 2.6, iv - 0.2)
		y -= h
	_lobby_middle(kind, iu, iv, du, a, b_v, lv)
	# the middle: a carpet from the door to the stair hall, columns and planters beside it, a seat island
	_box(du - 1.0, HALL_V, 0.0, du + 1.0, iv - 0.9, 0.006, false, RUNNERS[rng.randi() % RUNNERS.size()], &"runner")
	if iv > 20.0:
		_zone(&"lounge", 0.0, 1.0, 3.0, 8.2, 10.7)
		_zone(&"library" if kind == &"apartment" else &"cafe", 0.0, 1.0, 3.0, 12.4, 16.4)
	_hall_dress(kind, iu, du, 0, WALNUT if kind == &"hotel" else STEEL, RUNNERS[0])


## Takes what stands in a part of the floor out of the list (not the walls).
func _clear(u0: float, v0: float, u1: float, v1: float) -> void:
	var i := out.size() - 1
	while i >= 0:
		var b: Array = out[i]
		if b[9] != &"wall" and b[9] != &"door" and float(b[0]) < u1 and float(b[3]) > u0 and float(b[1]) < v1 and float(b[4]) > v0:
			out.remove_at(i)
		i -= 1


## The street floor of a shop with flats above: goods along the walls and on islands, a second cooler, a checkout with a wall of goods behind it, signs over the aisles, shoppers.
func shop(iu: float, iv: float, du: float) -> void:
	_u = 0.0
	_s = 1.0
	_f = FABRICS[rng.randi() % FABRICS.size()]
	_clear(0.0, 7.0, 1.6, iv)
	_box(0.02, 8.6, 0.0, 0.5, iv - 0.6, 2.1, true, WHITE, &"goods")
	seats.append([1.05, lerpf(8.6, iv, 0.5), 0.0, Vector2(-1, 0), &"stand"])
	var u := 2.1
	while u + 0.9 < du - 2.6:
		var v_from := maxf(iv - 9.5, 3.8 + (iv - 4.8) * (u + 0.1) / maxf(du - 0.7, 1.0) + 1.7)          # (the way from the door to the stairs stays open)
		if iv - 1.4 - v_from > 1.5:
			_box(u, v_from, 0.0, u + 0.8, iv - 1.4, 1.45, true, WHITE, &"goods")
		seats.append([u + 1.3, iv - 3.0, 0.0, Vector2(-1, 0), &"phone" if u > 3.0 else &"stand"])
		u += 2.5
	# rows of shelves on the far side of the aisle, back to the hall by the stairs
	var rv := HALL_V + 1.2
	var nr := 0
	while rv + 0.8 < iv - 7.2 and iu - 1.9 - (du + 1.7) > 2.0:
		_clear(du + 1.6, rv - 0.9, iu - 1.0, rv + 1.7)
		_box(du + 1.7, rv, 0.0, iu - 1.9, rv + 0.8, 1.6, true, WHITE, &"goods")
		seats.append([lerpf(du + 1.7, iu - 1.9, 0.3 + 0.4 * (nr % 2)), rv - 0.55, 0.0, Vector2(0, 1), &"stand"])
		rv += 2.7
		nr += 1
	# the checkout: a lit wall of goods behind the keeper
	var cu := du + 2.6 if du + 4.2 < iu else du - 3.3
	if cu > du and cu + 2.4 < iu:
		_box(cu + 1.75, iv - 4.8, 0.0, cu + 2.15, iv - 1.2, 2.2, true, WALNUT, &"goods")
	_pendant(cu + 0.35, iv - 4.0)
	_pendant(cu + 0.35, iv - 2.5)
	# fruit in crates by the door
	for i in 3:
		var a := du + 1.5 + 0.0 * i
		_p("box_open", &"crate", a, iv - 1.0 - 0.62 * i, a + 0.55, iv - 0.45 - 0.62 * i, 0.5, Vector2(-1, 0), true, OAK)
		_box(a + 0.06, iv - 0.94 - 0.62 * i, 0.4, a + 0.49, iv - 0.51 - 0.62 * i, 0.52, false, [Color(0.55, 0.05, 0.03), Color(0.6, 0.3, 0.02), Color(0.16, 0.4, 0.05)][i], &"fruit")
	# boards hung over the aisles
	for e: Array in [[du - 0.9, iv - 6.0, Color(0.05, 0.3, 0.2)], [du - 0.9, iv - 11.5, Color(0.35, 0.05, 0.05)], [maxf(1.5, du - 6.0), iv - 3.5, Color(0.05, 0.14, 0.34)]]:
		if float(e[1]) > 4.0:
			_box(e[0], e[1], 2.75, float(e[0]) + 1.8, float(e[1]) + 0.05, 3.2, false, e[2], &"board")
	_box(du - 1.0, HALL_V, 0.0, du + 1.0, iv - 0.5, 0.006, false, Color(0.12, 0.13, 0.14), &"runner")
	_paper(&"shopflat", 0.0, TowerFloors.SHAFT_W + 0.4, iu, iv, du)


## A warehouse floor: a glazed foreman's office in the front corner, marked lanes, a fork lift, drums and pallets, a work bench, hanging lamps.
func hall(k: int, iu: float, iv: float, du: float) -> void:
	_f = Color(0.3, 0.2, 0.05)
	var a := iu - 5.0
	if a > du + 2.0:
		var v := iv - 5.2
		_clear(a - 1.0, v - 1.1, iu, iv)
		_wall_u(a, iu, v, [iu - 1.2], Color(0.3, 0.33, 0.35), true)
		_box(a - 0.05, v, 0.0, a + 0.05, iv, 1.0, true, Color(0.3, 0.33, 0.35), &"wall")
		_box(a - 0.05, v, 2.5, a + 0.05, iv, cy - y, true, Color(0.3, 0.33, 0.35), &"wall")
		_box(a - 0.03, v, 1.0, a + 0.03, iv, 2.5, true, STEEL, &"glazing_v")
		_box(a + 0.06, v + 0.06, 0.0, iu, iv, 0.005, false, Color(0.3, 0.3, 0.28), &"floor_tile")
		_zone(&"desk", a + 0.06, 1.0, 2.6, v + 0.2, v + 2.6)
		_zone(&"lockers", iu, -1.0, 2.4, v + 1.7, iv - 0.2)
	# yellow lanes
	for u in [du - 1.45, du + 1.38]:
		_box(u, HALL_V - 2.0, 0.0, u + 0.07, iv - 0.4, 0.006, false, Color(0.62, 0.42, 0.02), &"line")
	var aisle := iv - minf(7.0, iv - TowerFloors.SHAFT_W - 5.0) - 0.8
	for v in [aisle - 0.95, aisle + 0.9]:
		_box(1.0, v, 0.0, iu - 1.0, v + 0.07, 0.006, false, Color(0.62, 0.42, 0.02), &"line")
	# the fork lift and what it was moving, in the front corner left of the door
	if du > 6.5:
		_clear(1.0, iv - 4.4, du - 1.7, iv - 0.3)
		var fu := 2.0 + rng.randf() * 0.8
		_box(fu, iv - 2.6, 0.0, fu + 2.3, iv - 1.4, 2.05, true, Color(0.62, 0.36, 0.02), &"forklift")
		_box(0.2, iv - 4.2, 0.0, 1.3, iv - 3.1, 1.25, true, OAK, &"pallet")
		_box(0.2, iv - 2.8, 0.0, 1.3, iv - 1.7, 0.9, true, OAK, &"pallet")
		if du > 8.5:
			for i in 4:
				var bu := du - 3.2 + 0.72 * (i % 2)
				_box(bu, iv - 3.6 + 0.72 * (i / 2), 0.0, bu + 0.62, iv - 2.98 + 0.72 * (i / 2), 0.92, true, [Color(0.05, 0.16, 0.3), Color(0.4, 0.05, 0.03), Color(0.32, 0.25, 0.04)][(i + k) % 3], &"barrel")
	# racks over the other half of the floor (the street floor keeps the way from the door to the stairs)
	if k > 0 and du - 1.8 - 3.6 > 2.0:
		var rv := HALL_V + 1.3
		while rv + 0.9 < iv - 5.2:
			if rv < aisle + 1.1 and rv + 0.9 > aisle - 1.1:
				rv = aisle + 1.1
				continue
			_clear(3.5, rv - 1.0, du - 1.6, rv + 1.9)
			TowerFloors._shelf(out, 3.6, du - 1.8, rv, rv + 0.9, y, 2.4)
			rv += 3.3
	elif k == 0 and iv > 20.0:
		for i in 3:
			_box(0.25, 12.0 + 1.5 * i, 0.0, 1.35, 13.1 + 1.5 * i, 0.9 + 0.38 * ((i + 1) % 3), true, OAK, &"pallet")
			_box(1.7, 13.4 + 1.5 * i, 0.0, 2.8, 14.5 + 1.5 * i, 0.9 + 0.38 * (i % 3), true, OAK, &"pallet")
	_zone(&"workbench", 0.0, 1.0, 2.6, 6.2, 8.8)
	_zone(&"storage", 0.0, 1.0, 2.6, 9.0, 11.6)
	for u in [iu * 0.3, iu * 0.55, iu * 0.8]:
		for v in [aisle, aisle + 3.4]:
			if v < iv - 1.0:
				_u = 0.0
				_s = 1.0
				_box(u - 0.28, v - 0.28, cy - y - 1.15, u + 0.28, v + 0.28, cy - y, false, Color(0.95, 0.95, 0.85), &"hiball")
