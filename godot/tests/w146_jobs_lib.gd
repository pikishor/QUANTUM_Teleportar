extends RefCounted
## w146-more-fights (score_w145 gap 3: "play more of the 17 job kinds through by finger (a driving job, an air job), give FIRESTORM a verb of its own"). More whole Mission Board
## jobs PLAYED BY FINGER, shared by the critic probe's phase `jobs` (tests/dev_w136_critic.gd) and tests/test_w146_more_jobs.gd. The real main scene at 844x390, REAL fingers only
## (tests/w116_fingers.gd touch and drag events, tests/touch_audit_lib.gd taps), on top of the wave 145 finger player (tests/w145_mission_lib.gd: PAUSE / MISSIONS / card / NEXT):
##   drive_job()  HIJACK AND DELIVER (a driving job): the left thumb walks to a parked car, a finger on ENTER, then GAS / BRAKE held by fingers and the stick steering along the
##                street route to each drop (the beacon), corner by corner; a car that is stuck backs off by BRAKE and the stick. The steps complete by PLAY (the runner's rules).
##   air_job()    HELI RESCUE (an air job, wave 126): the left thumb walks to the rescue helicopter the job leaves on the airport pad, a finger on ENTER, then the stick (yaw,
##                forward speed) and UP / DOWN held by fingers fly it to the climbers' pad, DOWN lands it and holds it down while they board, and it flies them to the hospital pad and
##                lands there. Nothing is placed, teleported or completed by the player code once the job runs.
##   firestorm_hurl()  FIRESTORM played with its own verb: the hero walks up the street, a finger HOLDS GRAB on the first fuel truck, a swipe turns the view onto the next one, the
##                finger lets go (HURL), then the rest is fought as in wave 145 (w145 lib play_job).
## Set-up (not play): a new game, the street cleared of ambient life, the start spot (for the air job: beside the airport's heli pad), WHICH jobs the board offers, and for the
## driving job one parked sedan by the kerb (a car to take: the street traffic is off in the probe). The hero is NOT in god mode (EASY, the mode a new player gets).

const MissionPlay := preload("res://tests/w145_mission_lib.gd")
const GAS := 5
const BRAKE := 4
const VERT := 1
var pr
var m                                  ## the w145 finger player (boot, start_job, wait_card, card_next, gs, clock)
var r := {}
var frames_on := true
var _gas := false
var _brake := false
var _vert := &""
var _enter_last := Vector3.INF
var _enter_side := 1.0
var _enter_stuck := 0
var _dbg_t := -99.0


func _init(probe) -> void:
	pr = probe
	m = MissionPlay.new(probe)


func _camp() -> CampaignRunner:
	return (Game.missions as Missions).campaign


func _board() -> MissionBoard:
	return (Game.missions as Missions).board


func _shot(name: String) -> void:
	if frames_on:
		await pr.shot(name)


# ---------------------------------------------------------------------------------------------------------------------------------------- fingers on pedals and UP / DOWN

func _pedal(gas: bool, brake: bool) -> void:
	var fg = pr.L.fg
	if gas != _gas:
		if gas:
			_gas = fg.press(GAS, &"move_forward")
		else:
			fg.up(GAS)
			_gas = false
	if brake != _brake:
		if brake:
			_brake = fg.press(BRAKE, &"move_back")
		else:
			fg.up(BRAKE)
			_brake = false


func _hold_vert(action: StringName) -> void:
	var fg = pr.L.fg
	if action == _vert:
		return
	fg.up(VERT)
	_vert = &""
	if action != &"" and fg.press(VERT, action):
		_vert = action


func _lift_all() -> void:
	_pedal(false, false)
	_hold_vert(&"")
	pr.L.fg.stick(Vector2.ZERO)


