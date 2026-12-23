extends RefCounted
## WAVE 146 A TRUE SIXTY-MINUTE FIRST HOUR OF A FRESH PROFILE, BY FINGER (score_w145: "The 'first hour' is about 4 wall minutes / 2 jobs of a fresh profile, not sixty
## minutes of play"; gap 2: "run a true 60-minute fresh-profile first hour").
## The LIVE game as tests/test_w145_first_hour.gd boots it (Game.autostart false: the title is the first screen, the Mission Board runs the game, nothing is skipped by code,
## no god mode), a fresh profile, a phone (844x390). Every input is a real finger. After the title, the prologue and LANDFALL the hour goes round and round, as a new
## player's does, until the GAME clock (the sum of the physics steps, tests/w145_mission_lib.gd) reads W146_HOUR_SEC seconds (3600 in tools/w146_first_hour.sh):
##   a JOB     PAUSE, MISSIONS and a card of the board by finger; the job is walked and fought through by the stick, view swipes and FIRE; its result card, NEXT, FREE ROAM
##             (a job the walk-and-shoot fingers cannot finish in JOB_LIMIT game seconds is ABANDONED by finger on the board, and that kind is not picked again)
##   a ROAM    the stick walks the street route to the next district of the round (market, foundry, towers, slums); patrols on the way are fought
##   a DRIVE   the nearest car is walked to, ENTER by finger, GAS and the stick for DRIVE_SEC game seconds, EXIT by finger
##   the GOALS every third round: the minimap by finger, GOALS, the list is read, CLOSE
## A death is answered by RESPAWN by finger. Every 300 game seconds one line goes to the timeline: place, district, credits, jobs, deaths, memory, nodes, orphans.
## The game runs 3x fast (Lib.fast: 180 physics steps a second of 1/60 game second each, as the suite's first hour does), so an hour of content takes about 25 minutes.
##   F1 the hour starts as a store reviewer's does: the title with PLAY and no CONTINUE, PLAY by finger, the prologue by taps, LANDFALL starts by itself and is played to its end
##   F2 the game clock reached the hour and the round never hung: in every 300 s window the hero moved (on foot or at the wheel) and the game was back in `play` at every round
##   F3 jobs: finished by finger, of several kinds, paid (credits and the count are printed; the floor scales with the hour)
##   F4 the walk: metres by the stick and the districts stood in
##   F5 the drives: cars entered and left by finger, metres driven
##   F6 deaths: every one answered by RESPAWN by finger (none left the game on the death screen)
##   F7 the goals list by finger: the FIRST STEPS done by play grew through the hour
##   F8 no leak: in the steady state (minute 40 to 60) static memory (x1.03), node count (x1.10) and orphan nodes do not grow; over the whole hour memory stays inside
##      x1.20 of the first stamp and the nodes under the 7000 limit at every stamp (Player.pinch_releases, the times the w146 guard freed a held hero, is printed)
##   F9 the hour is on the profile: the autosave is there, the next launch says CONTINUE
##   F10 (w147, only with W147_HOUR_FRAMES and a renderer: tools/w147_hour_frames.sh) frames of the hour itself: the title, every 5-minute stamp, every job's result
##      card, every fourth drive and the end are saved as JPG, and none is a flat or black picture. The CI job `first-hour` uploads them.
## The suite runs a 150 s slice (same code, floors scaled); the full hour: tools/w146_first_hour.sh <out_dir>. With W146_HOUR_OUT set the timeline is written there.
## Run: tools/test.sh tests/test_w146_first_hour.gd

const TIMEOUT_SECONDS := 140
const Probe := preload("res://tests/dev_w136_critic.gd")
const Lib := preload("res://tests/w120_reach_lib.gd")
const MissionPlay := preload("res://tests/w145_mission_lib.gd")
const Wheel := preload("res://tests/w146_wheel_lib.gd")
const PHONE := Vector2i(844, 390)
const JOB_LIMIT := 240.0
const JOB_CHUNK := 80.0                ## a job that shows no progress (no step, no enemy dropped, under 30 m walked) in this many game seconds is dropped early
## Kinds the fingers of THIS test do not play: they walk and shoot, and these are flown or driven (tests/test_air_w126*.gd, test_tank_missions*.gd, the w145 drive probe play those).
const RIDE_KINDS: Array[String] = ["vehicle", "chase", "convoy", "hijack", "courier", "heli_extract", "mountain_pursuit", "river_chase", "air_race", "plane_delivery"]
## ... and kinds that need the swing / snake verbs (tests/test_snake_*.gd play those): the stick, the view and FIRE alone do not finish them.
const VERB_KINDS: Array[String] = ["swing_city", "snake_hunt", "snake_arena", "roof_chase"]
const ROAM_SEC := 70.0
const DRIVE_SEC := 40.0
const STAMP_EVERY := 300.0
const MEM_GROWTH := 1.03               ## static memory at the end against the 40-minute stamp (the steady state)
const WHOLE_GROWTH := 1.20             ## ... and against the first stamp (the whole hour)
const NODE_LIMIT := 7000
const NODE_GROWTH := 1.10
const ROUND: Array[Vector3] = [Vector3(-150.0, 0.0, -120.0), Vector3(140.0, 0.0, -150.0), Vector3(150.0, 0.0, 130.0), Vector3(-130.0, 0.0, 150.0)]     # market, foundry, towers, slums
const SAVES := ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://save.cfg.old", "user://map.cfg", "user://settings.cfg", "user://snake_missions.cfg", "user://roam_world.cfg"]

