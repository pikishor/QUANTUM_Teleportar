extends RefCounted
## One landmark silhouette per district (wave 16 art library), standing on the empty plaza lot nearest to the district's target point (city_districts.gd LANDMARK_TARGETS):
##   market   LANTERN SPIRE  a slim hex column carrying three glowing lantern pods and a crown of tines (124 m)
##   foundry  TWIN STACKS    two tapering chimneys with furnace bands, a bridge and burning flare tops (113 m)
##   slums    RELAY TOWER    a leaning-braced lattice mast with lit cabins, dishes and a beacon (125 m)
##   towers   VAEL NEEDLE    a thin glass needle with three floating light rings (150 m)
## Each has two levels of geometry (full detail within `LOD_SWITCH` metres of the camera, a coarse silhouette beyond); they are NOT nodes of their own: the street-kit window
## (city_kit_window.gd) merges the level it needs into its one mesh, so all four landmarks and the 16 street props together cost ONE draw call. A solid core column each stands for
## the physics. Nothing here touches the 80 m street grid: the plaza lots are the only empty blocks, and the plaza furniture (ring of bollards, radius 11 m) stays outside the 6 m plinth.
## The reflection under the wet ground is not drawn for the landmarks (one more draw call each), the tall lit parts still bloom.

const MB := preload("res://scripts/world/mesh_builder.gd")
const Districts := preload("res://scripts/world/city_districts.gd")
const Kit := preload("res://scripts/world/city_kit.gd")

const LOD_SWITCH := 230.0
const HEIGHTS: Array[float] = [124.0, 113.0, 125.0, 150.0]
const CORE: Array[float] = [4.4, 5.0, 3.2, 4.8]              ## width of the solid core column

## w150: the four outer zones had none. Same rules (an empty plaza lot, merged into the street-kit mesh, a solid core):
##   docks    HARBOUR LIGHT   a banded lighthouse with a gallery and a lit lantern room (76 m)
##   amber    SUN CLOCK       a brick campanile with four lit dials and a copper roof (84 m)
##   grow     ORCHARD TOWER   seven planted discs on one stem (88 m)
##   spires   HALO GATE       a ring 36 m across held over the roofs by two leaning legs, a light running in it (84 m)
const OUTER_IDS: Array[StringName] = [&"harbour_light", &"sun_clock", &"orchard_tower", &"halo_gate"]
const OUTER_TARGETS: Array[Vector2] = [Vector2(40.0, -520.0), Vector2(520.0, 40.0), Vector2(-40.0, 520.0), Vector2(-520.0, -40.0)]
const OUTER_HEIGHTS: Array[float] = [76.0, 84.0, 88.0, 84.0]
const OUTER_CORE: Array[float] = [8.0, 7.4, 4.0, 5.0]

var outer: Array[Dictionary] = []                            ## the outer zones' landmarks (same records; district = zone 4..7)
var items: Array[Dictionary] = []                            ## {district, id, pos, height, near: geometry, far: geometry} (geometry = flat arrays, see Kit.make_geo)


func build(layout: CityLayout, _kit_placements: Array = []) -> void:
	items.clear()
	var used := {}
	for d in Districts.COUNT:
		var target: Vector2 = Districts.LANDMARK_TARGETS[d]
		var best := Vector2.INF
		var best_d := 1.0e12
		for pl: Vector2 in layout.plazas:
			if used.has(pl) or Districts.at(pl.x, pl.y) != d or ArmourSites.claims(pl.x, pl.y):       # wave 118: never on the ARMY YARD or a city helipad
				continue
			var dd := pl.distance_squared_to(target)
			if dd < best_d:
				best_d = dd
				best = pl
		if best == Vector2.INF:
			continue                                         # a district without a plaza keeps no landmark (never the case for the shipped layout)
		used[best] = true
		items.append({"district": d, "id": Districts.LANDMARKS[d], "pos": Vector3(best.x, 0.0, best.y), "height": HEIGHTS[d], "near": make_geo(d, true), "far": make_geo(d, false), "seed": 0.13 + 0.2 * float(d)})