## A finger on ENTER (the DOOR slot) once the hero stands beside `v`: the left thumb walks him there first.
func _enter(v: Vehicle, limit := 14.0) -> bool:
	var L = pr.L
	var fg = L.fg
	var t := 0.0
	var from: Vector3 = L.p.global_position
	while t < limit and L.p.vehicle != v:
		if fg.button_label(&"interact") == "ENTER" and v.edge_distance(L.p.global_position) < VehicleSpecs.ENTER_REACH - 0.4:
			fg.stick(Vector2.ZERO)
			await L.f(3)
			if fg.press(6, &"interact"):
				await L.f(4)
				fg.up(6)
			await L.f(20)
			if L.p.vehicle == v:
				break
		var at := v.global_position
		m._face(at, 0.25)
		var here: Vector3 = L.p.global_position
		if t >= 1.0 and Lib_flat(here, _enter_last) < 0.4:
			_enter_side = -_enter_side if _enter_stuck >= 6 else _enter_side       # blocked (a kerb, a pad rim, a fence): the thumb steers round it, then the other way
			_enter_stuck = 0 if _enter_stuck >= 6 else _enter_stuck + 1
			fg.stick(Vector2(0.9 * _enter_side, -0.4))
			await m.gs(0.5)
			t += 0.5
		else:
			fg.stick(Vector2(0.0, -0.7))
			await m.gs(0.25)
			t += 0.25
		_enter_last = here
	fg.stick(Vector2.ZERO)
	if L.p.vehicle != v:
		pr.note("ENTER missed %s at %s: %.1f m from its edge (reach %.1f), door label '%s', in %s; the hero walked %s -> %s" % [v.kind, str(v.global_position), v.edge_distance(L.p.global_position),
			VehicleSpecs.ENTER_REACH, fg.button_label(&"interact"), str(L.p.vehicle.kind) if L.p.vehicle != null else "nothing", str(from), str(L.p.global_position)])
	return L.p.vehicle == v


static func _head(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))


# ---------------------------------------------------------------------------------------------------------------------------------------- the driving job

## Drives `v` by finger toward the running step's waypoint until the step changes or the job ends. Returns the metres driven.
func _drive_step(v: Vehicle, tag: String, limit: float) -> float:
	var L = pr.L
	var k := _camp()
	var idx := k.step_index
	var t0: float = m.clock
	var last := v.global_position
	var driven := 0.0
	var stuck := 0.0
	var top := 0.0
	var n_shot := 0
	var t_shot: float = m.clock
	while _board().is_running() and k.step_index == idx and m.clock - t0 < limit and is_instance_valid(v) and L.p.vehicle == v:
		if Game.state != &"play":
			_lift_all()
			await L.f(4)
			continue
		var goal: Vector3 = m._goal()
		if not goal.is_finite():
			_pedal(false, true)
			await m.gs(0.25)
			continue
		var gp := v.global_position
		var corner: Vector3 = m._next_corner(goal, 9.0)
		var err := wrapf(_head(gp, corner) - v.heading, -PI, PI)
		var spd := v.vel.length()
		top = maxf(top, spd)
		var dgoal := Vector2(goal.x - gp.x, goal.z - gp.z).length()
		var dcorner := Vector2(corner.x - gp.x, corner.z - gp.z).length()
		var want := 15.0
		if absf(err) > 0.5:
			want = 6.0
		elif dcorner < 22.0 and corner != goal:
			want = 9.0
		if dgoal < 30.0:
			want = minf(want, 7.0)
		L.fg.stick(Vector2(clampf(-2.2 * err, -1.0, 1.0), 0.0) if absf(err) > 0.03 else Vector2(0.0, 0.0))
		_pedal(spd < want, spd > want + 5.0)
		await m.gs(0.2)
		var moved := Lib_flat(v.global_position, last)
		driven += moved if moved < 30.0 else 0.0
		last = v.global_position
		if spd < 1.0 and m.clock - t0 > 2.0:
			stuck += 0.2
			if stuck >= 1.6:                                     # blocked (a kerb, a lamp post, a car): BRAKE backs it off with the wheel turned the other way, then on again
				_pedal(false, true)
				L.fg.stick(Vector2(clampf(2.0 * err, -1.0, 1.0) if absf(err) > 0.1 else 0.8, 0.0))
				await m.gs(1.4)
				_pedal(false, false)
				stuck = 0.0
		else:
			stuck = 0.0
		if m.clock - t_shot >= 6.0 and n_shot < 6:
			t_shot = m.clock
			n_shot += 1
			await _shot("%s_drive_%d_%02d" % [tag, idx, n_shot])
	_pedal(false, false)
	L.fg.stick(Vector2.ZERO)
	r["%s_top" % tag] = maxf(float(r.get("%s_top" % tag, 0.0)), top)
	return driven


