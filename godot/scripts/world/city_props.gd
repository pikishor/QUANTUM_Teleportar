extends RefCounted
## Street furniture of the city: lamps, traffic signals, bus stops, kiosks, dumpsters, trash, hydrants, barriers, plaza sets,
## steam vent grates, plus the additive glow sprites and light shafts that give the street its air. Placement is deterministic
## (own RNG, independent of the layout random stream). Every family is one MultiMesh.
##
## Instance data of the prop shader: INSTANCE_CUSTOM = (seed, variant 0..1, phase, intensity). Mesh vertex colour alpha is the
## emission code (see assets/shaders/prop_core.gdshaderinc), UV2 = (metallic, roughness).

const MB := preload("res://scripts/world/mesh_builder.gd")
const Roofs := preload("res://scripts/world/city_roofs.gd")
const Facade := preload("res://scripts/world/city_facade.gd")
const Kit := preload("res://scripts/world/city_kit.gd")
const Districts := preload("res://scripts/world/city_districts.gd")

## Distance (metres) beyond which a family is no longer drawn (before the quality scale; see city_stream.gd). Tuned against the fog:
## at 200 m the exponential haze already covers about two thirds of an object.
const RADIUS_LAMPS := 260.0
const RADIUS_SHAFTS := 170.0
const RADIUS_SIGNALS := 230.0
const RADIUS_BUS_STOPS := 200.0
const RADIUS_DUMPSTERS := 140.0
const RADIUS_TRASH := 110.0
const RADIUS_KIOSKS := 160.0
const RADIUS_HYDRANTS := 110.0
const RADIUS_BARRIERS := 170.0
const RADIUS_PLAZAS := 240.0
const RADIUS_VENTS := 120.0
const RADIUS_PLANTERS := 150.0
const RADIUS_SHOP_SETS := 58.0         ## was 80: the sidewalk dressing (street_dress_mesh) took its triangles in the spawn budget; a cafe table beyond 64 m is a few pixels
const RADIUS_STALLS := 60.0
const RADIUS_STREET_DRESS := 46.0

const EM_LAMP := 0.15
const EM_FLASHER := 0.45
const EM_SCREEN := 0.60
const EM_BLADE := 0.70
const EM_POSTER := 0.80
const EM_RED := 0.90
const EM_AMBER := 0.93
const EM_GREEN := 0.96
const EM_GLOW := 1.0

## Result entries: {name, mm, kind (&"prop" | &"glow" | &"shaft"), mirror, shadow}
var parts: Array[Dictionary] = []
var vents: Array[Vector3] = []            ## steam vent positions (x, 0, z), filled by build()
var kit: Kit = Kit.new()                  ## the street kit (16 district props, merged window; city_kit.gd), filled by build()
var rng := RandomNumberGenerator.new()
var doors: Array = []                     ## w123-clutter: the city's doors (city_doors.gd), set before build()
var door_lanes := {}                      ## w123-clutter: StreetClutter lane grid of those doors (no solid prop stands in front of a door)

var _glow: Array = []                     ## [pos: Vector3, color: Color(rgb, brightness), kind, size, phase, seed]


## Street lamps: Vector4(x, z, arm_dx, arm_dz). Corner lamps follow the prototype (two diagonal corners per junction), plus a
## lamp per block face on both sides so the streets never go completely dark between junctions.
static func lamp_list() -> Array[Vector4]:
	var out: Array[Vector4] = []
	var n := CityLayout.N
	var lim := CityLayout.HALF + 11.0
	var s2 := 0.7071
	for i in range(0, n + 1):
		for j in range(0, n + 1):
			var x := CityLayout.road_center(i)
			var z := CityLayout.road_center(j)
			if absf(x - 10.6) < lim and absf(z - 10.6) < lim:
				out.append(Vector4(x - 10.6, z - 10.6, s2, s2))
			if absf(x + 10.6) < lim and absf(z + 10.6) < lim:
				out.append(Vector4(x + 10.6, z + 10.6, -s2, -s2))
	for i in range(0, n + 1):
		for k in range(0, n):
			var c := CityLayout.road_center(i)
			var m := CityLayout.road_center(k) + CityLayout.PITCH * 0.5
			for side in [-1.0, 1.0]:
				out.append(Vector4(m, c + side * 10.6, 0.0, -side))        # road along x
				out.append(Vector4(c + side * 10.6, m, -side, 0.0))        # road along z
	return out


# --- meshes ----------------------------------------------------------------------------------------------------------------

static func _mb(metal: float, rough: float) -> MB:
	var b := MB.new()
	b.uv2 = Vector2(metal, rough)
	return b


static func _finish(b: MB) -> ArrayMesh:
	return b.build(null, true, true)


static func lamp_mesh() -> ArrayMesh:
	var b := _mb(0.8, 0.45)
	var metal := Color(0.075, 0.08, 0.085, 0.0)
	b.cylinder(Vector3(0, 0, 0), 0.15, 7.45, 6, metal, 0.065, false)         # one tapered pole (the grime in the shader darkens its foot)
	b.strut(Vector3(0, 7.3, 0), Vector3(1.1, 7.78, 0), 0.10, metal, false)
	b.strut(Vector3(1.1, 7.78, 0), Vector3(2.35, 7.72, 0), 0.08, metal, false)
	b.box(Vector3(2.5, 7.67, 0), Vector3(1.05, 0.2, 0.44), Color(0.12, 0.125, 0.13, 0.0), false)
	b.uv2 = Vector2(0.0, 0.2)
	var y := 7.565
	b.quad(Vector3(2.08, y, -0.15), Vector3(2.92, y, -0.15), Vector3(2.92, y, 0.15), Vector3(2.08, y, 0.15), Vector3.DOWN, Color(1, 1, 1, EM_LAMP))
	return _finish(b)


static func signal_mesh() -> ArrayMesh:
	var b := _mb(0.7, 0.5)
	var metal := Color(0.10, 0.105, 0.11, 0.0)
	b.cylinder(Vector3(0, 0, 0), 0.12, 5.1, 6, metal, 0.075, false)
	b.strut(Vector3(0, 5.15, 0), Vector3(4.6, 5.3, 0), 0.13, metal, false)
	b.box(Vector3(0.0, 4.75, 0.14), Vector3(0.9, 0.2, 0.03), Color(0.02, 0.18, 0.12, 0.0), false)
	var ys := [5.08, 4.75, 4.42]
	var codes := [EM_RED, EM_AMBER, EM_GREEN]
	for hx in [4.3, 2.4]:
		b.box(Vector3(hx, 4.75, 0.0), Vector3(0.38, 1.12, 0.3), Color(0.03, 0.03, 0.035, 0.0), false)
		b.uv2 = Vector2(0.0, 0.2)
		for k in 3:
			var c := Vector3(hx, ys[k], 0.152)
			b.quad(c + Vector3(-0.1, -0.1, 0), c + Vector3(0.1, -0.1, 0), c + Vector3(0.1, 0.1, 0), c + Vector3(-0.1, 0.1, 0), Vector3.BACK, Color(1, 1, 1, codes[k]))
		b.uv2 = Vector2(0.7, 0.5)
	return _finish(b)


