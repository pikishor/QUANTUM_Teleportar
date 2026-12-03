class_name ProfileFiles
extends RefCounted
## w137-missions #14 / #15: the profile's progress files OUTSIDE save.cfg (Progress keeps save / map / interiors / activities itself). Before wave 137 a NEW GAME and RESET PROGRESS
## left these behind (outskirts finds, alien loot, snake hints, stunt and race bests), and the DEMO wrote its finds into them (the demo's sandbox marked the real profile).
##   writable()     false while the DEMO runs: the side saves skip their writes (the demo's finds stay in memory only)
##   reload_side()  the demo ended: every side system forgets what the demo did and reads the real profile's files again
##   wipe_side()    RESET PROGRESS and a fresh NEW GAME: every side file is deleted and every side system forgets its state

const SIDE: Array[String] = ["user://world_roam.cfg", "user://roam_world.cfg", "user://outskirts.cfg", "user://alien_world.cfg", "user://snake_war.cfg", "user://snake_traversal.cfg", "user://freedom.cfg"]


static func writable() -> bool:
	return W137M.old or not DemoMode.active


static func _jobs() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(&"jobs") if tree != null else null


static func wipe_side() -> void:
	OutskirtsSites.reset_found()
	AlienSites.reset_all()
	AlienLoot.reset()
	SnakeWarMissions.reset_flags()
	SnakeMissions.reset_flags()
	if WorldRoam.instance != null and is_instance_valid(WorldRoam.instance):
		WorldRoam.instance.reset()
	if RoamWorld.instance != null and is_instance_valid(RoamWorld.instance):
		RoamWorld.instance.reset()
	var j := _jobs()
	if j != null and j.has_method(&"clear_profile"):
		j.call(&"clear_profile")
	for f: String in SIDE:
		for g: String in [f, f + ".tmp"]:
			if FileAccess.file_exists(g):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(g))


static func reload_side() -> void:
	OutskirtsSites.reload()
	AlienSites.reload()
	AlienLoot.reload()
	SnakeWarMissions.reload()
	SnakeMissions.reload()
	if WorldRoam.instance != null and is_instance_valid(WorldRoam.instance):
		WorldRoam.instance.reload()
	if RoamWorld.instance != null and is_instance_valid(RoamWorld.instance):
		RoamWorld.instance.reload()
	var j := _jobs()
	if j != null and j.has_method(&"reload"):
		j.call(&"reload")