static func Lib_flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## HIJACK AND DELIVER by finger: walk to the car, ENTER, drive to the drop, drive to the buyer. Returns the job's numbers (also in r with prefix `tag`_).
func drive_job(tag := "d", limit := 300.0, want_car: Vehicle = null) -> Dictionary:
	var L = pr.L
	var k := _camp()
	var b := _board()
	var p := L.p as Player
	var st := {"done": false, "steps": 0, "fails": 0, "deaths": 0, "driven": 0.0, "walked": 0.0, "entered": false, "t": 0.0, "lines": []}
	var steps: Array[String] = []
	var fails: Array[String] = []
	var on_done := func(_c: int, i: int, kd: StringName) -> void: steps.append("%d %s" % [i, kd])
	var on_fail := func(_c: int, i: int, kd: StringName, why: String) -> void: fails.append("%d %s %s" % [i, kd, why])
	k.step_completed.connect(on_done)
	k.step_failed.connect(on_fail)
	var t0: float = m.clock
	# the car: the nearest one parked by the kerb
	var vm := Game.vehicles as VehicleManager
	var car: Vehicle = want_car if is_instance_valid(want_car) else null
	var bd := INF
	if car == null:
		for v in vm.list:
			if is_instance_valid(v) and v.active and not v.dead and v.craft == null and v.global_position.distance_to(p.global_position) < bd:
				bd = v.global_position.distance_to(p.global_position)
				car = v
	var p0 := p.global_position
	await _shot("%s_00_start" % tag)
	if car != null:
		st["entered"] = await _enter(car)
	st["walked"] = Lib_flat(p.global_position, p0)
	if bool(st["entered"]):
		await _shot("%s_01_seated" % tag)
		while b.is_running() and m.clock - t0 < limit and p.vehicle == car:
			(st["lines"] as Array).append(k.hud_line())
			var d := await _drive_step(car, tag, limit - (m.clock - t0))
			st["driven"] = float(st["driven"]) + d
			if not b.is_running():
				break
			if k.state == &"active":
				await _shot("%s_%02d_step" % [tag, k.step_index + 2])
			await L.f(2)
	_lift_all()
	k.step_completed.disconnect(on_done)
	k.step_failed.disconnect(on_fail)
	st["t"] = m.clock - t0
	st["steps"] = steps.size()
	st["fails"] = fails.size()
	st["step_list"] = steps
	st["fail_list"] = fails
	st["done"] = not b.is_running() and bool(b.last_result.get("ok", false))
	st["result"] = b.last_result.duplicate()
	st["car"] = str(car.kind) if car != null else ""
	st["car_hp"] = car.hp / maxf(car.max_hp, 1.0) if is_instance_valid(car) else 0.0
	st["top"] = float(r.get("%s_top" % tag, 0.0))
	for key: String in st:
		r["%s_%s" % [tag, key]] = st[key]
	pr.note("%s '%s' by finger: done %s in %.0f game s; walked %.0f m to the %s, ENTER %s; steps by play %d %s; driven %.0f m by GAS / BRAKE / stick, top %.0f m/s; fails %d %s; lines %s" % [tag,
		str(b.active.get("title", "HIJACK")), st["done"], st["t"], st["walked"], st["car"], st["entered"], st["steps"], str(steps), st["driven"], st["top"], st["fails"], str(fails), str(st["lines"])])
	return st


# ---------------------------------------------------------------------------------------------------------------------------------------- the air job

