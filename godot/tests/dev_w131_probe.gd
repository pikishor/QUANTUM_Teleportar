extends RefCounted
## w131-testarea dev probe: what stands on the test grounds that is not the grounds' own (names of the top nodes of every visible 3D instance within 60 m of the hero).
const TIMEOUT_SECONDS := 140
const D := preload("res://scripts/testarea/test_area_data.gd")
func run(host: Node) -> void:
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	await TestLib.frames(host, 10)
	TestArea.go_there()
	for i in 600:
		await host.get_tree().physics_frame
	var p := Game.player as Player
	var seen := {}
	for n in host.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or g.global_position.distance_to(p.global_position) > 120.0:
			continue
		var path := str(g.get_path())
		if path.contains("TestArea") or path.contains("Player") or path.contains("Terrain"):
			continue
		var key := path.get_slice("/", 3) + "/" + path.get_slice("/", 4) + "/" + path.get_slice("/", 5)
		seen[key] = int(seen.get(key, 0)) + 1
	for n in host.get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null or not (n as Node3D).is_visible_in_tree():
			continue
		var cnt := 0
		var vis := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in vis:
			var x := (n as Node3D).global_transform * mm.get_instance_transform(i)
			if x.origin.distance_to(p.global_position) < 120.0:
				cnt += 1
		if cnt > 0:
			print("NEAR MM ", str(n.get_path()), " x", cnt)
	for k in seen:
		print("NEAR ", k, " x", seen[k])
	TestLib.check(true, "probe")
	main.queue_free()
	await TestLib.frames(host, 2)