func build_outer(layout: CityLayout) -> void:
	outer.clear()
	for k in 4:
		var best := Vector2.INF
		var bd := 1.0e12
		for pl: Vector2 in layout.plazas:
			if Districts.zone_at(pl.x, pl.y) != 4 + k or ArmourSites.claims(pl.x, pl.y):
				continue
			var dd := pl.distance_squared_to(OUTER_TARGETS[k])
			if dd < bd:
				bd = dd
				best = pl
		if best != Vector2.INF:
			outer.append({"district": 4 + k, "id": OUTER_IDS[k], "pos": Vector3(best.x, 0.0, best.y), "height": OUTER_HEIGHTS[k], "near": outer_geo(k, true), "far": outer_geo(k, false), "seed": 0.2 + 0.19 * float(k), "range": 620.0})


static func triangle_count(geo: Dictionary) -> int:
	return int(geo["count"]) / 3


## Solid core columns: [center, size, name] boxes for the City's static body.
func collision_boxes() -> Array:
	var out: Array = []
	for it in items:
		var d: int = it["district"]
		var h: float = it["height"]
		var w := CORE[d]
		var pos: Vector3 = it["pos"]
		out.append([pos + Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, w), "Landmark_%s" % String(it["id"])])
	for it in outer:
		var k := int(it["district"]) - 4
		var at: Vector3 = it["pos"]
		if k == 3:                                          # the ring is walked through: two feet and the plinth
			for sx in [-1.0, 1.0]:
				out.append([at + Vector3(float(sx) * 6.5, 7.0, 0.0), Vector3(4.0, 14.0, 5.0), "OuterMark_%s%d" % [String(it["id"]), int(sx)]])
		else:
			out.append([at + Vector3(0.0, OUTER_HEIGHTS[k] * 0.5, 0.0), Vector3(OUTER_CORE[k], OUTER_HEIGHTS[k], OUTER_CORE[k]), "OuterMark_%s" % String(it["id"])])
	return out


func item_for(d: int) -> Dictionary:
	for it in items:
		if int(it["district"]) == d:
			return it
	return {}


# --- meshes ----------------------------------------------------------------------------------------------------------------

static func make_geo(d: int, near: bool) -> Dictionary:
	var p := Kit._pal(d, 0)
	var b := MB.new()
	b.uv2 = Vector2(0.6, 0.5)
	match d:
		Districts.MARKET:
			_lantern_spire(b, p, near)
		Districts.FOUNDRY:
			_twin_stacks(b, p, near)
		Districts.SLUMS:
			_relay_tower(b, p, near)
		_:
			_vael_needle(b, p, near)
	return Kit._flat(b)


static func outer_geo(k: int, near: bool) -> Dictionary:
	var p := Kit._pal([Districts.FOUNDRY, Districts.MARKET, Districts.SLUMS, Districts.TOWERS][k], 0)
	var b := MB.new()
	b.uv2 = Vector2(0.2, 0.7)
	match k:
		0:
			_harbour_light(b, p, near)
		1:
			_sun_clock(b, p, near)
		2:
			_orchard_tower(b, p, near)
		_:
			_halo_gate(b, p, near)
	return Kit._flat(b)