## One step of the thumbs flying a helicopter toward `to`: yaw by the stick, forward speed by the stick, UP / DOWN held toward `agl`. `land`: come down at `to`.
func _heli_tick(v: Vehicle, to: Vector3, agl_want: float, land: bool) -> void:
	var L = pr.L
	var gp := v.global_position
	var d := Lib_flat(gp, to)
	var err := wrapf(_head(gp, to) - v.heading, -PI, PI)
	var agl := VehicleCraft.altitude(v)
	var vf := v.vel.dot(v.forward())
	var sx := clampf(-2.0 * err + 0.5 * v.yaw_rate, -1.0, 1.0) if d > 6.0 else 0.0
	var sy := 0.0
	if d > 8.0 and absf(err) < 0.5 and agl > 12.0:
		var want_v := clampf(d * 0.45, 5.0, 60.0)                 # slow down on the way in (the hover assist stops the drift when the stick lets go)
		sy = -1.0 if vf < want_v else (0.6 if vf > want_v + 6.0 else -0.2)
	elif vf > 3.0:
		sy = 0.5
	L.fg.stick(Vector2(sx, sy) if absf(sx) + absf(sy) > 0.02 else Vector2.ZERO)
	var target_agl := agl_want
	if land and d < 20.0 and vf < 10.0:
		target_agl = -1.0
	if target_agl < 0.0:
		_hold_vert(&"crouch")
	elif agl < target_agl - 5.0:
		_hold_vert(&"jump")
	elif agl > target_agl + 10.0:
		_hold_vert(&"crouch")
	else:
		_hold_vert(&"")


## HELI RESCUE by finger: walk to the rescue helicopter, ENTER, fly to the climbers, land and hold, fly them to the hospital pad, land.
func air_job(tag := "a", limit := 420.0) -> Dictionary:
	var L = pr.L
	var k := _camp()
	var b := _board()
	var p := L.p as Player
	var st := {"done": false, "steps": 0, "fails": 0, "entered": false, "flown": 0.0, "top_agl": 0.0, "landings": 0, "t": 0.0, "lines": []}
	var steps: Array[String] = []
	var fails: Array[String] = []
	var on_done := func(_c: int, i: int, kd: StringName) -> void: steps.append("%d %s" % [i, kd])
	var on_fail := func(_c: int, i: int, kd: StringName, why: String) -> void: fails.append("%d %s %s" % [i, kd, why])
	k.step_completed.connect(on_done)
	k.step_failed.connect(on_fail)
	var t0: float = m.clock
	var heli: Vehicle = null
	for i in 40:
		if not k.ws.provided.is_empty():
			heli = k.ws.provided[0]
			break
		await L.f(3)
	await _shot("%s_00_pad" % tag)
	if heli != null:
		st["entered"] = await _enter(heli, 40.0)
	if bool(st["entered"]):
		await _shot("%s_01_seated" % tag)
		var last := heli.global_position
		var was_air := false
		var idx := -1
		var n_shot := 0
		var t_shot: float = m.clock
		while b.is_running() and m.clock - t0 < limit and p.vehicle == heli and not heli.dead:
			if Game.state != &"play":
				_lift_all()
				await L.f(4)
				continue
			if k.step_index != idx:
				idx = k.step_index
				(st["lines"] as Array).append(k.hud_line())
				await _shot("%s_%02d_step" % [tag, idx + 1])
			var goal: Vector3 = m._goal()
			if not goal.is_finite():
				goal = k.pos
			var land := k.kind == &"air_task" or bool(k.step.get("land", false))
			var far := Lib_flat(heli.global_position, goal) > 400.0
			_heli_tick(heli, goal, 90.0 if far else 45.0, land)
			await m.gs(0.15)
			var mv := Lib_flat(heli.global_position, last)
			st["flown"] = float(st["flown"]) + (mv if mv < 60.0 else 0.0)
			last = heli.global_position
			st["top_agl"] = maxf(float(st["top_agl"]), VehicleCraft.altitude(heli))
			if heli.craft != null:
				if was_air and not heli.craft.airborne:
					st["landings"] = int(st["landings"]) + 1
					await _shot("%s_land_%d" % [tag, int(st["landings"])])
				was_air = heli.craft.airborne
			if k.kind == &"air_task" and m.clock - _dbg_t >= 6.0:
				_dbg_t = m.clock
				pr.note("%s land: %.0f m from the ring (r %.0f), agl %.1f, speed %.1f, airborne %s, landed %s, vert '%s', hud '%s'" % [tag, Lib_flat(heli.global_position, goal),
					float(k.step.get("radius", 30.0)), VehicleCraft.altitude(heli), heli.speed, heli.craft.airborne if heli.craft != null else false, WorldSteps.landed(heli), _vert, k.hud_line()])
			if m.clock - t_shot >= 8.0 and n_shot < 8:
				t_shot = m.clock
				n_shot += 1
				await _shot("%s_fly_%02d" % [tag, n_shot])
	_lift_all()
	k.step_completed.disconnect(on_done)
	k.step_failed.disconnect(on_fail)
	st["t"] = m.clock - t0
	st["steps"] = steps.size()
	st["fails"] = fails.size()
	st["step_list"] = steps
	st["fail_list"] = fails
	st["done"] = not b.is_running() and bool(b.last_result.get("ok", false))
	st["result"] = b.last_result.duplicate()
	st["heli"] = str(heli.kind) if heli != null else ""
	for key: String in st:
		r["%s_%s" % [tag, key]] = st[key]
	pr.note("%s 'HELI RESCUE' by finger: done %s in %.0f game s; ENTER %s (%s); steps by play %d %s; flown %.0f m, top %.0f m over the ground, %d landings; fails %d %s; lines %s" % [tag,
		st["done"], st["t"], st["entered"], st["heli"], st["steps"], str(steps), st["flown"], st["top_agl"], st["landings"], st["fails"], str(fails), str(st["lines"])])
	return st


