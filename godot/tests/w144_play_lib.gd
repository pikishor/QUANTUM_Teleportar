extends RefCounted
## w144-prove-play (score_w143 gap 2: "no run here pressed a vehicle FIRE button inside a rendered frame ... a burning car in a frame comes from the scripted blast, not from the hero driving
## and shooting"; "mission payoff and streak: PROVEN by suite, not seen in a probe frame"). The phases `amp` and `job` of the critic probe (tests/dev_w136_critic.gd) and the checks of
## tests/test_w144_prove_play.gd, played by REAL fingers on the real main scene at 844x390 (tests/w116_fingers.gd, tests/touch_audit_lib.gd taps):
##   amp  tank   the hero walks to a parked battle tank, ENTER by finger, swipes the view (the turret follows) onto a sedan parked 34 m up the avenue and presses FIRE by finger:
##               his own shell, his own blast, his own fire and the sedan he set alight, in frames at 0..4 s (amp_tank_*). Up to MAX_SHELLS shells if the first does not light it.
##        ult    on foot, a sedan 10 m ahead: MORE by finger, ULT by finger (the hero's MEGA BLAST, a quantum blast from his body): frames at 0..4 s (amp_ult_*), his fire, the car.
##   job         a Mission Board job is started by finger three times in a row (PAUSE -> MISSIONS -> the first card). The first two are finished by the runner's own signal (set-up:
##               a whole job is minutes of play) and their result card opens by itself; the second card carries the STREAK line (frame job_card_streak). The third job then runs
##               in play: the HUD's mission line carries "STREAK x2  THIS JOB +20% PAY" while the hero walks the street by the stick (frames job_play_*).
## Set-up (start spots, spawning the tank and the sedans, the scripted job ends) is by teleport / spawn / signal; every ENTER, aim, FIRE, MORE, ULT, PAUSE, card and NEXT is a finger.
## Audio in play: during the tank shot and the ULT the SFX bus is RECORDED (peak dB and energy per event, music and ambience muted at their buses): r["audio_tank_shell"], r["audio_ult"].
## Results land in `r` (the test reads them); each is also a probe note.

const Audit := preload("res://tests/touch_audit_lib.gd")
const MAX_SHELLS := 3
const AVENUE := Vector3(5.0, 0.3, 300.0)          ## the north-south avenue x = 0 (the drive phase's lane): the tank stands here, facing north (-z)
const TARGET_AT := 34.0
var r := {}
var pr                                            ## the probe (tests/dev_w136_critic.gd): L, note(), shot(), aim(), _enter()


func _init(probe) -> void:
	pr = probe


# ---------------------------------------------------------------------------------------------------------------------------------------- the bus recorder
## w144 audio in play: while recording, every process frame reads the SFX bus peak (the Dummy driver still mixes: tests/test_w144_audio_capture.gd); `peak_db` and `energy` (sum of linear
## peak^2 x seconds) per event land in r["audio_<event>"]. Music, ambience and the radio are muted at their buses for the window, so the number is the event's own sound.
var _rec := {"on": false, "peak": -200.0, "energy": 0.0, "last": 0}
var _rec_cb := Callable()
var _muted_buses: Array[int] = []


func _rec_tick() -> void:
	if not bool(_rec["on"]):
		return
	var bus := AudioServer.get_bus_index(&"SFX")
	if bus < 0:
		return
	var now := Time.get_ticks_usec()
	var dt := float(now - int(_rec["last"])) / 1.0e6
	_rec["last"] = now
	var pk := maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0), AudioServer.get_bus_peak_volume_right_db(bus, 0))
	_rec["peak"] = maxf(float(_rec["peak"]), pk)
	var lin := db_to_linear(pk)
	_rec["energy"] = float(_rec["energy"]) + lin * lin * dt