static func _harbour_light(b: MB, p: Kit.Pal, near: bool) -> void:
	var seg := 16 if near else 7
	var white := Color(0.30, 0.29, 0.27, 0.0)
	var red := Color(0.26, 0.03, 0.025, 0.0)
	b.cylinder(Vector3.ZERO, 7.0, 2.2, seg, p.t(Color(0.10, 0.10, 0.10, 0.0)), 6.4)
	var bands := 7
	for i in bands:
		var t0 := float(i) / float(bands)
		var t1 := float(i + 1) / float(bands)
		b.cylinder(Vector3(0, 2.2 + 56.0 * t0, 0), lerpf(4.8, 2.9, t0), 56.0 / float(bands), seg, white if i % 2 == 0 else red, lerpf(4.8, 2.9, t1), false)
	b.cylinder(Vector3(0, 58.2, 0), 2.9, 1.6, seg, p.t(Color(0.05, 0.05, 0.055, 0.0)), 4.6, false)
	b.cylinder(Vector3(0, 59.8, 0), 4.6, 0.4, seg, p.t(Color(0.05, 0.05, 0.055, 0.0)))
	b.uv2 = Vector2(0.0, 0.3)
	b.cylinder(Vector3(0, 60.2, 0), 2.3, 6.4, 10 if near else 6, Color(1.0, 0.78, 0.42, 1.0), -1.0, false)
	b.uv2 = Vector2(0.6, 0.4)
	b.cylinder(Vector3(0, 66.6, 0), 3.2, 4.4, seg, red, 0.3, false)
	b.cylinder(Vector3(0, 71.0, 0), 0.22, 5.0, 5, white, 0.08)
	if near:
		for i in 14:
			var a := TAU * float(i) / 14.0
			b.box(Vector3(cos(a) * 4.45, 60.8, sin(a) * 4.45), Vector3(0.08, 1.2, 0.08), white, false)
		_ring(b, 61.4, 4.45, 14, 0.09, white)
		for i in 8:
			var a2 := TAU * float(i) / 8.0
			b.box(Vector3(cos(a2) * 2.34, 63.4, sin(a2) * 2.34), Vector3(0.14, 6.4, 0.14), p.t(Color(0.05, 0.05, 0.055, 0.0)), false)
		for i in 5:                                            # windows winding up the shaft
			var y := 9.0 + 10.0 * float(i)
			var r := lerpf(4.8, 2.9, (y - 2.2) / 56.0)
			var a3 := 1.3 * float(i)
			b.box_yaw(Vector3(cos(a3) * r, y, sin(a3) * r), Vector3(1.1, 2.0, 0.5), -a3 + PI * 0.5, p.glow(0.6), true)
		b.box(Vector3(0, 3.4, 4.9), Vector3(2.6, 3.8, 1.0), p.t(Color(0.08, 0.08, 0.085, 0.0)), false)


static func _sun_clock(b: MB, p: Kit.Pal, near: bool) -> void:
	var brick := Color(0.19, 0.085, 0.05, 0.0)
	var stone := Color(0.27, 0.225, 0.155, 0.0)
	var copper := Color(0.07, 0.17, 0.135, 0.0)
	b.box(Vector3(0, 1.0, 0), Vector3(11.0, 2.0, 11.0), stone, false)
	b.box(Vector3(0, 27.0, 0), Vector3(7.0, 50.0, 7.0), brick, false)
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		b.box(Vector3(s.x * 3.5, 27.0, s.y * 3.5), Vector3(1.1, 50.0, 1.1), stone, false)
	for y: float in ([14.0, 27.0, 40.0, 52.0] if near else [52.0]):
		b.box(Vector3(0, y, 0), Vector3(8.6, 0.7, 8.6), stone, true)
	b.box(Vector3(0, 57.5, 0), Vector3(8.4, 10.4, 8.4), brick, true)
	b.box(Vector3(0, 63.2, 0), Vector3(9.8, 1.0, 9.8), stone, true)
	for f in 4:
		var s2 := b.verts.size()
		b.uv2 = Vector2(0.0, 0.4)
		var disc := b.verts.size()
		b.cylinder(Vector3.ZERO, 3.5, 0.25, 20 if near else 8, Color(1.0, 0.80, 0.48, 0.85), -1.0, true)
		b.xform_from(disc, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 57.6, 4.2)))
		b.uv2 = Vector2(0.5, 0.5)
		if near:
			for h in 12:
				var a := TAU * float(h) / 12.0
				b.box(Vector3(sin(a) * 2.9, 57.6 + cos(a) * 2.9, 4.48), Vector3(0.3, 0.3, 0.08), Color(0.01, 0.01, 0.01, 0.0), true)
			b.strut(Vector3(0, 57.6, 4.52), Vector3(1.5, 59.6, 4.52), 0.26, Color(0.01, 0.01, 0.01, 0.0), false)
			b.strut(Vector3(0, 57.6, 4.52), Vector3(-0.4, 54.8, 4.52), 0.18, Color(0.01, 0.01, 0.01, 0.0), false)
			for c in 2:                                          # tall arched slots up the shaft
				b.box(Vector3(-1.2 + 2.4 * float(c), 20.5, 3.52), Vector3(0.9, 9.0, 0.12), p.glow(0.28), false)
				b.box(Vector3(-1.2 + 2.4 * float(c), 46.0, 3.52), Vector3(0.9, 8.0, 0.12), p.glow(0.28), false)
			b.cylinder(Vector3(0, 63.7, 3.9), 0.34, 4.6, 8, stone, -1.0, false)
			b.cylinder(Vector3(3.9, 63.7, 3.9), 0.42, 4.6, 8, stone, -1.0, false)
		b.xform_from(s2, Transform3D(Basis(Vector3.UP, PI * 0.5 * float(f)), Vector3.ZERO))
	b.uv2 = Vector2(0.0, 0.3)
	b.box(Vector3(0, 65.8, 0), Vector3(2.4, 2.8, 2.4), p.glow(0.7), true)
	b.uv2 = Vector2(0.5, 0.5)
	b.box(Vector3(0, 68.7, 0), Vector3(9.4, 0.8, 9.4), stone, true)
	var s3 := b.verts.size()
	b.cylinder(Vector3.ZERO, 6.5, 12.5, 4, copper, 0.15, false)
	b.xform_from(s3, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 69.1, 0)))
	b.cylinder(Vector3(0, 81.4, 0), 0.14, 2.8, 5, Color(0.4, 0.27, 0.06, 0.0), 0.05)


