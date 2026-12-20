extends RefCounted
## w145-missions (score_w144 gap 2: "Missions that are played, not set up ... add a mission that is fought through by finger in the probe (objective, enemies, payoff, streak) and one
## more kind of job, then play a fresh-profile first hour end to end"). A FINGER PLAYER for a running Mission Board job, shared by the critic probe's phase `mission`
## (tests/dev_w136_critic.gd), tests/test_w145_mission_touch.gd and tests/test_w145_first_hour.gd. The real main scene at 844x390, REAL fingers only (tests/w116_fingers.gd touch and
## drag events, tests/touch_audit_lib.gd taps):
##   play_job()   plays the job the board is running to its END: the left thumb walks the hero along the street route to the step's waypoint (the right thumb swipes the view onto the
##                next corner), a finger holds FIRE while the right thumb keeps the view on the nearest step enemy or fuel truck, the steps complete by PLAY (the runner's own
##                rules), a death is answered by a finger on RESPAWN. Nothing is completed, killed, damaged or teleported by the player code. It reads the game (waypoint, enemies) the
##                way a person reads the beacon and the red markers.
##   start_job()  PAUSE by finger, MISSIONS by finger, the card by finger.     card_next()  the result card's NEXT by finger.
## What it measures per job lands in the returned dictionary and in `r` (prefix "<tag>_"): steps done by play, enemies dropped, trucks torched, shots fired, metres walked by the
## stick, hero hp lost, deaths, step fails, game seconds.

const Audit := preload("res://tests/touch_audit_lib.gd")
const FIRE_FINGER := 6
const ENGAGE := 30.0                  ## metres: a step enemy this close (and in sight) is fought before the walk goes on
const TRUCK_FROM := 36.0              ## metres: a fuel truck is shot from this far (its blast reaches 13.5 m)
const TRUCK_MIN := 19.0               ## never closer than this to a truck that is being torched
var pr                                ## the probe (L, note(), shot(), aim())
var a                                 ## the touch audit lib on the probe's main scene (taps on drawn buttons)
var r := {}
var frames_on := true                 ## pr.shot() frames along the way
var _firing := false
var _steps: Array[String] = []
var _fails: Array[String] = []
var _said: Array[String] = []


func _init(probe) -> void:
	pr = probe


func boot() -> bool:
	if a != null:
		return true
	a = Audit.new()
	var ok: bool = await a.boot(pr.L.host, "w145m", false)
	if not ok:
		a = null
		return false
	_clock_cb = Callable(self, "_clock_tick")
	pr.L.host.get_tree().physics_frame.connect(_clock_cb)
	return true


func shutdown() -> void:
	if _clock_cb.is_valid() and pr.L.host.get_tree().physics_frame.is_connected(_clock_cb):
		pr.L.host.get_tree().physics_frame.disconnect(_clock_cb)


## GAME seconds since boot(): every physics step adds its own delta (so it is right under Lib.fast and through a blast's slow motion).
var clock := 0.0
var _clock_cb := Callable()


func _clock_tick() -> void:
	clock += pr.L.host.get_physics_process_delta_time()


## Waits `s` GAME seconds.
func gs(s: float) -> void:
	var tree: SceneTree = pr.L.host.get_tree()
	var until := clock + s
	var n := 0
	while clock < until and n < 4000:
		n += 1
		await tree.physics_frame