func _audio_on(on: bool) -> void:
	var tree: SceneTree = pr.L.host.get_tree()
	if on:
		Sfx.muted = false
		for nm: StringName in [&"Music", &"Ambient", &"Voice"]:
			var i := AudioServer.get_bus_index(nm)
			if i >= 0 and not AudioServer.is_bus_mute(i):
				AudioServer.set_bus_mute(i, true)
				_muted_buses.append(i)
		if not _rec_cb.is_valid():
			_rec_cb = Callable(self, "_rec_tick")
		if not tree.process_frame.is_connected(_rec_cb):
			tree.process_frame.connect(_rec_cb)
	else:
		Sfx.muted = true
		for i in _muted_buses:
			AudioServer.set_bus_mute(i, false)
		_muted_buses.clear()
		if _rec_cb.is_valid() and tree.process_frame.is_connected(_rec_cb):
			tree.process_frame.disconnect(_rec_cb)


func _rec_begin() -> void:
	_rec = {"on": true, "peak": -200.0, "energy": 0.0, "last": Time.get_ticks_usec()}


func _rec_end(event: String) -> void:
	_rec["on"] = false
	r["audio_" + event] = {"peak_db": float(_rec["peak"]), "energy": float(_rec["energy"])}
	pr.note("audio in play: %s  SFX bus peak %.1f dB, energy %.3f" % [event, float(_rec["peak"]), float(_rec["energy"])])


func _quiet_street() -> void:
	Game.heat = 0.0
	(Game.enemies as EnemyManager).clear()
	if AlienWorld.instance != null:
		AlienWorld.instance.ambient_enabled = false
		AlienWorld.instance.clear_all()
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
		NearTraffic.instance.reset()
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
		RoadTraffic.instance.reset()


func _clear_near(vm: VehicleManager, at: Vector3, rad: float, keep: Array) -> void:
	for v: Vehicle in vm.list.duplicate():
		if is_instance_valid(v) and not keep.has(v) and v != (Game.player as Player).vehicle and v.global_position.distance_to(at) < rad:
			vm._release(v)
	vm._clear_wrecks()


func _park(vm: VehicleManager, kind: StringName, at: Vector3, heading: float, keep: Array = []) -> Vehicle:
	var tries := 0
	while vm.list.size() >= vm.cap() - 1 and tries < 40:              # set-up: room under the tier cap (the farthest street car goes; never the hero's ride or the probe's own)
		tries += 1
		var far: Vehicle = null
		for v: Vehicle in vm.list:
			if is_instance_valid(v) and not keep.has(v) and v != (Game.player as Player).vehicle and (far == null or v.global_position.distance_to(at) > far.global_position.distance_to(at)):
				far = v
		if far == null:
			break
		vm._release(far)
	vm._fixed_n += 1
	var v := vm.spawn_parked(kind, at, heading)
	vm._count_fixed()
	if v != null:
		v.set_meta(&"hold", true)
	return v


## The hero's own fires: burning fields lit by the hero (or by the vehicle he drives) within `rad` of `at`.
func _own_fires(ops: BlastOps, at: Vector3, rad: float, src_ok: Array) -> int:
	var n := 0
	for z: Dictionary in ops._zones:
		if StringName(z["kind"]) != &"fire" or (z["pos"] as Vector3).distance_to(at) > rad:
			continue
		var s: Variant = z.get("src")
		if src_ok.has(s) or BlastTable._is_hero(s, {}):
			n += 1
	return n


func _burning(car: Vehicle) -> Dictionary:
	if not is_instance_valid(car):
		return {"burning": true, "husk": true, "gone": true}
	return {"burning": car.fuse >= 0.0 or car.dmg_state >= 2 or car.dead, "husk": car.dead and car.wreck, "gone": false}


# ---------------------------------------------------------------------------------------------------------------------------------------- amp