static func bus_stop_mesh() -> ArrayMesh:
	var b := _mb(0.6, 0.5)
	var metal := Color(0.10, 0.105, 0.11, 0.0)
	b.box(Vector3(0, 2.55, 0.1), Vector3(3.3, 0.1, 1.5), Color(0.06, 0.065, 0.07, 0.0))
	b.box(Vector3(0, 2.62, 0.1), Vector3(3.3, 0.04, 1.5), Color(0.13, 0.135, 0.14, 0.0))
	for x in [-1.6, 1.6]:
		b.cylinder(Vector3(x, 0, -0.55), 0.05, 2.5, 6, metal)
		b.cylinder(Vector3(x, 0, 0.7), 0.05, 2.5, 6, metal)
	b.uv2 = Vector2(0.0, 0.08)
	b.box(Vector3(-0.35, 1.25, -0.6), Vector3(2.4, 2.1, 0.03), Color(0.03, 0.045, 0.06, 0.0))      # glass back
	b.uv2 = Vector2(0.6, 0.5)
	b.box(Vector3(1.9, 1.0, -0.6), Vector3(0.9, 1.8, 0.14), Color(0.07, 0.075, 0.08, 0.0))         # poster box housing
	b.uv2 = Vector2(0.0, 0.3)
	b.quad(Vector3(1.45, 0.25, -0.52), Vector3(2.35, 0.25, -0.52), Vector3(2.35, 1.75, -0.52), Vector3(1.45, 1.75, -0.52), Vector3.BACK,
			Color(1, 1, 1, EM_POSTER), Vector2.ZERO, Vector2.ZERO, PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	b.uv2 = Vector2(0.4, 0.6)
	b.box(Vector3(-0.4, 0.5, -0.38), Vector3(1.9, 0.06, 0.4), Color(0.12, 0.10, 0.08, 0.0))       # bench
	for x in [-1.2, 0.4]:
		b.box(Vector3(x, 0.25, -0.38), Vector3(0.05, 0.5, 0.36), metal)
	# route sign on a short pole
	b.cylinder(Vector3(2.2, 0, 0.7), 0.04, 3.0, 6, metal)
	b.box(Vector3(2.2, 3.0, 0.7), Vector3(0.5, 0.5, 0.04), Color(0.1, 0.25, 0.6, 0.0))
	return _finish(b)


static func kiosk_mesh() -> ArrayMesh:
	var b := _mb(0.5, 0.55)
	b.box(Vector3(0, 1.25, 0), Vector3(2.4, 2.5, 1.7), Color(0.07, 0.075, 0.08, 0.0))
	b.box(Vector3(0, 2.58, 0), Vector3(2.7, 0.16, 2.0), Color(0.05, 0.05, 0.055, 0.0))
	b.uv2 = Vector2(0.0, 0.3)
	b.quad(Vector3(-1.0, 0.9, 0.86), Vector3(1.0, 0.9, 0.86), Vector3(1.0, 2.0, 0.86), Vector3(-1.0, 2.0, 0.86), Vector3.BACK,
			Color(1, 1, 1, EM_POSTER), Vector2.ZERO, Vector2.ZERO, PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	b.quad(Vector3(-1.1, 2.15, 0.87), Vector3(1.1, 2.15, 0.87), Vector3(1.1, 2.5, 0.87), Vector3(-1.1, 2.5, 0.87), Vector3.BACK,
			Color(1, 1, 1, EM_BLADE), Vector2.ZERO, Vector2.ZERO, PackedVector2Array([Vector2(0, 0.2), Vector2(0.3, 0.2), Vector2(0.3, 0.0), Vector2(0, 0.0)]))
	b.uv2 = Vector2(0.5, 0.55)
	b.box(Vector3(0, 0.55, 0.9), Vector3(2.2, 0.1, 0.25), Color(0.04, 0.04, 0.045, 0.0))
	return _finish(b)


## A curbside market stall (owner round 3: no vendors): counter with glowing wares, two poles, a striped awning, a lit sign blade. Local +Z is the customer side, the vendor stands at -Z.
static func stall_mesh() -> ArrayMesh:
	var b := _mb(0.3, 0.6)
	var wood := Color(0.52, 0.34, 0.19, 0.0)
	var metal := Color(0.34, 0.36, 0.40, 0.0)
	b.box(Vector3(0.0, 0.5, 0.0), Vector3(2.5, 1.0, 0.95), wood)                                    # counter
	b.box(Vector3(0.0, 1.02, 0.0), Vector3(2.6, 0.06, 1.05), Color(0.55, 0.56, 0.6, 0.0))           # top
	b.box(Vector3(0.0, 0.2, 0.49), Vector3(2.3, 0.3, 0.04), Color(0.15, 0.55, 0.6, 0.0))            # painted skirt
	for sx in [-1.2, 1.2]:
		b.box(Vector3(sx, 1.15, -1.75), Vector3(0.07, 2.3, 0.07), metal)                            # rear poles (the vendor stands between them and the counter)
		b.box(Vector3(sx, 0.95, 0.55), Vector3(0.06, 1.9, 0.06), metal)                             # front poles
	b.box(Vector3(0.0, 1.5, -1.75), Vector3(2.4, 1.0, 0.05), Color(0.95, 0.58, 0.26, EM_GLOW))        # back wall: a warm lit panel, so the vendor in front of it reads as a figure
	b.box(Vector3(0.0, 0.5, -1.75), Vector3(2.4, 1.0, 0.05), Color(0.3, 0.2, 0.16, 0.0))              # its dark lower half behind the counter
	# the awning: four stripes (lit, alternating warm and cool), sloping down to the customers, seen from above and from below
	var cols := [Color(1.0, 0.62, 0.25), Color(0.2, 0.85, 0.9), Color(1.0, 0.3, 0.6), Color(0.95, 0.8, 0.3)]
	for k in 4:
		var x0 := -1.35 + 0.675 * float(k)
		var x1 := x0 + 0.675
		var cc: Color = cols[k]
		var lit := Color(cc.r * 0.75, cc.g * 0.75, cc.b * 0.75, EM_GLOW)
		b.quad(Vector3(x0, 2.32, -1.85), Vector3(x1, 2.32, -1.85), Vector3(x1, 1.98, 0.78), Vector3(x0, 1.98, 0.78), Vector3.UP, lit)
		b.quad(Vector3(x0, 2.32, -1.85), Vector3(x1, 2.32, -1.85), Vector3(x1, 1.98, 0.78), Vector3(x0, 1.98, 0.78), Vector3.DOWN, lit)
	b.box(Vector3(0.0, 1.96, 0.8), Vector3(2.7, 0.1, 0.05), Color(0.08, 0.08, 0.09, 0.0))
	# wares on the counter: crates and glowing orbs
	b.box(Vector3(-0.8, 1.14, 0.1), Vector3(0.55, 0.2, 0.45), Color(0.5, 0.34, 0.18, 0.0))
	b.box(Vector3(0.1, 1.12, 0.1), Vector3(0.55, 0.16, 0.45), Color(0.42, 0.3, 0.17, 0.0))
	b.box(Vector3(0.9, 1.14, 0.1), Vector3(0.5, 0.2, 0.42), Color(0.5, 0.34, 0.18, 0.0))
	for k in 4:
		var ox := -0.9 + 0.6 * float(k)
		var oc: Color = cols[k % 4]
		b.sphere(Vector3(ox, 1.31, 0.12 + 0.05 * float(k % 2)), Vector3(0.11, 0.11, 0.11), 4, 2, Color(oc.r, oc.g, oc.b, EM_GLOW))
	# a lit sign board over the awning
	b.box(Vector3(0.0, 2.62, -1.0), Vector3(1.9, 0.4, 0.06), Color(0.9, 0.5, 0.2, EM_GLOW))
	b.cylinder(Vector3(0.0, 1.72, 0.55), 0.07, 0.1, 6, Color(1.0, 0.8, 0.5, EM_GLOW), -1.0, true)
	return _finish(b)


static func dumpster_mesh() -> ArrayMesh:
	var b := _mb(0.25, 0.65)
	var body := Color(0.10, 0.24, 0.17, 0.0)
	b.box(Vector3(0, 0.62, 0), Vector3(1.9, 1.05, 1.0), body)
	b.box(Vector3(0, 0.12, 0), Vector3(1.8, 0.14, 0.95), Color(0.04, 0.04, 0.04, 0.0))
	var lid := Color(0.06, 0.07, 0.065, 0.0)
	b.box_yaw(Vector3(-0.5, 1.2, 0.0), Vector3(0.95, 0.06, 1.06), 0.0, lid)
	b.box(Vector3(0.45, 1.22, 0.0), Vector3(0.95, 0.06, 1.06), lid)
	for x in [-0.75, 0.75]:
		b.box(Vector3(x, 0.1, 0.45), Vector3(0.14, 0.2, 0.08), Color(0.02, 0.02, 0.02, 0.0))
		b.box(Vector3(x, 0.1, -0.45), Vector3(0.14, 0.2, 0.08), Color(0.02, 0.02, 0.02, 0.0))
	b.box(Vector3(0, 0.85, 0.52), Vector3(1.9, 0.07, 0.04), Color(0.05, 0.05, 0.05, 0.0))
	return _finish(b)


static func trash_mesh() -> ArrayMesh:
	var b := _mb(0.0, 0.38)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var cols: Array[Color] = [Color(0.025, 0.025, 0.03, 0.0), Color(0.04, 0.06, 0.045, 0.0), Color(0.09, 0.09, 0.1, 0.0), Color(0.05, 0.04, 0.03, 0.0)]
	for i in 3:
		var p := Vector3(r.randf_range(-0.6, 0.6), 0.0, r.randf_range(-0.4, 0.4))
		var s := Vector3(r.randf_range(0.28, 0.44), r.randf_range(0.2, 0.32), r.randf_range(0.26, 0.4))
		p.y = s.y * 0.7 + (0.25 if i == 2 else 0.0)
		b.sphere(p, s, 5, 2, cols[r.randi() % cols.size()])
	b.box(Vector3(0.5, 0.12, 0.3), Vector3(0.5, 0.24, 0.4), Color(0.15, 0.10, 0.06, 0.0), false)
	return _finish(b)


static func hydrant_mesh() -> ArrayMesh:
	var b := _mb(0.3, 0.45)
	var red := Color(0.40, 0.035, 0.03, 0.0)
	b.cylinder(Vector3(0, 0, 0), 0.13, 0.7, 6, red, 0.1, false)
	b.sphere(Vector3(0, 0.74, 0), Vector3(0.12, 0.09, 0.12), 6, 2, red)
	b.box(Vector3(0, 0.42, 0), Vector3(0.4, 0.12, 0.12), red, false)
	return _finish(b)


static func barrier_mesh() -> ArrayMesh:
	var b := _mb(0.0, 0.8)
	var profile := PackedVector2Array([Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.24, 0.3), Vector2(0.11, 0.8), Vector2(-0.11, 0.8), Vector2(-0.24, 0.3)])
	b.prism(profile, -1.2, 1.2, Color(0.42, 0.42, 0.40, 0.0))
	# hazard stripes on the top portion
	for k in 4:
		var z0 := -1.2 + 0.6 * k
		var c := Color(0.55, 0.20, 0.03, 0.0) if k % 2 == 0 else Color(0.5, 0.5, 0.48, 0.0)
		b.box(Vector3(0, 0.62, z0 + 0.3), Vector3(0.33, 0.14, 0.58), c)
	b.uv2 = Vector2(0.0, 0.3)
	b.box(Vector3(0, 0.9, 0), Vector3(0.14, 0.12, 0.14), Color(1.0, 0.5, 0.05, EM_FLASHER))
	return _finish(b)


## Concrete planter box with shrubs: low street cover on the sidewalks.
static func planter_mesh() -> ArrayMesh:
	var b := _mb(0.0, 0.8)
	b.box(Vector3(0, 0.42, 0), Vector3(2.2, 0.84, 0.9), Color(0.17, 0.17, 0.175, 0.0))
	b.box(Vector3(0, 0.86, 0), Vector3(2.3, 0.08, 1.0), Color(0.24, 0.24, 0.245, 0.0))
	b.uv2 = Vector2(0.0, 0.9)
	for x in [-0.6, 0.45]:
		b.sphere(Vector3(x, 1.0, 0.0), Vector3(0.55, 0.32, 0.38), 6, 3, Color(0.03, 0.09, 0.045, 0.0))
	return _finish(b)


## Shopfront set (art pass, market street): a cafe table with two stools and a candle, a lit sandwich board, a crate stack with a barrel and two reflective bollards, about 3.4 m wide.
## Local +Z is the street side. One merged mesh, one family: placed in front of about 60 percent of the shopfronts so the sidewalk has things on it.
static func shop_set_mesh() -> ArrayMesh:
	var b := _mb(0.2, 0.6)
	var wood := Color(0.42, 0.26, 0.13, 0.0)
	var metal := Color(0.16, 0.17, 0.19, 0.0)
	# cafe table + stools
	b.cylinder(Vector3(0.1, 0.0, 0.0), 0.2, 0.04, 6, metal, -1.0, true)
	b.cylinder(Vector3(0.1, 0.04, 0.0), 0.035, 0.7, 4, metal, -1.0, false)
	b.cylinder(Vector3(0.1, 0.72, 0.0), 0.42, 0.04, 9, wood, -1.0, true)
	for sx in [-0.62, 0.82]:
		b.cylinder(Vector3(sx, 0.0, 0.05), 0.03, 0.45, 4, metal, -1.0, false)
		b.cylinder(Vector3(sx, 0.45, 0.05), 0.19, 0.06, 6, Color(0.7, 0.14, 0.1, 0.0) if sx < 0.0 else Color(0.08, 0.5, 0.55, 0.0), -1.0, true)
	b.uv2 = Vector2(0.0, 0.3)
	b.cylinder(Vector3(0.12, 0.76, 0.05), 0.045, 0.07, 6, Color(1.0, 0.62, 0.25, EM_AMBER), -1.0, true)               # candle
	b.uv2 = Vector2(0.2, 0.6)
	# sandwich board with a lit chalk panel
	b.box(Vector3(-1.45, 0.55, 0.0), Vector3(0.74, 1.08, 0.07), Color(0.08, 0.08, 0.09, 0.0))
	b.strut(Vector3(-1.45, 0.9, -0.03), Vector3(-1.45, 0.0, -0.4), 0.035, metal, false)
	b.uv2 = Vector2(0.0, 0.3)
	b.quad(Vector3(-1.78, 0.18, 0.04), Vector3(-1.12, 0.18, 0.04), Vector3(-1.12, 0.98, 0.04), Vector3(-1.78, 0.98, 0.04), Vector3.BACK, Color(1, 1, 1, EM_POSTER),
			Vector2.ZERO, Vector2.ZERO, PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	b.uv2 = Vector2(0.2, 0.6)
	# crates, a barrel and a sack
	b.box(Vector3(1.55, 0.25, -0.1), Vector3(0.62, 0.5, 0.5), Color(0.42, 0.28, 0.15, 0.0))
	b.box_yaw(Vector3(1.6, 0.68, -0.08), Vector3(0.5, 0.36, 0.42), 0.35, Color(0.5, 0.34, 0.18, 0.0))
	if DaylightW149.old():
		b.cylinder(Vector3(2.15, 0.0, 0.05), 0.27, 0.8, 6, Color(0.12, 0.3, 0.45, 0.0), 0.25, true)
		b.box(Vector3(2.15, 0.45, 0.05), Vector3(0.56, 0.05, 0.56), Color(0.5, 0.45, 0.1, 0.0), false)
	else:                                                        # w149: a round drum with a round band (a square plate went through it) and boards on the crates
		b.cylinder(Vector3(2.15, 0.0, 0.05), 0.27, 0.8, 8, Color(0.12, 0.3, 0.45, 0.0), 0.255, true)
		b.cylinder(Vector3(2.15, 0.42, 0.05), 0.275, 0.09, 8, Color(0.5, 0.45, 0.1, 0.0), -1.0, false)
		var slit := Color(0.10, 0.06, 0.03, 0.0)
		for y: float in [0.17, 0.34]:                                # the gaps between the boards: front and side of the big crate, front of the small one
			b.quad(Vector3(1.26, y - 0.012, 0.153), Vector3(1.84, y - 0.012, 0.153), Vector3(1.84, y + 0.012, 0.153), Vector3(1.26, y + 0.012, 0.153), Vector3.BACK, slit)
			b.quad(Vector3(1.237, y - 0.012, -0.33), Vector3(1.237, y - 0.012, 0.13), Vector3(1.237, y + 0.012, 0.13), Vector3(1.237, y + 0.012, -0.33), Vector3.LEFT, slit)
		var bs := Basis(Vector3.UP, 0.35)
		for y2: float in [0.62, 0.74]:
			var q: Array[Vector3] = [Vector3(-0.23, y2 - 0.01, 0.213), Vector3(0.23, y2 - 0.01, 0.213), Vector3(0.23, y2 + 0.01, 0.213), Vector3(-0.23, y2 + 0.01, 0.213)]
			for i in 4:
				q[i] = bs * q[i] + Vector3(1.6, 0.0, -0.08)
			b.quad(q[0], q[1], q[2], q[3], bs * Vector3.BACK, slit)
	b.sphere(Vector3(1.0, 0.16, -0.25), Vector3(0.24, 0.16, 0.2), 6, 3, Color(0.6, 0.52, 0.4, 0.0))
	# bollards with a reflective band
	for bx in [-2.1, 2.7]:
		b.cylinder(Vector3(bx, 0.0, 0.5), 0.07, 0.85, 6, metal, -1.0, true)
		b.uv2 = Vector2(0.0, 0.3)
		b.cylinder(Vector3(bx, 0.62, 0.5), 0.075, 0.1, 6, Color(1.0, 0.7, 0.15, EM_AMBER), -1.0, false)
		b.uv2 = Vector2(0.2, 0.6)
	return _finish(b)


## Sidewalk dressing (round 4 street pass): a street tree in a pit, a slatted bench with its back to the shopfront, a litter bin, a post box and a parking meter, about 5 m wide.
## Local +Z is the street side. One merged mesh, one family (one draw), placed in front of about a third of the frontages from its own random stream.
static func street_dress_mesh() -> ArrayMesh:
	var b := _mb(0.1, 0.7)
	var steel := Color(0.12, 0.13, 0.15, 0.0)
	var wood := Color(0.34, 0.2, 0.1, 0.0)
	var leaf_a := Color(0.12, 0.3, 0.15, 0.0)
	var leaf_b := Color(0.16, 0.38, 0.18, 0.0)
	# tree: a grating, a trunk and two crowns (about 100 triangles: the family is drawn all along the sidewalks); the crown stays low and small so it never hides a shop sign
	b.box(Vector3(-1.9, 0.02, 1.1), Vector3(1.0, 0.04, 1.0), Color(0.07, 0.07, 0.08, 0.0), false)
	b.cylinder(Vector3(-1.9, 0.03, 1.1), 0.11, 2.3, 5, Color(0.2, 0.13, 0.08, 0.0), 0.08, false)
	b.sphere(Vector3(-1.9, 2.9, 1.1), Vector3(1.0, 0.8, 1.0), 6, 3, leaf_a)
	b.sphere(Vector3(-1.4, 2.55, 1.3), Vector3(0.65, 0.5, 0.65), 5, 2, leaf_b)
	# bench: a seat and a back rest on two cast ends
	b.box(Vector3(0.4, 0.46, 0.4), Vector3(1.7, 0.05, 0.42), wood, false)
	b.box(Vector3(0.4, 0.78, 0.12), Vector3(1.7, 0.32, 0.04), wood, false)
	for sx in [-0.4, 1.2]:
		b.box(Vector3(sx, 0.36, 0.26), Vector3(0.06, 0.72, 0.4), steel, false)
	# litter bin
	b.cylinder(Vector3(1.85, 0.0, 0.35), 0.21, 0.85, 6, Color(0.1, 0.16, 0.14, 0.0), 0.2, true)
	# post box
	b.box(Vector3(2.45, 0.6, 0.15), Vector3(0.5, 1.0, 0.42), Color(0.04, 0.12, 0.34, 0.0))
	# parking meter
	b.cylinder(Vector3(3.1, 0.0, 0.8), 0.035, 1.15, 4, steel, -1.0, false)
	b.uv2 = Vector2(0.0, 0.3)
	b.box(Vector3(3.1, 1.3, 0.8), Vector3(0.16, 0.26, 0.12), Color(0.35, 0.9, 0.55, EM_GREEN), false)
	return _finish(b)


static func vent_mesh() -> ArrayMesh:
	var b := _mb(0.7, 0.5)
	b.box(Vector3(0, 0.03, 0), Vector3(1.5, 0.06, 1.0), Color(0.04, 0.04, 0.045, 0.0))
	b.uv2 = Vector2(0.0, 0.5)
	for k in 6:
		b.box(Vector3(0, 0.065, -0.4 + k * 0.16), Vector3(1.3, 0.012, 0.06), Color(1.0, 0.45, 0.15, EM_GLOW))
	return _finish(b)


## Plaza furniture set: bollards with light rings around the plaza, two benches, a planter and a lit column.
## `far` (w148-look): the same set for the far cells of the merged window: no posts (their light sprites stay), the seats, a box planter, the lit column.
static func plaza_mesh(far := false) -> ArrayMesh:
	var b := _mb(0.5, 0.5)
	for k in 8:
		var a := TAU * float(k) / 8.0
		var p := Vector3(cos(a), 0.0, sin(a)) * 11.0
		if far:                                                      # 24 cm posts are under two pixels out there: their light sprites stay
			continue
		b.cylinder(p, 0.12, 0.9, 5, Color(0.07, 0.075, 0.08, 0.0), -1.0, false)
		b.uv2 = Vector2(0.0, 0.3)
		b._cap(p + Vector3(0, 0.901, 0), 0.115, 5, Color(0.3, 0.95, 1.0, EM_GLOW), true)      # flat light disc on top (its 1 mm rim is not drawn)
		b.uv2 = Vector2(0.5, 0.5)
	for sgn in [-1.0, 1.0]:
		var c := Vector3(sgn * 4.5, 0.0, 0.0)
		if far:
			b.quad(c + Vector3(-0.25, 0.49, 1.3), c + Vector3(0.25, 0.49, 1.3), c + Vector3(0.25, 0.49, -1.3), c + Vector3(-0.25, 0.49, -1.3), Vector3.UP, Color(0.12, 0.10, 0.08, 0.0))
			continue
		b.box(c + Vector3(0, 0.45, 0), Vector3(0.5, 0.08, 2.6), Color(0.12, 0.10, 0.08, 0.0), false)
		b.box(c + Vector3(-0.22, 0.75, 0), Vector3(0.08, 0.5, 2.6), Color(0.12, 0.10, 0.08, 0.0), false)
		b.box(c + Vector3(0, 0.2, 1.1), Vector3(0.4, 0.4, 0.1), Color(0.05, 0.05, 0.05, 0.0), false)
		b.box(c + Vector3(0, 0.2, -1.1), Vector3(0.4, 0.4, 0.1), Color(0.05, 0.05, 0.05, 0.0), false)
	b.box(Vector3(0, 0.4, 5.5), Vector3(3.0, 0.8, 1.4), Color(0.1, 0.1, 0.105, 0.0), false)
	b.uv2 = Vector2(0.0, 0.9)
	b.sphere(Vector3(0, 1.1, 5.5), Vector3(1.3, 0.7, 0.6), 4 if far else 6, 2, Color(0.03, 0.08, 0.04, 0.0))
	b.uv2 = Vector2(0.4, 0.5)
	b.cylinder(Vector3(0, 0, -5.5), 0.5, 3.6, 4 if far else 8, Color(0.06, 0.065, 0.07, 0.0), -1.0, false)
	b.uv2 = Vector2(0.0, 0.3)
	b.quad(Vector3(-0.45, 1.0, -5.0), Vector3(0.45, 1.0, -5.0), Vector3(0.45, 3.2, -5.0), Vector3(-0.45, 3.2, -5.0), Vector3.BACK,
			Color(1, 1, 1, EM_SCREEN), Vector2.ZERO, Vector2.ZERO, PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	return _finish(b)


static func shaft_mesh() -> ArrayMesh:
	var b := MB.new()
	b.funnel(Vector3(0, 7.5, 0), 0.0, 4.6, 12, 0.12, Color(1, 1, 1, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.verts
	arrays[Mesh.ARRAY_NORMAL] = b.norms
	arrays[Mesh.ARRAY_TEX_UV] = b.uvs
	arrays[Mesh.ARRAY_COLOR] = b.cols
	arrays[Mesh.ARRAY_INDEX] = b.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func glow_quad_mesh() -> ArrayMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var arrays := q.get_mesh_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# --- placement -------------------------------------------------------------------------------------------------------------

## `radius` (metres): the family only draws the instances within that distance of the camera (city_stream.gd); 0 = always all of them.
func add_family(name: String, mesh: Mesh, items: Array, mirror := false, shadow := false, min_quality := 0, radius := 0.0) -> void:
	## items: [Transform3D, custom Color]
	if items.is_empty():
		return
	# The mesh carries vertex COLOR (base colour + emission code). The MultiMesh therefore has instance colours too, written as white:
	# in the Compatibility (GL) renderer a mesh with vertex colours but a MultiMesh without instance colours reads COLOR as 0 (flat slabs,
	# green poles, lost emission codes), while with a white instance colour both renderers see the vertex colour unchanged.
	var mm := MB.new_multimesh(mesh, items.size(), true, true)
	var buf := MB.new_buffer(items.size(), true, true)
	for i in items.size():
		MB.write_instance(buf, i, items[i][0], true, Color.WHITE, true, items[i][1])
	mm.buffer = buf
	parts.append({"name": name, "mm": mm, "kind": &"prop", "mirror": mirror, "shadow": shadow, "min": min_quality, "radius": radius})


func glow_add(pos: Vector3, color: Color, kind: int, size: float, phase := 0.0, seed_v := 0.0) -> void:
	_glow.append([pos, color, kind, size, phase, seed_v])


func _flush_glow() -> void:
	if _glow.is_empty():
		return
	var mm := MB.new_multimesh(glow_quad_mesh(), _glow.size(), true, true)
	var buf := MB.new_buffer(_glow.size(), true, true)
	for i in _glow.size():
		var g: Array = _glow[i]
		MB.write_instance(buf, i, Transform3D(Basis.IDENTITY, g[0]), true, g[1], true, Color(float(g[2]), g[3], g[4], g[5]))
	mm.buffer = buf
	parts.append({"name": "Glow", "mm": mm, "kind": &"glow", "mirror": true, "shadow": false})
	_glow.clear()


static func _lamp_color(variant: float) -> Color:
	var t := clampf(variant * 2.0, 0.0, 1.0)
	var c := Color(1.0, 0.62, 0.30).lerp(Color(0.78, 0.90, 1.0), t)
	return c.lerp(Color(0.45, 0.90, 1.0), clampf(variant * 2.0 - 1.0, 0.0, 1.0))


func build(layout: CityLayout, building_data: Array = []) -> void:
	rng.seed = 90210
	parts.clear()
	_glow.clear()
	kit = Kit.new()
	door_lanes = StreetClutter.grid_for(doors) if StreetClutter.on else {}
	_place_lamps()
	_place_signals()
	_place_bus_stops()
	_place_lot_props(layout)
	_place_corner_props()
	_place_plazas(layout)
	_place_vents()
	if not building_data.is_empty():
		Roofs.new().build(self, layout, building_data)
		Facade.new().build(self, layout, building_data)
	kit.build(self, layout, parts)        # after every other family: it keeps clear of them (and adds its light sprites to the shared Glow family)
	_flush_glow()


func _place_lamps() -> void:
	var items: Array = []
	var shafts: Array = []
	for lamp in lamp_list():
		var dir := Vector2(lamp.z, lamp.w)
		var theta := atan2(-dir.y, dir.x)
		var variant := 0.0
		var r := rng.randf()
		if r > 0.9:
			variant = 1.0
		elif r > 0.72:
			variant = 0.5
		if float(Districts.palette(Districts.look_at(lamp.x, lamp.y))["lamp"]) > 0.5 and r > 0.3:
			variant = 1.0 if r > 0.6 else 0.5                        # glass towers: the street lamps run cool (white and cyan) instead of warm
		var seed_v := rng.randf()
		var xf := Transform3D(Basis(Vector3.UP, theta), Vector3(lamp.x, 0.0, lamp.y))
		items.append([xf, Color(seed_v, variant, 0.0, 1.0)])
		var lens := Vector3(lamp.x + dir.x * 2.5, 7.55, lamp.y + dir.y * 2.5)
		var col := _lamp_color(variant)
		glow_add(lens, Color(col.r, col.g, col.b, 1.5), 1 if seed_v > 0.86 else 0, 6.0, 0.0, seed_v)
		shafts.append([Transform3D(Basis.IDENTITY, Vector3(lens.x, 0.0, lens.z)), Color(col.r, col.g, col.b, 0.55)])
	add_family("Lamps", lamp_mesh(), items, false, false, 0, RADIUS_LAMPS)
	# light shafts: one MultiMesh with instance colour
	var mm := MB.new_multimesh(shaft_mesh(), shafts.size(), true, false)
	var buf := MB.new_buffer(shafts.size(), true, false)
	for i in shafts.size():
		MB.write_instance(buf, i, shafts[i][0], true, shafts[i][1])
	mm.buffer = buf
	parts.append({"name": "LampShafts", "mm": mm, "kind": &"shaft", "mirror": false, "shadow": false, "min": 0, "radius": RADIUS_SHAFTS})


func _place_signals() -> void:
	var items: Array = []
	for i in range(0, CityLayout.N + 1):
		for j in range(0, CityLayout.N + 1):
			var x := CityLayout.road_center(i)
			var z := CityLayout.road_center(j)
			var phase := rng.randf() * 22.0
			# pole A over the road along x (heads face -x), pole B over the road along z (heads face +z)
			var corners := [[Vector3(x + 10.6, 0.0, z - 10.6), -PI * 0.5, 0.0], [Vector3(x - 10.6, 0.0, z + 10.6), 0.0, 11.0]]
			for c in corners:
				var pos: Vector3 = c[0]
				if absf(pos.x) > CityLayout.HALF + 11.0 or absf(pos.z) > CityLayout.HALF + 11.0:
					continue
				var theta: float = c[1]
				var ph: float = phase + c[2]
				var basis := Basis(Vector3.UP, theta)
				items.append([Transform3D(basis, pos), Color(rng.randf(), 0.0, ph, 1.0)])
				for hx in [4.3, 2.4]:
					var ys := [5.08, 4.75, 4.42]
					var cols := [Color(1.0, 0.08, 0.05, 1.3), Color(1.0, 0.62, 0.05, 1.3), Color(0.10, 1.0, 0.45, 1.3)]
					for k in 3:
						var wp := pos + basis * Vector3(hx, ys[k], 0.24)
						glow_add(wp, cols[k], 2, 1.7, ph, float(k))
	add_family("Signals", signal_mesh(), items, false, false, 0, RADIUS_SIGNALS)


func _place_bus_stops() -> void:
	var items: Array = []
	StreetLife.bus_stops.clear()
	var n := CityLayout.N
	for k in 34:
		var axis := rng.randi() % 2
		var road := rng.randi_range(1, n - 1)
		var seg := rng.randi_range(0, n - 1)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var c := CityLayout.road_center(road)
		var m := CityLayout.road_center(seg) + CityLayout.PITCH * 0.5 + rng.randf_range(-14.0, 14.0)
		var pos: Vector3
		var theta: float
		if axis == 0:
			pos = Vector3(m, 0.0, c + side * 11.8)
			theta = PI if side > 0.0 else 0.0
		else:
			pos = Vector3(c + side * 11.8, 0.0, m)
			theta = -side * PI * 0.5
		var bs_c := Color(rng.randf(), 0.0, 0.0, 1.0)
		var bs_g := rng.randf()
		if StreetClutter.blocks_lane(door_lanes, pos.x, pos.z, 1.7):
			continue                                                # w123-clutter: no shelter in front of a door (random stream drawn all the same)
		items.append([Transform3D(Basis(Vector3.UP, theta), pos), bs_c])
		StreetLife.bus_stops.append(pos)                 # w123-life: the near-traffic buses stop here
		glow_add(pos + Basis(Vector3.UP, theta) * Vector3(1.9, 1.0, -0.4), Color(0.7, 0.85, 1.0, 0.7), 0, 3.4, 0.0, bs_g)
	add_family("BusStops", bus_stop_mesh(), items, false, false, 0, RADIUS_BUS_STOPS)


## Dumpsters, trash heaps and lit kiosks in the block alleys and on the sidewalks.
func _place_lot_props(layout: CityLayout) -> void:
	var dump: Array = []
	var trash: Array = []
	var kiosks: Array = []
	var planters: Array = []
	for lot: CityLayout.Lot in layout.lots:
		var bx := -CityLayout.HALF + (lot.block_i + 0.5) * CityLayout.PITCH
		var bz := -CityLayout.HALF + (lot.block_j + 0.5) * CityLayout.PITCH
		var sx := 1.0 if lot.cx > bx else -1.0
		var sz := 1.0 if lot.cz > bz else -1.0
		# alley wall (towards the block centre line) of this lot
		var wall_x := lot.cx - sx * lot.w * 0.5
		if rng.randf() < 0.45:
			var z := lot.cz + sz * (lot.d * 0.5 - rng.randf_range(1.6, 4.5))
			var p := Vector3(wall_x - sx * 1.0, 0.0, z)
			dump.append([Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.08, 0.08)), p), Color(rng.randf(), rng.randf(), 0.0, 1.0)])
			if rng.randf() < 0.8:
				trash.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(-sx * 0.2, 0.0, rng.randf_range(1.6, 2.4) * (1.0 if rng.randf() < 0.5 else -1.0))), Color(rng.randf(), 0.0, 0.0, 1.0)])
		if rng.randf() < 0.55:
			# rubbish bags against the front wall (towards the street)
			var wz := lot.cz + sz * lot.d * 0.5
			var px := lot.cx + rng.randf_range(-lot.w * 0.35, lot.w * 0.35)
			trash.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(px, 0.0, wz + sz * 0.7)), Color(rng.randf(), 0.0, 0.0, 1.0)])
		if rng.randf() < 0.5:
			# a planter box on the sidewalk in front of the shopfront: cover for the street fights
			var wz3 := lot.cz + sz * (lot.d * 0.5 + 2.6)
			planters.append([Transform3D(Basis(Vector3.UP, 0.0 if rng.randf() < 0.5 else PI), Vector3(lot.cx + rng.randf_range(-lot.w * 0.4, lot.w * 0.4), 0.0, wz3)), Color(rng.randf(), 0.0, 0.0, 1.0)])
		if rng.randf() < 0.11 and lot.h < 50.0:
			# lit kiosk on the sidewalk in front, facing the street
			var wz2 := lot.cz + sz * (lot.d * 0.5 + 1.6)
			var theta := 0.0 if sz > 0.0 else PI
			kiosks.append([Transform3D(Basis(Vector3.UP, theta), Vector3(lot.cx + rng.randf_range(-lot.w * 0.3, lot.w * 0.3), 0.0, wz2)), Color(rng.randf(), 0.0, 0.0, 1.0)])
	# shopfront sets: their own random stream per lot (no other placement moves)
	var sets: Array = []
	var r2 := RandomNumberGenerator.new()
	for li in layout.lots.size():
		var lt: CityLayout.Lot = layout.lots[li]
		r2.seed = 4417 + li * 7919
		if r2.randf() > 0.85 or lt.w < 7.0:
			continue
		var lbx := -CityLayout.HALF + (lt.block_i + 0.5) * CityLayout.PITCH
		var lbz := -CityLayout.HALF + (lt.block_j + 0.5) * CityLayout.PITCH
		var lsz := 1.0 if lt.cz > lbz else -1.0
		var sz_pos := Vector3(lt.cx + r2.randf_range(-lt.w * 0.22, lt.w * 0.22), 0.0, lt.cz + lsz * (lt.d * 0.5 + 1.9))
		sets.append([Transform3D(Basis(Vector3.UP, 0.0 if lsz > 0.0 else PI), sz_pos), Color(r2.randf(), 0.0, 0.0, 1.0)])
		if lt.w >= 14.0:
			# a wide frontage gets a second set further along, so the long walls are not bare
			var other := Vector3(lt.cx + (-1.0 if sz_pos.x > lt.cx else 1.0) * r2.randf_range(lt.w * 0.22, lt.w * 0.38), 0.0, sz_pos.z + lsz * r2.randf_range(-0.3, 0.3))
			var bas := Basis(Vector3.UP, (0.0 if lsz > 0.0 else PI) + r2.randf_range(-0.12, 0.12))
			sets.append([Transform3D(bas, other), Color(r2.randf(), 0.0, 0.0, 1.0)])
	add_family("ShopSets", shop_set_mesh(), sets, false, false, 0, RADIUS_SHOP_SETS)
	# sidewalk dressing: its own random stream per lot, nothing else moves
	var dress: Array = []
	StreetLife.benches.clear()
	var r3 := RandomNumberGenerator.new()
	for li in layout.lots.size():
		var ld: CityLayout.Lot = layout.lots[li]
		r3.seed = 9113 + li * 6151
		if r3.randf() > 0.3 or ld.w < 9.0:
			continue
		var dbz := -CityLayout.HALF + (ld.block_j + 0.5) * CityLayout.PITCH
		var dsz := 1.0 if ld.cz > dbz else -1.0
		var dpos := Vector3(ld.cx + r3.randf_range(-ld.w * 0.25, ld.w * 0.25), 0.0, ld.cz + dsz * (ld.d * 0.5 + 1.25))
		var dcol := Color(r3.randf(), 0.0, 0.0, 1.0)
		if StreetLife.critic:                                                 # w123-critic: the bench set is solid now: slide it along the front out of every door lane (no rng drawn)
			var dbas := Basis(Vector3.UP, 0.0 if dsz > 0.0 else PI)
			var moved := false
			for step in 13:
				var sh := float((step + 1) / 2) * (1.0 if step % 2 == 1 else -1.0) * 1.0
				if absf(dpos.x + sh - ld.cx) > ld.w * 0.5 - 2.0:
					continue
				var dctr := dpos + Vector3(sh, 0.0, 0.0) + dbas * Vector3(0.4, 0.0, 0.4)
				if not StreetClutter.blocks_lane(door_lanes, dctr.x, dctr.z, 1.0) and not StreetClutter.blocks_lane(door_lanes, dpos.x + sh, dpos.z, 1.0):
					dpos.x += sh
					moved = true
					break
			if not moved:
				continue
		dress.append([Transform3D(Basis(Vector3.UP, 0.0 if dsz > 0.0 else PI), dpos), dcol])
		var seat := dpos + Basis(Vector3.UP, 0.0 if dsz > 0.0 else PI) * Vector3(0.4, 0.0, 0.5)
		StreetLife.benches.append(Vector3(seat.x, dsz, seat.z))           # w123-life: somebody sits here (StreetLife)
	add_family("StreetDress", street_dress_mesh(), dress, false, false, 0, RADIUS_STREET_DRESS)
	var stalls: Array = []
	for site: Dictionary in StreetVendors.sites():                      # no rng here: the other placements keep their stream
		stalls.append([Transform3D(Basis(Vector3.UP, float(site["yaw"])), site["pos"]), Color(fposmod(float(stalls.size()) * 0.6180339, 1.0), 0.0, 0.0, 1.0)])
	add_family("MarketStalls", stall_mesh(), stalls, false, false, 0, RADIUS_STALLS)
	for st in stalls:
		var sxf: Transform3D = st[0]
		glow_add(sxf.origin + sxf.basis * Vector3(0.0, 1.6, 0.5), Color(1.0, 0.8, 0.5, 0.9), 1, 3.0, 0.0, fposmod(sxf.origin.x * 0.137, 1.0))
	add_family("Dumpsters", dumpster_mesh(), dump, false, false, 0, RADIUS_DUMPSTERS)
	add_family("Trash", trash_mesh(), trash, false, false, 1, RADIUS_TRASH)
	kit.fold_family(Kit.KIOSK_LIT, kiosk_mesh(), kiosks)
	planters = StreetClutter.filter_items(planters, door_lanes, 1.1)
	add_family("Planters", planter_mesh(), planters, false, false, 0, RADIUS_PLANTERS)
	for k in kiosks.size():
		var xf: Transform3D = kiosks[k][0]
		glow_add(xf.origin + xf.basis * Vector3(0.0, 1.4, 1.0), Color(0.9, 0.95, 1.0, 0.8), 1, 3.2, 0.0, rng.randf())


