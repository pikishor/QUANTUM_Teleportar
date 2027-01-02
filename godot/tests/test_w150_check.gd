extends RefCounted
## w150 check pass: the shop awning is closed at both ends and lined (from below it was a black wedge stuck on the wall), and the concrete of platforms and tunnels has joints.


func run(_host: Node) -> void:
	var mesh: ArrayMesh = (load("res://scripts/world/city_roofs.gd") as GDScript).awning_mesh()
	var arr := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var ends := 0
	var black := 0
	for i in normals.size():
		if absf(normals[i].x) > 0.9:
			ends += 1
		if cols[i].get_luminance() < 0.03:
			black += 1
	TestLib.check(ends >= 8, "the awning has both ends (%d end vertices)" % ends)
	TestLib.check(black == 0, "the awning has no black face (%d black vertices)" % black)
	TestLib.check((load("res://assets/shaders/rail_kit.gdshader") as Shader).code.contains("joint"), "platform and tunnel concrete has joints")
	var sky: RefCounted = (load("res://scripts/world/city_skyline.gd") as GDScript).new()
	RailNet.ensure()
	sky.call("build")
	var on_line := 0
	for r: Rect2 in sky.get("rects"):
		for i in 5:
			for j in 5:
				var at := r.position + r.size * Vector2(i, j) * 0.25
				var rn := RailNet.nearest(at.x, at.y)
				if int(rn[1]) >= 0 and int(rn[3]) != RailNet.MODE_TUNNEL and float(rn[0]) < 8.0:
					on_line += 1
	TestLib.check(on_line == 0, "no skyline tower stands on a line or a platform (%d footprint points do)" % on_line)
