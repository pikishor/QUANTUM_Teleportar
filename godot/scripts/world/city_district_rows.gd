extends "res://scripts/world/city_lantern_row.gd"
## w148-world (docs/sprint/score_w146.md gap 5: "carry LANTERN ROW and terraces into the other three districts with their own set pieces, denser life (sitting, talking, shop
## interiors seen from the street), shown in avenue frames, not just at the spawn"): the DISTRICT ROWS. Every quarter of the core has streets of its own kind:
##   market    SPICE BAZAAR   silk sails draped facade to facade, bead strings, sacks of spice, tea tables; tea house / spice shop / florist
##   foundry   FORGE ROW      steel gantries with chain hooks and hot billets over the road, a pipe bridge, fire drums, crate tables; tool shop / smithy / diner
##   slums     WASH LANE      washing lines, sagging cables with small bulbs, radio barrels, game tables; laundry / barber / noodle bar
##   towers    HALO WALK      light arches and hoops over the road, holo kiosks, glass lounge tables; gallery / arcade / cafe
## A row has overhead pieces on its strings, a gate with its name over the road at both ends, ROOMS (a shop front one can look into: a lit room 1.5 m deep with its counter, shelves
## and things of its trade, a keeper behind the counter), SIT sets (a table and two seats) and TALK sets (something to stand round, two people talking).
##
## Placement is the LANTERN ROW's (`_find`: strings that end in a facade on both sides and stay in the open street), on spans no lantern row uses, PER_DISTRICT rows in each quarter,
## avenues first and spread out. Rooms stand only on the 6 m sidewalks, clear of every door, its lane, its shop windows and the street kit; sets stand on the terrace line (13 m from
## the road centre, off the walkers' band). Built by StreetDetail.build() last, so no placement of the older city moves.
##
## Cost: NO node, NO draw call (the rows ride in the street-detail mesh). Levels: 2 full to FULL m, 1 body to NEAR m (the overhead pieces, the gates and the lit rooms stay readable
## from the avenue), 3 far to FAR m (the two gates only). The solid parts (tables, drums, shop fronts) are shapes of the street-detail body near the hero.
## W148W_OLD=1: none of it (the wave 147 city).

const PER_DISTRICT := 5
const FAR := 300.0
const GATE_NAMES: Array[String] = ["SPICE BAZAAR", "FORGE ROW", "WASH LANE", "HALO WALK"]
const ROOM_W := 5.0
const ROOM_H := 3.1
const ROOM_D := 1.5
const THIN := 0.38                       ## the deepest thin facade piece (a pilaster 0.33, a roll shutter 0.26)
const KitWorld := preload("res://scripts/world/city_kit_world.gd")
const ROOM_FACE := 15.6                  ## a facade nearer to the road centre than this has a 2 m sidewalk: no room for a shop front
const ROOM_NAMES: Array = [["TEA", "SPICES", "FLOWERS"], ["TOOLS", "SMITH", "DINER"], ["LAUNDRY", "BARBER", "NOODLES"], ["GALLERY", "ARCADE", "CAFE"]]
const SET_LAT := 13.0                    ## m from the road centre: the terrace line (StreetDetail.TERRACE_U from the block centre)
const SET_STEP := 4.6
const SIT_X := 0.8                       ## seat distance from the table centre (StreetDetail.SEAT_X: the seat poses are the same)
const TALK_X := 0.95
const SET_R := 1.25

static var rows_on := OS.get_environment("W148W_OLD") != "1"

var rooms := 0
var sit_sets := 0
var talk_sets := 0
var seats: Array[Vector4] = []           ## [x, z, axis, face] as StreetDetail.terrace_seats
var talkers: Array[Vector4] = []         ## the same, for people who stand and talk (two after each other belong together)
var keepers: Array[Vector4] = []         ## the same, behind the counters


## `taken` holds "a_road_span" keys that already carry a row (the lantern rows). `sd` is the StreetDetail (lanes, doors and spacing tests).
func build_rows(layout: CityLayout, buildings: Array, taken: Dictionary, sd: Node3D) -> void:
	items.clear()
	seats.clear()
	talkers.clear()
	keepers.clear()
	rooms = 0
	sit_sets = 0
	talk_sets = 0
	if not rows_on:
		return
	_layout = layout
	_buildings = buildings
	_read_pieces(sd._city)
	var k0 := CityLayout.CORE0
	var cands: Array = [[], [], [], []]
	for a in 2:
		for k in range(k0, k0 + CityLayout.CORE_N + 1):
			for j in range(k0, k0 + CityLayout.CORE_N):
				if taken.has("%d_%d_%d" % [a, k, j]):
					continue
				var m := _span_mid([a, k, j])
				# a road on a district line belongs to the quarter south / east of it; it is left to the lantern rows
				if absf(m.x) < 1.0 or absf(m.y) < 1.0:
					continue
				cands[Districts.at(m.x, m.y)].append([a, k, j, float(_hash(a + 7, k, j) % 1000) * 0.001 + (0.0 if a == 1 else 0.35)])
	for d in 4:
		var list: Array = cands[d]
		list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[3]) < float(y[3]))
		var got: Array[Vector2] = []
		for gap: float in [150.0, 100.0, 60.0]:                         # spread first, then fill up
			for c: Array in list:
				if got.size() >= PER_DISTRICT:
					break
				var mid := _span_mid(c)
				var near := false
				for g in got:
					near = near or g.distance_to(mid) < gap
				if near:
					continue
				var it := _find(int(c[0]), int(c[1]), int(c[2]))
				if it.is_empty():
					continue
				it["seed"] = 0.31 + 0.03 * float(items.size())
				_dress(it, sd)
				_make(it)
				items.append(it)
				got.append(mid)


static var shortcut := true                 ## tests: false = walk every step from the kerb (the same answers)
var walked := 0                             ## tests: steps tried for a facade


## The lantern row's walk outward in 0.25 m steps, begun at the nearest footprint of the block instead of at the kerb: nothing is solid before it. The rows ask this some
## thousands of times while the city starts.
func _facade(a: int, line: float, u: float, sg: float, y: float) -> float:
	var s := CityLayout.ROAD * 0.5 + 0.5
	if shortcut:
		var first := world(a, line, u, sg * s, y)
		var near := INF
		for lot: CityLayout.Lot in _layout.block_lots(first.x, first.z):
			var r := lot.rect
			if u < (r.position.x if a == 0 else r.position.y) or u > (r.end.x if a == 0 else r.end.y):
				continue
			var edge := ((r.position.y if a == 0 else r.position.x) - line) if sg > 0.0 else (line - (r.end.y if a == 0 else r.end.x))
			near = minf(near, edge)
		if near > REACH:
			return INF
		s += floorf(maxf(near - 0.1 - s, 0.0) / 0.25) * 0.25
	while s <= REACH:
		walked += 1
		if _solid(world(a, line, u, sg * s, y)):
			return s
		s += 0.25
	return INF


## Rooms and sets along both sidewalks of the row.
func _dress(it: Dictionary, sd: Node3D) -> void:
	var a: int = it["a"]
	var line: float = it["line"]
	var d: int = it["district"]
	var um: float = (float(it["u0"]) + float(it["u1"])) * 0.5
	var rm: Array = []
	var st: Array = []
	var solid: Array = []
	var n := items.size()
	for sg: float in [-1.0, 1.0]:
		var v := -23.0
		while v <= 23.0:                                                # rooms: as many as the free facades hold
			var u := um + v
			var f := _facade_at(a, line, u, sg)
			if f >= ROOM_FACE and f < 17.5 and _room_ok(it, u, sg, f, sd):
				f -= _cover(a, line, u, sg, f)
				rm.append([u, sg, f, (n + rm.size()) % 3])
				var c := world(a, line, u, sg * (f - ROOM_D * 0.5), 1.5)
				solid.append([c, Vector3(ROOM_W * 0.5, 1.5, ROOM_D * 0.5 - 0.02) if a == 0 else Vector3(ROOM_D * 0.5 - 0.02, 1.5, ROOM_W * 0.5)])
				var kp := world(a, line, u + 0.9, sg * (f - 0.42))
				keepers.append(Vector4(kp.x, kp.z, float(a), -sg))
				v += ROOM_W + 1.2
			else:
				v += 0.8
	for sg: float in [-1.0, 1.0]:
		var v := -22.0 + float(n % 3)
		var q := n + (0 if sg < 0.0 else 1)
		while v <= 22.0:
			var u := um + v
			var p := world(a, line, u, sg * SET_LAT)
			if sd._terrace_ok(_layout, p.x, p.z):
				var talk := q % 5 == 1 or q % 5 == 3
				st.append([u, sg, talk, q % 3])
				sd.reserve(p.x, p.z, SET_R)
				solid.append([p + Vector3(0.0, 0.42, 0.0), Vector3(0.36, 0.42, 0.36)])
				for e: float in [-1.0, 1.0]:
					var sp := world(a, line, u + e * (TALK_X if talk else SIT_X), sg * SET_LAT)
					var seat := Vector4(sp.x, sp.z, float(1 - a), -e)           # along the road: axis 1 faces +-x, axis 0 faces +-z
					if talk:
						talkers.append(seat)
					else:
						seats.append(seat)
				if talk:
					talk_sets += 1
				else:
					sit_sets += 1
				q += 1
				v += SET_STEP
			else:
				v += 0.7                                                  # a door lane, a tree or a sign here: the next free metre
	rooms += rm.size()
	it["rooms"] = rm
	it["sets"] = st
	it["solid"] = solid


