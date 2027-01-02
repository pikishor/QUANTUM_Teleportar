extends RefCounted
## WAVE 150 INTEGRATION: a tower's floor is made on a worker thread that never reads a model itself. On the plain merge it did: every read waited for the renderer, a hero on a slow phone walked into a
## building without walls or floor, and the main thread could wait for the worker that waited for it.
const TIMEOUT_SECONDS := 100
const Lib := preload("res://tests/w120_reach_lib.gd")


func run(h: Node) -> void:
	var was := TowerFloors.threaded
	InteriorFurniture._cache.clear()
	InteriorFurniture._warm_at = 0
	TowerFloors.threaded = true
	var L := Lib.new()
	await L.start(h)
	var tf := TowerFloors.instance
	tf.towers.clear()
	tf._collect()
	var tw := tf.nearest(Game.SPAWN, TowerFloors.MIN_H, &"office")
	L.p.teleport_to(TowerFloors.door_pos(tw, 7.0))
	tf.open(tw)
	var n := 0
	while tf.jobs_done == 0 and n < 600:
		n += 1
		await h.get_tree().process_frame
	TestLib.check(tf.jobs_done > 0 and tf._mesh.mesh != null and tf._mesh.mesh.get_surface_count() > 0, "the floor is there (after %d frames)" % n)
	TestLib.check(InteriorFurniture.worker_reads == 0, "no model was read on the worker (%d)" % InteriorFurniture.worker_reads)
	var all := true
	for f in DirAccess.get_files_at("res://assets/models"):
		if f.begins_with("furn_") and f.ends_with(".glb") and not InteriorFurniture.PIECES.has(f.trim_prefix("furn_").trim_suffix(".glb")):
			all = false
	TestLib.check(all and InteriorFurniture.warmed(), "every furniture model is on the list")
	TowerFloors.threaded = was
