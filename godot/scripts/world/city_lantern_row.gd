extends RefCounted
## w146-world-hero: LANTERN ROW, the second set-piece type of the core city (docs/sprint/score_w145.md gap 1: "add a second district or set-piece type, denser sidewalk life").
## Night-market streets: strings of paper lanterns and festival bunting hung facade to facade across the road, 5.5 to 7.5 m over the traffic (under the SKYWAY decks, over every
## truck and bus), and a NIGHT MARKET banner over the road at both ends of the row. The market street next to the spawn (the road z = 0, x -80..0, where the street stalls stand) and
## the avenue x = 0 the plain walk frames look down always carry a row; more core spans by a stable hash, at most COUNT rows.
##
## Placement (`build`, deterministic, from the layout alone): a string needs a solid facade on BOTH sides of the road at its anchor height within REACH m of the road centre
## (BM.contains, the test of City.is_inside_building; the open walk-in lots are never used); a span keeps its row when at least MIN_STRINGS strings found their facades.
##
## Cost (paid inside the budget): NO node and NO draw call: the rows ride in the street-detail window mesh (street_detail.gd `lanterns`, its one draw call), with three levels:
## full detail (12-segment cables, every lantern with its cap, the bunting, the lettered banners) within FULL m of the camera, a body (4-segment cables, every second lantern, a
## plain lit banner) to NEAR m, nothing beyond (thin cables are under a pixel there). No physics (cables and paper overhead; nothing to stand on).
## W146L_OLD=1: no lantern rows (the wave 145 city).