var pr
var L: Lib
var tree: SceneTree
var mplay
var a
var p: Player
var target := 150.0
var t_start := 0
var timeline: Array[String] = []
var stamps: Array[Dictionary] = []
var next_stamp := STAMP_EVERY
var walked := 0.0
var driven := 0.0
var window_move := 0.0
var worst_window := 1.0e9
var districts := {}
var jobs_done: Array[String] = []
var jobs_dropped: Array[String] = []
var bad_types := {}
var deaths := 0
var respawns := 0
var drives := 0
var drive_tries := 0
var rounds := 0
var not_play := 0
var goals_seen: Array[int] = []
var goals_total := 0
var skipped_offers := 0
var car_legs := 0                      ## steps of a job DRIVEN by finger (a "take a car to" goal, an escape at the wheel)
var car_leg_m := 0.0
var rearmed := 0                       ## a job the fingers dropped twice came back by itself and was abandoned at once
var _win_t0 := 0.0
var enter_refused := 0


## w147: FRAMES OF THE HOUR. With W147_HOUR_FRAMES=<dir> and a real renderer (tools/w147_hour_frames.sh: Vulkan Mobile under xvfb) the hour is played with the render
## loop OFF (the game, the HUD and the fingers run as in the headless hour; nothing is drawn, so software Vulkan costs next to nothing) and switched on for three frames
## at the title, at every 5-minute stamp and at every job's result card: the third frame is saved as a JPG named by the game minute. The frames are the hour itself, not
## a second run. Headless (no renderer) nothing is saved and the hour is the wave 146 one.
var frames_dir := ""
var frames_saved: Array[String] = []
var _shot_want: Array[String] = []
var _shot_busy := false
var flush_every := int(OS.get_environment("W147_FLUSH_EVERY")) if OS.get_environment("W147_FLUSH_EVERY") != "" else 0      ## w147: an optional plain frame this often (process frames); 0 = never
var flushes := 0


