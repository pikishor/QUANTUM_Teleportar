class_name ProfileFiles
extends RefCounted
## WAVE 137 STABILITY: every file of the player's profile outside the save itself, and the in-memory state behind it, in ONE place.
##   * RESET PROGRESS (Progress.reset_progress) deletes all of them and clears the memory (it left alien parts, cleared camps, race bests, found sites and the snake hint flags).
##   * DEMO MODE points every one at a demo_* file (`path()`), so a camp cleared in the demo is not cleared in the real campaign.
##   * `reload_all()` makes every module read its file again (after a reset, entering or leaving the demo).
## `on` = false (W137S_OLD=1) gives the old behaviour for the fail-first runs of tests/test_stability_w137*.gd.

static var on := OS.get_environment("W137S_OLD") != "1"

## The module files (the save, its backups, map.cfg, interiors.cfg and activities.cfg are handled by Progress / DemoMode as before).
const FILES: Array[String] = ["user://alien_world.cfg", "user://roam_world.cfg", "user://world_roam.cfg", "user://freedom.cfg", "user://outskirts.cfg",
	"user://snake_traversal.cfg", "user://snake_war.cfg"]


## The path a module reads and writes now: its own file, or the demo copy while DEMO MODE runs.
static func path(real: String) -> String:
	if on and DemoMode.active and real.begins_with("user://") and not real.begins_with("user://demo_"):
		return "user://demo_" + real.substr(7)
	return real


static func demo_files() -> Array[String]:
	var out: Array[String] = []
	for f in FILES:
		out.append("user://demo_" + f.substr(7))
	return out


static func remove(files: Array[String]) -> void:
	for f in files:
		for g: String in [f, f + ".tmp"]:
			if FileAccess.file_exists(g):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(g))


## Writes what the live modules hold to their current files (before the paths change).
static func save_live() -> void:
	var rw := RoamWorld.instance
	if rw != null:
		rw.save_now()
	var wr := WorldRoam.instance
	if wr != null:
		wr.call(&"_save")
	var jb := _jobs()
	if jb != null:
		jb.call(&"_save")


## Every module forgets its memory and reads its (current) file again; a missing file means an empty state.
static func reload_all() -> void:
	AlienSites.forget()
	AlienLoot.forget()
	OutskirtsSites.forget()
	SnakeMissions.forget()
	SnakeWarMissions.forget()
	var rw := RoamWorld.instance
	if rw != null:
		rw.reload_profile()
	var wr := WorldRoam.instance
	if wr != null:
		wr.reload_profile()
	var jb := _jobs()
	if jb != null:
		jb.reload_profile()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for n in tree.get_nodes_in_group(&"snake_director"):
			n.call(&"reload_profile")


static func _jobs() -> Jobs:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(&"jobs") as Jobs if tree != null else null
