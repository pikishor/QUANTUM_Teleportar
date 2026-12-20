extends RefCounted
## w145-city-world: THE SKYWAY, a set-piece of the core city (score_w144 gap 1: "new districts or set-pieces"). Glass-and-steel sky bridges span the core streets between
## facing towers, 12 to 26 m over the traffic: a steel deck on a V truss, glass walls between ribs, a lit corridor inside, a neon strip under the deck and a SKYWAY blade sign.
## They read down every avenue the hero walks (the street views of bot_w144_hero_city.gd look straight under one) and break the flat roof line of the toy-box city.
##
## Placement (`build`, deterministic, from the layout alone): along every core road, at every 4 m between the junctions and at four deck heights, a bridge is possible where BOTH
## facing buildings are solid at the deck and at the roof of the tube on both edges of its width (BM.contains, the same test as City.is_inside_building), with a span of 18 to 34 m.
## The candidates nearest the core centre win, at least SPACING m apart, at most COUNT. The open walk-in lots (ShopFronts, TowerFloors) are never used.
##
## Cost (paid inside the budget): NO node and NO draw call: the bridges ride in the street-detail window mesh (street_detail.gd `setpieces`, the one draw call of the street
## signs, trees and shop fronts) with four levels: full detail (ribs, truss) within FULL m of the camera, the body with its glass, lights and sign to NEAR m, a one-box
## silhouette with its neon strip to FAR m, nothing beyond (the fog has taken them). The triangles are paid by the hero's coarse shadow LOD (shadow_proxy.gd, w145).
## The physics: one box per tube (the hero can stand on a roof, a helicopter hits it). W145S_OLD=1: no skyway (the wave 144 city).

