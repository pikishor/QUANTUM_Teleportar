extends SceneTree
func _init() -> void:
	for nm in ["foes/r136_shield_bearer", "foes/em136_stalker", "foes/r135_hiveling", "foes/em136_bulwark"]:
		var ps := load("res://assets/models/%s.glb" % nm) as PackedScene
		if ps == null:
			print(nm, " missing"); continue
		var root := ps.instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var sd := RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0)
			var lods: Array = sd.get("lods", [])
			var s := ""
			for l in lods:
				s += " %d" % ((l["index_data"] as PackedByteArray).size() / (4 if sd.get("vertex_count", 0) > 65535 else 2) / 3)
			var a := mi.mesh.surface_get_arrays(0)
			print(nm, " ", mi.name, " tris ", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " lods", s)
	quit()