func _facade_at(a: int, line: float, u: float, sg: float) -> float:
	var s := _facade(a, line, u, sg, 1.5)
	if s == INF:
		return s
	for i in 10:                                                         # _facade steps by 0.25 m: the wall itself, to 2.5 cm
		if not _solid(world(a, line, u, sg * (s - 0.025), 1.5)):
			break
		s -= 0.025
	return s


## w148: the street kit's facade pieces at the ground (columns, roll shutters, stoops, pilasters, window frames): 8 m cell -> their places. A thin one
## (up to THIN m) gets the room built THIN m further out, over it; at a colonnade, a stoop or a cluster there is no room. (Before: the braces of a roll shutter stood in the back wall of the spice shop.)
var _pieces := {}

func _read_pieces(city: Node) -> void:
	_pieces.clear()
	var kit = city.call(&"street_kit") if city != null and city.has_method(&"street_kit") else null
	if kit == null:
		return
	for pl: Dictionary in kit.placements:
		var w: Vector3 = pl["pos"]
		var kk := int(pl["kind"]) - int(kit.KC_FIRST)
		var thin: bool = kk in [KitWorld.PILASTER, KitWorld.WINDOW, KitWorld.DRESS_FIRST + KitWorld.Dress.SHUTTER]
		if w.y > 2.2 or not (thin or kk in [KitWorld.DRESS_FIRST + KitWorld.Dress.COLONNADE, KitWorld.DRESS_FIRST + KitWorld.Dress.STOOP, KitWorld.DRESS_FIRST + KitWorld.Dress.CLUSTER]):
			continue
		var c := Vector2i(floori(w.x / 8.0), floori(w.z / 8.0))
		var l: PackedVector3Array = _pieces.get(c, PackedVector3Array())
		l.append(Vector3(w.x, 1.0 if thin else 2.0, w.z))
		_pieces[c] = l


## 0 no facade piece within `r` of c, 1 thin ones, 2 one that a room cannot cover.
func _piece_near(c: Vector3, r: float) -> int:
	var worst := 0
	for ix in range(floori((c.x - r) / 8.0), floori((c.x + r) / 8.0) + 1):
		for iz in range(floori((c.z - r) / 8.0), floori((c.z + r) / 8.0) + 1):
			for q: Vector3 in _pieces.get(Vector2i(ix, iz), PackedVector3Array()):
				if maxf(absf(q.x - c.x), absf(q.z - c.z)) < r:
					worst = maxi(worst, int(q.y))
	return worst


## How far a room at `u` stands off its facade to cover the thin pieces there (a few hang in front of the wall itself).
func _cover(a: int, line: float, u: float, sg: float, f: float) -> float:
	var c := world(a, line, u, sg * f)
	var out := 0.0
	for ix in range(floori((c.x - 4.0) / 8.0), floori((c.x + 4.0) / 8.0) + 1):
		for iz in range(floori((c.z - 4.0) / 8.0), floori((c.z + 4.0) / 8.0) + 1):
			for q: Vector3 in _pieces.get(Vector2i(ix, iz), PackedVector3Array()):
				var du := absf((q.x if a == 0 else q.z) - u)
				var before := f - sg * ((q.z if a == 0 else q.x) - line)
				if q.y < 1.5 and du < ROOM_W * 0.5 + 1.1 and absf(before) < 1.0:
					out = maxf(out, before + THIN)
	return out


func _room_ok(it: Dictionary, u: float, sg: float, f: float, sd: Node3D) -> bool:
	var a: int = it["a"]
	var line: float = it["line"]
	var c := world(a, line, u, sg * (f - 0.1))
	if sd.door_near(c, 6.4) or _piece_near(c, ROOM_W * 0.5 + 0.9) == 2:
		return false
	for e: float in [-2.0, 0.0, 2.0]:
		var q := world(a, line, u + e, sg * (f - ROOM_D * 0.5))
		if not sd.front_free(q.x, q.z, 0.95):
			return false
	for e: float in [-1.0, -0.5, 0.5, 1.0]:                              # the wall runs on behind the whole front, bottom and top
		var uu := u + e * (ROOM_W * 0.5 + 0.15)
		if not _solid(world(a, line, uu, sg * (f + 0.3), ROOM_H + 0.5)) or absf(_facade_at(a, line, uu, sg) - f) > 0.03:
			return false
	return true


const SEGMENTS := 3                       ## the rooms and tables of a row come in three stretches of 18 m, each at its own level: only the stretch near the camera is in full detail
const SEG_FULL := 50.0

## The meshes of a row are made when they are first drawn (whole, stretch), not all with the row: all nine of all twenty rows were about a third of the rows' share of the start-up.
func _make(it: Dictionary) -> void:
	var segs: Array = []
	for k in SEGMENTS:
		segs.append([{}, {}])                                             # [full, body]
	it["segs"] = segs


const WHOLE_LEVEL := {"full": 2, "near": 1, "far": 3}


## What hangs over the road, and the gates, as "full", "near" or "far".
static func whole(it: Dictionary, key: String) -> Dictionary:
	if not it.has(key):
		it[key] = row_geo(it, int(WHOLE_LEVEL[key]), -1)
	return it[key]


## The rooms and tables of stretch k: i 0 in full, 1 the body.
static func stretch(it: Dictionary, k: int, i: int) -> Dictionary:
	var sg: Array = (it["segs"] as Array)[k]
	if (sg[i] as Dictionary).is_empty():
		sg[i] = row_geo(it, 2 - i, k)
	return sg[i]


## Every mesh of every row now, and the triangles of each level (tests, look-dev).
func finish_geometry() -> void:
	for it: Dictionary in items:
		var tris := [0, 0]
		for k in SEGMENTS:
			for i in 2:
				tris[i] += int(stretch(it, k, i)["count"]) / 3
		for key: String in WHOLE_LEVEL:
			var lvl := int(WHOLE_LEVEL[key])
			it["tris_" + key] = int(whole(it, key)["count"]) / 3 + (int(tris[2 - lvl]) if lvl < 3 else 0)


static func _segment_of(it: Dictionary, u: float) -> int:
	return clampi(int((u - float(it["u0"])) / maxf(float(it["u1"]) - float(it["u0"]), 1.0) * float(SEGMENTS)), 0, SEGMENTS - 1)


## Is stretch k of the row in full detail for this camera?
static func seg_full(it: Dictionary, k: int, cam: Vector2) -> bool:
	var a: int = it["a"]
	var step := (float(it["u1"]) - float(it["u0"])) / float(SEGMENTS)
	var u := cam.x if a == 0 else cam.y
	var lat := (cam.y if a == 0 else cam.x) - float(it["line"])
	var c := clampf(u, float(it["u0"]) + step * float(k), float(it["u0"]) + step * float(k + 1))
	return Vector2(u - c, lat).length() <= SEG_FULL


# --- meshes --------------------------------------------------------------------------------------------------------------------------------------