## Waits until `cond` holds, at most `secs` REAL seconds (menus and cards run on real time).
func until_s(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	var tree: SceneTree = pr.L.host.get_tree()
	while not cond.call() and float(Time.get_ticks_msec() - t0) < secs * 1000.0:
		await tree.process_frame
	return cond.call()


func _camp() -> CampaignRunner:
	return (Game.missions as Missions).campaign


func _board() -> MissionBoard:
	return (Game.missions as Missions).board


# ---------------------------------------------------------------------------------------------------------------------------------------- fingers on menus

## PAUSE by finger, MISSIONS by finger (when the board is not up yet), the card `pick` ("board_pick_0", "board_story" ...) by finger. True when a job runs after it.
func start_job(pick: String, shot_name := "") -> bool:
	var L = pr.L
	_fire(false)
	L.fg.up_all()
	await L.f(2)
	if Game.state == &"play":
		var pause: Dictionary = a.find(a.touch_controls(), "pause")
		if pause.is_empty():
			return false
		await a.tap(a.centre_of(pause))
		await L.f(8)
	if Game.state == &"paused" and not a.hud._board_open:
		var mb: Dictionary = a.find(a.hud_controls(), "board_open")
		if mb.is_empty():
			return false
		await a.tap(a.centre_of(mb))
		await L.f(8)
	var c: Dictionary = a.find(a.hud_controls(), pick)
	if c.is_empty():
		return false
	if shot_name != "" and frames_on:
		await pr.shot(shot_name)
	await a.tap(a.centre_of(c))
	await L.f(10)
	return _board().is_running()


## The card of the board (0..2) whose offer is of type `t`; -1 when the board does not offer it.
func offer_index(t: StringName) -> int:
	var b := _board()
	for i in b.offers.size():
		if StringName(b.offers[i]["type"]) == t:
			return i
	return -1


## Waits for the result card (it opens by itself after a finished job). Returns {open, title, reward, outcome, streak}.
func wait_card(max_s := 15.0) -> Dictionary:
	var rc := a.node_of("ResultCard") as ResultCard
	var opened: bool = await until_s(func() -> bool: return rc != null and rc.is_open, max_s)
	if not opened:
		return {"open": false}
	await pr.L.f(30)
	return {"open": true, "title": str(rc.current.get("title", "")), "reward": int(rc.current.get("credits", rc.current.get("reward", 0))), "outcome": rc.outcome_text(), "streak": rc.streak_text()}


## NEXT by finger. The board comes up after it (MissionBoard.offer_next). True when the card closed.
func card_next() -> bool:
	var rc := a.node_of("ResultCard") as ResultCard
	if rc == null or not rc.is_open:
		return false
	await a.tap(rc.next_rect().get_center())
	await pr.L.f(10)
	return not rc.is_open


# ---------------------------------------------------------------------------------------------------------------------------------------- the fight and the walk

func _fire(on: bool) -> void:
	var L = pr.L
	if on and not _firing:
		_firing = L.fg.press(FIRE_FINGER, &"fire")
	elif not on and _firing:
		L.fg.up(FIRE_FINGER)
		_firing = false


func _alive(d) -> bool:
	return d != null and is_instance_valid(d) and d.active and not d.dead and not d.remove


## In sight: nothing of the world between the camera and `at`.
func _sees(at: Vector3) -> bool:
	var L = pr.L
	var from: Vector3 = L.p.camera_rig.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, at, Game.L_WORLD)
	var hit: Dictionary = L.p.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(at) < 1.5


## The nearest living enemy of the running step (its target, its guards, its waves) within `rad` and in sight, or one that is hunting the hero.
func _foe(rad: float) -> Node3D:
	var k := _camp()
	var p: Vector3 = pr.L.p.global_position
	var best: Node3D = null
	var bd := INF
	var list: Array = k.foes.duplicate()
	if is_instance_valid(k.target) and not list.has(k.target):
		list.append(k.target)
	for f: Variant in list:
		if not _alive(f):
			continue
		var d: float = (f as Node3D).global_position.distance_to(p)
		if d < bd and (d <= rad or (bool(f.get(&"aware")) and d <= rad * 1.6)) and _sees((f as Node3D).global_position + Vector3(0.0, 1.1, 0.0)):
			bd = d
			best = f
	return best


func _foes_left() -> int:
	var k := _camp()
	var n := k.foes_alive()
	if _alive(k.target) and not k.foes.has(k.target):
		n += 1
	return n


## FIRESTORM: the nearest fuel truck that does not burn yet (null on any other step).
func _truck() -> Vehicle:
	var k := _camp()
	if k.state != &"active" or k.kind != &"smash" or not bool(k.step.get("burn", false)) or k.get(&"fire") == null:
		return null
	var p: Vector3 = pr.L.p.global_position
	var best: Vehicle = null
	var bd := INF
	for tv: Variant in k.fire.trucks:
		if k.fire.is_torched(tv):
			continue
		var t := tv as Vehicle
		var d := t.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = t
	return best