const MB := preload("res://scripts/world/mesh_builder.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const Kit := preload("res://scripts/world/city_kit.gd")
const Districts := preload("res://scripts/world/city_districts.gd")
const SD := preload("res://scripts/world/street_detail.gd")

const COUNT := 14
const SPACING := 7.0                     ## metres between two strings along the road
const END_CLEAR := 13.0                  ## metres kept clear of the junction centre lines (signals, wires, the turning trucks)
const ANCHOR_Y := 7.2                    ## anchor height on the facades (varies +-0.35 per string)
const SAG := 1.35                        ## metres the middle of a string hangs below its anchors (lowest lantern bottom ~ 5.1 m: over a bus roof of 3.6 m)
const REACH := 18.0                      ## a facade farther than this from the road centre line holds no string
const MIN_STRINGS := 4
const FULL := 56.0                       ## full detail within this many metres of the camera (a lantern of 0.36 m is ~1 px of a 390 px phone frame at ~90 m)
const NEAR := 190.0                      ## the body to here, then nothing
const HASH_CHANCE := 220                 ## per mille of the other core spans that may carry a row
## [a, road index, span index]: a = 0 the road runs along x (z = road centre), a = 1 along z. The market street next to the spawn (z = 0, x -80..0, StreetVendors.FORCED) and the
## two spans of the avenue x = 0 that the plain walk / avenue frames look down (z -80..0 and 0..80).
const FORCED: Array = [[0, 13, 12], [1, 13, 12], [1, 13, 13]]

static var on := OS.get_environment("W146L_OLD") != "1"

## {a, line, u0, u1, mid: Vector3, pos: Vector3 (the origin of the geometry: road centre at the row's middle, y 0), district, seed, strings: Array of [u, s_lo, s_hi, y],
##  full / near: geo, tris_full, tris_near}
var items: Array[Dictionary] = []
var _layout: CityLayout
var _buildings: Array = []


static func _hash(a: int, k: int, j: int) -> int:
	var h := (a * 73856093) ^ (k * 19349663) ^ (j * 83492791) ^ 0x5bd1e995
	h = (h ^ (h >> 13)) * 0x2c1b3c6d
	h = h ^ (h >> 15)
	return h & 0x7fffffff


func build(layout: CityLayout, buildings: Array) -> void:
	items.clear()
	if not on:
		return
	_layout = layout
	_buildings = buildings
	var cands: Array = []
	for f: Array in FORCED:
		cands.append([int(f[0]), int(f[1]), int(f[2]), true])
	var k0 := CityLayout.CORE0
	for a in 2:
		for k in range(k0, k0 + CityLayout.CORE_N + 1):              # the core roads (their centre lines at -320 .. 320)
			for j in range(k0, k0 + CityLayout.CORE_N):
				if _hash(a, k, j) % 1000 < HASH_CHANCE:
					cands.append([a, k, j, false])
	var centre := Vector2(Game.SPAWN.x, Game.SPAWN.z)
	cands.sort_custom(func(x: Array, y: Array) -> bool:
		if bool(x[3]) != bool(y[3]):
			return bool(x[3])
		return _span_mid(x).distance_to(centre) < _span_mid(y).distance_to(centre))
	var used := {}
	for c: Array in cands:
		if items.size() >= COUNT:
			break
		var key := "%d_%d_%d" % [c[0], c[1], c[2]]
		if used.has(key):
			continue
		used[key] = true
		var it := _fit(int(c[0]), int(c[1]), int(c[2]))
		if it.is_empty():
			continue
		it["forced"] = bool(c[3])
		items.append(it)


static func _span_mid(c: Array) -> Vector2:
	var line := CityLayout.road_center(int(c[1]))
	var u := CityLayout.road_center(int(c[2])) + CityLayout.PITCH * 0.5
	return Vector2(u, line) if int(c[0]) == 0 else Vector2(line, u)


## World point of road-local (u along the road, s across it from the centre line, y).
static func world(a: int, line: float, u: float, s: float, y := 0.0) -> Vector3:
	return Vector3(u, y, line + s) if a == 0 else Vector3(line + s, y, u)


func _solid(p: Vector3) -> bool:
	var lot := _layout.lot_at(p.x, p.z)
	if lot == null or lot.index == ShopFronts.open_lot or lot.index == TowerFloors.open_lot:
		return false
	if lot.index >= _buildings.size():
		return false
	var b = _buildings[lot.index]
	return BM.contains(b.cls, p.x - lot.cx, p.y, p.z - lot.cz, lot.w, lot.d, lot.h)


## The facade distance from the road centre on side `sg` at (u, y), INF when none within REACH.
func _facade(a: int, line: float, u: float, sg: float, y: float) -> float:
	var s := CityLayout.ROAD * 0.5 + 0.5
	while s <= REACH:
		if _solid(world(a, line, u, sg * s, y)):
			return s
		s += 0.25
	return INF


func _fit(a: int, k: int, j: int) -> Dictionary:
	var it := _find(a, k, j)
	if it.is_empty():
		return it
	it["full"] = make_geo(it, 2)
	it["near"] = make_geo(it, 1)
	it["tris_full"] = int((it["full"] as Dictionary)["count"]) / 3
	it["tris_near"] = int((it["near"] as Dictionary)["count"]) / 3
	return it


## The row a span can carry (its strings, no geometry yet), {} when too few strings find their facades.
func _find(a: int, k: int, j: int) -> Dictionary:
	var line := CityLayout.road_center(k)
	var u0 := CityLayout.road_center(j) + END_CLEAR
	var u1 := CityLayout.road_center(j + 1) - END_CLEAR
	if absf(line) > CityLayout.CORE_HALF + 0.1 or u0 < -CityLayout.CORE_HALF or u1 > CityLayout.CORE_HALF:
		return {}
	var strings: Array = []
	var n := int(floorf((u1 - u0) / SPACING))
	for q in n + 1:
		var u := u0 + (u1 - u0) * float(q) / float(maxi(n, 1))
		var y := ANCHOR_Y + 0.35 * sin(float(q) * 2.1 + float(k + j))
		var lo := _facade(a, line, u, -1.0, y)
		var hi := _facade(a, line, u, 1.0, y)
		if lo == INF or hi == INF:
			continue
		var cand := [u, -lo, hi, y]
		var clear := true
		for t10 in range(1, 20):                                  # the sagging curve stays in the open street (a podium or an awning box below the anchors)
			var tt := float(t10) / 20.0
			var sp := world(a, line, u, lerpf(-lo, hi, tt), y - SAG * 4.0 * tt * (1.0 - tt))
			if _solid(sp) or _solid(sp + Vector3(0.0, -0.6, 0.0)):
				clear = false
				break
		if clear:
			strings.append(cand)
	if strings.size() < MIN_STRINGS:
		return {}
	var um := (u0 + u1) * 0.5
	var pos := world(a, line, um, 0.0)
	var d := Districts.at(pos.x, pos.z)
	var it := {"a": a, "line": line, "u0": u0, "u1": u1, "mid": pos, "pos": pos, "district": d, "seed": 0.37 + 0.05 * float(items.size()), "strings": strings,
		"road": k, "span": j}
	return it


# --- meshes (local = world axes, origin at the item's `pos`) ------------------------------------------------------------------------------------

const LANTERN_COLS: Array[Color] = [Color(1.0, 0.22, 0.12), Color(1.0, 0.55, 0.12), Color(1.0, 0.82, 0.35), Color(0.95, 0.3, 0.55)]
const FLAG_COLS: Array[Color] = [Color(0.85, 0.12, 0.1), Color(0.95, 0.75, 0.1), Color(0.1, 0.55, 0.85), Color(0.15, 0.7, 0.35), Color(0.9, 0.35, 0.75)]


static func _pt(it: Dictionary, u: float, s: float, y: float) -> Vector3:
	return world(int(it["a"]), float(it["line"]), u, s, y) - (it["pos"] as Vector3)


## The point at t (0..1) along string `st` (its sagging curve).
static func string_point(it: Dictionary, st: Array, t: float) -> Vector3:
	var s: float = lerpf(float(st[1]), float(st[2]), t)
	var y: float = float(st[3]) - SAG * 4.0 * t * (1.0 - t)
	return _pt(it, float(st[0]), s, y)


## Geometry of one row at `level`: 2 full, 1 body.
static func make_geo(it: Dictionary, level: int) -> Dictionary:
	var d: int = it["district"]
	var p := Kit._pal(d, int(it["road"]) + int(it["span"]))
	var b := MB.new()
	var cable := p.t(Color(0.05, 0.05, 0.055, 0.0))
	var strings: Array = it["strings"]
	var segs := 8 if level >= 2 else 3
	for si in strings.size():
		var st: Array = strings[si]
		b.uv2 = Vector2(0.6, 0.5)
		for q in segs:                                                    # the sagging cable
			b.strut(string_point(it, st, float(q) / float(segs)), string_point(it, st, float(q + 1) / float(segs)), 0.04 if level >= 2 else 0.07, cable, false)
		if level >= 2:
			for e in [0.0, 1.0]:                                          # wall brackets
				var ep := string_point(it, st, e)
				b.box(ep + Vector3(0.0, -0.05, 0.0), Vector3(0.22, 0.1, 0.22), cable, false)
		var bunting := level >= 2 and si % 3 == 1
		var count := 10
		for q in count:
			var t := (float(q) + 0.5) / float(count)
			var c := string_point(it, st, t)
			if bunting:                                                   # festival bunting: a pennant per 1/10 of the string, both faces
				var c2 := string_point(it, st, minf(t + 0.05, 1.0))
				var col: Color = FLAG_COLS[(q + si) % FLAG_COLS.size()]
				col = Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.0)
				var tip := (c + c2) * 0.5 + Vector3(0.0, -0.42, 0.0)
				var nrm := (c2 - c).cross(tip - c).normalized()
				b.uv2 = Vector2(0.0, 0.85)
				_pennant(b, c, c2, tip, nrm, col)
				_pennant(b, c2, c, tip, -nrm, col)
				continue
			if level < 2 and q % 2 == 1:
				continue
			var lc: Color = LANTERN_COLS[(q * 3 + si) % LANTERN_COLS.size()]
			if (q + si) % 5 == 0:
				lc = p.glow(1.0, q % 2 == 0)                              # the district's neon among the paper
			b.uv2 = Vector2(0.0, 0.3)
			var lp := c + Vector3(0.0, -0.36, 0.0)
			b.box(lp, Vector3(0.36, 0.46, 0.36), Color(lc.r * 0.6, lc.g * 0.6, lc.b * 0.6, Kit.EM_GLOW), level >= 2, b.uv2, MB.F_TOP)       # the paper body, lit from inside (its top is under the cap)
			if level >= 2:
				b.uv2 = Vector2(0.6, 0.5)
				b.box(lp + Vector3(0.0, 0.26, 0.0), Vector3(0.3, 0.06, 0.3), cable, false)        # the cap, hung on the cable
	# NIGHT MARKET banners over the road at both ends of the row: a lit board on two hangers below the end strings
	for e in [0, strings.size() - 1]:
		var st2: Array = strings[e]
		var mid := string_point(it, st2, 0.5)
		var across := (string_point(it, st2, 0.6) - string_point(it, st2, 0.4))
		across.y = 0.0
		across = across.normalized()
		var bc := mid + Vector3(0.0, -0.75, 0.0)
		var board_size := Vector3(6.4, 1.15, 0.12) if int(it["a"]) == 1 else Vector3(0.12, 1.15, 6.4)
		b.uv2 = Vector2(0.6, 0.5)
		b.box(bc, board_size, cable, true)
		for hx in [-2.6, 2.6]:
			b.strut(bc + across * hx + Vector3(0.0, 0.55, 0.0), mid + across * hx + Vector3(0.0, 0.15, 0.0), 0.03, cable, false)
		var neon := p.glow(1.0, e != 0)
		var fwd := across.cross(Vector3.UP).normalized()                 # the board's faces look along the road
		b.uv2 = Vector2(0.0, 0.3)
		var out_sg := 1.0 if (bc + fwd).distance_to(Vector3.ZERO) > bc.distance_to(Vector3.ZERO) else -1.0      # the face that looks out of the row (the one seen on the way in)
		for sg in [-1.0, 1.0]:
			if level >= 2 and sg != out_sg:
				b.quad(bc + fwd * sg * 0.07 - across * 2.9 + Vector3(0, -0.4, 0), bc + fwd * sg * 0.07 + across * 2.9 + Vector3(0, -0.4, 0),
					bc + fwd * sg * 0.07 + across * 2.9 + Vector3(0, 0.4, 0), bc + fwd * sg * 0.07 - across * 2.9 + Vector3(0, 0.4, 0), fwd * sg,
					Color(neon.r * 0.8, neon.g * 0.8, neon.b * 0.8, Kit.EM_GLOW))
				continue
			var fc: Vector3 = bc + fwd * sg * 0.07
			var r: Vector3 = across * -sg
			if level >= 2:
				SD._text(b, "NIGHT MARKET", fc + fwd * sg * 0.005, r, 0.62, Color(neon.r, neon.g, neon.b, Kit.EM_GLOW))
				var rim := Color(0.6, 0.36, 0.12, Kit.EM_GLOW)
				b.quad(fc - r * 3.1 + Vector3(0, -0.52, 0), fc + r * 3.1 + Vector3(0, -0.52, 0), fc + r * 3.1 + Vector3(0, -0.44, 0), fc - r * 3.1 + Vector3(0, -0.44, 0), fwd * sg, rim)
			else:
				b.quad(fc - r * 2.9 + Vector3(0, -0.4, 0), fc + r * 2.9 + Vector3(0, -0.4, 0), fc + r * 2.9 + Vector3(0, 0.4, 0), fc - r * 2.9 + Vector3(0, 0.4, 0), fwd * sg,
					Color(neon.r * 0.8, neon.g * 0.8, neon.b * 0.8, Kit.EM_GLOW))
	return Kit._flat(b)


