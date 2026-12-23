extends SceneTree
## Turns the json of build_citizen_w147.py into the crowd's resources: assets/models/citizen_w147_{hi,near,far}.res (one surface ArrayMesh each: CUSTOM0 = surface, piece / 20, baked shade, part
## tag; CUSTOM1 = the two strongest bones and the weight of the first, / 255) and assets/anim/citizen_w147.res (RGBA half float, 3 texels per bone, one row per frame; meta "clips", "bones", "rest").
## Run by tools/citizen/build.sh.


func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var bones: Array = d["bones"]
	for k: String in d["meshes"]:
		var m: Dictionary = d["meshes"][k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var vf: Array = m["v"]
		var nf: Array = m["n"]
		for i in vf.size() / 3:
			v.append(Vector3(vf[i * 3], vf[i * 3 + 1], vf[i * 3 + 2]))
			n.append(Vector3(nf[i * 3], nf[i * 3 + 1], nf[i * 3 + 2]).normalized())
		var c0 := PackedByteArray()
		for x: float in m["s"]:
			c0.append(clampi(roundi(x * 255.0), 0, 255))
		var c1 := PackedByteArray()
		for x: float in m["b"]:
			c1.append(int(x))
		var idx := PackedInt32Array()
		for x: float in m["i"]:
			idx.append(int(x))
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_CUSTOM0] = c0
		arr[Mesh.ARRAY_CUSTOM1] = c1
		arr[Mesh.ARRAY_INDEX] = idx
		# like every imported model it gets Godot's LOD chain (the wave 146 crowd's citizen.glb had one too)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "", (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		im.generate_lods(60.0, 25.0, [])
		for l in im.get_surface_lod_count(0):
			print("  lod ", l, " size ", im.get_surface_lod_size(0, l), " tris ", im.get_surface_lod_indices(0, l).size() / 3)
		var am := im.get_mesh()
		am.resource_name = "CitizenW147_" + k
		am.custom_aabb = AABB(Vector3(-0.95, -0.1, -0.95), Vector3(1.9, 2.4, 1.9))
		print(k, " ", idx.size() / 3, " ", ResourceSaver.save(am, "res://assets/models/citizen_w147_%s.res" % k, ResourceSaver.FLAG_COMPRESS))
	var rows := int(d["rows"])
	var a: Array = d["anim"]
	var img := Image.create(bones.size() * 3, rows, false, Image.FORMAT_RGBAH)
	for y in rows:
		for x in bones.size() * 3:
			var o := (y * bones.size() * 3 + x) * 4
			img.set_pixel(x, y, Color(a[o], a[o + 1], a[o + 2], a[o + 3]))
	var t := ImageTexture.create_from_image(img)
	t.resource_name = "CitizenW147Anim"
	t.set_meta(&"clips", d["clips"])
	t.set_meta(&"bones", bones)
	t.set_meta(&"rest", d["rest"])
	print("anim ", img.get_size(), " ", ResourceSaver.save(t, "res://assets/anim/citizen_w147.res", ResourceSaver.FLAG_COMPRESS))
	quit()