const MB := preload("res://scripts/world/mesh_builder.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const Kit := preload("res://scripts/world/city_kit.gd")
const Districts := preload("res://scripts/world/city_districts.gd")

const COUNT := 10
const SPACING := 95.0                      ## metres between two bridges (mid points)
const WIDTH := 4.6                         ## outer width of the tube
const TUBE_H := 3.6                        ## floor to roof
const SPAN_MIN := 18.0
const SPAN_MAX := 34.0
const DECKS: Array[float] = [14.0, 18.0, 22.0, 26.0]
const FULL := 70.0                         ## ribs and truss within this many metres (a 0.2 m strut is under a pixel of a 390 px tall phone frame beyond ~90 m)
const NEAR := 200.0                        ## the body (glass, lights, sign) within this many metres (not scaled by the quality: the set-piece reads the same on every tier)
const FAR := 620.0                         ## the silhouette to here, then nothing
const CENTRE := Vector2(0.0, -20.0)        ## the bridges nearest this point win (the core avenues the hero walks first)

static var on := OS.get_environment("W145S_OLD") != "1"

## {pos: Vector3 (west / north end, deck height), axis: 0 = along x, 1 = along z, span, mid: Vector3, district, seed, full / near / far: geo}
var items: Array[Dictionary] = []


func build(layout: CityLayout, buildings: Array) -> void:
	items.clear()
	if not on:
		return
	var cands: Array[Dictionary] = []
	var lines: Array[float] = []
	var k := -CityLayout.CORE_HALF
	while k <= CityLayout.CORE_HALF + 0.1:
		lines.append(k)
		k += CityLayout.PITCH
	var hseed := 0
	for axis in 2:                                        # axis 0: a road along z (x = line), the bridge runs along x; axis 1: a road along x, the bridge runs along z
		for line in lines:
			var t := -CityLayout.CORE_HALF + 16.0
			while t < CityLayout.CORE_HALF - 16.0:
				var m := fposmod(t, CityLayout.PITCH)
				if m > 18.0 and m < CityLayout.PITCH - 18.0:          # clear of the junctions (and their signals and wires)
					hseed += 1
					for di in DECKS.size():
						var y: float = DECKS[(di + hseed) % DECKS.size()]         # the deck heights vary from bridge to bridge
						var c := _fit(layout, buildings, axis, line, t, y)
						if not c.is_empty():
							cands.append(c)
							break
				t += 4.0
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	for c in cands:
		if items.size() >= COUNT:
			break
		var mid: Vector3 = c["mid"]
		var clear := true
		for it in items:
			if Vector2(mid.x, mid.z).distance_to(Vector2((it["mid"] as Vector3).x, (it["mid"] as Vector3).z)) < SPACING:
				clear = false
				break
		if not clear:
			continue
		var d := Districts.at(mid.x, mid.z)
		c["district"] = d
		c["seed"] = 0.21 + 0.11 * float(items.size())
		c["full"] = make_geo(float(c["span"]), d, 2, items.size())
		c["near"] = make_geo(float(c["span"]), d, 1, items.size())
		c["far"] = make_geo(float(c["span"]), d, 0, items.size())
		items.append(c)


## A bridge across the road `line` at `t` along it and deck height y, or {} when the buildings do not hold one there.
func _fit(layout: CityLayout, buildings: Array, axis: int, line: float, t: float, y: float) -> Dictionary:
	var lo := INF
	var hi := INF
	for side in [-1.0, 1.0]:
		var hit := INF
		var s := CityLayout.ROAD * 0.5 + 0.5
		while s < CityLayout.ROAD * 0.5 + SPAN_MAX * 0.5 + 2.0:
			if _solid(layout, buildings, axis, line + side * s, t, y):
				hit = s
				break
			s += 0.5
		if hit == INF:
			return {}
		hit += 0.6                                         # the tube's end sits 0.6 m inside the facade
		if side < 0.0:
			lo = line - hit
		else:
			hi = line + hit
	var span := hi - lo
	if span < SPAN_MIN or span > SPAN_MAX:
		return {}
	for e in [lo, hi]:                                     # both ends: solid at the deck and the roof, over the whole width
		for dw in [-WIDTH * 0.5, WIDTH * 0.5]:
			for dy in [0.2, TUBE_H]:
				if not _solid(layout, buildings, axis, e, t + dw, y + dy):
					return {}
	var a := Vector3(lo, y, t) if axis == 0 else Vector3(t, y, lo)
	var mid := Vector3((lo + hi) * 0.5, y, t) if axis == 0 else Vector3(t, y, (lo + hi) * 0.5)
	return {"pos": a, "axis": axis, "span": span, "mid": mid, "score": Vector2(mid.x, mid.z).distance_to(CENTRE) + y * 0.5}


static func _solid(layout: CityLayout, buildings: Array, axis: int, u: float, t: float, y: float) -> bool:
	var x := u if axis == 0 else t
	var z := t if axis == 0 else u
	var lot := layout.lot_at(x, z)
	if lot == null or lot.index == ShopFronts.open_lot or lot.index == TowerFloors.open_lot:
		return false
	var b = buildings[lot.index]
	return BM.contains(b.cls, x - lot.cx, y, z - lot.cz, lot.w, lot.d, lot.h)


## The world transform of a bridge: local +X runs along the span from `pos`, the deck is at local y = 0, the width is local z.
static func xform(it: Dictionary) -> Transform3D:
	var basis := Basis.IDENTITY if int(it["axis"]) == 0 else Basis(Vector3.UP, -PI * 0.5)
	return Transform3D(basis, it["pos"])


## Collision boxes [centre, size, name] (one per tube, deck to roof).
func collision_boxes() -> Array:
	var out: Array = []
	for i in items.size():
		var it: Dictionary = items[i]
		var span: float = it["span"]
		var sz := Vector3(span, TUBE_H + 1.2, WIDTH) if int(it["axis"]) == 0 else Vector3(WIDTH, TUBE_H + 1.2, span)
		out.append([(it["mid"] as Vector3) + Vector3(0.0, TUBE_H * 0.5 - 0.6, 0.0), sz, "Skyway%d" % i])
	return out


# --- meshes ----------------------------------------------------------------------------------------------------------------

## Geometry of one bridge at `level`: 2 full (ribs and truss), 1 body (deck, roof, glass, lights, collars, sign), 0 silhouette.
static func make_geo(span: float, d: int, level: int, variant: int) -> Dictionary:
	var p := Kit._pal(d, variant)
	var b := MB.new()
	var hw := WIDTH * 0.5
	var steel := p.t(Color(0.075, 0.08, 0.09, 0.0))
	var deck := p.t(Color(0.12, 0.12, 0.125, 0.0))
	var glass := Color(0.10, 0.20, 0.28, 0.0)                 # blue-green tower glass (UV2 metallic 0.9, rough 0.08: it takes the sky)
	var lit := Color(1.0, 0.86, 0.62, 0.0)                 # the corridor's warm ceiling light (window code)
	if level == 0:
		b.uv2 = Vector2(0.6, 0.3)
		b.box(Vector3(span * 0.5, TUBE_H * 0.5 - 0.5, 0.0), Vector3(span, TUBE_H + 1.0, WIDTH), glass, true)
		b.uv2 = Vector2(0.0, 0.3)
		b.box(Vector3(span * 0.5, -1.06, 0.0), Vector3(span, 0.1, 0.5), p.glow(0.9), false)
		return Kit._flat(b)
	# deck slab and roof
	b.uv2 = Vector2(0.3, 0.75)
	b.box(Vector3(span * 0.5, -0.5, 0.0), Vector3(span, 1.0, WIDTH + 0.6), deck, true)
	b.uv2 = Vector2(0.7, 0.4)
	b.box(Vector3(span * 0.5, TUBE_H + 0.18, 0.0), Vector3(span, 0.36, WIDTH + 0.4), steel, true)
	# glass walls (inside and out) between the ribs
	b.uv2 = Vector2(0.9, 0.08)
	for sgn in [-1.0, 1.0]:
		var z: float = sgn * hw
		b.quad(Vector3(0.0, 0.0, z), Vector3(span, 0.0, z), Vector3(span, TUBE_H, z), Vector3(0.0, TUBE_H, z), Vector3(0.0, 0.0, sgn), glass)
		b.quad(Vector3(span, 0.0, z * 0.98), Vector3(0.0, 0.0, z * 0.98), Vector3(0.0, TUBE_H, z * 0.98), Vector3(span, TUBE_H, z * 0.98), Vector3(0.0, 0.0, -sgn), glass)
	if level >= 2:
		# ribs every 3 m (their outer face and sides: the inner face is behind the glass, top and bottom are in the roof and the deck)
		var ribs := maxi(3, int(span / 3.0))
		b.uv2 = Vector2(0.75, 0.4)
		for r in ribs + 1:
			var x := span * float(r) / float(ribs)
			for sgn in [-1.0, 1.0]:
				b.box(Vector3(x, TUBE_H * 0.5, sgn * (hw + 0.06)), Vector3(0.22, TUBE_H, 0.2), steel, false, b.uv2, MB.F_TOP | MB.F_BOTTOM | (MB.F_NZ if sgn > 0.0 else MB.F_PZ))
		# the V truss under the deck, in its middle plane, and the bottom chord
		var bays := maxi(2, int(span / 4.0))
		for r in bays:
			var x0 := span * float(r) / float(bays)
			var x1 := span * float(r + 1) / float(bays)
			var xm := (x0 + x1) * 0.5
			b.strut(Vector3(x0, -1.0, 0.0), Vector3(xm, -2.6, 0.0), 0.2, steel, false)
			b.strut(Vector3(xm, -2.6, 0.0), Vector3(x1, -1.0, 0.0), 0.2, steel, false)
		b.strut(Vector3(0.0, -2.6, 0.0), Vector3(span, -2.6, 0.0), 0.26, steel, false)
	# lit corridor: a ceiling strip and a hand rail glow, and the neon strip under the deck
	b.uv2 = Vector2(0.0, 0.3)
	b.box(Vector3(span * 0.5, TUBE_H - 0.12, 0.0), Vector3(span - 0.4, 0.12, 1.2), Color(lit.r, lit.g, lit.b, Kit.EM_POSTER), false)
	for sgn in [-1.0, 1.0]:
		b.box(Vector3(span * 0.5, 1.0, sgn * (hw - 0.25)), Vector3(span - 0.4, 0.06, 0.06), p.glow(0.8, sgn > 0.0), false)
		b.box(Vector3(span * 0.5, -1.06, sgn * (hw + 0.2)), Vector3(span, 0.08, 0.12), p.glow(0.95, true), false)
	if level >= 2:
		b.box(Vector3(span * 0.5, -2.74, 0.0), Vector3(span, 0.1, 0.3), p.glow(0.9), false)
	# end collars where the tube enters the towers
	b.uv2 = Vector2(0.5, 0.5)
	for x in [0.4, span - 0.4]:
		b.box(Vector3(x, TUBE_H * 0.5 - 0.6, 0.0), Vector3(0.8, TUBE_H + 2.2, WIDTH + 1.2), steel, true)
	# the SKYWAY blade sign under the middle of the span (a neon panel on both faces, a steel frame)
	var sx := span * 0.5
	b.uv2 = Vector2(0.7, 0.4)
	b.box(Vector3(sx, -3.6, 0.0), Vector3(3.6, 1.4, 0.18), steel, true)
	b.uv2 = Vector2(0.0, 0.3)
	var neon := p.glow(1.0, variant % 2 == 1)
	for sgn in [-1.0, 1.0]:
		var z2: float = sgn * 0.1
		if sgn > 0.0:
			b.quad(Vector3(sx - 1.6, -4.2, z2), Vector3(sx + 1.6, -4.2, z2), Vector3(sx + 1.6, -3.0, z2), Vector3(sx - 1.6, -3.0, z2), Vector3(0, 0, 1), Color(neon.r, neon.g, neon.b, 0.70))
		else:
			b.quad(Vector3(sx + 1.6, -4.2, z2), Vector3(sx - 1.6, -4.2, z2), Vector3(sx - 1.6, -3.0, z2), Vector3(sx + 1.6, -3.0, z2), Vector3(0, 0, -1), Color(neon.r, neon.g, neon.b, 0.70))
	b.uv2 = Vector2(0.7, 0.4)
	for dx in [-1.2, 1.2]:
		b.box(Vector3(sx + dx, -2.0, 0.0), Vector3(0.1, 2.5, 0.1), steel, false)
	return Kit._flat(b)


# --- the window (street_detail.gd calls these: the bridges share its one mesh) -----------------------------------------------------------

## 3 = full, 2 = body, 1 = silhouette, 0 = left out, for a camera at (x, z).
static func level_at(it: Dictionary, cam: Vector2) -> int:
	var m: Vector3 = it["mid"]
	var dd := Vector2(m.x, m.z).distance_to(cam) - float(it["span"]) * 0.5
	if dd <= FULL:
		return 3
	if dd <= NEAR:
		return 2
	return 1 if dd <= FAR else 0


## Appends the bridges of `items` around `cam` (every one at full detail when `everything`) to the window arrays; returns [triangles, full, body, silhouette].
static func append(items: Array, cam: Vector2, everything: bool, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		col: PackedColorArray, sd: PackedFloat32Array) -> Array:
	var out := [0, 0, 0, 0]
	for it: Dictionary in items:
		var lvl := 3 if everything else level_at(it, cam)
		if lvl == 0:
			continue
		var g: Dictionary = it[["", "far", "near", "full"][lvl]]
		var xf := xform(it)
		v.append_array(xf * (g["v"] as PackedVector3Array))
		nr.append_array(Transform3D(xf.basis, Vector3.ZERO) * (g["n"] as PackedVector3Array))
		uv.append_array(g["uv"])
		uv2.append_array(g["uv2"])
		col.append_array(g["c"])
		var ss := PackedFloat32Array()
		ss.resize(int(g["count"]))
		ss.fill(float(it["seed"]))
		sd.append_array(ss)
		out[0] = int(out[0]) + int(g["count"]) / 3
		out[4 - lvl] = int(out[4 - lvl]) + 1
	return out


static func triangle_count(geo: Dictionary) -> int:
	return int(geo["count"]) / 3