## part -1: what hangs over the road and the gates; 0 .. SEGMENTS - 1: the rooms and tables of that stretch.
static func row_geo(it: Dictionary, level: int, part: int) -> Dictionary:
	var d: int = it["district"]
	var p := Kit._pal(d, int(it["road"]) + int(it["span"]))
	var b := MB.new()
	if part < 0 and level != 3:
		var strings: Array = it["strings"]
		for si in strings.size():
			if si == 0 or si == strings.size() - 1:
				continue                                                 # the gates hang there
			match d:
				0: _sail(b, p, it, strings[si], si, level)
				1: _gantry(b, p, it, strings[si], si, level)
				2: _washing(b, p, it, strings[si], si, level)
				_: _halo(b, p, it, strings[si], si, level)
	if part >= 0:
		for r: Array in it["rooms"]:
			if _segment_of(it, float(r[0])) != part:
				continue
			var start := b.verts.size()
			_room(b, p, d, int(r[3]), level)
			b.xform_from(start, _frame(it, float(r[0]), float(r[1]), float(r[2])))
		if level == 2:
			for s: Array in it["sets"]:
				if _segment_of(it, float(s[0])) != part:
					continue
				var start2 := b.verts.size()
				if bool(s[2]):
					_talk_prop(b, p, d, int(s[3]))
				else:
					_sit_set(b, p, d, int(s[3]))
				b.xform_from(start2, _frame(it, float(s[0]), float(s[1]), SET_LAT))
	else:
		_gates(b, p, it, d, level)
	return Kit._flat(b)


## Local frame of something on side `sg` at `u`, `f` m from the road centre: +Z looks at the road, +X along it.
static func _frame(it: Dictionary, u: float, sg: float, f: float) -> Transform3D:
	var o := _pt(it, u, sg * f, 0.0)
	var z := (_pt(it, u, 0.0, 0.0) - o).normalized()
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), o)


static func _lit(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, Kit.EM_GLOW)


static func _flatc(c: Color, k := 1.0) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, 0.0)


## A cloth seen from both sides.
static func _cloth(b: MB, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c: Color) -> void:
	var n := (p1 - p0).cross(p3 - p0).normalized()
	b.quad(p0, p1, p2, p3, n, c)
	b.quad(p0, p1, p2, p3, -n, c)


static func _along(it: Dictionary) -> Vector3:
	return Vector3.RIGHT if int(it["a"]) == 0 else Vector3.BACK


## A level point across the road: the straight line between the two anchors, `drop` m below it.
static func _across(it: Dictionary, st: Array, t: float, drop := 0.0) -> Vector3:
	return _pt(it, float(st[0]), lerpf(float(st[1]), float(st[2]), t), float(st[3]) - drop)


const SILKS: Array[Color] = [Color(0.75, 0.1, 0.16), Color(0.9, 0.42, 0.05), Color(0.85, 0.65, 0.12), Color(0.05, 0.42, 0.42), Color(0.5, 0.1, 0.42)]


## SPICE BAZAAR: two silk sails from facade to facade with a scalloped edge, bead strings with lamps between.
static func _sail(b: MB, p: Kit.Pal, it: Dictionary, st: Array, si: int, level: int) -> void:
	var al := _along(it)
	var segs := 8 if level == 2 else 5
	b.uv2 = Vector2(0.0, 0.85)
	var w := 1.5
	for q in segs:
		var t0 := float(q) / float(segs)
		var t1 := float(q + 1) / float(segs)
		var a0 := _across(it, st, t0, 0.95 * 4.0 * t0 * (1.0 - t0))
		var a1 := _across(it, st, t1, 0.95 * 4.0 * t1 * (1.0 - t1))
		var col := SILKS[(si * 2 + (q / 2 if level == 2 else q)) % SILKS.size()]
		var tilt := Vector3(0.0, 0.28 * (1.0 if si % 2 == 0 else -1.0), 0.0)
		_cloth(b, a0 - al * w - tilt, a1 - al * w - tilt, a1 + al * w + tilt, a0 + al * w + tilt, _flatc(col, 0.8))
		if level == 2:
			for e: float in [-1.0, 1.0]:                               # the scallops
				var m := (a0 + a1) * 0.5 + (al * w + tilt) * e + Vector3(0.0, -0.32, 0.0)
				var c0 := a0 + (al * w + tilt) * e
				var c1 := a1 + (al * w + tilt) * e
				var nn := al * e
				_pennant(b, c0, c1, m, nn, _flatc(SILKS[(si * 2 + q / 2 + 1) % SILKS.size()], 0.9))
				_pennant(b, c1, c0, m, -nn, _flatc(SILKS[(si * 2 + q / 2 + 1) % SILKS.size()], 0.9))
	# hanging glass lamps under the sail
	b.uv2 = Vector2(0.0, 0.3)
	var lamps := 5 if level == 2 else 3
	for q in lamps:
		var t := (float(q) + 0.5) / float(lamps)
		var c := _across(it, st, t, 0.95 * 4.0 * t * (1.0 - t))
		if level == 2:
			b.strut(c, c + Vector3(0.0, -0.4, 0.0), 0.025, _flatc(Color(0.1, 0.07, 0.03)), false)
		var lc := _lit(SILKS[(q + si) % 3] if q % 2 == 0 else p.accent, 0.95)
		b.box(c + Vector3(0.0, -0.62, 0.0), Vector3(0.3, 0.42, 0.3), lc, level == 2)
		if level == 2:
			b.box(c + Vector3(0.0, -0.88, 0.0), Vector3(0.12, 0.12, 0.12), lc, true)


## FORGE ROW: a gantry (two chords and a zigzag) with chain hooks and hot billets; every third is a pipe bridge with warning lamps.
static func _gantry(b: MB, p: Kit.Pal, it: Dictionary, st: Array, si: int, level: int) -> void:
	var steel := p.t(Color(0.13, 0.075, 0.045, 0.0))
	var dark := p.t(Color(0.05, 0.05, 0.055, 0.0))
	b.uv2 = Vector2(0.7, 0.5)
	var a := _across(it, st, 0.0)
	var c := _across(it, st, 1.0)
	c.y = a.y
	if si % 3 == 2:
		for e: float in [-0.34, 0.34]:
			b.strut(a + _along(it) * e, c + _along(it) * e, 0.42, steel if e < 0.0 else dark, false)
		var rings := 6 if level == 2 else 3
		for q in rings:
			var r := a.lerp(c, (float(q) + 0.5) / float(rings))
			b.box(r, Vector3(1.0, 0.56, 0.16) if int(it["a"]) == 1 else Vector3(0.16, 0.56, 1.0), dark, true)
			b.uv2 = Vector2(0.0, 0.3)
			b.box(r + Vector3(0.0, -0.42, 0.0), Vector3(0.24, 0.22, 0.24), _lit(p.accent2, 1.0), true)
			b.uv2 = Vector2(0.7, 0.5)
		return
	var h := Vector3(0.0, 0.8, 0.0)
	b.strut(a, c, 0.2, steel, false)
	b.strut(a + h, c + h, 0.2, steel, false)
	var bays := 8 if level == 2 else 4
	for q in bays:
		var x0 := a.lerp(c, float(q) / float(bays))
		var x1 := a.lerp(c, float(q + 1) / float(bays))
		b.strut(x0 if q % 2 == 0 else x0 + h, x1 + h if q % 2 == 0 else x1, 0.11, steel, false)
		if level == 2 and q % 2 == 0:                                      # hazard plates
			b.box((x0 + x1) * 0.5 + Vector3(0.0, -0.02, 0.0), Vector3(0.24, 0.26, 0.9) if int(it["a"]) == 1 else Vector3(0.9, 0.26, 0.24), _flatc(Color(0.75, 0.5, 0.03)), true)
	for q in 3:                                                         # trolleys: a chain, a hook, a hot billet
		var t := 0.24 + 0.26 * float(q)
		var o := a.lerp(c, t)
		b.box(o + Vector3(0.0, -0.18, 0.0), Vector3(0.5, 0.22, 0.5), dark, level == 2)
		b.strut(o, o + Vector3(0.0, -1.0, 0.0), 0.06, dark, false)
		if (q + si) % 2 == 0:
			b.uv2 = Vector2(0.0, 0.3)
			b.box(o + Vector3(0.0, -1.18, 0.0), Vector3(0.34, 0.34, 1.3) if int(it["a"]) == 0 else Vector3(1.3, 0.34, 0.34), _lit(Color(1.0, 0.33, 0.05), 1.0), true)
			b.uv2 = Vector2(0.7, 0.5)
		else:
			b.box(o + Vector3(0.0, -1.1, 0.0), Vector3(0.3, 0.24, 0.1), _flatc(Color(0.6, 0.42, 0.04)), true)


const LINEN: Array[Color] = [Color(0.62, 0.6, 0.55), Color(0.16, 0.34, 0.5), Color(0.55, 0.16, 0.14), Color(0.16, 0.4, 0.26), Color(0.6, 0.48, 0.18), Color(0.38, 0.38, 0.42)]