## w147: the picture on or off. The render loop switch alone did not stop the drawing: since Godot 4.4 the main loop draws every viewport anyway (without presenting)
## while the rendering device has resources pending, and a game that streams its world always has some. The first full try ran at 0.44 of real time with the four
## software-rasterizer threads at 70 % each (600 game s in 1364 wall s; headless the hour runs at 2.0). So the ROOT VIEWPORT is switched off too
## (RenderingServer.viewport_set_active): nothing of the scene is drawn between the frames that are saved. W147_HOUR_VP_OLD=1: the render loop switch alone.
func _draw_on(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	if OS.get_environment("W147_HOUR_VP_OLD") != "1":
		RenderingServer.viewport_set_active(tree.root.get_viewport_rid(), on)


func _shot(tag: String) -> void:
	if frames_dir != "" and _shot_want.size() < 4:
		_shot_want.append("%s_m%02d_%s" % ["%03d" % (frames_saved.size() + _shot_want.size()), int((mplay.clock if mplay != null else 0.0) / 60.0), tag])


## Runs beside the hour (started once in run): takes the frames that were asked for.
func _shot_loop() -> void:
	var since := 0
	while frames_dir != "":
		await tree.process_frame
		# w147: an optional plain frame every `flush_every` process frames (W147_FLUSH_EVERY, off by default: it was tried against the slow hour and changed nothing,
		# 0.44 -> 0.49 of real time; the cause was the root viewport still being drawn, see _draw_on).
		since += 1
		if _shot_want.is_empty() and not _shot_busy and flush_every > 0 and since >= flush_every:
			since = 0
			_shot_busy = true
			_draw_on(true)
			await RenderingServer.frame_post_draw
			_draw_on(frames_dir == "")
			flushes += 1
			_shot_busy = false
			continue
		if _shot_want.is_empty() or _shot_busy:
			continue
		since = 0
		_shot_busy = true
		var tag: String = _shot_want.pop_front()
		_draw_on(true)
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := tree.root.get_texture().get_image() if frames_dir != "" else null
		_draw_on(frames_dir == "")
		if img != null and not img.is_empty():
			var path := frames_dir.path_join("hour_%s.jpg" % tag)
			if img.save_jpg(path, 0.9) == OK:
				frames_saved.append(path)
		_shot_busy = false


## A frame NOW: asked for and waited for (a result card is on screen only until the next tap).
func _shot_now(tag: String) -> void:
	if frames_dir == "":
		return
	_shot(tag)
	var guard := 0
	while (_shot_busy or not _shot_want.is_empty()) and guard < 600:
		guard += 1
		await tree.process_frame


## Different colours (4 bits a channel) on a grid of a saved frame: a black or flat frame has a handful.
func _frame_colours(path: String) -> int:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return 0
	var seen := {}
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			seen[(int(c.r * 15.0) << 8) | (int(c.g * 15.0) << 4) | int(c.b * 15.0)] = true
	return seen.size()


func _wall() -> float:
	return float(Time.get_ticks_msec() - t_start) / 1000.0


func _note(s: String) -> void:
	var line := "[%5.0f game s | %5.0f wall s] %s" % [mplay.clock if mplay != null else 0.0, _wall(), s]
	timeline.append(line)
	print("  ", line)


## Every physics step: the metres the hero moved, to the walk or (at a wheel) to the drive. A step of more than 3 m is a respawn or a board start, not play.
var _track_last := Vector3.INF
func _track() -> void:
	if not is_instance_valid(p) or Game.state != &"play":
		_track_last = Vector3.INF
		return
	var gp := p.global_position
	if _track_last.is_finite():
		var d := Vector2(gp.x - _track_last.x, gp.z - _track_last.z).length()
		if d < 3.0:
			window_move += d
			if p.vehicle != null:
				driven += d
			else:
				walked += d
	_track_last = gp
	if mplay != null and mplay.clock >= next_stamp and next_stamp > 0.0:
		_stamp_due()                                     # on the 300 s mark itself, also in the middle of a job


func _moved(from: Vector3, to: Vector3) -> float:
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	return d if d < 30.0 else 0.0                   # a longer jump is a respawn or a board start, not play


func _stamp_due() -> void:
	districts[Sfx.district_name(p.global_position)] = true
	if mplay.clock < next_stamp:
		return
	next_stamp += STAMP_EVERY
	var prog := Game.progress as Progress
	var st := {"t": mplay.clock, "mem": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "move": window_move}
	stamps.append(st)
	var span: float = mplay.clock - _win_t0                    # the closing stamp is a part of a window (run 3: 23 s): its metres are read at the rate of a whole one, a window under 20 s is not judged
	if span >= STAMP_EVERY * 0.95:
		worst_window = minf(worst_window, window_move)
	elif span >= 20.0:
		worst_window = minf(worst_window, window_move * STAMP_EVERY / span)
	_win_t0 = mplay.clock
	_note("STAMP %2.0f min: at %s (%s), credits %d, jobs done %d dropped %d, deaths %d, pinch releases %d, walked %.0f m, driven %.0f m (this window %.0f m), memory %.1f MB, nodes %d, orphans %d, objects %d" % [mplay.clock / 60.0,
		str(p.global_position.snapped(Vector3.ONE)), Sfx.district_name(p.global_position), prog.credits, jobs_done.size(), jobs_dropped.size(), deaths, p.pinch_releases, walked, driven, window_move, float(st["mem"]), int(st["nodes"]),
		int(st["orphans"]), int(st["objects"])])
	_shot("stamp")
	window_move = 0.0


func _tap_id(list: Array[Dictionary], id: String) -> bool:
	var c: Dictionary = a.find(list, id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	await L.f(8)
	return true


## Whatever screen is up, by finger back to the street: the result card's NEXT, the board's FREE ROAM, RESUME, RESPAWN, the map's CLOSE.
func _to_play() -> bool:
	mplay._fire(false)
	L.fg.up_all()
	for i in 14:
		await L.f(4)
		var rc := a.node_of("ResultCard") as ResultCard
		if Game.state == &"dead":
			deaths += 1
			if await mplay._respawn_by_finger():
				respawns += 1
			continue
		if rc != null and rc.is_open:
			await mplay.card_next()
			continue
		if MapScreen.up:
			await _tap_id(a.node_controls(), "Close")
			continue
		if a.hud._board_open:
			if not await _tap_id(a.hud_controls(), "board_back"):
				a.back_key()
				await L.f(6)
			continue
		if Game.state == &"paused":
			await _tap_id(a.hud_controls(), "resume")
			continue
		if Game.state == &"cutscene" or ((Game.story as Story) != null and (Game.story as Story).cards_active()):
			L.fg.down(4, L.fg.vp() * Vector2(0.5, 0.45))
			await L.f(2)
			L.fg.up(4)
			await L.f(10)
			continue
		if Game.state == &"play":
			return true
	return Game.state == &"play"


## The stick walks the street route to `goal` for at most `limit` game seconds; patrols in the way are fought. True when within `arrive` metres.
func _roam_to(goal: Vector3, limit: float, arrive := 8.0) -> bool:
	var t0: float = mplay.clock
	var last := p.global_position
	var still := 0.0
	var side := 1.0
	while mplay.clock - t0 < limit:
		if Game.state == &"dead":
			deaths += 1
			if await mplay._respawn_by_finger():
				respawns += 1
			last = p.global_position
			continue
		if Game.state != &"play":
			if not await _to_play():
				break
			continue
		var gp := p.global_position
		last = gp
		_stamp_due()
		if Vector2(goal.x - gp.x, goal.z - gp.z).length() < arrive:
			L.fg.stick(Vector2.ZERO)
			return true
		var foe: Node3D = mplay._foe(MissionPlay.ENGAGE)
		if foe != null:
			L.fg.stick(Vector2.ZERO)
			mplay._fire(true)
			await pr.aim(pr._center(foe))
			await mplay.gs(0.15)
			still = 0.0
			continue
		mplay._fire(false)
		mplay._face(mplay._next_corner(goal))
		L.fg.stick(Vector2(0.0, -1.0))
		var w0: float = mplay.clock
		await mplay.gs(0.25)
		if Vector2(p.global_position.x - gp.x, p.global_position.z - gp.z).length() / maxf(mplay.clock - w0, 0.05) < 0.5:
			still += 0.25
			if still >= 0.75 and still < 1.0:
				await L.press(&"jump")
			elif still >= 1.5:
				side = -side
				L.fg.stick(Vector2(0.95 * side, -0.3))
				await mplay.gs(0.9)
				still = 0.0
		else:
			still = 0.0
	mplay._fire(false)
	L.fg.stick(Vector2.ZERO)
	return false


func _ride_kind(ty: String) -> bool:
	if ty == "hijack":                                   # w146: TAKE A CAR TO THE DROP is driven by finger now (_car_job)
		return false
	return ty.begins_with("air_") or ty.begins_with("tank_") or ty.begins_with("world_") or RIDE_KINDS.has(ty) or VERB_KINDS.has(ty)


func _job() -> void:
	var board := (Game.missions as Missions).board
	var tag := "j%02d" % (jobs_done.size() + jobs_dropped.size() + 1)
	if Game.state == &"play" and not board.is_running():          # PAUSE and MISSIONS by finger bring the board (start_job does the same; here first, so the offers can be read)
		await _tap_id(a.touch_controls(), "pause")
		await _tap_id(a.hud_controls(), "board_open")
	var pick := -1
	for attempt in 4:
		for i in board.offers.size():                             # a kind the fingers have not finished yet first, then any kind they did not have to drop
			var oty := str(board.offers[i]["type"])
			if not bad_types.has(oty) and not _ride_kind(oty) and (pick < 0 or (not jobs_done.has(oty) and jobs_done.has(str(board.offers[pick]["type"])))):
				pick = i
			if oty == OS.get_environment("W146_DEV_KIND") and not bad_types.has(oty):      # a dev knob for a short run of one kind; not set in the hour
				pick = i
				break
		if pick >= 0 or board.is_running():
			break
		skipped_offers += board.offers.size()                     # only flying / driving jobs (or kinds dropped before) on the board: NEW JOBS by finger deals again
		if not await _tap_id(a.hud_controls(), "board_new"):
			break
	if pick < 0 and not board.is_running():
		_note("%s: the board offers nothing the walking fingers play (%s)" % [tag, str(board.offers.map(func(o: Dictionary) -> String: return str(o["type"])))])
		await _to_play()
		return
	var started: bool = board.is_running() or await mplay.start_job("board_pick_%d" % pick)
	if not started:
		_note("%s: the card did not start a job (offers %s)" % [tag, str(board.offers.map(func(o: Dictionary) -> String: return str(o["type"])))])
		await _to_play()
		return
	await L.f(6)
	var ty := str(board.active.get("type", "?"))
	if board.is_running() and int(bad_types.get(ty, 0)) >= 2:           # the story chapter the fingers dropped twice starts again by itself: it is not played a third time
		rearmed += 1
		_note("%s %s is back by itself after %d drops: ABANDON by finger at once" % [tag, ty, int(bad_types[ty])])
		await _to_play()
		await _tap_id(a.touch_controls(), "pause")
		await _tap_id(a.hud_controls(), "board_open")
		await _tap_id(a.hud_controls(), "board_abandon")
		await L.f(10)
		await _to_play()
		return
	var st := {"done": false, "t": 0.0, "steps": 0, "kills": 0, "shots": 0, "walked": 0.0, "fail_list": []}
	while board.is_running() and float(st["t"]) < JOB_LIMIT:            # in chunks: a job with no progress in a chunk is not waited out
		var part: Dictionary = (await _car_job(tag, JOB_CHUNK)) if _car_step() else (await mplay.play_job(tag, JOB_CHUNK))
		for key: String in ["t", "steps", "kills", "shots", "walked"]:
			st[key] = float(st[key]) + float(part[key])
		st["done"] = part["done"]
		st["fail_list"] = part.get("fail_list", [])
		deaths += int(part["deaths"])
		respawns += int(part["deaths"]) if Game.state != &"dead" else int(part["deaths"]) - 1
		_stamp_due()
		if int(part["steps"]) == 0 and int(part["kills"]) == 0 and float(part["walked"]) < 30.0:
			break
	if bool(st["done"]):
		jobs_done.append(ty)
		var card: Dictionary = await mplay.wait_card(12.0)
		_note("%s %s DONE in %.0f game s: %d steps, %d dropped, %d shots, %.0f m; card %s, pay %s, %s" % [tag, ty, float(st["t"]), int(st["steps"]), int(st["kills"]), int(st["shots"]), float(st["walked"]),
			card.get("open", false), str(card.get("reward", "")), str(card.get("streak", ""))])
		await _shot_now("job_%s" % ty)                  # w147: the result card of this job, as the player sees it
	else:
		jobs_dropped.append(ty)
		bad_types[ty] = int(bad_types.get(ty, 0)) + 1
		_note("%s %s NOT finished by the fingers in %.0f game s (steps %d, fails %s, running %s): ABANDON by finger" % [tag, ty, float(st["t"]), int(st["steps"]), str(st.get("fail_list", [])), board.is_running()])
		if board.is_running():
			await _to_play()
			await _tap_id(a.touch_controls(), "pause")
			await _tap_id(a.hud_controls(), "board_open")
			await _tap_id(a.hud_controls(), "board_abandon")
			await L.f(10)
	await _to_play()
	if p.vehicle != null and Game.state == &"play":                   # a job that ended at the wheel: EXIT by finger, the round goes on on foot
		await L.press(&"interact")
		await L.f(30)


## True while the job's step is one for the wheel: a goal that only counts in a car, or the pursuit to lose while the hero sits in one.
func _car_step() -> bool:
	var k: CampaignRunner = mplay._camp()
	if k == null or k.state != &"active":
		return false
	return (k.kind == &"reach" and bool(k.step.get("car", false))) or (k.kind == &"escape" and p.vehicle != null)


## A step of a job at the wheel, by finger: walk to the car the HUD points at (or the nearest one), ENTER, GAS held, the stick steers along the street route to the goal ring;
## with no goal (a pursuit to lose) the route leads to the far side of the city. At most `limit` game seconds. The same dictionary as MissionPlay.play_job.
func _car_job(tag: String, limit: float) -> Dictionary:
	var k: CampaignRunner = mplay._camp()
	var board := (Game.missions as Missions).board
	var st := {"done": false, "t": 0.0, "steps": 0, "kills": 0, "shots": 0, "walked": 0.0, "deaths": 0, "fail_list": []}
	var n := [0]
	var on_done := func(_c: int, _i: int, _kd: StringName) -> void: n[0] += 1
	k.step_completed.connect(on_done)
	var t0: float = mplay.clock
	var what := str(k.kind)
	if p.vehicle == null:
		var spot: Vector3 = mplay._goal() if k._take_the_car() else Vector3.INF
		if not spot.is_finite():
			spot = _nearest_car(140.0).get("spot", Vector3.INF)
		if spot.is_finite():
			await _roam_to(spot, 45.0, 3.4)
			for i in 90:
				if L.fg.button_label(&"interact") == "ENTER":
					break
				await L.f(1)
			await L.press(&"interact")
			await L.f(30)
	var dist := 0.0
	var why := "ENTER by finger seated nobody"
	if p.vehicle != null and Game.state == &"play":
		var far := [ROUND[0]]
		for r: Vector3 in ROUND:
			if r.distance_to(p.global_position) > (far[0] as Vector3).distance_to(p.global_position):
				far[0] = r
		var goal_fn := func() -> Vector3:
			var g: Vector3 = mplay._goal()
			if g.is_finite():
				return g
			if (far[0] as Vector3).distance_to(p.global_position) < 60.0:        # a pursuit to lose has no goal: across the city, then back
				far[0] = -(far[0] as Vector3)
			return far[0]
		var res: Dictionary = await Wheel.drive(L.fg, p, goal_fn, func() -> bool: return board.is_running() and _car_step(), func() -> float: return mplay.clock, mplay.gs, limit)
		dist = float(res["dist"])
		why = "%s, backed off %d times, hull %.0f %%, heat %.1f" % [res["why"], int(res["backs"]), float(res["hp"]) * 100.0, Game.heat]
	k.step_completed.disconnect(on_done)
	if Game.state == &"dead":
		st["deaths"] = 1
		await mplay._respawn_by_finger()
	st["t"] = mplay.clock - t0
	st["steps"] = int(n[0])
	st["walked"] = dist
	st["done"] = not board.is_running() and bool(board.last_result.get("ok", false))
	car_legs += int(n[0])
	car_leg_m += dist
	_note("%s at the wheel (%s): %.0f game s, %.0f m by GAS and the stick, steps done %d, seated %s, job done %s; ended by: %s" % [tag, what, float(st["t"]), dist, int(n[0]), p.vehicle != null, st["done"], why])
	return st


## The nearest car a new player sees within `reach` m: a real vehicle that stands, or a car parked at the kerb (ParkedCars: it becomes real at ENTER). {} when none.
func _nearest_car(reach: float) -> Dictionary:
	var vm := Game.vehicles as VehicleManager
	var gp := p.global_position
	var out := {}
	var best := reach
	for v: Vehicle in vm.list:
		if is_instance_valid(v) and v.active and not v.dead and not v.wreck and not v.ai and not v.chasing and not v.has_meta(&"hold") and VehicleSpecs.cls_of(v.kind) in [&"car", &"bike", &"quad", &"hover"]:
			var d := v.global_position.distance_to(gp)
			if d < best:
				best = d
				out = {"spot": v.global_position, "what": "%s (a real vehicle)" % v.kind}
	var pc := ParkedCars.instance
	if pc != null:
		for i in pc._n:
			if pc.car_alive(i):
				var d2 := pc.car_position(i).distance_to(gp)
				if d2 < best:
					best = d2
					out = {"spot": pc.car_position(i), "what": "%s (parked at the kerb)" % pc.car_kind(i)}
	return out


func _drive() -> void:
	var vm := Game.vehicles as VehicleManager
	var gp := p.global_position
	var spot := Vector3.INF                               # the nearest car a new player sees: a real vehicle that stands, or a car parked at the kerb (ParkedCars: it becomes real at ENTER)
	var best := 90.0
	var what := ""
	for v: Vehicle in vm.list:
		if is_instance_valid(v) and v.active and not v.dead and not v.wreck and not v.ai and not v.chasing and not v.has_meta(&"hold") and VehicleSpecs.cls_of(v.kind) in [&"car", &"bike", &"quad", &"hover"]:
			var d := v.global_position.distance_to(gp)
			if d < best:
				best = d
				spot = v.global_position
				what = "%s (a real vehicle)" % v.kind
	var pc := ParkedCars.instance
	if pc != null:
		for i in pc._n:
			if pc.car_alive(i):
				var d2 := pc.car_position(i).distance_to(gp)
				if d2 < best:
					best = d2
					spot = pc.car_position(i)
					what = "%s (parked at the kerb)" % pc.car_kind(i)
	if not spot.is_finite():
		_note("drive: no standing car within 90 m of %s" % str(gp.snapped(Vector3.ONE)))
		return
	drive_tries += 1
	await _roam_to(spot, 35.0, 3.4)
	if Game.state != &"play":
		return
	for i in 90:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	var label: String = L.fg.button_label(&"interact")
	await L.press(&"interact")
	await L.f(30)
	var car := p.vehicle as Vehicle
	if car == null:
		_note("drive: ENTER by finger did not seat the hero at the %s (button '%s' before the press, %.1f m from its place %s, hero at %s; reach query %s; interior %s, lift '%s', heat %.1f)" % [what, label,
			p.global_position.distance_to(spot), str(spot.snapped(Vector3(0.1, 0.1, 0.1))), str(p.global_position.snapped(Vector3(0.1, 0.1, 0.1))), str(vm.reach_query(p.global_position)), InteriorGameplay.active,
			TowerLift.instance.use_prompt() if TowerLift.instance != null else "-", Game.heat])
		var slots: Array[String] = []
		for v: Vehicle in vm.list:
			slots.append("%s%s%s%s%s%s%s" % [v.kind, " starter" if v == vm.starter else "", " ride" if vm.is_ride(v) else "", " hold" if v.has_meta(&"hold") else "", " police" if v.patrol else "", " fixed" if v.has_meta(&"fixed") else "",
				" %.0fm" % v.global_position.distance_to(p.global_position)])
		_note("drive: the car pool at that press: %d of cap %d: %s" % [vm.list.size(), vm.cap(), str(slots)])
		enter_refused += 1
		return
	L.fg.press(5, &"move_forward")
	var t0: float = mplay.clock
	var last := car.global_position
	var stuck := 0.0
	var dist := 0.0
	var turn := 0.0
	while mplay.clock - t0 < DRIVE_SEC and is_instance_valid(car) and p.vehicle == car and Game.state == &"play":
		await mplay.gs(0.25)
		var d := _moved(last, car.global_position)
		dist += d
		last = car.global_position
		turn += 0.25
		if turn == 4.0 and drives % 4 == 0:
			_shot("drive_%s" % car.kind)                # w147: a frame at the wheel, four game seconds into every fourth drive (the GAS stays held)
		if car.vel.length() < 1.0 and mplay.clock - t0 > 3.0:
			stuck += 0.25
			if stuck > 2.0:                               # blocked: back off and turn by the stick, then the GAS again
				L.fg.up(5)
				L.fg.stick(Vector2(0.8, 0.9))
				await mplay.gs(1.5)
				L.fg.stick(Vector2.ZERO)
				L.fg.press(5, &"move_forward")
				stuck = 0.0
		else:
			stuck = 0.0
			if turn > 9.0:                                # a corner now and then: the stick steers for a second
				turn = 0.0
				L.fg.stick(Vector2(0.7, 0.0))
				await mplay.gs(0.9)
				L.fg.stick(Vector2.ZERO)
	L.fg.up_all()
	if Game.state == &"dead":
		await _to_play()
	elif p.vehicle != null:
		await L.press(&"interact")
		await L.f(30)
	var out := p.vehicle == null
	if out and dist > 20.0:
		drives += 1
	_note("drive %s: ENTER by finger, GAS %.0f game s, %.0f m, EXIT by finger %s" % [car.kind if is_instance_valid(car) else &"?", mplay.clock - t0, dist, out])
	_stamp_due()


func _goals() -> void:
	var map: MapScreen = a.map_screen()
	if not await _tap_id(a.touch_controls(), "minimap"):
		return
	if not (MapScreen.up and map != null and map.is_open()):
		return
	await mplay.until_s(func() -> bool: return float(map.get("_open_age")) >= MapScreen.INPUT_QUIET, 5.0)
	if await _tap_id(a.node_controls(), "Goals") and bool(map.get("goals_open")):
		var n := 0
		goals_total = 0
		for row: Dictionary in map.get("goal_rows"):
			if str(row["group"]) == "FIRST STEPS":
				goals_total += 1
				n += 1 if bool(row["done"]) else 0
		goals_seen.append(n)
		_note("goals by finger: %d of %d FIRST STEPS done by play" % [n, goals_total])
	await _tap_id(a.node_controls(), "Close")
	await _to_play()


func run(h: Node) -> void:
	tree = h.get_tree()
	t_start = Time.get_ticks_msec()
	if OS.get_environment("W146_HOUR_SEC") != "":
		target = float(OS.get_environment("W146_HOUR_SEC"))
	pr = Probe.new()
	pr.tree = tree
	pr.shots = ""
	pr.tag = "LOW"
	tree.root.size = PHONE
	await pr._size_settle(h)
	for f: String in SAVES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	var was_auto := Game.autostart
	var was_quiet := CrateReveal._quiet
	Game.autostart = false
	CrateReveal._quiet = 0
	Game.quality = 0
	L = Lib.new()
	L.host = h
	L.main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(L.main)
	for i in 3000:
		await tree.process_frame
		if Game.state == &"menu" and is_instance_valid(Game.player) and tree.root.find_child("Hud", true, false) != null and tree.root.find_child("LoadingOverlay", true, false) == null:
			break
	await L.f(20)
	L.p = Game.player as Player
	p = L.p
	L.fg = Lib.Fingers.new(h)
	pr.L = L
	for n in tree.root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	mplay = MissionPlay.new(pr)
	mplay.frames_on = false
	var booted: bool = await mplay.boot()
	a = mplay.a
	tree.physics_frame.connect(_track)
	frames_dir = OS.get_environment("W147_HOUR_FRAMES") if DisplayServer.get_name() != "headless" else ""
	if frames_dir != "":
		DirAccess.make_dir_recursive_absolute(frames_dir)
		_shot_loop()
		_shot("title")
		await L.f(8)
		while _shot_busy or not _shot_want.is_empty():
			await L.f(1)
		_draw_on(false)                                      # from here on the hour is drawn only when a frame is taken
	var prog := Game.progress as Progress
	var ms := Game.missions as Missions
	var board := ms.board
	# ---- F1 the title, PLAY, the prologue, LANDFALL
	var play_card: Dictionary = a.find(a.hud_controls(), "deploy") if booted else {}
	var cont_card: Dictionary = a.find(a.hud_controls(), "continue") if booted else {}
	var title_ok := booted and Game.state == &"menu" and not play_card.is_empty() and cont_card.is_empty()
	if not title_ok:
		TestLib.check(false, "F1 a fresh profile opens on the title with PLAY and no CONTINUE (booted %s, state %s)" % [booted, Game.state])
		await _end(was_auto, was_quiet)
		return
	await a.tap(a.centre_of(play_card))
	await L.f(10)
	var st := Game.story as Story
	var guard := 0
	while guard < 400 and (Game.state == &"cutscene" or (st != null and st.cards_active())):
		guard += 1
		L.fg.down(4, L.fg.vp() * Vector2(0.5, 0.45))
		await L.f(2)
		L.fg.up(4)
		await L.f(14)
	var started: bool = await mplay.until_s(func() -> bool: return board.is_running() and (ms.campaign as CampaignRunner).state == &"active", 25.0)
	await L.f(20)
	L.fast(true)
	var c0 := prog.credits
	var first := {"done": false, "steps": 0, "t": 0.0, "walked": 0.0, "deaths": 0}
	if started:
		first = await mplay.play_job("j00", JOB_LIMIT)
		deaths += int(first["deaths"])
		respawns += int(first["deaths"])
		if bool(first["done"]):
			jobs_done.append(str(first.get("type", "story")))
		await mplay.wait_card(15.0)
	TestLib.check(Game.state != &"menu" and started and bool(first["done"]) and int(first["steps"]) >= 2 and prog.credits > c0,
		"F1 the hour starts as a reviewer's does: the title with PLAY and no CONTINUE, PLAY by finger, %d prologue taps, the first job starts by itself %s and is played to its end by finger %s (%d steps, %.0f game s), paid %d -> %d cr" % [guard,
			started, first["done"], int(first["steps"]), float(first["t"]), c0, prog.credits])
	_note("the first job done %s; the round begins" % first["done"])
	await _to_play()
	# ---- the hour, round and round
	while mplay.clock < target and rounds < 400:
		rounds += 1
		if not await _to_play():
			not_play += 1
			_note("round %d: the fingers did not get the game back to play (state %s, board %s, map %s)" % [rounds, Game.state, a.hud._board_open, MapScreen.up])
			if not_play >= 3:
				break
			continue
		await _job()
		if mplay.clock >= target:
			break
		await _roam_to(ROUND[rounds % ROUND.size()], ROAM_SEC)
		if mplay.clock >= target:
			break
		await _drive()
		if rounds % 3 == 1:
			await _goals()
	L.fast(false)
	await _to_play()
	await L.f(30)
	next_stamp = 0.0
	_stamp_due()                                         # the closing stamp
	next_stamp = INF                                     # w147: and no stamp after it (the frames of F10 wait on drawn frames here: every tick of that wait stamped again, 13 closing stamps in the first full run)
	# ---- the checks; the floors scale with the hour played (k = 1 for 3600 s)
	var k := target / 3600.0
	var kinds := {}
	for ty in jobs_done:
		kinds[ty] = true
	TestLib.check(mplay.clock >= target and not_play == 0 and worst_window >= 40.0 and Game.state == &"play",
		"F2 the game clock reached %.0f s (%.1f min) in %d rounds, %.0f wall s; the fingers got back to play every round (misses %d); the least the hero moved in a 300 s window: %.0f m (want 40 or more)" % [mplay.clock,
			mplay.clock / 60.0, rounds, _wall(), not_play, worst_window])
	TestLib.check(jobs_done.size() >= maxi(1, int(8.0 * k)) and kinds.size() >= mini(3, maxi(1, int(4.0 * k))) and prog.credits > c0,
		"F3 jobs finished by finger: %d (want %d or more) of %d kinds %s, dropped %d %s, %d flying / driving offers left on the board; credits %d -> %d; board count %d, streak %d" % [jobs_done.size(), maxi(1, int(8.0 * k)),
			kinds.size(), str(kinds.keys()), jobs_dropped.size(), str(bad_types), skipped_offers, c0, prog.credits, board.done_count, board.streak])
	print("NOTE: steps of jobs driven by finger (a car goal, a pursuit lost at the wheel): %d, %.0f m; a twice-dropped job that came back by itself and was abandoned at once: %d" % [car_legs, car_leg_m, rearmed])
	TestLib.check(walked >= 1500.0 * k and districts.size() >= (4 if k >= 0.5 else 1), "F4 the walk: %.0f m by the stick (want %.0f), districts stood in: %s" % [walked, 1500.0 * k, str(districts.keys())])
	TestLib.check(drives >= maxi(1 if k >= 0.08 else 0, int(4.0 * k)) and driven >= (600.0 * k if k >= 0.08 else 0.0), "F5 the drives: %d cars entered and left by finger of %d tried (want %d; a press on ENTER that seated nobody: %d), %.0f m driven (want %.0f)" % [drives, drive_tries,
		maxi(1 if k >= 0.08 else 0, int(4.0 * k)), enter_refused, driven, 600.0 * k])
	TestLib.check(respawns >= deaths and Game.state != &"dead", "F6 deaths %d, each answered by RESPAWN by finger (%d)" % [deaths, respawns])
	var g_first := goals_seen[0] if not goals_seen.is_empty() else -1
	var g_last := goals_seen[goals_seen.size() - 1] if not goals_seen.is_empty() else -1
	TestLib.check(g_last >= 2 and g_last >= g_first and (k < 0.5 or g_last >= 4), "F7 the goals list by finger, %d times: FIRST STEPS done by play %d -> %d of %d" % [goals_seen.size(), g_first, g_last, goals_total])
	# No leak. Two full runs showed the shape: memory and nodes STEP up when a part of the world is first seen (the outskirts and the airfield at minute 35: +28 MB, +234 nodes)
	# and pools fill, then stand (minute 40 to 60: 761.0 -> 769.7 MB, 4992 -> 5000 nodes). So: (a) the steady state, the last third of the hour, may not grow; (b) the whole hour
	# stays inside WHOLE_GROWTH of its first stamp and under the node limit. A slice with no 40-minute stamp compares its first and last stamp.
	var s0: Dictionary = stamps[0]
	for sd: Dictionary in stamps:
		if float(sd["t"]) >= 2400.0 and float(s0["t"]) < 2400.0:
			s0 = sd
	var s1: Dictionary = stamps[stamps.size() - 1]
	var st0: Dictionary = stamps[0]
	var top_nodes := 0
	for sd: Dictionary in stamps:
		top_nodes = maxi(top_nodes, int(sd["nodes"]))
	TestLib.check(float(s1["mem"]) <= float(s0["mem"]) * MEM_GROWTH and float(s1["nodes"]) <= float(s0["nodes"]) * NODE_GROWTH and int(s1["orphans"]) <= int(s0["orphans"]) + 20,
		"F8 no leak in the steady state: from minute %.0f to minute %.0f static memory %.1f -> %.1f MB (limit x%.2f), nodes %d -> %d (limit x%.2f), orphans %d -> %d, objects %d -> %d" % [float(s0["t"]) / 60.0, float(s1["t"]) / 60.0,
			float(s0["mem"]), float(s1["mem"]), MEM_GROWTH, int(s0["nodes"]), int(s1["nodes"]), NODE_GROWTH, int(s0["orphans"]), int(s1["orphans"]), int(s0["objects"]), int(s1["objects"])])
	TestLib.check(float(s1["mem"]) <= float(st0["mem"]) * WHOLE_GROWTH and top_nodes < NODE_LIMIT, "F8 the whole hour: static memory %.1f MB at the first stamp, %.1f MB at the end (x%.2f, limit x%.2f: the world streams in and pools fill), the most nodes at any stamp %d (limit %d)" % [
		float(st0["mem"]), float(s1["mem"]), float(s1["mem"]) / maxf(float(st0["mem"]), 1.0), WHOLE_GROWTH, top_nodes, NODE_LIMIT])
	var has_save := bool(prog.call(&"has_save"))
	TestLib.check(has_save and prog.credits > 0 and not prog.story_done.is_empty(), "F9 the hour is on the profile: autosave %s (CONTINUE on the next launch), story missions done %s, credits %d" % [has_save, str(prog.story_done.keys()), prog.credits])
	if frames_dir != "":                                 # w147 F10: the frames of this hour
		await _shot_now("end")
		var flat := 0
		var stamp_frames := 0
		var least := 1 << 20
		for fp in frames_saved:
			var n := _frame_colours(fp)
			least = mini(least, n)
			flat += 1 if n < 150 else 0
			stamp_frames += 1 if fp.contains("_stamp") else 0
			_note("FRAME %s: %d colours" % [fp.get_file(), n])
		TestLib.check(frames_saved.size() >= stamps.size() + 2 and stamp_frames >= stamps.size() - 1 and flat == 0,
			"F10 frames of the hour itself: %d JPG saved (title, %d of %d stamps, job cards, drives, the end), none flat or black (the least: %d colours of 4096, want 150 or more)" % [frames_saved.size(),
				stamp_frames, stamps.size(), least])
	var out := OS.get_environment("W146_HOUR_OUT")
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		var f := FileAccess.open(out + "/hour_timeline.txt", FileAccess.WRITE)
		if f != null:
			for s in timeline:
				f.store_line(s)
			f.close()
	await _end(was_auto, was_quiet)


func _end(was_auto: bool, was_quiet: int) -> void:
	if frames_dir != "":
		frames_dir = ""
		_draw_on(true)
	L.fg.up_all()
	L.fast(false)
	Game.autostart = was_auto
	CrateReveal._quiet = was_quiet
	Game.state = &"menu"
	Game.force_touch = false
	if tree.physics_frame.is_connected(_track):
		tree.physics_frame.disconnect(_track)
	if mplay != null:
		mplay.shutdown()
	L.main.queue_free()
	await L.f(3)
	for f: String in SAVES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