static func _orchard_tower(b: MB, p: Kit.Pal, near: bool) -> void:
	var conc := Color(0.20, 0.205, 0.19, 0.0)
	var green := Color(0.035, 0.12, 0.03, 0.0)
	b.cylinder(Vector3.ZERO, 7.0, 1.4, 12 if near else 7, conc, 6.0)
	b.cylinder(Vector3(0, 1.4, 0), 2.0, 82.0, 10 if near else 6, conc, 1.3, false)
	for i in 7:
		var y := 17.0 + 10.6 * float(i)
		var r: float = [9.5, 12.0, 10.0, 11.5, 8.5, 9.5, 6.0][i]
		var off := Vector3(cos(float(i) * 2.2), 0, sin(float(i) * 2.2)) * 1.8
		b.uv2 = Vector2(0.1, 0.8)
		b.cylinder(off + Vector3(0, y - 1.6, 0), r * 0.35, 1.6, 14 if near else 7, conc, r, false)
		b.cylinder(off + Vector3(0, y, 0), r, 0.9, 14 if near else 7, conc, r * 1.03)
		b.uv2 = Vector2(0.0, 0.3)
		if not near:
			b.uv2 = Vector2(0.0, 0.9)
			b.sphere(off + Vector3(0, y + 2.6, 0), Vector3(r * 0.8, 2.6, r * 0.8), 6, 3, green)
			continue
		b.cylinder(off + Vector3(0, y + 0.25, 0), r * 1.035, 0.22, 14 if near else 7, p.glow(0.6), -1.0, false)
		b.uv2 = Vector2(0.0, 0.9)
		for k in (7 if near else 1):
			var a := TAU * float(k) / (7.0 if near else 3.0) + float(i)
			var q := off + Vector3(cos(a), 0, sin(a)) * r * (0.62 if near else 0.45)
			var s := (1.9 if near else 4.6) * (0.8 + 0.4 * fposmod(float(k * 7 + i * 3) * 0.37, 1.0))
			b.sphere(q + Vector3(0, y + 0.9 + s * 0.8, 0), Vector3(s, s * 1.05, s), 7 if near else 5, 5 if near else 3, green if (k + i) % 3 else Color(0.09, 0.14, 0.02, 0.0))
	b.uv2 = Vector2(0.0, 0.3)
	b.box(Vector3(0, 84.0, 0), Vector3(0.6, 1.2, 0.6), Color(1, 1, 1, Kit.EM_BEACON), false)