## WASH LANE: a washing line full of sheets, shirts and trousers; every third is a tangle of cables with small bulbs.
static func _washing(b: MB, p: Kit.Pal, it: Dictionary, st: Array, si: int, level: int) -> void:
	var cable := p.t(Color(0.05, 0.05, 0.055, 0.0))
	var segs := 8 if level == 2 else 4
	var sag := 0.75
	b.uv2 = Vector2(0.6, 0.5)
	for q in segs:
		var t0 := float(q) / float(segs)
		var t1 := float(q + 1) / float(segs)
		b.strut(_across(it, st, t0, sag * 4.0 * t0 * (1.0 - t0)), _across(it, st, t1, sag * 4.0 * t1 * (1.0 - t1)), 0.04 if level == 2 else 0.06, cable, false)
	if si % 3 == 2:                                                      # cables and bulbs
		for line in (3 if level == 2 else 1):
			var s2 := 1.1 + 0.35 * float(line)
			for q in segs:
				var t0 := float(q) / float(segs)
				var t1 := float(q + 1) / float(segs)
				var off := _along(it) * (0.5 * float(line) - 0.5)
				b.strut(_across(it, st, t0, s2 * 4.0 * t0 * (1.0 - t0)) + off * sin(t0 * PI), _across(it, st, t1, s2 * 4.0 * t1 * (1.0 - t1)) + off * sin(t1 * PI), 0.05, cable, false)
		b.uv2 = Vector2(0.0, 0.3)
		var bulbs := 14 if level == 2 else 7
		for q in bulbs:
			var t := (float(q) + 0.5) / float(bulbs)
			b.box(_across(it, st, t, 1.1 * 4.0 * t * (1.0 - t)) + Vector3(0.0, -0.14, 0.0), Vector3(0.2, 0.24, 0.2), _lit(p.accent if q % 3 == 0 else Color(1.0, 0.72, 0.35), 0.95), level == 2)
		return
	var n := 11
	b.uv2 = Vector2(0.0, 0.9)
	var x := (_across(it, st, 1.0) - _across(it, st, 0.0))
	x.y = 0.0
	var span := x.length()
	x = x / span
	for q in n:
		if level != 2 and q % 2 == 1:
			continue
		var t := (float(q) + 0.7) / (float(n) + 0.4)
		var o := _across(it, st, t, sag * 4.0 * t * (1.0 - t) + 0.02)
		var c := _flatc(LINEN[(q * 5 + si) % LINEN.size()], 0.85)
		var sway := _along(it) * 0.12 * sin(float(q) * 1.7 + float(si))
		var kind := (q + si) % 4
		var hw := span * 0.036
		if kind == 0 or kind == 2:                                        # a sheet
			var l := 1.25 if kind == 0 else 0.8
			_cloth(b, o - x * hw * 1.15, o + x * hw * 1.15, o + x * hw * 1.1 + Vector3(0.0, -l, 0.0) + sway, o - x * hw * 1.1 + Vector3(0.0, -l, 0.0) + sway, c)
		elif kind == 1:                                                  # a shirt: body and two sleeves
			_cloth(b, o - x * 0.3, o + x * 0.3, o + x * 0.28 + Vector3(0.0, -0.85, 0.0) + sway, o - x * 0.28 + Vector3(0.0, -0.85, 0.0) + sway, c)
			if level == 2:
				for e: float in [-1.0, 1.0]:
					_cloth(b, o + x * 0.3 * e, o + x * 0.62 * e + Vector3(0.0, -0.28, 0.0), o + x * 0.5 * e + Vector3(0.0, -0.44, 0.0), o + x * 0.29 * e + Vector3(0.0, -0.26, 0.0), c)
		else:                                                            # trousers
			for e: float in [-1.0, 1.0]:
				_cloth(b, o + x * 0.02 * e, o + x * 0.26 * e, o + x * 0.24 * e + Vector3(0.0, -1.0, 0.0) + sway, o + x * 0.06 * e + Vector3(0.0, -1.0, 0.0) + sway, c)


## HALO WALK: arches of light from facade to facade; between them a hoop hanging over the middle of the road.
static func _halo(b: MB, p: Kit.Pal, it: Dictionary, st: Array, si: int, level: int) -> void:
	var white := p.t(Color(0.3, 0.32, 0.36, 0.0))
	if si % 2 == 1:
		var segs := 12 if level == 2 else 7
		var last := Vector3.ZERO
		for q in segs + 1:
			var ang := PI * float(q) / float(segs)
			var t := 0.5 - 0.5 * cos(ang)
			var o := _across(it, st, t, 1.9 - 2.9 * sin(ang))
			if q > 0:
				b.uv2 = Vector2(0.0, 0.3)
				b.strut(last, o, 0.2, _lit(p.accent if (q / 3) % 2 == 0 else p.accent2, 1.0), false)
				if level == 2:
					b.uv2 = Vector2(0.7, 0.3)
					b.strut(last + Vector3(0.0, 0.24, 0.0), o + Vector3(0.0, 0.24, 0.0), 0.26, white, false)
			last = o
		return
	var mid := _across(it, st, 0.5, 0.7)
	var x := (_across(it, st, 1.0) - _across(it, st, 0.0))
	x.y = 0.0
	x = x.normalized()
	b.uv2 = Vector2(0.6, 0.4)
	for e: float in [0.0, 1.0]:                                          # the two stays
		b.strut(_across(it, st, e), mid + x * (1.5 if e > 0.5 else -1.5) + Vector3(0.0, 0.6, 0.0), 0.05, white, false)
	var n := 12 if level == 2 else 8
	b.uv2 = Vector2(0.0, 0.3)
	for ring in (2 if level == 2 else 1):
		var r := 1.6 - 0.65 * float(ring)
		for q in n:
			var a0 := TAU * float(q) / float(n)
			var a1 := TAU * float(q + 1) / float(n)
			b.strut(mid + (x * cos(a0) + Vector3.UP * sin(a0)) * r * Vector3(1.0, 0.8, 1.0), mid + (x * cos(a1) + Vector3.UP * sin(a1)) * r * Vector3(1.0, 0.8, 1.0), 0.13,
				_lit(p.accent2 if ring == 0 else p.accent, 1.0), false)


## The name over the road at both ends; at level 3 all that is left of the row.
static func _gates(b: MB, p: Kit.Pal, it: Dictionary, d: int, level: int) -> void:
	var strings: Array = it["strings"]
	var al := _along(it)
	var body: Color = [Color(0.35, 0.05, 0.05, 0.0), Color(0.12, 0.07, 0.04, 0.0), Color(0.05, 0.1, 0.09, 0.0), Color(0.14, 0.16, 0.22, 0.0)][d]
	for e in [0, strings.size() - 1]:
		var st: Array = strings[e]
		var c := _across(it, st, 0.5, 0.2)
		var l := _across(it, st, 0.0, 0.2)
		var r := _across(it, st, 1.0, 0.2)
		l.y = c.y
		r.y = c.y
		var x := (r - l).normalized()
		var neon := _lit(p.accent, 1.0)
		b.uv2 = Vector2(0.6, 0.5)
		if level != 3:                                                    # a beam from facade to facade
			b.strut(l + Vector3(0.0, 0.8, 0.0), r + Vector3(0.0, 0.8, 0.0), 0.22, body, false)
		var hw := 4.4
		b.box(c, Vector3(hw * 2.0, 1.5, 0.2) if int(it["a"]) == 1 else Vector3(0.2, 1.5, hw * 2.0), body, true)
		for sg: float in [-1.0, 1.0]:
			var fc := c + al * sg * 0.115
			var rt := Vector3.UP.cross(al * sg).normalized()
			b.uv2 = Vector2(0.0, 0.3)
			if level == 2:
				SD._text(b, GATE_NAMES[d], fc, rt, 0.8, neon)
			else:
				b.quad(fc - rt * 3.6 + Vector3(0, -0.36, 0), fc + rt * 3.6 + Vector3(0, -0.36, 0), fc + rt * 3.6 + Vector3(0, 0.36, 0), fc - rt * 3.6 + Vector3(0, 0.36, 0), al * sg, _lit(p.accent, 0.7))
			for yy: float in [-0.69, 0.61]:
				b.quad(fc - rt * hw + Vector3(0, yy, 0), fc + rt * hw + Vector3(0, yy, 0), fc + rt * hw + Vector3(0, yy + 0.08, 0), fc - rt * hw + Vector3(0, yy + 0.08, 0), al * sg, _lit(p.accent2, 0.9))
		if level == 2:                                                    # the crest: the district's sign on both shoulders
			for sx: float in [-1.0, 1.0]:
				var o := c + x * sx * (hw + 0.5)
				b.uv2 = Vector2(0.0, 0.3)
				b.box(o, Vector3(0.34, 1.9, 0.34), _lit(p.accent2, 0.85), true)


