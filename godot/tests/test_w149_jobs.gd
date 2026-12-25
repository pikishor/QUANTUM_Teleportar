extends RefCounted
## w149-play EACH KIND HAS ITS OWN LARGE THING. The real main scene as a phone (844x390): each job is taken from its card by REAL fingers; the frame is taken at the goal at the normal
## camera distance. (Set-up, not play: the hero is put 16 to 24 m short of the goal of the step the landmark stands on.)
##   M1 [old fails] STEALTH: the guards' sight zones lie on the street, one per guard
##   M2 [old fails] HACK: the dish stands over the node and its lamps light with the upload (by standing in the ring)
##   M3 [old fails] DEFEND: the core crystal under its dome
##   M4 [old fails] ARENA: the pylon ring closes and lights as the fight goes on
##   M5 [old fails] BOUNTY: the spotlight hangs over the mark and follows him
## W149P_OLD=1: none of them. Frames: C_SHOTS=<dir> under xvfb (w149jobs_*.jpg), C_Q=0|1|2.   Run: tools/test.sh tests/test_w149_jobs.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149jobs")
	TestLib.check(w != null, "M0 the phone HUD")
	if w == null:
		return
	var god_was: bool = TestMode.god
	TestMode.god = true                                    # the frames are of the landmarks, not of a fight
	var L = w.pr.L
	var p := L.p as Player
	var tw = (Game.missions as Missions).board.twists
	for row: Array in [[&"stealth", &"sneak", &"sight", "M1"], [&"hack", &"hack", &"dish", "M2"], [&"defend", &"defend", &"core", "M3"], [&"arena", &"survive", &"arena", "M4"], [&"bounty", &"kill_target", &"spot", "M5"]]:
		var t: StringName = row[0]
		if not await w.start(t, Vector3(14.0, 0.5, 120.0), str(t)):
			TestLib.check(false, "%s [old fails] the card starts %s" % [row[3], t])
			continue
		var k: CampaignRunner = w._camp()
		for i in 8:                                        # set-up: skip the walk steps before the step the landmark belongs to
			if k.kind == row[1]:
				break
			for j in 20:
				if k.state == &"active":
					break
				await h.get_tree().physics_frame
			var at: Vector3 = k.pos
			await L.tp(Vector3(at.x, at.y + 0.5, at.z), 0.0)
			await L.f(20)
		for j in 90:
			await h.get_tree().physics_frame
			if k.kind == row[1] and k.state == &"active":
				break
		var goal: Vector3 = k.pos
		var back := 19.0 if t != &"arena" else 6.0
		var q := PlayerUtil.nearest_street(goal + Vector3(back, 0.0, 0.0))
		await L.tp(Vector3(q.x, goal.y + 0.5, q.z), 0.0)
		await L.f(30)
		w.m._face(goal, 0.03)
		await L.f(20)
		var lm = tw.marks_big
		var kind: StringName = lm.kind if lm != null else &""
		await w.shot(str(t))
		match t:
			&"stealth":
				TestLib.check(kind == row[2] and lm.zones == k._sneak_foes.size() and lm.zones >= 2, "M1 [old fails] the sight zones of %d guards lie on the street (%s)" % [lm.zones if lm != null else 0, kind])
			&"hack":
				var lit0: int = lm.lit if lm != null else -1
				await L.tp(Vector3(goal.x + 2.0, goal.y + 0.5, goal.z), 0.0)
				var top := lit0
				for j in 70:                                   # until two more lamps are lit, 7 s at most (a slow frame uploads far: a job that ended here took the landmark and the next card with it)
					top = maxi(top, lm.lit if lm != null else -1)
					if top >= lit0 + 2 or k.kind != &"hack":
						break
					await w.m.gs(0.1)
				w.m._face(goal, 0.03)
				await w.shot("hack_upload")
				TestLib.check(kind == row[2] and top > lit0, "M2 [old fails] the dish stands (%s) and %d of 8 lamps are lit by the upload (%d before)" % [kind, top, lit0])
			&"arena":
				await w.m.gs(10.0)
				await w.shot("arena_later")
				TestLib.check(kind == row[2] and lm.lit >= 1, "M4 [old fails] the pylon ring (%s) has %d of 12 lit" % [kind, lm.lit if lm != null else 0])
			_:
				TestLib.check(kind == row[2], "%s [old fails] the %s stands for %s (%s)" % [row[3], row[2], t, kind])
		w._board().abandon()
		(Game.enemies as EnemyManager).clear()
		Game.heat = 0.0
		await L.f(20)
		TestLib.check(lm == null or lm.kind == &"", "%s the landmark leaves with the job" % row[3])
	TestMode.god = god_was
	w.close()
