extends RefCounted
## w135-vehicles probe (not a check): triangles of every procedural roster model (W135C_OLD=1: the sharp wave 134 boxes).
const TIMEOUT_SECONDS := 200


func run(_h: Node) -> void:
	for k: StringName in VehicleSpecs.ROSTER:
		var sp: Dictionary = VehicleSpecs.SPECS.get(k, {})
		if not sp.has("procedural"):
			continue
		var m := VehicleCraftModels.build(String(sp["procedural"]), sp)
		var n := 0
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh is ArrayMesh:
				for s in mi.mesh.get_surface_count():
					n += mi.mesh.surface_get_array_len(s) / 3
		print("TRIS %s %d %d" % [k, n, TankModels.tri_count(k)])
		m.free()
