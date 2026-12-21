extends RefCounted
## WAVE 146 NEVER PINCHED (found by the 60-minute first hour, tests/test_w146_first_hour.gd: from minute 30 the hero stood at (-468.3, 0, 127), in a 0.7 m slot between a
## tower's wall and a kerb prop where EXIT from a car had put him; the stick, a jump and a side step moved him 1 m in 25 minutes and eleven jobs were dropped there).
## The real main scene as a phone, a real finger on the stick, no god mode needed.
##   P1 the slot is real: put there, the hero has no direction open (PlayerUtil.pinched)
##   P2 [old fails] a finger pushes the stick for 3 s: the guard sets him on the nearest open spot (once), not through the wall (a chest-high ray from the slot to the
##      spot is clear), and from there he walks 6 m or more by the stick
##   P3 a plain wall is not a pinch: pushing the stick into the tower's wall for 3 s frees nothing
## W146P_OLD=1 = no guard (P2 fails).   Run: tools/test.sh tests/test_w146_pinch.gd

const TIMEOUT_SECONDS := 120
const Lib := preload("res://tests/w120_reach_lib.gd")
const SLOT := Vector3(-468.3, 0.3, 127.0)


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var L := Lib.new()
	await L.start(h)
	Game.set_quality(0)
	TestMode.god = false
	var p := L.p
	await L.tp(SLOT + Vector3(0.0, 0.0, 12.0), 0.0)          # the street beside it: the colliders of the block are built
	await L.secs(1.0)
	p.global_position = SLOT                                  # set-up: where the car's EXIT left him
	p.velocity = Vector3.ZERO
	await L.f(4)
	var was_pinched := PlayerUtil.pinched(p)
	TestLib.check(was_pinched and PlayerUtil.free_dirs(p, SLOT) == 0, "P1 the slot between the tower wall and the kerb prop holds the hero: %d of 8 directions open" % PlayerUtil.free_dirs(p, SLOT))
	var rel0 := p.pinch_releases
	L.fg.stick(Vector2(0.0, -1.0))
	var out := p.global_position
	for i in 3 * 60:                                          # 3 s; the place the guard sets him on is read on the very step it happens (he walks on afterwards)
		await h.get_tree().physics_frame
		if p.pinch_releases > rel0:
			out = p.global_position
			break
	await L.secs(0.5)
	L.fg.stick(Vector2.ZERO)
	await L.f(4)
	var moved := Vector2(out.x - SLOT.x, out.z - SLOT.z).length()
	var space := p.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(SLOT + Vector3(0.0, 0.9, 0.0), Vector3(out.x, SLOT.y + 0.9, out.z), Game.L_WORLD))
	TestLib.check(p.pinch_releases == rel0 + 1 and moved > 0.5 and moved < 4.5 and PlayerUtil.free_dirs(p, out) >= 3, "P2 [old fails] a finger on the stick for 3 s: the guard freed him %d time(s), he was set %.1f m from the slot at %s and can move (%d of 8 directions open there)" % [
		p.pinch_releases - rel0, moved, str(out.snapped(Vector3(0.1, 0.1, 0.1))), PlayerUtil.free_dirs(p, out)])
	TestLib.check(p.pinch_releases > rel0 and wall.is_empty(), "P2 [old fails] not through a wall: a chest-high ray from the slot to where he stands now is clear")
	var from := p.global_position
	var best := 0.0
	for yaw: float in [PI, 0.0, PI * 0.5, -PI * 0.5]:                # he walks off: the view is turned (set-up) and the finger pushes the stick, whichever way is the street
		p.camera_rig.yaw = yaw
		await L.f(2)
		L.fg.stick(Vector2(0.0, -1.0))
		await L.secs(1.6)
		L.fg.stick(Vector2.ZERO)
		best = maxf(best, Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length())
		if best >= 6.0:
			break
	TestLib.check(best >= 6.0, "P2 and from there he walks by the stick: %.1f m (want 6 or more)" % best)
	# ---- P3 a plain wall
	var rel1 := p.pinch_releases
	await L.tp(SLOT + Vector3(0.0, 0.0, 12.0), 0.0)
	await L.secs(0.5)
	var east := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0.0, 0.9, 0.0), p.global_position + Vector3(30.0, 0.9, 0.0), Game.L_WORLD))
	var west := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0.0, 0.9, 0.0), p.global_position + Vector3(-30.0, 0.9, 0.0), Game.L_WORLD))
	var to_wall := east if not east.is_empty() else west
	var pushed := false
	if not to_wall.is_empty():
		var wp: Vector3 = to_wall["position"]
		p.camera_rig.yaw = atan2(-(wp.x - p.global_position.x), -(wp.z - p.global_position.z))
		await L.f(2)
		L.fg.stick(Vector2(0.0, -1.0))
		await L.secs(6.0)
		pushed = p.global_position.distance_to(wp) < 1.5 and p.is_on_wall()
		await L.secs(3.0)
		L.fg.stick(Vector2.ZERO)
	TestLib.check(pushed and p.pinch_releases == rel1, "P3 pushing the stick into a plain wall for 3 s frees nothing (at the wall %s, releases %d)" % [pushed, p.pinch_releases - rel1])
	L.fg.up_all()
	await L.finish()