static func _halo_gate(b: MB, p: Kit.Pal, near: bool) -> void:
	var steel := Color(0.16, 0.175, 0.20, 0.0)
	var seg := 30 if near else 14
	var r := 18.0
	var cy := 65.0
	for lane in (3 if near else 2):
		var w: float = [3.2, 2.2, 0.5][lane]
		var rr: float = [r, r - 1.5, r - 2.7][lane]
		var th: float = [1.4, 1.0, 0.35][lane]
		b.uv2 = Vector2(0.75, 0.3) if lane < 2 else Vector2(0.0, 0.3)
		for k in seg:
			var a0 := TAU * float(k) / float(seg)
			var a1 := TAU * float(k + 1) / float(seg)
			var p0 := Vector3(cos(a0) * rr, cy + sin(a0) * rr, 0)
			var p1 := Vector3(cos(a1) * rr, cy + sin(a1) * rr, 0)
			var s := b.verts.size()
			b.box(Vector3.ZERO, Vector3(p0.distance_to(p1) * 1.03, th, w), steel if lane < 2 else p.glow(0.85, k % 5 == 0), true)
			b.xform_from(s, Transform3D(Basis(Vector3.BACK, atan2(p1.y - p0.y, p1.x - p0.x)), (p0 + p1) * 0.5))
	b.uv2 = Vector2(0.2, 0.7)
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 6.0, 1.6, 0), Vector3(4.6, 3.2, 8.0), Color(0.13, 0.135, 0.15, 0.0), false)
		b.strut(Vector3(sx * 6.0, 2.0, 2.8), Vector3(sx * 17.0, 60.0, 0), 1.5, steel, false)
		b.strut(Vector3(sx * 6.0, 2.0, -2.8), Vector3(sx * 17.0, 60.0, 0), 1.5, steel, false)
		for k in (5 if near else 0):                              # rungs between the two bars of a leg
			var t := 0.12 + 0.17 * float(k)
			b.strut(Vector3(sx * lerpf(6.0, 17.0, t), lerpf(2.0, 60.0, t), 2.8 * (1.0 - t)), Vector3(sx * lerpf(6.0, 17.0, t), lerpf(2.0, 60.0, t), -2.8 * (1.0 - t)), 0.5, p.glow(0.5), false)
	if near:
		b.uv2 = Vector2(0.0, 0.3)
		for k in 10:
			var a := PI * (0.06 + 0.88 * float(k) / 9.0)
			b.box(Vector3(cos(a) * (r + 1.1), cy + sin(a) * (r + 1.1), 0), Vector3(0.5, 0.5, 3.6), p.glow(0.7), true)
		b.box(Vector3(0, cy + r + 1.6, 0), Vector3(0.6, 1.2, 0.6), Color(1, 1, 1, Kit.EM_BEACON), false)


## A ring of box segments around the Y axis at height y (radius r, segment thickness t), optionally tilted about X.
static func _ring(b: MB, y: float, r: float, segs: int, t: float, c: Color, tilt := 0.0) -> void:
	var start := b.verts.size()
	var seg_len := TAU * r / float(segs) * 1.04
	for k in segs:
		var a := TAU * float(k) / float(segs)
		b.box_yaw(Vector3(cos(a) * r, 0.0, sin(a) * r), Vector3(seg_len, t, t), -a + PI * 0.5, c, false)
	b.xform_from(start, Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0.0, y, 0.0)))


static func _lantern_spire(b: MB, p: Kit.Pal, near: bool) -> void:
	var conc := p.t(Color(0.13, 0.125, 0.12, 0.0))
	var metal := p.t(Color(0.07, 0.065, 0.065, 0.0))
	b.uv2 = Vector2(0.2, 0.8)
	b.box(Vector3(0, 0.6, 0), Vector3(7.0, 1.2, 7.0), conc, false)
	b.uv2 = Vector2(0.7, 0.45)
	b.cylinder(Vector3(0, 1.2, 0), 2.1, 118.0, 8 if near else 5, metal, 0.7, false)
	var pods := [[38.0, 5.8], [66.0, 4.8], [92.0, 3.8]]
	for k in pods.size():
		var y: float = pods[k][0]
		var rad: float = pods[k][1]
		b.uv2 = Vector2(0.0, 0.4)
		b.sphere(Vector3(0, y, 0), Vector3(rad, rad * 0.78, rad), 10 if near else 6, 6 if near else 3, p.glow(0.55, k == 1))
		if near:
			b.uv2 = Vector2(0.7, 0.45)
			b.cylinder(Vector3(0, y - 0.25, 0), rad + 0.12, 0.5, 10, metal, -1.0, false)
			b.cylinder(Vector3(0, y + rad * 0.78 - 0.1, 0), 0.5, 1.3, 6, metal, 0.18, false)
	if near:
		b.uv2 = Vector2(0.7, 0.45)
		for k in 6:
			var a := TAU * float(k) / 6.0
			var dir := Vector3(cos(a), 0.0, sin(a))
			b.strut(Vector3(0, 106.0, 0) + dir * 0.9, Vector3(0, 123.0, 0) + dir * 4.6, 0.35, metal, false)
		b.uv2 = Vector2(0.0, 0.3)
		b.box(Vector3(0, 124.6, 0), Vector3(0.6, 1.2, 0.6), Color(1, 1, 1, Kit.EM_BEACON), false)
		b.box(Vector3(0, 118.0, 0), Vector3(0.8, 0.8, 0.8), p.glow(0.8), false)