## Where the walk goes now: the step's waypoint (the beacon / the red marker), Vector3.INF when the step has none.
func _goal() -> Vector3:
	var k := _camp()
	if k.state != &"active":
		return Vector3.INF
	var w := k.waypoint()
	if w.has("pos"):
		return w["pos"]
	return Vector3.INF


## The next corner of the street route from the hero to `goal`: the first route point more than `skip` metres away.
func _next_corner(goal: Vector3, skip := 5.0) -> Vector3:
	var p: Vector3 = pr.L.p.global_position
	var direct := Vector2(goal.x - p.x, goal.z - p.z).length()
	if direct < 26.0:
		return goal
	var pts := CampaignSteps.street_route(p, goal)
	for i in range(1, pts.size()):
		if Vector2(pts[i].x - p.x, pts[i].z - p.z).length() > skip:
			return pts[i]
	return goal


func _face(at: Vector3, tol := 0.17) -> void:
	var L = pr.L
	var gp: Vector3 = L.p.global_position
	var want := atan2(-(at.x - gp.x), -(at.z - gp.z))
	var err := wrapf(want - L.p.camera_rig.yaw, -PI, PI)
	if absf(err) > tol:
		L.fg.look(-err * 160.0, 0.0, 4)


func _respawn_by_finger() -> bool:
	var L = pr.L
	_fire(false)
	L.fg.up_all()
	for i in 240:
		var c: Dictionary = a.find(a.hud_controls(), "respawn")
		if not c.is_empty() and a.hud.screen_age > 0.6:
			await a.tap(a.centre_of(c))
			await L.f(10)
			if Game.state == &"play":
				return true
		await L.f(2)
	return Game.state == &"play"