func _place_corner_props() -> void:
	var hyd: Array = []
	var barr: Array = []
	var n := CityLayout.N
	for i in range(1, n):
		for j in range(1, n):
			var x := CityLayout.road_center(i)
			var z := CityLayout.road_center(j)
			if rng.randf() < 0.5:
				var sx := 1.0 if rng.randf() < 0.5 else -1.0
				var sz := 1.0 if rng.randf() < 0.5 else -1.0
				hyd.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(x + sx * 10.5, 0.0, z + sz * 14.0)), Color(rng.randf(), 0.0, 0.0, 1.0)])
	# road works: a row of barriers along a kerb, with flashers
	for k in 10:
		var axis := rng.randi() % 2
		var road := rng.randi_range(1, n - 1)
		var seg := rng.randi_range(0, n - 1)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var c := CityLayout.road_center(road)
		var m := CityLayout.road_center(seg) + CityLayout.PITCH * 0.5 + rng.randf_range(-12.0, 12.0)
		var cnt := rng.randi_range(3, 5)
		for q in cnt:
			var along := m + (float(q) - float(cnt) * 0.5) * 2.5
			var lat := c + side * 8.6
			var pos := Vector3(along, 0.0, lat) if axis == 0 else Vector3(lat, 0.0, along)
			var theta := 0.0 if axis == 1 else PI * 0.5
			barr.append([Transform3D(Basis(Vector3.UP, theta), pos), Color(rng.randf(), 0.0, float(q), 1.0)])
			if q == 0 or q == cnt - 1:
				glow_add(pos + Vector3(0, 0.9, 0), Color(1.0, 0.5, 0.08, 1.0), 4, 1.6, 0.0, rng.randf())
	kit.fold_family(Kit.HYDRANT, hydrant_mesh(), hyd)
	add_family("Barriers", barrier_mesh(), barr, false, false, 0, RADIUS_BARRIERS)