# --- the rooms (local: +Z = the road, x along the facade, y 0 = the sidewalk; the facade is z = 0) -----------------------------------------------

const ROOM_WALLS: Array = [[Color(0.5, 0.22, 0.08), Color(0.42, 0.28, 0.1), Color(0.18, 0.32, 0.16)], [Color(0.24, 0.24, 0.26), Color(0.3, 0.15, 0.08), Color(0.42, 0.3, 0.2)],
	[Color(0.2, 0.36, 0.4), Color(0.4, 0.4, 0.36), Color(0.42, 0.14, 0.08)], [Color(0.5, 0.52, 0.56), Color(0.12, 0.08, 0.26), Color(0.32, 0.26, 0.22)]]


static func _room(b: MB, p: Kit.Pal, d: int, type: int, level: int) -> void:
	var hw := ROOM_W * 0.5
	var z1 := ROOM_D
	var frame := p.t(Color(0.05, 0.05, 0.055, 0.0))
	var wall: Color = ROOM_WALLS[d][type]
	var neon := _lit(p.accent if type % 2 == 0 else p.accent2, 1.0)
	# the shell: roof with a sign band, two cheeks, a low sill, the lit back wall
	b.uv2 = Vector2(0.4, 0.6)
	b.box(Vector3(0.0, ROOM_H - 0.3, (z1 - 2.0 * THIN) * 0.5), Vector3(ROOM_W + 0.2, 0.6, z1 + 2.0 * THIN), frame, true, b.uv2, MB.F_NZ)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * (hw - 0.05), 1.25, (z1 - 2.0 * THIN) * 0.5), Vector3(0.1, 2.5, z1 + 2.0 * THIN), _flatc(wall, 0.8), false, b.uv2, MB.F_NZ)
	b.box(Vector3(0.0, 0.2, z1 - 0.06), Vector3(ROOM_W, 0.4, 0.12), frame, false)
	b.uv2 = Vector2(0.0, 0.7)
	for q in 3:                                                          # lit from the lamp above: bright at the top, dim at the floor
		var y0 := 2.5 * float(q) / 3.0
		b.quad(Vector3(-hw, y0, 0.03), Vector3(hw, y0, 0.03), Vector3(hw, y0 + 0.834, 0.03), Vector3(-hw, y0 + 0.834, 0.03), Vector3.BACK, _lit(wall, [0.1, 0.17, 0.27][q]))
	b.uv2 = Vector2(0.0, 0.3)
	var lamp: Color = [Color(1.0, 0.72, 0.4), Color(1.0, 0.8, 0.55), Color(0.8, 1.0, 0.9), Color(0.85, 0.93, 1.0)][d]
	b.box(Vector3(0.0, 2.44, 0.75), Vector3(ROOM_W - 0.7, 0.07, 0.16), _lit(lamp, 1.0), true, b.uv2, MB.F_TOP)
	if level != 2:                                                       # from the avenue: the lit room, a dark counter, a sign strip
		b.quad(Vector3(-1.5, ROOM_H - 0.5, z1 + 0.01), Vector3(1.5, ROOM_H - 0.5, z1 + 0.01), Vector3(1.5, ROOM_H - 0.12, z1 + 0.01), Vector3(-1.5, ROOM_H - 0.12, z1 + 0.01), Vector3.BACK, neon)
		b.uv2 = Vector2(0.3, 0.6)
		b.box(Vector3(0.6, 0.75, 1.0), Vector3(2.6, 0.7, 0.4), _flatc(wall, 0.4), false, b.uv2, MB.F_NZ)
		b.box(Vector3(-1.5, 1.2, 0.2), Vector3(1.2, 1.9, 0.3), _flatc(p.accent, 0.4), false, b.uv2, MB.F_NZ)
		return
	SD._text(b, String(ROOM_NAMES[d][type]), Vector3(0.0, ROOM_H - 0.31, z1 + 0.012), Vector3.RIGHT, 0.42, neon)
	b.uv2 = Vector2(0.6, 0.4)
	b.quad(Vector3(-hw, 0.02, 0.0), Vector3(hw, 0.02, 0.0), Vector3(hw, 0.02, z1), Vector3(-hw, 0.02, z1), Vector3.UP, _flatc(wall, 0.35))         # the floor
	for sx: float in [-0.5, 0.5]:                                        # mullions
		b.box(Vector3(sx * ROOM_W * 0.62, 1.45, z1 - 0.05), Vector3(0.05, 2.1, 0.05), frame, false)
	# the counter, where the keeper stands behind it
	var top := _flatc(Color(0.36, 0.2, 0.09) if d != 3 else Color(0.5, 0.52, 0.56))
	b.uv2 = Vector2(0.3, 0.5)
	b.box(Vector3(0.9, 0.55, 1.02), Vector3(2.3, 1.0, 0.36), _flatc(wall, 0.55), false)
	b.box(Vector3(0.9, 1.07, 1.02), Vector3(2.45, 0.05, 0.48), top, true)
	_goods(b, p, d * 3 + type)


