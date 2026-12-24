extends RefCounted
## w148-play: each of rescue, escort, heist, stealth and demolition has its own lock on the street (scripts/missions/job_twists.gd), worked by a REAL finger on the PULSE disc.
## STAGED set-up (not play): the job is started by its card, the steps before the lock's own are completed by the runner, the hero is set down facing the lock. Then one tap.
##   L<type>   the lock stands, the disc shows, the tap opens it, and it does its own thing
## The full finger play of the jobs is tests/dev_w148_play.gd (too long for the suite). W147M_OLD=1 (no locks): every L check fails.
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "locks")
	TestLib.check(w != null, "L0 the phone HUD")
	if w == null:
		return
	var tw = (Game.missions as Missions).board.twists
	for item: Array in [[&"rescue", &"cage"], [&"escort", &"gate_lock"], [&"heist", &"fuse"], [&"stealth", &"alarm"], [&"demolition", &"fuel"]]:
		await _one(h, w, tw, item[0], item[1])
	w.close()


func _lock(tw, kind: StringName) -> Dictionary:
	for g: Dictionary in tw.gates:
		if g["kind"] == kind:
			return g
	return {}


func _one(h: Node, w, tw, t: StringName, kind: StringName) -> void:
	var L = w.pr.L
	var p := L.p as Player
	if not await w.start(t, Vector3(14.0, 0.5, 120.0), String(t)):
		TestLib.check(false, "L%s the card starts the job" % t)
		return
	var k: CampaignRunner = w._camp()
	for tries in 5:
		for i in 40:
			await h.get_tree().physics_frame
		if not _lock(tw, kind).is_empty():
			break
		if k.state == &"active":
			k._complete_step(k.pos)                                   # set-up: the steps before the lock's own
	var g := _lock(tw, kind)
	if g.is_empty():
		TestLib.check(false, "L%s the lock stands (step %d %s %s)" % [t, k.step_index, k.kind, k.state])
		return
	var at: Vector3 = g["pos"]
	await L.tp(at + Vector3(0.0, 0.3, 6.0), 0.0)
	var guards_before: float = k.step.get("escape_time", 0.0)
	var broke: int = Breakables.current.break_total
	p.pulse.cool = 0.0
	Game.heat = 0.0
	var disc := Vector2.INF
	for i in 120:
		p.camera_rig.yaw = atan2(-(at.x - p.global_position.x), -(at.z - p.global_position.z))
		await h.get_tree().physics_frame
		disc = L.fg.button(&"pulse")
		if i > 20 and disc != Vector2.INF:
			break
	var n0: int = tw.lock_pulses
	await w.shot("%s_a_lock" % t)
	if disc != Vector2.INF:
		L.fg.down(7, disc)
		for i in 4:
			await h.get_tree().process_frame
		await w.shot("%s_b_pulse" % t)
		L.fg.up(7)
		for i in 20:
			await h.get_tree().physics_frame
		await w.shot("%s_c_open" % t)
	var opened: bool = tw.lock_pulses - n0 >= 1 and _lock(tw, kind).is_empty()
	var own := ""
	var good := false
	match kind:
		&"cage", &"gate_lock":
			good = not k.escort_hold
			own = "the escortee is free to walk (hold %s)" % k.escort_hold
		&"fuse":
			good = float(k.step.get("escape_time", 0.0)) > guards_before
			own = "getaway time %.0f to %.0f s" % [guards_before, float(k.step.get("escape_time", 0.0))]
		&"alarm":
			var looking := 0
			for d: Drone in k._sneak_foes:
				looking += 1 if d.search_t > 0.0 and not d.aware else 0
			good = looking >= 1
			own = "%d guard(s) gone to look" % looking
		&"fuel":
			good = tw.stacks >= 1 and Breakables.current.break_total - broke >= 1
			own = "the stack went up, %d street prop(s) with it" % (Breakables.current.break_total - broke)
	TestLib.check(disc != Vector2.INF and opened and good, "L%s [old fails] disc %s, the tap opened the %s: %s; %s" % [t, disc != Vector2.INF, kind, opened, own])
