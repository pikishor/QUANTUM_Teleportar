extends RefCounted
## w137-world development probe: the door census (how many of the city's doors lead into a real walk-in building).   Run: tools/test.sh tests/dev_w137_world.gd
const TIMEOUT_SECONDS := 140


func run(host: Node) -> void:
	for f in ["user://progress.cfg", "user://save.cfg", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	var city := Game.world as City
	var tf := TowerFloors.instance
	if tf.towers.is_empty():
		tf._collect()
	var doors: Array = city.doors
	var n_tower := 0
	var n_shop := 0
	var n_use := 0
	var use_cls := {}
	var use_type := {}
	var by_lot := {}
	for b in city.building_data:
		by_lot[b.lot.index] = b
	for d: Dictionary in doors:
		if d.get("tower", false):
			n_tower += 1
		elif d.get("walk_in", false):
			n_shop += 1
		else:
			n_use += 1
			var b = by_lot.get(int(d["id"]))
			var c := str(b.cls) if b != null else "?"
			var core: bool = b != null and CityLayout.is_core_block(b.lot.block_i, b.lot.block_j)
			var key := "%s/%s/h%d" % [c, "core" if core else "outer", int(b.lot.h) if b != null else 0]
			use_cls[key] = int(use_cls.get(key, 0)) + 1
			use_type[d["type"]] = int(use_type.get(d["type"], 0)) + 1
	var kinds := {}
	var core_t := 0
	for tw in tf.towers:
		kinds[tw["kind"]] = int(kinds.get(tw["kind"], 0)) + 1
		if CityLayout.is_core_block(tw["lot"].block_i, tw["lot"].block_j):
			core_t += 1
	print("CENSUS doors=%d tower=%d shop=%d use=%d | towers=%d core=%d kinds=%s diag=%s" % [doors.size(), n_tower, n_shop, n_use, tf.towers.size(), core_t, str(kinds), str(TowerFloors.diag)])
	print("USE by class: ", use_cls)
	print("USE by type: ", use_type)
	print("buildings=%d" % city.building_data.size())
	main.queue_free()
