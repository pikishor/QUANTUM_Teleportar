extends RefCounted
## Dev: triangles of the street detail mesh and of every district row per level, at the spawn (the perf view). tools/test.sh tests/dev_w148_tris.gd
const Rows := preload("res://scripts/world/city_district_rows.gd")


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await TestLib.frames(host, 3)
	var sd := StreetDetail.instance
	if not sd.built:
		sd.build()
	for q in 3:
		city.set_quality(q)
		sd.update(Vector2(-30, 4), true)
		var arr := (sd.mesh as ArrayMesh).surface_get_arrays(0) if sd.mesh.get_surface_count() > 0 else []
		print("TRIS q%d mesh %d rows %d levels %s" % [q, (arr[0] as PackedVector3Array).size() / 3 if not arr.is_empty() else -1, sd.row_tris, str(sd.row_levels)])
	sd.district_rows.finish_geometry()
	for it: Dictionary in sd.district_rows.items:
		print("TRIS row d%d dist %.0f level %d  full %d near %d far %d rooms %d sets %d" % [it["district"], Vector2(-30, 4).distance_to(Vector2(it["mid"].x, it["mid"].z)), Rows.row_level(it, Vector2(-30, 4)), it["tris_full"], it["tris_near"], it["tris_far"], it["rooms"].size(), it["sets"].size()])
	TestLib.check(true, "listed")