func _place_plazas(layout: CityLayout) -> void:
	var items: Array = []
	for p in layout.plazas:
		var r1 := rng.randf()
		var r2 := rng.randf()
		if ArmourSites.claims(p.x, p.y):
			continue                                                # wave 118: the ARMY YARD and the city helipads stand on this lot (the random stream is drawn all the same: nothing else moves)
		items.append([Transform3D(Basis(Vector3.UP, 0.0), Vector3(p.x, 0.0, p.y)), Color(r1, 0.0, 0.0, 1.0)])
		glow_add(Vector3(p.x, 3.6, p.y - 5.5), Color(0.5, 0.9, 1.0, 1.1), 0, 6.0, 0.0, r2)
	if OS.get_environment("W148_OLD") == "1":
		add_family("Plazas", plaza_mesh(), items, false, false, 0, RADIUS_PLAZAS)
	else:
		kit.fold_family(Kit.PLAZA, plaza_mesh(), items, plaza_mesh(true))


## Steam vents: grates on the roads near kerbs and at alley mouths (the steam itself is built by city_misc.gd).
func _place_vents() -> void:
	var items: Array = []
	var n := CityLayout.N
	vents.clear()
	for k in 16:
		var axis := rng.randi() % 2
		var road := rng.randi_range(0, n)
		var seg := rng.randi_range(0, n - 1)
		var c := CityLayout.road_center(road)
		var m := CityLayout.road_center(seg) + rng.randf_range(16.0, CityLayout.PITCH - 16.0)
		var lat := c + (rng.randf_range(6.2, 8.8) * (1.0 if rng.randf() < 0.5 else -1.0))
		var pos := Vector3(m, 0.0, lat) if axis == 0 else Vector3(lat, 0.0, m)
		if absf(pos.x) > CityLayout.HALF - 12.0 or absf(pos.z) > CityLayout.HALF - 12.0:
			continue
		var theta := 0.0 if axis == 0 else PI * 0.5
		items.append([Transform3D(Basis(Vector3.UP, theta), pos), Color(rng.randf(), 0.0, 0.0, 1.0)])
		vents.append(pos)
		glow_add(pos + Vector3(0, 0.15, 0), Color(1.0, 0.5, 0.2, 0.8), 0, 2.6, 0.0, rng.randf())
	# a few fixed vents along the spawn avenue so the first street already carries visible steam
	for sp: Vector3 in [Vector3(-52.0, 0.0, -7.4), Vector3(-14.0, 0.0, 8.0), Vector3(-66.0, 0.0, 8.4), Vector3(-34.0, 0.0, -8.2)]:
		items.append([Transform3D(Basis(Vector3.UP, 0.0), sp), Color(rng.randf(), 0.0, 0.0, 1.0)])
		vents.append(sp)
		glow_add(sp + Vector3(0, 0.15, 0), Color(1.0, 0.5, 0.2, 0.8), 0, 2.6, 0.0, rng.randf())
	# more vents at the kerbs and alley mouths of the streets, from their own random stream (nothing placed after this moves)
	var vr := RandomNumberGenerator.new()
	vr.seed = 8088
	for k in 18:
		var axis2 := vr.randi() % 2
		var road2 := vr.randi_range(1, n - 1)
		var seg2 := vr.randi_range(0, n - 1)
		var c2 := CityLayout.road_center(road2)
		var m2 := CityLayout.road_center(seg2) + vr.randf_range(16.0, CityLayout.PITCH - 16.0)
		var lat2 := c2 + (vr.randf_range(6.4, 8.6) * (1.0 if vr.randf() < 0.5 else -1.0))
		var pos2 := Vector3(m2, 0.0, lat2) if axis2 == 0 else Vector3(lat2, 0.0, m2)
		if absf(pos2.x) > CityLayout.HALF - 12.0 or absf(pos2.z) > CityLayout.HALF - 12.0:
			continue
		items.append([Transform3D(Basis(Vector3.UP, 0.0 if axis2 == 0 else PI * 0.5), pos2), Color(vr.randf(), 0.0, 0.0, 1.0)])
		vents.append(pos2)
		glow_add(pos2 + Vector3(0, 0.15, 0), Color(1.0, 0.5, 0.2, 0.8), 0, 2.6, 0.0, vr.randf())
	kit.fold_family(Kit.VENT_GRATE, vent_mesh(), items)