## What the trade shows: shelves or machines on the left half, small things on the counter (x -2.4 .. -0.4 and the counter at y 1.1).
static func _goods(b: MB, p: Kit.Pal, k: int) -> void:
	var wood := Color(0.2, 0.12, 0.06, 0.0)
	var steel := Color(0.2, 0.21, 0.23, 0.0)
	b.uv2 = Vector2(0.3, 0.55)
	match k:
		0:                                                              # TEA: a wall of tins, a samovar, bowls
			_shelves(b, wood, 4, 6, [Color(0.6, 0.12, 0.08), Color(0.7, 0.5, 0.12), Color(0.1, 0.35, 0.3)], Vector3(0.2, 0.26, 0.2))
			b.uv2 = Vector2(0.9, 0.25)
			b.cylinder(Vector3(1.7, 1.1, 1.0), 0.16, 0.42, 8, Color(0.65, 0.4, 0.1, 0.0), 0.12)
			for q in 3:
				b.cylinder(Vector3(0.1 + 0.32 * float(q), 1.1, 1.05), 0.06, 0.1, 6, Color(0.6, 0.62, 0.6, 0.0), 0.09)
		1:                                                              # SPICES: open cones of colour in bowls, sacks on the floor
			for q in 6:
				var c: Color = [Color(0.8, 0.25, 0.03), Color(0.8, 0.55, 0.05), Color(0.45, 0.08, 0.04), Color(0.3, 0.4, 0.08), Color(0.6, 0.4, 0.2), Color(0.75, 0.12, 0.2)][q]
				var o := Vector3(-2.05 + 0.75 * float(q % 3), 0.62 + 0.55 * float(q / 3), 0.95 - 0.45 * float(q / 3))
				b.box(o + Vector3(0.0, -0.14, 0.0), Vector3(0.7, 0.1, 0.5), wood, false)
				b.cylinder(o + Vector3(0.0, -0.09, 0.0), 0.28, 0.32, 8, _flatc(c), 0.02, false)
			_shelves(b, wood, 2, 7, [Color(0.7, 0.35, 0.05), Color(0.5, 0.1, 0.05), Color(0.35, 0.4, 0.1)], Vector3(0.16, 0.2, 0.16), 1.6)
		2:                                                              # FLOWERS: buckets of blooms on steps
			for q in 9:
				var o := Vector3(-2.1 + 0.62 * float(q % 3), 0.1 + 0.42 * float(q / 3), 1.15 - 0.38 * float(q / 3))
				b.cylinder(o, 0.13, 0.3, 6, steel, 0.17, false)
				b.sphere(o + Vector3(0.0, 0.5, 0.0), Vector3(0.24, 0.22, 0.22), 6, 3, Color(0.08, 0.25, 0.08, 0.0))
				var fc: Color = [Color(0.85, 0.15, 0.3), Color(0.9, 0.7, 0.1), Color(0.75, 0.3, 0.8), Color(0.85, 0.82, 0.75)][(q * 3) % 4]
				for m in 4:
					b.box(o + Vector3(0.15 * cos(float(m) * 1.6 + float(q)), 0.62 + 0.05 * float(m % 2), 0.14 * sin(float(m) * 1.6 + float(q))), Vector3(0.12, 0.1, 0.12), _flatc(fc), false)
		3:                                                              # TOOLS: a board of tools, drawers, a vice
			b.box(Vector3(-1.4, 1.55, 0.09), Vector3(2.0, 1.5, 0.06), Color(0.32, 0.2, 0.06, 0.0), false)
			for q in 10:
				var x := -2.2 + 0.4 * float(q % 5)
				var y := 1.95 if q < 5 else 1.25
				b.box(Vector3(x, y, 0.15), Vector3(0.06, 0.46, 0.05), steel, false)
				b.box(Vector3(x, y + 0.2, 0.16), Vector3(0.2 if q % 2 == 0 else 0.1, 0.1, 0.06), Color(0.55, 0.08, 0.04, 0.0) if q % 3 == 0 else steel, false)
			for q in 6:
				b.box(Vector3(-2.1 + 0.62 * float(q % 3), 0.25 + 0.36 * float(q / 3), 0.35), Vector3(0.58, 0.32, 0.4), Color(0.5, 0.07, 0.03, 0.0), false)
			b.box(Vector3(1.6, 1.22, 1.02), Vector3(0.36, 0.24, 0.18), Color(0.05, 0.14, 0.3, 0.0), true)
		4:                                                              # SMITH: a glowing hearth, an anvil, bars
			b.box(Vector3(-1.5, 0.45, 0.45), Vector3(1.5, 0.9, 0.8), Color(0.12, 0.09, 0.08, 0.0), false)
			b.box(Vector3(-1.5, 1.95, 0.35), Vector3(1.3, 0.9, 0.6), Color(0.1, 0.08, 0.08, 0.0), true)
			b.uv2 = Vector2(0.0, 0.3)
			b.box(Vector3(-1.5, 0.95, 0.5), Vector3(1.1, 0.14, 0.55), Color(0.75, 0.13, 0.01, Kit.EM_GLOW), false)
			b.box(Vector3(-1.75, 1.08, 0.5), Vector3(0.3, 0.16, 0.25), Color(0.95, 0.33, 0.04, Kit.EM_GLOW), false)
			b.uv2 = Vector2(0.8, 0.4)
			b.box(Vector3(-0.6, 0.6, 1.0), Vector3(0.56, 0.16, 0.2), steel, true)
			b.box(Vector3(-0.6, 0.27, 1.0), Vector3(0.26, 0.54, 0.24), Color(0.16, 0.1, 0.05, 0.0), false)
			for q in 5:
				b.box(Vector3(0.4 + 0.3 * float(q), 1.85, 0.1), Vector3(0.05, 0.9, 0.05), steel, false)
		5:                                                              # DINER: a griddle, pans, mugs, a pie case
			_shelves(b, steel, 3, 6, [Color(0.65, 0.62, 0.55), Color(0.6, 0.1, 0.06), Color(0.55, 0.5, 0.2)], Vector3(0.16, 0.16, 0.16), 1.1)
			b.box(Vector3(-1.4, 0.45, 0.6), Vector3(1.9, 0.9, 0.7), steel, false)
			b.uv2 = Vector2(0.0, 0.3)
			b.box(Vector3(-1.4, 0.92, 0.6), Vector3(1.5, 0.03, 0.5), Color(0.9, 0.35, 0.08, Kit.EM_GLOW), false)
			b.box(Vector3(1.5, 1.28, 1.02), Vector3(0.7, 0.34, 0.3), Color(0.9, 0.75, 0.5, Kit.EM_GLOW), true)
		6:                                                              # LAUNDRY: two rows of drum machines, folded linen
			for q in 6:
				var o := Vector3(-2.05 + 0.72 * float(q % 3), 0.42 + 0.84 * float(q / 3), 0.35)
				b.box(o, Vector3(0.68, 0.8, 0.6), Color(0.55, 0.58, 0.6, 0.0), false)
				b.box(o + Vector3(0.0, 0.3, 0.31), Vector3(0.6, 0.12, 0.02), Color(0.12, 0.13, 0.15, 0.0), false)
				b.uv2 = Vector2(0.0, 0.3)
				for m in 6:                                                 # the round door, lit from inside
					var a0 := TAU * float(m) / 6.0
					var a1 := TAU * float(m + 1) / 6.0
					var i0 := b.vertex(o + Vector3(0.0, -0.05, 0.32), Vector3.BACK, _lit(Color(0.35, 0.8, 0.9), 0.8 if q % 2 == 0 else 0.35))
					var i1 := b.vertex(o + Vector3(cos(a1) * 0.24, -0.05 + sin(a1) * 0.24, 0.32), Vector3.BACK, _lit(Color(0.1, 0.3, 0.4), 0.7))
					var i2 := b.vertex(o + Vector3(cos(a0) * 0.24, -0.05 + sin(a0) * 0.24, 0.32), Vector3.BACK, _lit(Color(0.1, 0.3, 0.4), 0.7))
					b.tri(i0, i1, i2)
				b.uv2 = Vector2(0.3, 0.55)
			for q in 4:
				b.box(Vector3(0.3 + 0.42 * float(q), 1.18 + 0.03 * float(q % 2), 1.02), Vector3(0.36, 0.16 + 0.06 * float(q % 2), 0.3), _flatc(LINEN[q], 0.9), false)
		7:                                                              # BARBER: mirrors with lit frames, two chairs, the pole
			for q in 2:
				var x := -2.0 + 1.1 * float(q)
				b.uv2 = Vector2(0.0, 0.3)
				b.box(Vector3(x, 1.65, 0.07), Vector3(0.86, 1.1, 0.04), Color(0.9, 0.85, 0.7, Kit.EM_GLOW), false)
				b.uv2 = Vector2(0.95, 0.08)
				b.box(Vector3(x, 1.65, 0.1), Vector3(0.7, 0.94, 0.04), Color(0.4, 0.5, 0.55, 0.0), false)
				b.uv2 = Vector2(0.3, 0.55)
				b.box(Vector3(x, 0.55, 0.85), Vector3(0.52, 0.12, 0.5), Color(0.5, 0.05, 0.04, 0.0), true)
				b.box(Vector3(x, 0.95, 1.08), Vector3(0.5, 0.7, 0.1), Color(0.5, 0.05, 0.04, 0.0), true)
				b.box(Vector3(x, 0.26, 0.85), Vector3(0.14, 0.5, 0.14), steel, false)
			for q in 6:
				b.box(Vector3(2.62, 1.15 + 0.2 * float(q), ROOM_D + 0.1), Vector3(0.16, 0.2, 0.16), Color(0.8, 0.8, 0.8, Kit.EM_GLOW) if q % 2 == 0 else (Color(0.8, 0.05, 0.05, Kit.EM_GLOW) if q % 4 == 1 else Color(0.05, 0.15, 0.8, Kit.EM_GLOW)), false)
		8:                                                              # NOODLES: pots with steam lamps, stacked bowls, red menu boards
			b.box(Vector3(-1.4, 0.45, 0.6), Vector3(1.9, 0.9, 0.7), steel, false)
			for q in 3:
				b.cylinder(Vector3(-2.0 + 0.6 * float(q), 0.9, 0.6), 0.24, 0.34, 8, Color(0.3, 0.31, 0.33, 0.0))
			b.uv2 = Vector2(0.0, 0.3)
			for q in 5:
				b.box(Vector3(-2.1 + 0.9 * float(q), 2.05, 0.08), Vector3(0.5, 0.66, 0.04), Color(0.75, 0.1, 0.04, Kit.EM_GLOW) if q % 2 == 0 else Color(0.85, 0.6, 0.2, Kit.EM_GLOW), false)
			b.uv2 = Vector2(0.3, 0.55)
			for q in 4:
				b.cylinder(Vector3(0.2 + 0.4 * float(q), 1.1, 1.0), 0.07, 0.2, 6, Color(0.6, 0.6, 0.56, 0.0), 0.13)
		9:                                                              # GALLERY: three glowing pictures, a figure on a plinth
			b.uv2 = Vector2(0.0, 0.3)
			for q in 3:
				var x := -1.95 + 1.45 * float(q)
				b.box(Vector3(x, 1.6, 0.06), Vector3(1.1, 1.2, 0.04), Color(0.02, 0.02, 0.03, 0.0), false)
				for m in 4:
					var ac := p.accent.lerp(p.accent2, float((m + q) % 4) / 3.0)
					b.box(Vector3(x + 0.24 * (float(m) - 1.5), 1.6 + 0.12 * sin(float(m * 2 + q)), 0.09), Vector3(0.18, 0.3 + 0.18 * float((m + q) % 3), 0.03), _lit(ac, 0.9), false)
			b.uv2 = Vector2(0.9, 0.2)
			b.box(Vector3(-1.6, 0.4, 0.95), Vector3(0.4, 0.8, 0.4), Color(0.5, 0.52, 0.55, 0.0), false)
			b.sphere(Vector3(-1.6, 1.12, 0.95), Vector3(0.18, 0.32, 0.18), 6, 4, Color(0.55, 0.6, 0.7, 0.0))
		10:                                                             # ARCADE: a bank of cabinets with bright screens
			for q in 3:
				var x := -2.05 + 0.75 * float(q)
				b.uv2 = Vector2(0.4, 0.4)
				b.box(Vector3(x, 0.9, 0.35), Vector3(0.66, 1.8, 0.6), _flatc([Color(0.4, 0.04, 0.3), Color(0.04, 0.2, 0.45), Color(0.3, 0.3, 0.05)][q]), false)
				b.uv2 = Vector2(0.0, 0.3)
				b.box(Vector3(x, 1.25, 0.67), Vector3(0.52, 0.42, 0.03), _lit([p.accent, Color(1.0, 0.3, 0.7), Color(0.4, 1.0, 0.4)][q], 1.0), false)
				b.box(Vector3(x, 1.68, 0.67), Vector3(0.6, 0.16, 0.03), _lit([Color(1.0, 0.8, 0.2), p.accent, p.accent2][q], 1.0), false)
				b.uv2 = Vector2(0.4, 0.4)
				b.box(Vector3(x, 0.92, 0.75), Vector3(0.6, 0.08, 0.26), _flatc(Color(0.05, 0.05, 0.06)), true)
			b.uv2 = Vector2(0.0, 0.3)
			for q in 4:
				b.box(Vector3(0.3 + 0.5 * float(q), 1.9, 0.08), Vector3(0.34, 0.34, 0.03), _lit(p.accent if q % 2 == 0 else Color(1.0, 0.3, 0.7), 0.9), false)
		_:                                                              # CAFE: a coffee machine, cups, cakes under glass, a chalk board
			_shelves(b, wood, 3, 6, [Color(0.6, 0.58, 0.52), Color(0.3, 0.16, 0.08), Color(0.1, 0.25, 0.4)], Vector3(0.16, 0.22, 0.16))
			b.uv2 = Vector2(0.9, 0.2)
			b.box(Vector3(1.65, 1.32, 1.0), Vector3(0.62, 0.44, 0.34), Color(0.5, 0.52, 0.55, 0.0), true)
			b.uv2 = Vector2(0.0, 0.3)
			b.box(Vector3(0.45, 1.24, 1.04), Vector3(0.8, 0.26, 0.28), Color(0.9, 0.72, 0.45, Kit.EM_GLOW), true)
			b.uv2 = Vector2(0.1, 0.9)
			b.box(Vector3(0.9, 1.95, 0.07), Vector3(1.8, 0.7, 0.04), Color(0.02, 0.05, 0.04, 0.0), false)
			for q in 4:
				b.box(Vector3(0.6 + 0.1 * float(q % 2), 2.15 - 0.14 * float(q), 0.1), Vector3(0.9 - 0.15 * float(q % 3), 0.05, 0.01), Color(0.6, 0.6, 0.55, 0.0), false)


