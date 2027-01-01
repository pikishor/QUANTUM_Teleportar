extends RefCounted
## w150: what stands on the roof edge of a tower and is seen down the street and across the city, so the skyline is not a row of flat lids: stepped pylons (ART DECO), glass screens (GLASS
## CURTAIN, STEEL FINS), a steel frame (EXOSKELETON), lift towers (BRUTALIST), water tanks (WAREHOUSE, BRICK WALK-UP). One family, one draw call, MED and up; the mesh holds the five and the
## instance keeps one (prop_core.gdshaderinc, the same way as city_facade.gd). Everything keeps to the outer metre of the roof, the middle stays free for landings and pads.

const MB := preload("res://scripts/world/mesh_builder.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const Arch := preload("res://scripts/world/arch_styles.gd")
const RADIUS := 340.0
const MODULES := 8.0


static func mesh() -> ArrayMesh:
	var b := MB.new()
	var stone := Color(0.21, 0.18, 0.13, 0.0)
	b.uv2 = Vector2(0.0, 0.8)
	b.uv = Vector2(-1.0, 0.0)                                  # 0: stepped pylons at the corners and the middles of the sides
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		b.box(Vector3(s.x * 0.45, 1.7, s.y * 0.45), Vector3(0.10, 3.4, 0.10), stone, false)
	b.uv2 = Vector2(0.6, 0.35)
	for s: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		b.box(Vector3(s.x * 0.47, 2.2, s.y * 0.47), Vector3(0.06 if s.x != 0.0 else 0.16, 4.4, 0.06 if s.y != 0.0 else 0.16), Color(0.24, 0.17, 0.06, 0.0), false)
	b.uv = Vector2(-2.0, 0.0)                                  # 1: a screen round the plant deck
	b.uv2 = Vector2(0.7, 0.25)
	for s: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		b.box(Vector3(s.x * 0.475, 1.9, s.y * 0.475), Vector3(0.012 if s.x != 0.0 else 0.95, 3.0, 0.012 if s.y != 0.0 else 0.95), Color(0.08, 0.115, 0.14, 0.0), true)
	b.uv = Vector2(-3.0, 0.0)                                  # 2: a frame on four posts
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		b.box(Vector3(s.x * 0.47, 2.6, s.y * 0.47), Vector3(0.03, 5.2, 0.03), Color(0.14, 0.055, 0.03, 0.0), false, b.uv2, MB.F_TOP)
	for s: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		b.box(Vector3(s.x * 0.47, 5.2, s.y * 0.47), Vector3(0.03 if s.x != 0.0 else 0.97, 0.5, 0.03 if s.y != 0.0 else 0.97), Color(0.14, 0.055, 0.03, 0.0), true, b.uv2, MB.F_ENDS if s.y == 0.0 else (MB.F_PX | MB.F_NX))
	b.uv = Vector2(-4.0, 0.0)                                  # 3: two blind towers on one side
	b.uv2 = Vector2(0.0, 0.9)
	b.box(Vector3(-0.38, 2.8, -0.42), Vector3(0.24, 5.6, 0.16), Color(0.15, 0.148, 0.14, 0.0), false)
	b.box(Vector3(0.28, 1.7, -0.43), Vector3(0.34, 3.4, 0.14), Color(0.15, 0.148, 0.14, 0.0), false)
	b.uv = Vector2(-5.0, 0.0)                                  # 4: a water tank on legs (metres: the instance is not scaled)
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		b.box(Vector3(s.x * 0.95, 1.3, s.y * 0.95), Vector3(0.16, 2.6, 0.16), Color(0.05, 0.05, 0.052, 0.0), false, b.uv2, MB.F_TOP)
	b.cylinder(Vector3(0, 2.6, 0), 1.45, 2.8, 9, Color(0.115, 0.07, 0.04, 0.0), 1.35, false, true)
	b.cylinder(Vector3(0, 5.4, 0), 1.6, 1.1, 9, Color(0.075, 0.075, 0.08, 0.0), 0.06, false)
	return b.build(null, true, true)


static func module_of(style: int) -> int:
	match style:
		Arch.DECO:
			return 0
		Arch.GLASS, Arch.FINS:
			return 1
		Arch.EXO:
			return 2
		Arch.BRUTAL:
			return 3
		Arch.WAREHOUSE, Arch.WALKUP:
			return 4
	return -1


static func items(buildings: Array) -> Array:
	var out: Array = []
	for b in buildings:
		var m := module_of(b.arch)
		if m < 0 or (m == 4 and int(b.index) % 2 == 1) or (m != 4 and b.lot.h < 26.0):
			continue
		var lot: CityLayout.Lot = b.lot
		var pi := (BM.CLASSES[b.cls] as Array).size() - 1
		var p: Array = BM.CLASSES[b.cls][pi]
		var c := BM.cut(b.cls, pi)
		if c != Vector2.ZERO and m != 4:                          # a top with cut corners: the rectangle that fits into it
			c *= 0.5
		var x0 := (float(p[0]) + c.x) * lot.w
		var x1 := (float(p[1]) - c.x) * lot.w
		var z0 := (float(p[2]) + c.y) * lot.d
		var z1 := (float(p[3]) - c.y) * lot.d
		var mid := Vector3(lot.cx + (x0 + x1) * 0.5, lot.h, lot.cz + (z0 + z1) * 0.5)
		var bx := -CityLayout.HALF + (lot.block_i + 0.5) * CityLayout.PITCH
		var bz := -CityLayout.HALF + (lot.block_j + 0.5) * CityLayout.PITCH
		var xf := Transform3D(Basis.from_scale(Vector3(x1 - x0, 1.0, z1 - z0)), mid)
		if m == 3 and lot.cz < bz:                                # the towers stand on the side away from the street
			xf.basis = Basis(Vector3.UP, PI) * xf.basis
		elif m == 4:
			xf = Transform3D(Basis.IDENTITY, Vector3(lot.cx + (x0 + 2.4 if lot.cx > bx else x1 - 2.4), lot.h, lot.cz + (z0 + 2.4 if lot.cz > bz else z1 - 2.4)))
		out.append([xf, Color(fposmod(float(b.index) * 0.377, 1.0), 0.0, 0.0, (float(m) + 0.5) / MODULES)])
	return out
