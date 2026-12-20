extends RefCounted
## w145 dev probe (headless): what the street-kit window holds at the spawn per tier (props, kit pieces, landmarks near / far) and the sky bridges in the street-detail mesh. tools/test.sh tests/dev_w145_window.gd

const Skyway := preload("res://scripts/world/city_skyway.gd")


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	var kw = city.kit_window()
	var spawn := Vector2(Game.SPAWN.x, Game.SPAWN.z)
	var sd := StreetDetail.instance
	if sd != null and not sd.built:
		sd.build()
	for q in 3:
		city.set_quality(q)
		city.update_streaming(spawn, true)
		if sd != null:
			sd.q_scale = [0.65, 0.85, 1.0][q]
			sd.update(spawn, true)
		print("W145WIN q%d tris=%d near_props=%d far_props=%d kc=%d landmark_tris=%d | street detail %d, skyway %d %s" % [q, kw.triangles, kw.near_props, kw.far_props, kw.kc_props, kw.landmark_tris,
			sd.triangles if sd != null else -1, sd.setpiece_tris if sd != null else -1, str(sd.setpiece_levels) if sd != null else "-"])
	for it: Dictionary in city.landmarks().items:
		var p: Vector3 = it["pos"]
		print("W145LM %s d=%.0f near=%d far=%d" % [it["id"], Vector2(p.x, p.z).distance_to(spawn), int(it["near"]["count"]) / 3, int(it["far"]["count"]) / 3])
	for it: Dictionary in city.skyway().items:
		var m: Vector3 = it["mid"]
		print("W145SW mid=%s span=%.1f d=%.0f near=%d far=%d" % [str(m.round()), it["span"], Vector2(m.x, m.z).distance_to(spawn), Skyway.triangle_count(it["near"]), Skyway.triangle_count(it["far"])])
		print("W145SW   full=%d" % Skyway.triangle_count(it["full"]))
	TestLib.check(true, "probe")
	city.queue_free()