## Plays the running board job to its end by finger. `limit` game seconds. See the file comment for what is measured.
func play_job(tag: String, limit := 300.0) -> Dictionary:
	var L = pr.L
	var k := _camp()
	var b := _board()
	var p := L.p as Player
	var st := {"done": false, "steps": 0, "kills": 0, "trucks": 0, "shots": 0, "walked": 0.0, "hp_lost": 0.0, "deaths": 0, "fails": 0, "t": 0.0, "title": str(b.active.get("title", "")),
		"type": str(b.active.get("type", "")), "lines": [], "blast_seen": false}
	_steps.clear()
	_fails.clear()
	var on_done := func(_c: int, i: int, kd: StringName) -> void: _steps.append("%d %s" % [i, kd])
	var on_fail := func(_c: int, i: int, kd: StringName, why: String) -> void: _fails.append("%d %s %s" % [i, kd, why])
	k.step_completed.connect(on_done)
	k.step_failed.connect(on_fail)
	var shots0: int = p.weapon.shots_fired
	var hp_last := p.hp
	var last := p.global_position
	var t0 := clock
	var still := 0.0
	var foes_seen := {}
	var trucks_seen := 0
	var line_last := ""
	var shot_n := 0
	var det0: int = k.fire.detonations if k.get(&"fire") != null else 0
	var prog := Game.progress as Progress
	var kills0 := int(prog.achievements.stats.get("kills", 0)) if prog != null and prog.achievements != null else -1      # the game's own count of Vael dropped (the achievements' counter)
	var torch0: int = k.fire.torched_total if k.get(&"fire") != null else 0
	var looked_back := false
	var fight_shot := false
	var side := 1.0
	while b.is_running() and st["t"] < limit:
		st["t"] = clock - t0
		if Game.state == &"dead":
			st["deaths"] += 1
			pr.note("%s: the hero died (%.0f s); RESPAWN by finger" % [tag, st["t"]])
			if not await _respawn_by_finger():
				pr.note("%s: RESPAWN by finger did not bring the game back (state %s)" % [tag, Game.state])
				break
			hp_last = p.hp
			last = p.global_position
			continue
		if Game.state != &"play":
			await L.f(4)
			continue
		if p.hp < hp_last:
			st["hp_lost"] += hp_last - p.hp
		hp_last = p.hp
		var gp := p.global_position
		st["walked"] += Vector2(gp.x - last.x, gp.z - last.z).length() if Vector2(gp.x - last.x, gp.z - last.z).length() < 25.0 else 0.0      # (a longer jump is a respawn, not a walk)
		var line := k.hud_line() if k.state == &"active" else ""
		if line != "" and line.get_slice("  ", 0) != line_last.get_slice("  ", 0) and frames_on:
			shot_n += 1
			(st["lines"] as Array).append(line)
			await pr.shot("%s_%02d_step" % [tag, shot_n])
		if line != "":
			line_last = line
		var now: Array = k.foes.duplicate()                                 # the step's enemies (pooled: the same object comes back as another enemy, so a kill is counted when one is seen alive, then not)
		if is_instance_valid(k.target) and not now.has(k.target):
			now.append(k.target)
		for f: Variant in now:
			if _alive(f) and not foes_seen.has((f as Object).get_instance_id()):
				foes_seen[(f as Object).get_instance_id()] = f
				st["foes_seen"] = int(st.get("foes_seen", 0)) + 1
		for id: int in foes_seen.keys():
			if not _alive(foes_seen[id]):
				if is_instance_valid(foes_seen[id]) and bool(foes_seen[id].get(&"dead")):       # dropped (not a guard the finished step sent back to the pool)
					st["kills"] += 1
				foes_seen.erase(id)
		if k.get(&"fire") != null and k.fire.detonations > det0 and not looked_back:      # the dump blew behind him: the right thumb turns the view back onto it (the payoff a player turns to watch)
			looked_back = true
			st["blast_seen"] = true
			_fire(false)
			L.fg.stick(Vector2.ZERO)
			var at: Vector3 = k.fire.last_blast.get("pos", gp)
			for i in 3:
				await pr.aim(at + Vector3(0.0, 2.0, 0.0))
			await pr.shot("%s_dump_blast_0" % tag)
			await gs(0.7)
			await pr.shot("%s_dump_blast_1" % tag)
			await gs(0.7)
			await pr.shot("%s_dump_blast_2" % tag)
			continue
		var foe := _foe(ENGAGE)
		var truck := _truck()
		var truck_d := truck.global_position.distance_to(gp) if truck != null else INF
		if foe != null:
			L.fg.stick(Vector2.ZERO)
			_fire(true)
			await pr.aim(pr._center(foe))
			await gs(0.15)
			still = 0.0
			if not fight_shot and frames_on and p.weapon.shots_fired > shots0 + 3:
				fight_shot = true
				await pr.shot("%s_fight" % tag)
		elif truck != null and truck_d <= TRUCK_FROM and _sees(truck.global_position + Vector3(0.0, 1.4, 0.0)):
			if truck_d < TRUCK_MIN:
				L.fg.stick(Vector2(0.0, 1.0))                               # too close to a truck about to blow: the left thumb pulls back
			else:
				L.fg.stick(Vector2.ZERO)
			_fire(true)
			await pr.aim(truck.global_position + Vector3(0.0, 1.4, 0.0))
			await gs(0.15)
			still = 0.0
		else:
			_fire(false)
			var goal := _goal()
			if not goal.is_finite():
				L.fg.stick(Vector2.ZERO)
				await gs(0.25)
				last = p.global_position
				continue
			var corner := _next_corner(goal)
			_face(corner)
			L.fg.stick(Vector2(0.0, -1.0))
			var w0 := clock
			await gs(0.25)
			var moved := Vector2(p.global_position.x - gp.x, p.global_position.z - gp.z).length() / maxf(clock - w0, 0.05)
			if moved < 0.5:
				still += 0.25
				if still >= 0.75 and still < 1.0:
					await L.press(&"jump")
				elif still >= 1.5:                                        # something stands in the way: the left thumb steps round it
					side = -side
					L.fg.stick(Vector2(0.95 * side, -0.3))
					await gs(0.9)
					still = 0.0
			else:
				still = 0.0
		last = gp
	_fire(false)
	L.fg.stick(Vector2.ZERO)
	k.step_completed.disconnect(on_done)
	k.step_failed.disconnect(on_fail)
	st["steps"] = _steps.size()
	st["fails"] = _fails.size()
	st["shots"] = p.weapon.shots_fired - shots0
	for id: int in foes_seen:
		if not _alive(foes_seen[id]) and is_instance_valid(foes_seen[id]) and bool(foes_seen[id].get(&"dead")):
			st["kills"] += 1
	if kills0 >= 0:
		st["kills"] = int(prog.achievements.stats.get("kills", 0)) - kills0
	st["trucks"] = (k.fire.torched_total - torch0) if k.get(&"fire") != null else trucks_seen
	st["foes_seen"] = int(st.get("foes_seen", 0))
	st["done"] = not b.is_running() and bool(b.last_result.get("ok", false))
	st["result"] = b.last_result.duplicate()
	st["step_list"] = _steps.duplicate()
	st["fail_list"] = _fails.duplicate()
	for key: String in st:
		r["%s_%s" % [tag, key]] = st[key]
	pr.note("%s '%s' (%s) by finger: done %s in %.0f game s; steps by play %d %s; enemies dropped %d (the game's kill count; %d step enemies seen); fuel trucks torched %d; shots %d; walked %.0f m by the stick; hero lost %.0f hp, died %d, step fails %d %s; objective lines %s" % [
		tag, st["title"], st["type"], st["done"], st["t"], st["steps"], str(_steps), st["kills"], st["foes_seen"], st["trucks"], st["shots"], st["walked"], st["hp_lost"], st["deaths"], st["fails"], str(_fails), str(st["lines"])])
	return st


