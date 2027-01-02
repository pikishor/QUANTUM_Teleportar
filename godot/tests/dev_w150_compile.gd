extends RefCounted
## Loads the scripts named in W150_LOAD (comma list, default: the w150-city ones) so their parse errors show in seconds.
func run(_h: Node) -> void:
	var l := OS.get_environment("W150_LOAD")
	for p in (l if l != "" else "world/arch_styles,world/detail_kit,world/facade_relief,world/window_units,world/arch_detail,world/city,rail/train_kit,rail/train,rail/rail_world").split(","):
		var s := load("res://scripts/%s.gd" % p) as GDScript
		TestLib.check(s != null and s.can_instantiate(), p)
	if OS.get_environment("W150_BUILD") != "":
		var A: GDScript = load("res://scripts/world/arch_detail.gd")
		var layout := CityLayout.new()
		var B = (load("res://scripts/world/city_buildings.gd") as GDScript).new()
		B.assign(layout)
		var doors: Array = (load("res://scripts/world/city_doors.gd") as GDScript).call("compute", layout, B.buildings)
		var seen := {}
		for b in B.buildings:
			var key: int = b.arch * 10 + (1 if b.lot.h > 40.0 else 0)
			if seen.has(key):
				continue
			seen[key] = true
			for q in 4:
				var res := {}
				var t := Time.get_ticks_usec()
				A.call("build", b, doors[b.index]["wall"], doors[b.index]["normal"], q, res)
				print("ARCH %d h%d q%d tris %d  %.1f ms" % [b.arch, int(b.lot.h), q, (res["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if res.has("arrays") else 0, (Time.get_ticks_usec() - t) / 1000.0])
