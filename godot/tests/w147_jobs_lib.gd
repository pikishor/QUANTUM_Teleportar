extends RefCounted
## w147-missions: A FINGER PLAYER for ANY Mission Board job (and a story mission), on top of the wave 145 foot player (w145_mission_lib) and the wave 146 ENTER / wheel drivers.
## Car steps are driven (ENTER, GAS, stick along the street route); foot steps are walked and fought (play_job); a car to be wrecked on foot is shot with FIRE. Real touch events only.
const MissionPlay := preload("res://tests/w145_mission_lib.gd")
const JobsLib := preload("res://tests/w146_jobs_lib.gd")
const Wheel := preload("res://tests/w146_wheel_lib.gd")
var pr
var m
var j
var frames_on := true
var drive_log: Array[String] = []


func _init(probe) -> void:
	pr = probe
	j = JobsLib.new(probe)
	m = j.m


## A fresh phone game with the board on: the critic probe object (L, shot, note, aim) set up without its phases, the lib on top, the hero not in god mode (EASY).
static func boot(h: Node, tag_name := "w147"):
	var probe = load("res://tests/dev_w136_critic.gd").new()
	probe.tree = h.get_tree()
	probe.shots = OS.get_environment("C_SHOTS")
	if probe.shots != "":
		DirAccess.make_dir_recursive_absolute(probe.shots)
	probe.tag = tag_name
	probe.tree.root.size = Vector2i(844, 390)
	var L = load("res://tests/w120_reach_lib.gd").new()
	probe.L = L
	await L.start(h)
	Game.set_quality(int(OS.get_environment("C_Q")) if OS.get_environment("C_Q") != "" else 0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	var lib = load("res://tests/w147_jobs_lib.gd").new(probe)
	lib.frames_on = probe.shots != ""
	lib.m.frames_on = lib.frames_on
	lib.j.frames_on = lib.frames_on
	if not await lib.m.boot():
		return null
	var board := (Game.missions as Missions).board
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
	TestMode.god = false
	WeaponDefs.hero_mode = false
	(L.p as Player).hp = (L.p as Player).max_hp
	if probe.shots == "" and OS.get_environment("M_REALTIME") != "1":
		L.fast(true)
	return lib


## The next job of one test: the old one dropped, the hero on foot at `at`, his health full, the board offering `t` first. Returns true when the finger on its card started it.
func start(t: StringName, at: Vector3, tag: String) -> bool:
	var L = pr.L
	var b := _board()
	var ms := Game.missions as Missions
	if b.is_running():
		b.abandon()
	j._lift_all()
	if L.p.vehicle != null:
		(Game.vehicles as VehicleManager).exit_vehicle()
		await L.f(10)
	await L.tp(at, 0.0)
	(Game.enemies as EnemyManager).clear()
	Game.heat = 0.0
	(L.p as Player).hp = (L.p as Player).max_hp
	ms.campaign.abort()
	b.state = &"idle"
	b.generate(L.p.global_position, [t, &"patrol" if t != &"patrol" else &"courier", &"arena" if t != &"arena" else &"hack"])
	var i: int = m.offer_index(t)
	if i < 0 or not await m.start_job("board_pick_%d" % i, "%s_board" % tag):
		return false
	if Game.state != &"play":
		Game.state = &"play"
	await L.f(6)
	return true


## The payoff: the result card (a frame), NEXT by finger, the board closed. Returns the card.
func payoff(tag: String) -> Dictionary:
	var card: Dictionary = await m.wait_card()
	if bool(card.get("open", false)):
		await shot("%s_card" % tag)
		card["next"] = await m.card_next()
	if m.a.hud._board_open:
		var back: Dictionary = m.a.find(m.a.hud_controls(), "board_back")
		if not back.is_empty():
			await m.a.tap(m.a.centre_of(back))
	Game.state = &"play"
	return card


func close() -> void:
	pr.L.fast(false)
	j._lift_all()
	if _board().is_running():
		_board().abandon()
	m.shutdown()
	Game.state = &"play"
	TestMode.god = true


func _camp() -> CampaignRunner:
	return (Game.missions as Missions).campaign


func _board() -> MissionBoard:
	return (Game.missions as Missions).board


func shot(name: String) -> void:
	if frames_on:
		await pr.shot(name)
		print(PerfProbe.line("FRAME %s" % name, PerfProbe.snapshot(pr.L.p.get_viewport())))      # w149: what the frame cost (the perf gate does not look at a running job)


## True when the running step is one for the wheel.
func wheel_step() -> bool:
	var k := _camp()
	if k.state != &"active":
		return false
	var p := pr.L.p as Player
	match k.kind:
		&"reach": return bool(k.step.get("car", false)) or (p.vehicle != null)
		&"chase": return not bool(k.step.get("on_foot", false))
		&"convoy_intercept": return true
		&"escape": return p.vehicle != null
	return false


func _car_at_hand() -> Vehicle:
	var k := _camp()
	var p := pr.L.p as Player
	if k._chase_car != null and is_instance_valid(k._chase_car) and not k._chase_car.dead:
		return k._chase_car
	var best: Vehicle = null
	var bd := INF
	for v: Vehicle in (Game.vehicles as VehicleManager).list:
		if is_instance_valid(v) and v.active and not v.dead and not v.wreck and not v.ai and not v.chasing and v.craft == null and v != k.car and not k.convoy.has(v):
			var d := v.global_position.distance_to(p.global_position)
			if d < bd:
				bd = d
				best = v
	return best


func _exit_by_finger() -> void:
	var L = pr.L
	for i in 3:
		if L.p.vehicle == null:
			return
		await m.gs(0.6)
		if L.fg.press(6, &"interact"):
			await L.f(4)
			L.fg.up(6)
		await L.f(30)


## Where the wheel goes: the step's waypoint; a pursuit to lose has none (across the city); a car chase aims just past the target, so the nose meets its tail.
func _wheel_goal(far: Array) -> Vector3:
	var k := _camp()
	var p := pr.L.p as Player
	if (k.kind == &"chase" or k.kind == &"convoy_intercept"):
		var t: Vehicle = k.car if k.kind == &"chase" else k._nearest_moving_car()
		if t != null and is_instance_valid(t):
			return t.global_position + t.vel * 0.4
	var g: Vector3 = m._goal()
	if g.is_finite():
		return g
	if (far[0] as Vector3).distance_to(p.global_position) < 70.0:
		far[0] = -(far[0] as Vector3)
	return far[0]


func _fire_at_car(t: Vehicle) -> void:
	var L = pr.L
	var p := L.p as Player
	var d: float = j.Lib_flat(p.global_position, t.global_position)
	if d > 26.0 or not m._sees(t.global_position + Vector3(0.0, 1.0, 0.0)):
		m._fire(false)
		m._face(m._next_corner(t.global_position), 0.12)
		L.fg.stick(Vector2(0.0, -1.0))
		await m.gs(0.25)
		return
	L.fg.stick(Vector2(0.0, 1.0) if d < 9.0 else Vector2.ZERO)
	m._fire(true)
	await pr.aim(t.global_position + Vector3(0.0, 0.9, 0.0))
	await m.gs(0.15)


## The job's device of `kind` standing now ({} when none).
func device(kind: StringName) -> Dictionary:
	for g: Dictionary in _board().twists.gates:
		if g["kind"] == kind and float(g.get("cool", 0.0)) <= 0.0:
			return g
	return {}


func progress() -> float:
	return maxf(_camp().progress, 0.0)


## Walks the hero onto the device with the stick. The pylon and the surge pad are for a crowd: he waits beside them until a Vael is near (or 20 s).
func use_device(kind: StringName, count: String, before: int, tag: String) -> bool:
	var L = pr.L
	var p := L.p as Player
	var tw: Node = _board().twists
	var crowd := kind == &"pylon" or kind == &"surge"
	var t0: float = m.clock
	var waited := false
	var seen := false
	var held := [p.global_position, 0]
	while m.clock - t0 < 90.0 and _board().is_running() and int(tw.get(count)) <= before:
		if Game.state == &"dead":
			await m._respawn_by_finger()
			continue
		var g := device(kind)
		if g.is_empty() or Game.state != &"play":
			await L.f(4)
			continue
		var at: Vector3 = g["pos"]
		var d: float = j.Lib_flat(p.global_position, at)
		if not seen and d < 14.0:
			seen = true
			m._face(at, 0.12)
			await shot("%s_device" % tag)
		if crowd and not waited and d < 7.0:
			L.fg.stick(Vector2.ZERO)
			var near := false
			for f in tw._step_foes(_camp()):
				near = near or j.Lib_flat(f.global_position, at) < 16.0
			waited = near or m.clock - t0 > 45.0
			await m.gs(0.3)
			continue
		if d < 1.2:                                                   # on it (the pylon holds its charge until a Vael is in reach)
			L.fg.stick(Vector2.ZERO)
			await m.gs(0.3)
			continue
		m._face(m._next_corner(at) if d > 6.0 else at, 0.12)
		L.fg.stick(Vector2(0.0, -1.0) if d > 4.0 else Vector2(0.0, -0.6))
		await m.gs(0.15)
		await _round_a_post(held)
	L.fg.stick(Vector2.ZERO)
	if int(tw.get(count)) <= before:                                    # w149: why it was not used
		var k := _camp()
		var g1 := device(kind)
		print("DEVICE %s NOT USED after %.0f game s: job running %s, step %d %s, device %s, hero at %s hp %.0f state %s" % [kind, m.clock - t0, _board().is_running(), k.step_index, k.kind, "gone" if g1.is_empty() else "%.1f m away" % j.Lib_flat(p.global_position, g1["pos"]), p.global_position, p.hp, Game.state])
	return int(tw.get(count)) > before


## A job whose first step is a plain walk to a ring (arena, boss, defend, hack): walk there with the stick.
func walk_first_reach() -> void:
	var L = pr.L
	var k := _camp()
	var t0: float = m.clock
	var held := [(L.p as Player).global_position, 0]
	while k.kind == &"reach" and _board().is_running() and m.clock - t0 < 60.0:
		if Game.state == &"dead":
			await m._respawn_by_finger()
			continue
		if Game.state != &"play" or k.state != &"active":
			await L.f(4)
			continue
		var d: float = j.Lib_flat((L.p as Player).global_position, k.pos)
		m._face(m._next_corner(k.pos) if d > 6.0 else k.pos, 0.12)
		L.fg.stick(Vector2(0.0, -1.0))
		await m.gs(0.15)
		await _round_a_post(held)
	L.fg.stick(Vector2.ZERO)


## w149: a thumb that has pushed for 1.5 s without getting anywhere (a lamp post met head on stops the hero) steps to the side, as a player does. `held` = [where, pushes].
func _round_a_post(held: Array) -> void:
	var p := pr.L.p as Player
	if j.Lib_flat(p.global_position, held[0]) > 0.4:
		held[0] = p.global_position
		held[1] = 0
		return
	held[1] = int(held[1]) + 1
	if int(held[1]) >= 10:
		pr.L.fg.stick(Vector2(1.0, -0.3))
		await m.gs(0.5)
		held[1] = 0


## True when any step of the running job is (or may be) played at the wheel.
func _has_wheel_step() -> bool:
	for sd: Dictionary in _camp().steps:
		var kd := StringName(str(sd.get("kind", "")))
		if kd == &"convoy_intercept" or kd == &"escape" or (kd == &"reach" and bool(sd.get("car", false))) or (kd == &"chase" and not bool(sd.get("on_foot", false))):
			return true
	return false


## Plays the running job to its end. Returns {done, t, steps, fails, driven, walked, deaths, step_list, fail_list, entered, lines}.
func play(tag: String, limit := 260.0) -> Dictionary:
	var L = pr.L
	var k := _camp()
	var b := _board()
	var p := L.p as Player
	var st := {"done": false, "t": 0.0, "steps": 0, "fails": 0, "driven": 0.0, "walked": 0.0, "deaths": 0, "entered": false, "lines": []}
	var steps: Array[String] = []
	var fails: Array[String] = []
	var on_done := func(_c: int, i: int, kd: StringName) -> void: steps.append("%d %s" % [i, kd])
	var on_fail := func(_c: int, i: int, kd: StringName, why: String) -> void: fails.append("%d %s %s" % [i, kd, why])
	k.step_completed.connect(on_done)
	k.step_failed.connect(on_fail)
	var t0: float = m.clock
	var far := [Vector3(220.0, 0.0, 220.0)]
	var last := p.global_position
	var line_last := ""
	var n_shot := 0
	var t_shot: float = m.clock
	var stuck := 0.0
	var close_until := 0.0                  # w148: after a back-off the thumb follows the street's OWN next corner for a few seconds
	while (b.is_running()) and m.clock - t0 < limit:
		if Game.state == &"dead":
			st["deaths"] += 1
			await m._respawn_by_finger()
			continue
		if Game.state != &"play":
			await L.f(4)
			continue
		var line := k.hud_line() if k.state == &"active" else ""
		if line != "" and line.get_slice("  ", 0) != line_last:
			line_last = line.get_slice("  ", 0)
			(st["lines"] as Array).append(line)
			await shot("%s_%02d_step" % [tag, (st["lines"] as Array).size()])
		if m.clock - t_shot >= 4.0 and n_shot < 4:
			t_shot = m.clock
			n_shot += 1
			await shot("%s_play_%02d" % [tag, n_shot])
		var here: Vector3 = p.global_position
		var moved: float = j.Lib_flat(here, last)
		if moved < 30.0:
			st["driven" if p.vehicle != null else "walked"] += moved
		last = here
		if k.state != &"active":
			m._fire(false)
			L.fg.stick(Vector2.ZERO)
			j._pedal(false, false)
			await m.gs(0.3)
			continue
		if wheel_step():
			m._fire(false)
			if p.vehicle == null:
				var car := _car_at_hand()
				if car != null and await j._enter(car, 30.0):
					st["entered"] = true
					await shot("%s_seated" % tag)
				else:
					await m.gs(0.5)
				last = p.global_position
				continue
			st["entered"] = true
			var v := p.vehicle as Vehicle
			var goal := _wheel_goal(far)
			var direct: bool = j.Lib_flat(v.global_position, goal) < 24.0 or (k.kind == &"chase" and j.Lib_flat(v.global_position, goal) < 40.0)
			# w148 (CI run 51516660828, "LOSE THE AUTHORITY CARS" 247 s): the 14 m skip passes over a junction the car stands beside, so the thumb cut across the pavement into the same
			# wall and backed off it for ever. After a back-off it takes the junction itself (skip 4 m), which is what a player does.
			var at := goal if direct else Wheel.corner(v, goal, 4.0 if m.clock < close_until else 14.0)
			var err: float = Wheel.err_to(v, at)
			var spd := v.vel.length()
			var want := 17.0
			if absf(err) > 0.5:
				want = 6.0
			elif k.kind == &"reach" and j.Lib_flat(v.global_position, goal) < 30.0:
				want = 7.0
			elif not direct and j.Lib_flat(v.global_position, at) < 22.0:
				want = 10.0
			L.fg.stick(Vector2(clampf(-err * 2.0, -1.0, 1.0), 0.0) if absf(err) > 0.04 else Vector2.ZERO)
			j._pedal(spd < want, spd > want + 5.0)
			await m.gs(0.2)
			if v.vel.length() < 1.0:
				stuck += 0.2
				if stuck >= 1.8:
					j._pedal(false, true)
					L.fg.stick(Vector2(0.8 if err >= 0.0 else -0.8, 0.0))
					await m.gs(1.4)
					j._pedal(false, false)
					stuck = 0.0
					close_until = m.clock + 8.0
			else:
				stuck = 0.0
			continue
		j._pedal(false, false)
		if p.vehicle != null:
			L.fg.stick(Vector2.ZERO)
			j._pedal(false, true)
			await m.gs(1.0)
			j._pedal(false, false)
			await _exit_by_finger()
			last = p.global_position
			continue
		if k.kind == &"chase":
			if k.car != null and is_instance_valid(k.car):
				await _fire_at_car(k.car)
			else:
				await m.gs(0.2)
			continue
		if k.kind == &"escape" and st["entered"]:
			# w148 (CI run 51516660828, the same 247 s step): the car was wrecked mid-chase and the step went to the foot player, who has no escape verb and stood where he was while the
			# patrol stayed on him. A player takes a car that is near, else he runs on the same way.
			var car2 := _car_at_hand()
			if car2 != null and j.Lib_flat(car2.global_position, p.global_position) < 20.0 and await j._enter(car2, 8.0):
				continue
			var away: Vector3 = m._next_corner(_wheel_goal(far))
			m._face(away, 0.25)
			L.fg.stick(Vector2(0.0, -1.0))
			await m.gs(0.4)
			continue
		var pre := steps.size()
		# a job with no step at the wheel is left to the foot player in one go: handing it over every 8 s reset its stuck handling and it could circle a wall for good
		var part: Dictionary = await m.play_job(tag, 8.0 if _has_wheel_step() else maxf(limit - (m.clock - t0), 8.0))
		st["walked"] += float(part.get("walked", 0.0))
		st["deaths"] += int(part.get("deaths", 0))
		last = p.global_position
		if pre == steps.size() and not b.is_running():
			break
	j._lift_all()
	m._fire(false)
	L.fg.stick(Vector2.ZERO)
	k.step_completed.disconnect(on_done)
	k.step_failed.disconnect(on_fail)
	st["t"] = m.clock - t0
	st["steps"] = steps.size()
	st["fails"] = fails.size()
	st["step_list"] = steps
	st["fail_list"] = fails
	st["done"] = not b.is_running() and bool(b.last_result.get("ok", false))
	st["result"] = b.last_result.duplicate()
	pr.note("%s by finger: done %s in %.0f game s; steps by play %d %s; driven %.0f m, walked %.0f m, ENTER %s, deaths %d, fails %s; lines %s" % [tag, st["done"], st["t"], st["steps"], str(steps), st["driven"], st["walked"], st["entered"], st["deaths"], str(fails), str(st["lines"])])
	return st


## An AIR job (a helicopter is left waiting by the job): ENTER, then the stick and UP / DOWN fly it to each waypoint at the waypoint's height; a `land` step is landed. A step on
## foot before the flight (HELI EXTRACTION: get to the zone, hold it) is walked and fought as any other.
func fly(tag: String, limit := 420.0) -> Dictionary:
	var L = pr.L
	var k := _camp()
	var b := _board()
	var p := L.p as Player
	var st := {"done": false, "t": 0.0, "steps": 0, "fails": 0, "flown": 0.0, "landings": 0, "entered": false}
	var steps: Array[String] = []
	var fails: Array[String] = []
	var on_done := func(_c: int, i: int, kd: StringName) -> void: steps.append("%d %s" % [i, kd])
	var on_fail := func(_c: int, i: int, kd: StringName, why: String) -> void: fails.append("%d %s %s" % [i, kd, why])
	k.step_completed.connect(on_done)
	k.step_failed.connect(on_fail)
	var t0: float = m.clock
	var last := p.global_position
	var was_air := false
	var n_shot := 0
	var t_shot: float = m.clock
	var idx := -1
	while b.is_running() and m.clock - t0 < limit:
		if Game.state == &"dead":
			await m._respawn_by_finger()
			continue
		if Game.state != &"play":
			j._lift_all()
			await L.f(4)
			continue
		if k.step_index != idx:
			idx = k.step_index
			await shot("%s_%02d_step" % [tag, idx + 1])
		var heli: Vehicle = k.ws.provided[0] if not k.ws.provided.is_empty() else null
		var v := p.vehicle as Vehicle
		if str(k.step.get("veh", "")) == "ground" and k.state == &"active":               # the zone only counts in a car: take one and drive there
			if v == null:
				var car := _car_at_hand()
				if car != null and await j._enter(car, 30.0):
					await shot("%s_car" % tag)
				else:
					await m.gs(0.5)
				continue
			var g: Vector3 = m._goal()
			if g.is_finite():
				var at := g if j.Lib_flat(v.global_position, g) < 40.0 else Wheel.corner(v, g)
				var err: float = Wheel.err_to(v, at)
				L.fg.stick(Vector2(clampf(-err * 2.0, -1.0, 1.0), 0.0) if absf(err) > 0.04 else Vector2.ZERO)
				var want := 7.0 if j.Lib_flat(v.global_position, g) < 30.0 or absf(err) > 0.5 else 16.0
				j._pedal(v.vel.length() < want, v.vel.length() > want + 5.0)
				await m.gs(0.2)
				if v.vel.length() < 1.0:
					await m.gs(0.8)
					if v.vel.length() < 1.0:
						j._pedal(false, true)
						await m.gs(1.4)
						j._pedal(false, false)
			continue
		if v != null and v.craft == null and str(k.step.get("veh", "")) != "ground":       # arrived: out of the car
			j._pedal(false, true)
			await m.gs(1.0)
			j._pedal(false, false)
			await _exit_by_finger()
			continue
		var wants_heli := str(k.step.get("veh", "")) in ["heli", "air"]
		if v == null:
			if wants_heli and heli != null and is_instance_valid(heli) and k.state == &"active":
				st["entered"] = await j._enter(heli, 40.0) or st["entered"]
				if p.vehicle != null:
					await shot("%s_seated" % tag)
			else:
				var part: Dictionary = await m.play_job(tag, 8.0)
				st["fails"] += int(part.get("fails", 0)) * 0
			continue
		var goal: Vector3 = m._goal()
		if not goal.is_finite():
			goal = k.pos
		var land := bool(k.step.get("land", false))
		var agl_want := 45.0
		if k.kind == &"gates":
			agl_want = maxf(goal.y - TerrainHeight.height_at(goal.x, goal.z), 8.0)
		elif j.Lib_flat(v.global_position, goal) > 400.0:
			agl_want = 90.0
		j._heli_tick(v, goal, agl_want, land)
		if k.kind == &"gates" and j.Lib_flat(v.global_position, goal) < 30.0:             # at a gate: the height it stands at
			var dy := goal.y - v.global_position.y
			j._hold_vert(&"jump" if dy > 4.0 else (&"crouch" if dy < -4.0 else &""))
		await m.gs(0.15)
		var mv: float = j.Lib_flat(v.global_position, last)
		st["flown"] += mv if mv < 60.0 else 0.0
		last = v.global_position
		if v.craft != null:
			if was_air and not v.craft.airborne:
				st["landings"] += 1
				await shot("%s_land_%d" % [tag, int(st["landings"])])
			was_air = v.craft.airborne
		if m.clock - t_shot >= 6.0 and n_shot < 6:
			t_shot = m.clock
			n_shot += 1
			await shot("%s_fly_%02d" % [tag, n_shot])
	j._lift_all()
	m._fire(false)
	k.step_completed.disconnect(on_done)
	k.step_failed.disconnect(on_fail)
	st["t"] = m.clock - t0
	st["steps"] = steps.size()
	st["fails"] = fails.size()
	st["step_list"] = steps
	st["fail_list"] = fails
	st["done"] = not b.is_running() and bool(b.last_result.get("ok", false))
	pr.note("%s flown by finger: done %s in %.0f game s; steps by play %d %s; flown %.0f m, %d landings, ENTER %s, fails %s" % [tag, st["done"], st["t"], st["steps"], str(steps), st["flown"], st["landings"], st["entered"], str(fails)])
	return st
