extends RefCounted
## Dev: every mesh triangle that stands inside the shop rooms of the district rows (what pokes through a back wall). tools/test.sh tests/dev_w148_room.gd
const Rows := preload("res://scripts/world/city_district_rows.gd")
const TIMEOUT_SECONDS := 140.0


func run(host: Node) -> void:
	var world := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(world)
	await TestLib.frames(host, 3)
	if not StreetDetail.instance.built:
		StreetDetail.instance.build()
	var dr: Rows = StreetDetail.instance.district_rows
	var boxes: Array = []
	for it: Dictionary in dr.items:
		for r: Array in it["rooms"]:
			var a: int = it["a"]
			var c := Rows.world(a, it["line"], r[0], r[1] * (r[2] - 0.45), 1.4)
			var h := Vector3(2.4, 1.0, 0.38) if a == 0 else Vector3(0.38, 1.0, 2.4)
			boxes.append([AABB(c - h, h * 2.0), "%s a%d u%.1f sg%d f%.2f" % [it["district"], a, r[0], int(r[1]), r[2]], it, r])
	print("ROOMS ", boxes.size())
	var kit: RefCounted = world.street_kit()
	for b: Array in boxes:
		var c: Vector3 = (b[0] as AABB).get_center()
		for pl: Dictionary in kit.placements:
			var w: Vector3 = pl["pos"]
			if w.y < 6.0 and maxf(absf(w.x - c.x), absf(w.z - c.z)) < 4.0:
				print("KIT ", kit.kind_name(int(pl["kind"])), " ", w - c, " room ", b[1])
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		var mm := n as MultiMeshInstance3D
		var mi := n as MeshInstance3D
		var xs: Array = []
		var mesh: Mesh = null
		if mi != null and mi.mesh != null:
			mesh = mi.mesh
			xs.append(mi.global_transform)
		elif mm != null and mm.multimesh != null and mm.multimesh.mesh != null:
			mesh = mm.multimesh.mesh
			for i in mm.multimesh.instance_count:
				xs.append(mm.global_transform * mm.multimesh.get_instance_transform(i))
		if mesh == null:
			continue
		var ab := mesh.get_aabb()
		var faces := PackedVector3Array()
		var tally := {}
		for x: Transform3D in xs:
			var wab := x * ab
			for b: Array in boxes:
				if not wab.intersects(b[0]):
					continue
				if faces.is_empty():
					faces = mesh.get_faces()
				var k := 0
				for i in range(0, faces.size(), 3):
					var t := AABB(x * faces[i], Vector3.ZERO).expand(x * faces[i + 1]).expand(x * faces[i + 2])
					if t.intersects(b[0]):
						k += 1
				if k > 0:
					tally[b[1]] = int(tally.get(b[1], 0)) + k
		if not tally.is_empty():
			print("IN ROOM ", world.get_path_to(n), " vis ", n.is_visible_in_tree(), " ", tally.size(), " rooms ", str(tally).left(260))
	TestLib.check(true, "listed")
