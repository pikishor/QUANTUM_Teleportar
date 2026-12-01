extends RefCounted
## w134-world: how many buildings / triangles the city's families hold (dev probe for the air view budget).
const TIMEOUT_SECONDS := 120

func run(h: Node) -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	for i in 20:
		await h.get_tree().physics_frame
	var city := Game.world as City
	for f in city._stream.families:
		print("FAM %-22s total %6d tris/inst %6d radius %5.0f scale %.2f height_fade %s" % [f.name, f.total, f.tris, f.radius, f.scale, f.height_fade])
	TestLib.check(true, "ran")
	main.queue_free()
	await h.get_tree().physics_frame