static func _twin_stacks(b: MB, p: Kit.Pal, near: bool) -> void:
	var rust := p.t(Color(0.10, 0.075, 0.06, 0.0))
	var steel := p.t(Color(0.07, 0.07, 0.075, 0.0))
	b.uv2 = Vector2(0.3, 0.8)
	b.box(Vector3(0, 5.0, 0), Vector3(14.0, 10.0, 9.0), p.t(Color(0.09, 0.085, 0.085, 0.0)), false)
	for sx in [-5.5, 5.5]:
		b.uv2 = Vector2(0.5, 0.75)
		b.cylinder(Vector3(sx, 10.0, 0), 3.4, 100.0, 10 if near else 6, rust, 2.3, false)
		b.cylinder(Vector3(sx, 110.0, 0), 2.3, 3.0, 10 if near else 6, steel, 3.0, false)
		b.uv2 = Vector2(0.0, 0.3)
		b.cylinder(Vector3(sx, 113.0, 0), 2.7, 0.15, 10 if near else 6, p.glow(0.8), -1.0, true)
		if near:
			for y in [34.0, 56.0, 80.0]:
				var r := lerpf(3.4, 2.3, (y - 10.0) / 100.0) + 0.18
				b.cylinder(Vector3(sx, y, 0), r, 0.9, 10, p.glow(0.55, y > 40.0), -1.0, false)
	b.uv2 = Vector2(0.6, 0.5)
	b.box(Vector3(0, 66.0, 0), Vector3(11.0, 1.4, 1.6), steel, true)
	if near:
		for k in 3:
			b.strut(Vector3(-5.5, 68.0 + float(k) * 4.0, 0.0), Vector3(5.5, 68.0 + float(k) * 4.0, 0.0), 0.5, steel, false)
		b.strut(Vector3(-2.0, 67.0, 0.0), Vector3(-2.0, 11.0, 4.5), 0.5, steel, false)
		b.strut(Vector3(2.0, 67.0, 0.0), Vector3(2.0, 11.0, -4.5), 0.5, steel, false)