func amp() -> void:
	var L = pr.L
	var vm := Game.vehicles as VehicleManager
	var ops := BlastOps.shared(L.host.get_tree())
	_audio_on(true)
	WeaponDefs.hero_mode = true                          # the ULT button shows (BlastOps.ultimates_open) and the hero is not hurt by his own blasts
	TestMode.god = true
	_quiet_street()
	ops.reset()
	_clear_near(vm, AVENUE + Vector3(0, 0, -TARGET_AT * 0.5), 60.0, [])
	var tank := _park(vm, &"tank", AVENUE, 0.0)
	var car := _park(vm, &"sedan", AVENUE + Vector3(0.0, 0.0, -TARGET_AT), PI * 0.5, [tank])       # broadside in the lane ahead
	r["tank_spawned"] = tank != null and car != null
	if tank == null or car == null:
		pr.note("amp: tank %s, sedan %s did not spawn" % [tank, car])
		_audio_on(false)
		return
	await L.tp(AVENUE + Vector3(7.0, 0.2, 6.0), Lib_yaw(AVENUE + Vector3(7.0, 0.2, 6.0), AVENUE))
	var seated: bool = await pr._enter(tank)
	r["tank_seated"] = seated
	pr.note("amp tank: walked to it and a finger on ENTER seated the hero: %s (vehicle %s)" % [seated, (Game.player as Player).vehicle])
	if seated:
		await _tank_fire(tank, car, ops)
		await L.press(&"interact")                         # out of the tank by finger
		await L.f(20)
	_clear_near(vm, AVENUE, 80.0, [])
	if is_instance_valid(tank):
		vm._release(tank)
	await _ult(vm, ops)
	_audio_on(false)