## Shelves on the left half of the back wall from y0 up: rows x cols of things in `cols_in` colours.
static func _shelves(b: MB, board: Color, rows_n: int, cols_n: int, cols_in: Array, size: Vector3, y0 := 0.5) -> void:
	var gap := (2.4 - y0) / float(rows_n)
	for r in rows_n:
		var y := y0 + gap * float(r)
		b.box(Vector3(-1.4, y, 0.2), Vector3(2.0, 0.04, 0.32), board, true)
		for q in cols_n:
			if (r * 7 + q * 3) % 8 == 5:
				continue
			var c: Color = cols_in[(r + q * 2) % cols_in.size()]
			var h := size.y * (0.75 + 0.25 * float((q + r) % 2))
			b.box(Vector3(-2.28 + 1.76 * float(q) / float(maxi(cols_n - 1, 1)), y + 0.02 + h * 0.5, 0.2), Vector3(size.x, h, size.z), _flatc(c, 0.8), false)


# --- things on the sidewalk (local: +Z = the road, the people sit / stand at x +-SIT_X / +-TALK_X) --------------------------------------------

static func _sit_set(b: MB, p: Kit.Pal, d: int, v: int) -> void:
	var wood := Color(0.24, 0.14, 0.07, 0.0)
	var steel := p.t(Color(0.09, 0.09, 0.1, 0.0))
	b.uv2 = Vector2(0.3, 0.6)
	match d:
		0:                                                              # a brass tea table, cushioned stools, a lamp
			b.cylinder(Vector3.ZERO, 0.1, 0.6, 6, Color(0.5, 0.3, 0.07, 0.0), 0.06, false)
			b.cylinder(Vector3(0.0, 0.6, 0.0), 0.4, 0.05, 10, Color(0.6, 0.38, 0.1, 0.0))
			b.cylinder(Vector3(0.1, 0.65, 0.05), 0.07, 0.2, 6, Color(0.55, 0.34, 0.08, 0.0), 0.04)
			b.box(Vector3(-0.14, 0.7, -0.08), Vector3(0.07, 0.08, 0.07), Color(0.6, 0.6, 0.55, 0.0), false)
		1:                                                              # a cable reel as a table, steel drums as stools
			b.cylinder(Vector3.ZERO, 0.4, 0.08, 10, wood)
			b.cylinder(Vector3(0.0, 0.08, 0.0), 0.2, 0.56, 8, wood, -1.0, false)
			b.cylinder(Vector3(0.0, 0.64, 0.0), 0.42, 0.08, 10, wood)
			b.box(Vector3(0.1, 0.8, 0.1), Vector3(0.1, 0.16, 0.1), Color(0.55, 0.08, 0.04, 0.0), false)
			b.box(Vector3(-0.12, 0.76, -0.1), Vector3(0.24, 0.06, 0.16), Color(0.5, 0.42, 0.25, 0.0), false)
		2:                                                              # a board game on a crate, plastic stools, a patched umbrella
			b.box(Vector3(0.0, 0.34, 0.0), Vector3(0.62, 0.66, 0.62), wood, false)
			b.box(Vector3(0.0, 0.7, 0.0), Vector3(0.72, 0.05, 0.72), Color(0.45, 0.4, 0.28, 0.0), true)
			for q in 6:
				b.box(Vector3(-0.2 + 0.2 * float(q % 3), 0.74, -0.1 + 0.2 * float(q / 3)), Vector3(0.09, 0.04, 0.09), Color(0.05, 0.05, 0.05, 0.0) if q % 2 == 0 else Color(0.6, 0.08, 0.05, 0.0), false)
		_:                                                              # a glass table with a lit foot
			b.uv2 = Vector2(0.0, 0.3)
			b.cylinder(Vector3.ZERO, 0.14, 0.62, 8, _lit(p.accent, 0.7), 0.08, false)
			b.uv2 = Vector2(0.9, 0.08)
			b.cylinder(Vector3(0.0, 0.64, 0.0), 0.44, 0.04, 12, Color(0.35, 0.5, 0.6, 0.0), -1.0, true, true)
	var seat: Color = [Color(0.6, 0.08, 0.14, 0.0), Color(0.16, 0.1, 0.07, 0.0), [Color(0.6, 0.06, 0.05, 0.0), Color(0.05, 0.3, 0.5, 0.0), Color(0.6, 0.45, 0.05, 0.0)][v % 3], Color(0.5, 0.53, 0.58, 0.0)][d]
	b.uv2 = Vector2(0.2, 0.7)
	for e: float in [-1.0, 1.0]:
		if d == 3:                                                       # a moulded lounge chair
			b.box(Vector3(e * SIT_X, 0.4, 0.0), Vector3(0.5, 0.12, 0.54), seat, true)
			b.box(Vector3(e * (SIT_X + 0.26), 0.72, 0.0), Vector3(0.08, 0.66, 0.54), seat, true)
			b.box(Vector3(e * SIT_X, 0.17, 0.0), Vector3(0.12, 0.34, 0.12), steel, false)
		elif d == 2:
			b.cylinder(Vector3(e * SIT_X, 0.0, 0.0), 0.2, 0.44, 6, seat, 0.15)
		else:
			b.cylinder(Vector3(e * SIT_X, 0.0, 0.0), 0.2, 0.42, 8, steel if d == 1 else wood, -1.0, false)
			b.cylinder(Vector3(e * SIT_X, 0.4, 0.0), 0.22, 0.07, 8, seat)
	if d == 0 or d == 2:                                                 # a tall lamp / a patched umbrella over the table
		b.uv2 = Vector2(0.5, 0.5)
		b.box(Vector3(0.0, 1.45, -0.5), Vector3(0.05, 2.1 if d == 2 else 2.4, 0.05), steel, false)
		if d == 2 and not DaylightW149.old():                                    # w149: the patched umbrella is a curved one with a ragged edge
			StreetShapesW149.parasol(b, Vector3(0.0, 0.5, -0.3), 1.1, 2.28, 2.74, _flatc(LINEN[v % LINEN.size()], 0.8), _flatc(LINEN[(v + 2) % LINEN.size()], 0.8), steel)
		elif d == 2:
			for q in 6:
				var a0 := TAU * float(q) / 6.0
				var a1 := TAU * float(q + 1) / 6.0
				var apex := Vector3(0.0, 2.72, -0.3)
				var e0 := Vector3(cos(a0) * 1.1, 2.28, -0.3 + sin(a0) * 1.0)
				var e1 := Vector3(cos(a1) * 1.1, 2.28, -0.3 + sin(a1) * 1.0)
				var n := (e1 - apex).cross(e0 - apex).normalized()
				n = n if n.y > 0.0 else -n
				var c := _flatc(LINEN[(q + v) % LINEN.size()], 0.8)
				_pennant(b, apex, e0, e1, n, c)
				_pennant(b, apex, e1, e0, -n, c)
		else:
			b.uv2 = Vector2(0.0, 0.3)
			b.cylinder(Vector3(0.0, 2.3, -0.5), 0.1, 0.4, 6, _lit(Color(1.0, 0.55, 0.15), 1.0), 0.22, true, true)