static func _relay_tower(b: MB, p: Kit.Pal, near: bool) -> void:
	var iron := p.t(Color(0.075, 0.08, 0.08, 0.0))
	b.uv2 = Vector2(0.2, 0.8)
	b.box(Vector3(0, 0.8, 0), Vector3(11.0, 1.6, 11.0), p.t(Color(0.11, 0.11, 0.115, 0.0)), false)
	b.uv2 = Vector2(0.7, 0.55)
	b.cylinder(Vector3(0, 1.6, 0), 1.3, 120.0 if near else 112.0, 6 if near else 4, iron, 0.5, false)
	var levels := 6 if near else 3
	var top := 124.0
	var half0 := 4.4
	var half1 := 0.9
	var legs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for li in levels:
		var t0 := float(li) / float(levels)
		var t1 := float(li + 1) / float(levels)
		var y0 := lerpf(1.6, top, t0)
		var y1 := lerpf(1.6, top, t1)
		var h0 := lerpf(half0, half1, t0)
		var h1 := lerpf(half0, half1, t1)
		for k in 4:
			var a: Vector2 = legs[k]
			var a2: Vector2 = legs[(k + 1) % 4]
			b.strut(Vector3(a.x * h0, y0, a.y * h0), Vector3(a.x * h1, y1, a.y * h1), 0.34 if near else 0.5, iron, false)
			if near:
				b.strut(Vector3(a.x * h1, y1, a.y * h1), Vector3(a2.x * h1, y1, a2.y * h1), 0.18, iron, false)
				if li % 2 == 0:
					b.strut(Vector3(a.x * h0, y0, a.y * h0), Vector3(a2.x * h1, y1, a2.y * h1), 0.14, iron, false)
	if not near:
		return
	for y in [42.0, 78.0]:
		b.uv2 = Vector2(0.4, 0.6)
		b.box(Vector3(0, y, 0), Vector3(3.6, 2.4, 3.6), p.t(Color(0.09, 0.095, 0.10, 0.0)), true)
		b.uv2 = Vector2(0.0, 0.3)
		for sgn in [-1.0, 1.0]:
			b.quad(Vector3(-1.4, y - 0.3, sgn * 1.81), Vector3(1.4, y - 0.3, sgn * 1.81), Vector3(1.4, y + 0.6, sgn * 1.81), Vector3(-1.4, y + 0.6, sgn * 1.81), Vector3(0, 0, sgn), p.glow(0.5))
	for k in 3:
		var y2 := 94.0 + 9.5 * float(k)
		var start := b.verts.size()
		b.uv2 = Vector2(0.5, 0.5)
		b.cylinder(Vector3(0, 0, 0), 2.2 - 0.3 * float(k), 0.35, 8, p.t(Color(0.2, 0.2, 0.21, 0.0)), 0.3)
		b.xform_from(start, Transform3D(Basis(Vector3.UP, float(k) * 1.9) * Basis(Vector3.RIGHT, deg_to_rad(-60.0)), Vector3(1.5, y2, 0.0)))
	b.uv2 = Vector2(0.0, 0.3)
	b.box(Vector3(0, 124.6, 0), Vector3(0.7, 1.4, 0.7), Color(1, 1, 1, Kit.EM_BEACON), false)
	b.box(Vector3(0, 110.0, 0), Vector3(0.9, 0.9, 0.9), p.glow(0.8), false)


static func _vael_needle(b: MB, p: Kit.Pal, near: bool) -> void:
	var glass := p.t(Color(0.05, 0.065, 0.085, 0.0))
	b.uv2 = Vector2(0.2, 0.7)
	b.cylinder(Vector3(0, 0, 0), 6.0, 4.0, 8 if near else 6, p.t(Color(0.12, 0.125, 0.14, 0.0)), 5.2, true)
	b.uv2 = Vector2(0.9, 0.18)
	b.cylinder(Vector3(0, 4.0, 0), 2.6, 144.0, 8 if near else 5, glass, 0.25, false)
	b.uv2 = Vector2(0.0, 0.3)
	if near:
		for k in 4:
			var a := TAU * float(k) / 4.0 + PI * 0.25
			var dir := Vector3(cos(a), 0.0, sin(a))
			for seg in 3:
				var y0 := 8.0 + 40.0 * float(seg)
				var r0 := lerpf(2.6, 0.25, (y0 - 4.0) / 144.0)
				var r1 := lerpf(2.6, 0.25, (y0 + 30.0 - 4.0) / 144.0)
				b.strut(dir * (r0 + 0.04) + Vector3(0, y0, 0), dir * (r1 + 0.04) + Vector3(0, y0 + 30.0, 0), 0.16, p.glow(0.6), false)
		b.box(Vector3(0, 150.6, 0), Vector3(0.5, 1.2, 0.5), Color(1, 1, 1, Kit.EM_BEACON), false)
	var segs := 14 if near else 6
	_ring(b, 96.0, 9.0, segs, 0.7, p.glow(0.65), deg_to_rad(8.0))
	_ring(b, 114.0, 12.0, segs, 0.8, p.glow(0.55, true), deg_to_rad(-10.0))
	_ring(b, 130.0, 7.0, segs, 0.6, p.glow(0.7), deg_to_rad(14.0))