static func Lib_yaw(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


func _tank_fire(tank: Vehicle, car: Vehicle, ops: BlastOps) -> void:
	var L = pr.L
	await L.f(10)
	var aim_pt := car.global_position + Vector3(0.0, 0.9, 0.0)
	var ang := PI
	for k in 8:                                         # the right thumb swipes the view onto the sedan; the turret slews after the camera
		await pr.aim(aim_pt)
		await L.f(12)
		ang = (aim_pt - tank.muzzle_pos()).normalized().angle_to(tank.aim_dir())
		if ang < 0.03:
			break
	r["tank_aim_deg"] = rad_to_deg(ang)
	await pr.shot("amp_tank_aim")
	var hp0 := car.hp
	var shells := 0
	var b0 := BlastTable.blasts
	var he0 := int(BlastTable.by_id.get(BlastOps.selected_shell(), 0))       # the shell's own blasts (BlastTable.last is overwritten by the car's chain blast in the same frame)
	var shell_id := BlastOps.selected_shell()
	var lit := false
	var t_first := -1
	_rec_begin()
	for n in MAX_SHELLS:
		var t0 := Time.get_ticks_msec()
		while not tank.weapons.can_fire() and Time.get_ticks_msec() - t0 < 6000:
			await L.f(2)
		var s0: int = tank.weapons.shots
		var pressed: bool = L.fg.press(2, &"fire")       # FIRE by finger
		var w := 0
		while tank.weapons.shots <= s0 and w < 90:
			await L.f(1)
			w += 1
		L.fg.up(2)
		if not pressed or tank.weapons.shots <= s0:
			pr.note("amp tank: FIRE by finger did not fire (button %s, label '%s')" % [pressed, L.fg.button_label(&"fire")])
			break
		shells += 1
		await L.f(30)                                     # the shell flies 34 m (120 m/s) and the blast lands
		if shells == 1:
			var se := BlastTable.entry(shell_id)
			r["tank_blast_id"] = str(shell_id) if int(BlastTable.by_id.get(shell_id, 0)) > he0 else ""
			r["tank_blast_r"] = float(se.get("radius", 0.0)) * BlastTable.radius_amp(se) if not se.is_empty() else 0.0
			r["tank_last_blast"] = str(BlastTable.last.get("id", ""))
		var st := _burning(car)
		if bool(st["burning"]):
			lit = true
			break
	r["tank_shells"] = shells
	r["tank_blasts"] = BlastTable.blasts - b0
	r["tank_car_hit"] = not is_instance_valid(car) or car.hp < hp0 or car.dead
	var husk := false
	var burning := lit
	var fires := 0
	for sec in 5:
		if sec > 0:
			await pr.L.host.get_tree().create_timer(1.0, false).timeout
		Game.heat = 0.0
		var st := _burning(car)
		burning = burning or bool(st["burning"])
		husk = husk or bool(st["husk"])
		fires = maxi(fires, _own_fires(ops, car.global_position if is_instance_valid(car) else AVENUE + Vector3(0, 0, -TARGET_AT), 16.0, [tank, Game.player]))
		await pr.shot("amp_tank_%ds" % sec)
		if sec == 2:
			_rec_end("tank_shell")
	r["tank_car_burning"] = burning
	r["tank_car_husk"] = husk
	r["tank_own_fires"] = fires
	pr.note("amp tank: aimed by finger to %.1f deg, FIRE by finger %d shell(s), %d blast(s) (the shell %s r %.1f, the latest %s), sedan hit %s, set alight %s, burning husk %s, his own fires %d" % [r["tank_aim_deg"],
		shells, r["tank_blasts"], r.get("tank_blast_id", ""), float(r.get("tank_blast_r", 0.0)), r.get("tank_last_blast", ""), r["tank_car_hit"], burning, husk, fires])


func _ult(vm: VehicleManager, ops: BlastOps) -> void:
	var L = pr.L
	_quiet_street()
	ops.reset()
	var at := Vector3(14.0, 0.5, 240.0)
	await L.tp(at, 0.0)
	var p := Game.player as Player
	var fwd := Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	var side := fwd.cross(Vector3.UP).normalized()
	_clear_near(vm, p.global_position, 50.0, [])
	var car := _park(vm, &"sedan", p.global_position + fwd * 10.0 + side * 2.5, p.yaw + PI * 0.5)
	await L.f(10)
	await pr.aim(p.global_position + fwd * 20.0 + Vector3(0, 1.0, 0))
	await pr.shot("amp_ult_pre")
	var tc: TouchControls = L.fg.tc
	if not tc.more_open:
		await L.press(&"more")                            # MORE by finger opens the tray
	await L.f(4)
	r["ult_label"] = L.fg.button_label(&"ultimate")
	var c0 := ops.casts
	var hp0 := car.hp if car != null else 0.0
	_rec_begin()
	await L.press(&"ultimate")                            # ULT by finger
	var w := 0
	while ops.casts <= c0 and w < 60:
		await L.f(1)
		w += 1
	r["ult_cast"] = ops.casts > c0
	r["ult_id"] = str(ops.last_id)
	var e := BlastTable.entry(ops.last_id) if ops.casts > c0 else {}
	r["ult_element"] = str(e.get("element", ""))
	var burning := false
	var husk := false
	var fires := 0
	for sec in 5:
		if sec > 0:
			await L.host.get_tree().create_timer(1.0, false).timeout
		Game.heat = 0.0
		var st := _burning(car)
		burning = burning or bool(st["burning"])
		husk = husk or bool(st["husk"])
		fires = maxi(fires, _own_fires(ops, at, 30.0, [p]))
		await pr.shot("amp_ult_%ds" % sec)
		if sec == 2:
			_rec_end("ult")
	r["ult_car_hit"] = car != null and (not is_instance_valid(car) or car.hp < hp0 or car.dead)
	r["ult_car_burning"] = burning
	r["ult_car_husk"] = husk
	r["ult_own_fires"] = fires
	if tc.more_open:
		await L.press(&"more")
	pr.note("amp ult: MORE and '%s' by finger cast %s (%s, %s), the sedan 10 m away hit %s, set alight %s, burning husk %s, his own fires %d" % [r["ult_label"], r["ult_cast"], r["ult_id"],
		r["ult_element"], r["ult_car_hit"], burning, husk, fires])
	_clear_near(vm, at, 60.0, [])
	ops.reset()


# ---------------------------------------------------------------------------------------------------------------------------------------- job

func job() -> void:
	var L = pr.L
	var a = Audit.new()
	var ok: bool = await a.boot(L.host, "w144job", false)
	r["job_boot"] = ok
	if not ok:
		pr.note("job: no HUD")
		return
	var ms := Game.missions as Missions
	var board := ms.board
	var was_card := ResultCard.enabled
	ResultCard.enabled = true
	board.set_take_over(true)
	board.auto_open = false
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	await L.f(10)
	board.first_pending = false
	_quiet_street()
	await L.tp(Vector3(14.0, 0.5, 120.0), 0.0)
	var rc := a.node_of("ResultCard") as ResultCard
	board.streak = 0
	r["job_rounds"] = 0
	for round_i in 3:
		if board.is_running():
			board.abandon()
		ms.campaign.abort()
		board.state = &"idle"
		board.generate()
		await L.f(2)
		var started: bool = await _start_by_finger(a, board)
		r["job_start_%d" % round_i] = started
		if not started:
			pr.note("job round %d: the board card did not start a job by finger (state %s, board open %s)" % [round_i, Game.state, a.hud._board_open])
			break
		r["job_rounds"] = round_i + 1
		if Game.state != &"play":
			Game.state = &"play"
		await L.f(10)
		if round_i < 2:
			await L.host.get_tree().create_timer(1.0, false).timeout
			ms.campaign.chapter_completed.emit(ms.campaign.chapter())       # set-up: the job's last step is done (a whole job is minutes of play)
			var opened: bool = await a.until(func() -> bool: return rc != null and rc.is_open, 1500)
			r["job_card_%d" % round_i] = opened
			if opened:
				r["job_card_streak_%d" % round_i] = rc.streak_text()
				await L.f(30)
				await pr.shot("job_card_%d%s" % [round_i, "_streak" if rc.streak_text() != "" else ""])
				await a.tap(rc.next_rect().get_center())            # NEXT by finger
				await L.f(6)
				if a.hud._board_open:
					var back: Dictionary = a.find(a.hud_controls(), "board_back")
					if not back.is_empty():
						await a.tap(a.centre_of(back))
				Game.state = &"play"
				await L.f(6)
			pr.note("job round %d: started by finger, finished (set-up), the result card opened %s, its streak line '%s'" % [round_i, opened, r.get("job_card_streak_%d" % round_i, "")])
		else:
			var hud: Hud = a.hud
			hud._text_t = 0.0
			await L.f(4)
			r["job_play_line"] = hud.streak_line()
			r["job_play_camp"] = hud._camp_text
			await pr.shot("job_play_0")
			var fwd := Vector3(-sin(L.p.yaw), 0.0, -cos(L.p.yaw))
			await L.walk(L.p.global_position + fwd * 20.0, 6.0, 3.0)        # the hero plays on: the stick down the street
			r["job_play_line_after"] = hud.streak_line()
			r["job_play_running"] = board.is_running()
			await pr.shot("job_play_1")
			pr.note("job round 2 (in play): the job runs %s, its line '%s', the HUD streak line '%s' (after a walk: '%s')" % [board.is_running(), r["job_play_camp"], r["job_play_line"], r["job_play_line_after"]])
	r["job_streak"] = board.streak
	if board.is_running():
		board.abandon()
	ResultCard.enabled = was_card


## PAUSE by finger, MISSIONS by finger, the first card by finger. True when a job runs after it.
func _start_by_finger(a, board: MissionBoard) -> bool:
	var L = pr.L
	if Game.state == &"play":
		var pause: Dictionary = a.find(a.touch_controls(), "pause")
		if not pause.is_empty():
			await a.tap(a.centre_of(pause))
			await L.f(8)
	if Game.state == &"paused" and not a.hud._board_open:
		var mb: Dictionary = a.find(a.hud_controls(), "board_open")
		if not mb.is_empty():
			await a.tap(a.centre_of(mb))
			await L.f(8)
	var pick: Dictionary = a.find(a.hud_controls(), "board_pick_0")
	if pick.is_empty():
		return false
	await a.tap(a.centre_of(pick))
	await L.f(8)
	return board.is_running()