static func _talk_prop(b: MB, p: Kit.Pal, d: int, v: int) -> void:
	var steel := p.t(Color(0.09, 0.09, 0.1, 0.0))
	b.uv2 = Vector2(0.4, 0.7)
	match d:
		0:                                                              # open sacks of spice round a scale
			for q in 4:
				var o := Vector3(0.26 * (1.0 if q % 2 == 0 else -1.0), 0.0, 0.26 * (1.0 if q < 2 else -1.0))
				b.cylinder(o, 0.2, 0.5 + 0.08 * float(q % 3), 7, Color(0.42, 0.32, 0.18, 0.0), 0.24, false)
				b.cylinder(o + Vector3(0.0, 0.46 + 0.08 * float(q % 3), 0.0), 0.22, 0.2, 7, _flatc([Color(0.8, 0.3, 0.03), Color(0.8, 0.6, 0.06), Color(0.5, 0.07, 0.05), Color(0.3, 0.42, 0.1)][(q + v) % 4]), 0.03, false)
		1:                                                              # a fire drum
			b.cylinder(Vector3.ZERO, 0.32, 0.85, 9, Color(0.16, 0.07, 0.03, 0.0), -1.0, false)
			b.box(Vector3(0.0, 0.3, 0.0), Vector3(0.66, 0.05, 0.66), steel, false)
			b.uv2 = Vector2(0.0, 0.3)
			b.cylinder(Vector3(0.0, 0.8, 0.0), 0.29, 0.03, 9, Color(1.0, 0.35, 0.04, Kit.EM_GLOW))
			for q in 5:                                                     # flames
				var a := TAU * float(q) / 5.0
				b.cylinder(Vector3(cos(a) * 0.14, 0.82, sin(a) * 0.14), 0.09, 0.3 + 0.14 * float(q % 3), 4, Color(0.95, 0.24 + 0.1 * float(q % 2), 0.02, Kit.EM_GLOW), 0.0, false)
			b.box(Vector3(0.0, 0.4, 0.33), Vector3(0.12, 0.12, 0.02), Color(1.0, 0.4, 0.05, Kit.EM_GLOW), false)
		2:                                                              # a barrel with a radio and bottles
			b.cylinder(Vector3.ZERO, 0.3, 0.86, 9, Color(0.06, 0.18, 0.28, 0.0))
			b.box(Vector3(0.0, 1.0, 0.0), Vector3(0.44, 0.26, 0.16), Color(0.35, 0.08, 0.05, 0.0), false)
			b.strut(Vector3(0.18, 1.12, 0.0), Vector3(0.34, 1.6, 0.0), 0.02, steel)
			b.uv2 = Vector2(0.0, 0.3)
			b.box(Vector3(0.0, 1.04, 0.09), Vector3(0.24, 0.06, 0.01), _lit(p.accent, 1.0), false)
		_:                                                              # a holo kiosk: a lit globe over a plinth
			b.cylinder(Vector3.ZERO, 0.3, 0.8, 8, Color(0.36, 0.39, 0.45, 0.0), 0.18)
			b.uv2 = Vector2(0.0, 0.3)
			b.cylinder(Vector3(0.0, 0.8, 0.0), 0.2, 0.03, 8, _lit(p.accent, 1.0))
			b.sphere(Vector3(0.0, 1.25, 0.0), Vector3(0.24, 0.24, 0.24), 8, 5, _lit(p.accent2 if v % 2 == 0 else p.accent, 0.85))
			for q in 8:
				var a0 := TAU * float(q) / 8.0
				var a1 := TAU * float(q + 1) / 8.0
				b.strut(Vector3(cos(a0) * 0.38, 1.25 + 0.1 * sin(a0), sin(a0) * 0.38), Vector3(cos(a1) * 0.38, 1.25 + 0.1 * sin(a1), sin(a1) * 0.38), 0.03, _lit(p.accent, 1.0), false)


# --- the window -----------------------------------------------------------------------------------------------------------------------------------

## 2 full, 1 body, 3 the gates only, 0 nothing, for a camera at (x, z).
## The body level (rooms, sails, washing) is for a camera on the row's own avenue, near it or above the street: from the next avenue there are buildings in between and only the gates at the
## crossings can be seen. The camera at ground level pays for what it can see.
static var eye_y := 0.0                  ## the camera's height (StreetDetail sets it)
const OVER := 14.0
const OWN_AVENUE := 24.0
const AROUND := 75.0

## A number that changes when any part of the row changes its level.
static func row_sig(it: Dictionary, cam: Vector2) -> int:
	var n := row_level(it, cam)
	if n == 2:
		for k in SEGMENTS:
			n = n * 2 + (1 if seg_full(it, k, cam) else 0)
	return n


static func row_level(it: Dictionary, cam: Vector2) -> int:
	var lvl := level_at(it, cam)
	if lvl == 1 and eye_y < OVER:
		var a: int = it["a"]
		var lat := absf((cam.y if a == 0 else cam.x) - float(it["line"]))
		var u := cam.x if a == 0 else cam.y
		if lat > OWN_AVENUE and Vector2(maxf(maxf(float(it["u0"]) - u, u - float(it["u1"])), 0.0), lat).length() > AROUND:
			return 3
	if lvl != 0:
		return lvl
	return 3 if cam.distance_to(Vector2((it["mid"] as Vector3).x, (it["mid"] as Vector3).z)) <= FAR else 0


## As LanternRow.append; returns [triangles, full, body, far].
static func append_rows(items_in: Array, cam: Vector2, everything: bool, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		col: PackedColorArray, sd: PackedFloat32Array) -> Array:
	var out := [0, 0, 0, 0]
	for it: Dictionary in items_in:
		var lvl := 2 if everything else row_level(it, cam)
		if lvl == 0:
			continue
		var gs: Array = [whole(it, ["", "near", "full", "far"][lvl])]
		if lvl != 3:
			for k in SEGMENTS:
				gs.append(stretch(it, k, 0 if everything or (lvl == 2 and seg_full(it, k, cam)) else 1))
		for g: Dictionary in gs:
			if int(g["count"]) == 0:
				continue
			v.append_array(Transform3D(Basis.IDENTITY, it["pos"]) * (g["v"] as PackedVector3Array))
			nr.append_array(g["n"])
			uv.append_array(g["uv"])
			uv2.append_array(g["uv2"])
			col.append_array(g["c"])
			var ss := PackedFloat32Array()
			ss.resize(int(g["count"]))
			ss.fill(float(it["seed"]))
			sd.append_array(ss)
			out[0] = int(out[0]) + int(g["count"]) / 3
		out[[0, 2, 1, 3][lvl]] = int(out[[0, 2, 1, 3][lvl]]) + 1
	return out