## One face of a pennant, wound clockwise seen from `n` (the convention of MeshBuilder.quad).
static func _pennant(b: MB, p0: Vector3, p1: Vector3, p2: Vector3, n: Vector3, c: Color) -> void:
	var i0 := b.vertex(p0, n, c)
	var i1 := b.vertex(p1, n, c)
	var i2 := b.vertex(p2, n, c)
	if (p1 - p0).cross(p2 - p0).dot(n) > 0.0:
		b.tri(i0, i2, i1)
	else:
		b.tri(i0, i1, i2)


# --- the window (street_detail.gd calls these: the rows share its one mesh) ------------------------------------------------------------------

## 2 = full, 1 = body, 0 = left out, for a camera at (x, z).
static func level_at(it: Dictionary, cam: Vector2) -> int:
	var a: int = it["a"]
	var line: float = it["line"]
	var u := clampf(cam.x if a == 0 else cam.y, float(it["u0"]), float(it["u1"]))
	var nearest := Vector2(u, line) if a == 0 else Vector2(line, u)
	var dd := nearest.distance_to(cam)
	if dd <= FULL:
		return 2
	return 1 if dd <= NEAR else 0


## Appends the rows of `items` around `cam` (every one at full detail when `everything`) to the window arrays; returns [triangles, full, body].
static func append(items_in: Array, cam: Vector2, everything: bool, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		col: PackedColorArray, sd: PackedFloat32Array) -> Array:
	var out := [0, 0, 0]
	for it: Dictionary in items_in:
		var lvl := 2 if everything else level_at(it, cam)
		if lvl == 0:
			continue
		var g: Dictionary = it["full" if lvl == 2 else "near"]
		var o: Vector3 = it["pos"]
		v.append_array(Transform3D(Basis.IDENTITY, o) * (g["v"] as PackedVector3Array))         # (w148: moved by the engine in one call, not vertex by vertex here)
		nr.append_array(g["n"])
		uv.append_array(g["uv"])
		uv2.append_array(g["uv2"])
		col.append_array(g["c"])
		var ss := PackedFloat32Array()
		ss.resize(int(g["count"]))
		ss.fill(float(it["seed"]))
		sd.append_array(ss)
		out[0] = int(out[0]) + int(g["count"]) / 3
		out[3 - lvl] = int(out[3 - lvl]) + 1
	return out


## Lanterns (lit paper bodies) of a row at full detail (tests).
static func lantern_count(it: Dictionary) -> int:
	var n := 0
	for si in (it["strings"] as Array).size():
		if si % 3 != 1:
			n += 10
	return n
