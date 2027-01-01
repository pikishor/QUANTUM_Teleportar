class_name ProfileFiles
extends RefCounted
## WAVE 137 (stability + missions #14 / #15): every progress file of the player's profile OUTSIDE save.cfg, and the in-memory state behind it, in ONE place (Progress keeps
## save / map / interiors / activities itself). Before wave 137 a NEW GAME and RESET PROGRESS left these behind (outskirts finds, alien sites and parts, snake hints, street
## jobs, stunt and race bests, world finds), and the DEMO wrote its finds into them (the demo's sandbox marked the real profile).
##   path()         DEMO MODE points every module at a demo_* file, so a camp cleared in the demo is not cleared in the real campaign
##   writable()     the side saves may write (false only in the DEMO when the demo files are switched off: the demo's finds then stay in memory only)
##   reload_all()   every module forgets its memory and reads its (current) file again (after a reset, entering or leaving the demo); reload_side() is the same for the end of the demo
##   wipe_side()    RESET PROGRESS and a fresh NEW GAME: every side file is deleted and every side system forgets its state
## `on` = false (W137S_OLD=1) gives the old behaviour for the fail-first runs of tests/test_stability_w137*.gd; W137M_OLD=1 the same for tests/test_missions_w137*.gd.

static var on := OS.get_environment("W137S_OLD") != "1"

## The module files (the save, its backups, map.cfg, interiors.cfg and activities.cfg are handled by Progress / DemoMode as before).
const FILES: Array[String] = ["user://alien_world.cfg", "user://roam_world.cfg", "user://world_roam.cfg", "user://freedom.cfg", "user://outskirts.cfg",
	"user://snake_traversal.cfg", "user://snake_war.cfg", SnakeSpecies.SAVE,
	"user://damage.cfg"]
const SIDE := FILES


## The path a module reads and writes now: its own file, or the demo copy while DEMO MODE runs.
static func path(real: String) -> String:
	if on and DemoMode.active and real.begins_with("user://") and not real.begins_with("user://demo_"):
		return "user://demo_" + real.substr(7)
	return real


static func writable() -> bool:
	return W137M.old or not DemoMode.active or on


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
	DamageLedger.save_now()                          # w150-fire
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
	DamageLedger.forget()                            # w150-fire: read again by DamageKeeper.restore
	DamageLedger.load_now()
	AlienSites.forget()
	AlienLoot.forget()
	OutskirtsSites.forget()
	SnakeMissions.forget()
	SnakeWarMissions.forget()
	SnakeSpecies.reload_profile()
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


## The demo ended: every side system forgets what the demo did and reads the real profile's files again.
static func reload_side() -> void:
	# w149 checker: OutskirtsSites, AlienSites, SnakeWarMissions and SnakeMissions are forgotten by reload_all below. The old `OutskirtsSites.reload()` here was Godot's own Script.reload():
	# it compiled the script again in the middle of the game, while the vegetation thread was asking it for heights ("Nonexistent function 'carve'", hundreds of errors after QUIT DEMO).
	if WorldRoam.instance != null and is_instance_valid(WorldRoam.instance):
		WorldRoam.instance.reload()
	if RoamWorld.instance != null and is_instance_valid(RoamWorld.instance):
		RoamWorld.instance.reload()
	var j := _jobs()
	if j != null and j.has_method(&"reload"):
		j.call(&"reload")
	reload_all()


## RESET PROGRESS and a fresh NEW GAME: every side file of the profile is deleted (the demo's own copies are left to the demo) and every side system forgets its state.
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
	remove(FILES)
	reload_all()


static func _jobs() -> Jobs:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(&"jobs") as Jobs if tree != null else null