# ---------------------------------------------------------------------------------------------------------------------------------------- the probe phase `mission`

## Phase `mission` of the critic probe: two whole Mission Board jobs in a row, fought through by finger.
##   1 KILL PATROL (an old kind): PAUSE, MISSIONS and the card by finger; walk to the first patrol, fight it, walk to the second, fight it; the result card (pay, outcome); NEXT by finger.
##   2 FIRESTORM (the wave 145 kind): its card by finger; walk to the fuel dump, torch the trucks and fight the guards, get clear, turn and watch the dump blow; the result card
##     with STREAK x2 and the streak's extra pay.
## Set-up (not play): a new game, the street cleared of ambient life, the start spot, and WHICH three jobs the board offers (so the run is the same every time). The hero is NOT in
## god mode: he takes damage as a player does (EASY, the mode a new player gets).
func mission() -> void:
	var L = pr.L
	r["boot"] = await boot()
	if not bool(r["boot"]):
		pr.note("mission: no HUD")
		return
	var ms := Game.missions as Missions
	var board := ms.board
	var was_card := ResultCard.enabled
	var was_diff := Difficulty.current
	ResultCard.enabled = true
	board.set_take_over(true)
	board.auto_open = false
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	await L.f(10)
	board.first_pending = false
	Difficulty.current = Difficulty.EASY
	Game.heat = 0.0
	(Game.enemies as EnemyManager).clear()
	if AlienWorld.instance != null:
		AlienWorld.instance.ambient_enabled = false
		AlienWorld.instance.clear_all()
	await L.tp(Vector3(14.0, 0.5, 120.0), 0.0)
	TestMode.god = false
	WeaponDefs.hero_mode = false
	var p := L.p as Player
	p.hp = p.max_hp
	board.streak = 0
	var prog := Game.progress as Progress
	if pr.shots == "" and OS.get_environment("M_REALTIME") != "1":
		L.fast(true)                                        # headless: game time runs 3x so the two jobs fit the suite's 140 s (a rendered run plays in real time)
	# ---- job 1: KILL PATROL
	if board.is_running():
		board.abandon()
	ms.campaign.abort()
	board.state = &"idle"
	board.streak = 0
	board.generate(p.global_position, [&"patrol", &"firestorm", &"courier"])          # set-up: which three jobs are on the board
	r["offer_types"] = board.offers.map(func(o: Dictionary) -> String: return str(o["type"]))
	await L.f(2)
	var c0 := prog.credits
	r["m1_started"] = await start_job("board_pick_%d" % maxi(offer_index(&"patrol"), 0), "m1_board")
	pr.note("mission 1: the board offered %s; PAUSE, MISSIONS and the KILL PATROL card by finger started it: %s" % [str(r["offer_types"]), r["m1_started"]])
	if bool(r["m1_started"]):
		if Game.state != &"play":
			Game.state = &"play"
		await L.f(6)
		await play_job("m1", float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 300.0)
		var card: Dictionary = await wait_card()
		r["m1_card"] = card
		r["m1_paid"] = prog.credits - c0
		if bool(card.get("open", false)):
			await pr.shot("m1_card")
			r["m1_next"] = await card_next()
		pr.note("mission 1 payoff: the result card opened by itself %s, outcome '%s', streak line '%s'; credits %d -> %d; NEXT by finger closed it %s; the board came up %s" % [card.get("open", false),
			card.get("outcome", ""), card.get("streak", ""), c0, prog.credits, r.get("m1_next", false), a.hud._board_open])
	# ---- job 2: FIRESTORM (the new kind), on the streak
	if not board.is_running():
		board.generate(p.global_position, [&"firestorm", &"patrol", &"courier"])        # set-up: the new job is on the board (in the live game QuantumJobs.inject puts it there)
		await L.f(4)
	var fi := offer_index(&"firestorm")
	r["m2_offered"] = fi >= 0
	var c1 := prog.credits
	var offer: Dictionary = board.offers[fi] if fi >= 0 else {}
	r["m2_offer_reward"] = int(offer.get("reward", 0))
	r["m2_streak_before"] = board.streak
	r["m2_started"] = fi >= 0 and await start_job("board_pick_%d" % fi, "m2_board")
	pr.note("mission 2: FIRESTORM on the board %s (card %d, pay %d, '%s'); its card by finger started it: %s" % [fi >= 0, fi, int(offer.get("reward", 0)), str(offer.get("brief", "")), r["m2_started"]])
	if bool(r["m2_started"]):
		if Game.state != &"play":
			Game.state = &"play"
		await L.f(6)
		r["m2_hud_streak"] = a.hud.streak_line()
		var heat0 := Game.heat
		await play_job("m2", float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 300.0)
		var fire: FirestormSteps = ms.campaign.fire
		r["m2_detonations"] = fire.detonations
		r["m2_hero_at_blast"] = fire.hero_at_blast
		r["m2_blast_id"] = "%s x%d + %s x%d" % [FirestormSteps.BLAST_ID, int(BlastTable.by_id.get(FirestormSteps.BLAST_ID, 0)), FirestormSteps.CHAIN_ID, fire.chain_blasts]
		r["m2_heat"] = Game.heat - heat0
		var card2: Dictionary = await wait_card()
		r["m2_card"] = card2
		r["m2_paid"] = prog.credits - c1
		if bool(card2.get("open", false)):
			await pr.shot("m2_card_streak")
			r["m2_next"] = await card_next()
		pr.note("mission 2 payoff: the dump blew %d time(s) with the hero %.0f m away (%s); the result card opened %s, outcome '%s', streak line '%s'; credits %d -> %d (the card's pay %d, the offer %d + streak)" % [
			fire.detonations, fire.hero_at_blast, r["m2_blast_id"], card2.get("open", false), card2.get("outcome", ""), card2.get("streak", ""), c1, prog.credits, int(board.last_result.get("reward", 0)), int(offer.get("reward", 0))])
	L.fast(false)
	r["streak"] = board.streak
	r["hp_end"] = p.hp
	if a.hud._board_open:
		var back: Dictionary = a.find(a.hud_controls(), "board_back")
		if not back.is_empty():
			await a.tap(a.centre_of(back))
	if board.is_running():
		board.abandon()
	Game.state = &"play"
	TestMode.god = true
	Difficulty.current = was_diff
	ResultCard.enabled = was_card
	shutdown()
