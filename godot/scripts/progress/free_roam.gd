class_name FreeRoam
extends RefCounted
## w149-freedom (owner orders 24 December: "allow the user to just play it like full gta kind open roam and do anything"): FREE ROAM, a second choice on the title beside the story,
## on the normal profile. The whole map and every activity are open; no story step starts by itself, no objective line nags; missions stay a choice (MISSIONS in the pause menu).
## Progress is the same save: credits, weapons, vehicles, safehouses and the story's place are all kept, and PLAY / CONTINUE picks the story up where it was.

static var on := false


static func begin() -> void:
	on = true
	var camp := campaign()
	if camp != null:
		camp.abort()
	var prog := Game.progress as Progress
	if prog != null and prog.roam_pos != Vector3.ZERO and is_instance_valid(Game.player):
		(Game.player as Player).teleport_to(prog.roam_pos + Vector3(0.0, 0.3, 0.0))
	Game.say("FREE ROAM  THE CITY IS YOURS", 3.0)


static func end() -> void:
	on = false


static func campaign() -> Object:
	var m: Object = Game.missions if is_instance_valid(Game.missions) else null
	return m.get(&"campaign") if m != null else null


## The story's own start-up (poll, prologue, objective line) is held while free roam runs with no chapter the player asked for.
static func holds_story() -> bool:
	if not on:
		return false
	var camp := campaign()
	return camp == null or StringName(str(camp.get(&"state"))) in [&"idle", &"done"]