# ---------------------------------------------------------------------------------------------------------------------------------------- FIRESTORM with its verb

## On the FIRESTORM burn step: walk up to the first fuel truck (the stick), HOLD GRAB on it by finger, swipe the view onto the next truck, let go. True when a truck was hurled.
func firestorm_hurl(tag := "f") -> bool:
	var L = pr.L
	var k := _camp()
	var fire: FirestormSteps = k.fire
	var t0: float = m.clock
	while m.clock - t0 < 150.0 and not (k.state == &"active" and k.kind == &"smash" and fire.trucks.size() >= 2):
		var goal: Vector3 = m._goal()
		if goal.is_finite():
			m._face(m._next_corner(goal))
			L.fg.stick(Vector2(0.0, -1.0))
		await m.gs(0.25)
	L.fg.stick(Vector2.ZERO)
	if not (k.kind == &"smash" and fire.trucks.size() >= 2):
		pr.note("%s HURL: no burn step with two trucks (state %s, kind %s, trucks %d)" % [tag, k.state, k.kind, fire.trucks.size()])
		return false
	var h0 := HeroVerbs.hurls_total
	var tr := fire.trucks[0] as Vehicle
	var nxt := fire.trucks[1] as Vehicle
	var t1: float = m.clock
	var grab_seen := false
	while m.clock - t1 < 25.0 and not fire.is_torched(tr):
		var d := Lib_flat(L.p.global_position, tr.global_position)
		m._face(tr.global_position, 0.12)
		if L.fg.button(&"grab") != Vector2.INF and d > 5.0:
			grab_seen = true
			break
		L.fg.stick(Vector2(0.0, -0.8))
		await m.gs(0.2)
	L.fg.stick(Vector2.ZERO)
	r["%s_grab_seen" % tag] = grab_seen
	if not grab_seen:
		pr.note("%s HURL: GRAB never showed (%.1f m from the truck, torched %s, grab %s)" % [tag, Lib_flat(L.p.global_position, tr.global_position), fire.is_torched(tr), str(L.fg.button(&"grab"))])
		return false
	await _shot("%s_hurl_0_grab" % tag)
	if not L.fg.press(7, &"grab"):
		return false
	await m.gs(0.45)
	await _shot("%s_hurl_1_lifted" % tag)
	for i in 3:
		await pr.aim(nxt.global_position + Vector3(0.0, 4.5, 0.0))
	L.fg.up(7)
	await m.gs(0.4)
	await _shot("%s_hurl_2_thrown" % tag)
	await m.gs(0.9)
	await _shot("%s_hurl_3_fire" % tag)
	r["%s_hurled" % tag] = HeroVerbs.hurls_total - h0
	r["%s_hurl_lit" % tag] = fire.torched_count()
	pr.note("%s FIRESTORM HURL by finger: GRAB seen %s, hurled %d, %d of %d fuel trucks alight after it (HUD '%s')" % [tag, grab_seen, HeroVerbs.hurls_total - h0, fire.torched_count(), fire.trucks.size(), k.hud_line()])
	return HeroVerbs.hurls_total > h0


# ---------------------------------------------------------------------------------------------------------------------------------------- the probe phase `jobs`

## Phase `jobs` of the critic probe: HIJACK AND DELIVER (driven), HELI RESCUE (flown) and FIRESTORM with its HURL verb, each started by finger off the board and played to its end.
func jobs() -> void:
	var L = pr.L
	r["boot"] = await m.boot()
	if not bool(r["boot"]):
		pr.note("jobs: no HUD")
		return
	m.frames_on = frames_on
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
	TestMode.god = false
	WeaponDefs.hero_mode = false
	var p := L.p as Player
	p.hp = p.max_hp
	board.streak = 0
	var prog := Game.progress as Progress
	var parts := OS.get_environment("J_PARTS").split(",", false)
	if pr.shots == "" and OS.get_environment("M_REALTIME") != "1":
		L.fast(true)
	# ---- 1 HIJACK AND DELIVER (driving)
	if parts.is_empty() or parts.has("drive"):
		await L.tp(Vector3(11.0, 0.5, 300.0), 0.0)
		var vm := Game.vehicles as VehicleManager
		vm._fixed_n += 1
		var car := vm.spawn_parked(&"sedan", Vector3(5.0, 0.3, 292.0), 0.0)            # set-up: a car to take by the kerb
		vm._count_fixed()
		await L.f(10)
		if board.is_running():
			board.abandon()
		ms.campaign.abort()
		board.state = &"idle"
		board.generate(p.global_position, [&"hijack", &"patrol", &"courier"])
		r["d_offers"] = board.offers.map(func(o: Dictionary) -> String: return str(o["type"]))
		var hi: int = m.offer_index(&"hijack")
		var c0 := prog.credits
		r["d_started"] = hi >= 0 and await m.start_job("board_pick_%d" % hi, "d_board")
		pr.note("jobs 1: the board offered %s; the HIJACK card by finger started it: %s" % [str(r["d_offers"]), r["d_started"]])
		if bool(r["d_started"]):
			if Game.state != &"play":
				Game.state = &"play"
			await L.f(6)
			await drive_job("d", float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 300.0, car)
			var card: Dictionary = await m.wait_card()
			r["d_card"] = card
			r["d_paid"] = prog.credits - c0
			if bool(card.get("open", false)):
				await _shot("d_card")
				r["d_next"] = await m.card_next()
			pr.note("jobs 1 payoff: card %s '%s', credits +%d" % [card.get("open", false), card.get("outcome", ""), int(r["d_paid"])])
		if p.vehicle != null:
			if L.fg.press(6, &"interact"):
				await L.f(4)
				L.fg.up(6)
			await L.f(30)
		if is_instance_valid(car) and p.vehicle != car:
			vm._release(car)
	# ---- 2 HELI RESCUE (air)
	if parts.is_empty() or parts.has("air"):
		if board.is_running():
			board.abandon()
		if p.vehicle != null:                                      # set-up between jobs: out of the HIJACK car before the hero is put at the airport
			(Game.vehicles as VehicleManager).exit_vehicle()
			await L.f(10)
		var ap := WorldSites.airport()
		r["a_airport"] = bool(ap.get("real", false))
		if bool(ap.get("real", false)):
			var pad: Vector3 = ap["heli"]
			var gate: Vector3 = ap["gate"]
			var stand := pad + (gate - pad).normalized() * 24.0 if Lib_flat(gate, pad) > 1.0 else pad + Vector3(24.0, 0.0, 0.0)
			var g := TerrainHeight.height_at(stand.x, stand.z) if (absf(stand.x) > TerrainHeight.CITY_HALF or absf(stand.z) > TerrainHeight.CITY_HALF) else 0.0
			await L.tp(Vector3(stand.x, g + 0.5, stand.z), pr.L.yaw_to(stand, pad))             # set-up: the start spot beside the airport's heli pad
			await L.f(20)
			ms.campaign.abort()
			board.state = &"idle"
			board.world_offers = true
			board.generate(p.global_position, [&"air_rescue", &"patrol", &"courier"])
			r["a_offers"] = board.offers.map(func(o: Dictionary) -> String: return str(o["type"]))
			var ai: int = m.offer_index(&"air_rescue")
			var c1 := prog.credits
			r["a_started"] = ai >= 0 and await m.start_job("board_pick_%d" % ai, "a_board")
			pr.note("jobs 2: the board offered %s; the HELI RESCUE card by finger started it: %s" % [str(r["a_offers"]), r["a_started"]])
			if bool(r["a_started"]):
				if Game.state != &"play":
					Game.state = &"play"
				await L.f(6)
				await air_job("a", float(OS.get_environment("A_LIMIT")) if OS.get_environment("A_LIMIT") != "" else 420.0)
				var card2: Dictionary = await m.wait_card()
				r["a_card"] = card2
				r["a_paid"] = prog.credits - c1
				if bool(card2.get("open", false)):
					await _shot("a_card")
					r["a_next"] = await m.card_next()
				pr.note("jobs 2 payoff: card %s '%s', credits +%d" % [card2.get("open", false), card2.get("outcome", ""), int(r["a_paid"])])
			board.world_offers = false
			if p.vehicle != null:
				var hv := p.vehicle as Vehicle
				if L.fg.press(6, &"interact"):
					await L.f(4)
					L.fg.up(6)
				await L.f(30)
				if p.vehicle == null and is_instance_valid(hv):
					(Game.vehicles as VehicleManager)._release(hv)
	# ---- 3 FIRESTORM with its verb (HURL), then fought through as in wave 145
	if parts.is_empty() or parts.has("fire"):
		if board.is_running():
			board.abandon()
		if p.vehicle != null:
			(Game.vehicles as VehicleManager).exit_vehicle()
			await L.f(10)
		await L.tp(Vector3(14.0, 0.5, 120.0), 0.0)
		(Game.enemies as EnemyManager).clear()
		ms.campaign.abort()
		board.state = &"idle"
		board.generate(p.global_position, [&"firestorm", &"patrol", &"courier"])
		var fi: int = m.offer_index(&"firestorm")
		var c2 := prog.credits
		r["f_started"] = fi >= 0 and await m.start_job("board_pick_%d" % fi, "f_board")
		if bool(r["f_started"]):
			if Game.state != &"play":
				Game.state = &"play"
			await L.f(6)
			var pre: Array[String] = []                          # steps done by play while the hero walked up to the trucks for the HURL (before play_job listens)
			var on_pre := func(_c: int, i: int, kd: StringName) -> void: pre.append("%d %s" % [i, kd])
			ms.campaign.step_completed.connect(on_pre)
			r["f_hurl"] = await firestorm_hurl("f")
			ms.campaign.step_completed.disconnect(on_pre)
			await m.play_job("f", float(OS.get_environment("M_LIMIT")) if OS.get_environment("M_LIMIT") != "" else 300.0)
			for key: String in m.r:
				if key.begins_with("f_"):
					r[key] = m.r[key]
			r["f_steps"] = int(r.get("f_steps", 0)) + pre.size()
			r["f_step_list"] = pre + Array(r.get("f_step_list", []))
			pr.note("f FIRESTORM steps by play, the HURL walk included: %d %s" % [int(r["f_steps"]), str(r["f_step_list"])])
			var card3: Dictionary = await m.wait_card()
			r["f_card"] = card3
			r["f_paid"] = prog.credits - c2
			if bool(card3.get("open", false)):
				await _shot("f_card")
				r["f_next"] = await m.card_next()
			pr.note("jobs 3 payoff: FIRESTORM card %s '%s', credits +%d" % [card3.get("open", false), card3.get("outcome", ""), int(r["f_paid"])])
	L.fast(false)
	_lift_all()
	r["hp_end"] = p.hp
	if m.a.hud._board_open:
		var back: Dictionary = m.a.find(m.a.hud_controls(), "board_back")
		if not back.is_empty():
			await m.a.tap(m.a.centre_of(back))
	if board.is_running():
		board.abandon()
	Game.state = &"play"
	TestMode.god = true
	Difficulty.current = was_diff
	ResultCard.enabled = was_card
	m.shutdown()
