extends RefCounted
## WAVE 145 THE FIRST HOUR OF A FRESH PROFILE, END TO END BY TOUCH (score_w144 gap 2: "play a fresh-profile first hour end to end (title, training, first job, goals) as the store
## reviewer would"; "No fresh-profile full first hour was played end to end").
## The LIVE game, not the test flow: Game.autostart is false while main.tscn boots, so the title is the first screen, the Mission Board runs the game (take-over, the story card,
## world offers) and nothing is skipped by code. A fresh profile (no save, no settings). Every input is a real finger (tests/w116_fingers.gd, tests/touch_audit_lib.gd taps):
##   H1 the title: PLAY is on screen (no CONTINUE: a fresh profile); H1b [old fails] the FIRST LAUNCH graphics notice stands under the title's buttons, not across its emblem
##                                                                                                 frame fh_00_title
##   H2 a finger on PLAY starts the game; taps go through the prologue cards                      frame fh_01_prologue
##   H3 the first job starts BY ITSELF (LANDFALL: walk to the beacon, clear the patrol = the training): the objective line is on the HUD and the "how to move" hint is said
##   H4 LANDFALL is played to its end by finger (the stick, view swipes, FIRE): both steps by play frames fh1_*
##   H5 its payoff: the result card opens by itself and pays; NEXT by finger brings the board     frames fh1_card, fh_02_board
##   H6 [old fails] the board now offers the new FIRESTORM job (QuantumJobs: for sure after the first finished job) and a finger starts it
##   H7 [old fails] FIRESTORM is played to its end by finger; its card carries STREAK x2          frames fh2_*, fh2_card_streak
##   H8 FREE ROAM by finger gives the street back
##   H9 the goals of the first hour: a finger on the minimap opens the map, a finger on GOALS opens the list; TRAINING and TAKE A JOB are done, the count is on the title
##                                                                                                 frame fh_03_goals
##   H10 a finger on the next open step that has a place routes the GPS there and closes the list; CLOSE by finger    frame fh_04_route
##   H11 the profile is saved: the title of the next launch would say CONTINUE (the save has the story mission and the credits)
##   H12 nothing blocked the hour: no death without a way back, no step failed more than twice, no stage waited out its limit
## What blocked it before the fix is listed in docs/sprint/progress/w145-missions.md.
## Run: tools/test.sh tests/test_w145_first_hour.gd       (headless: checks only)
##      C_SHOTS=<dir> C_FPS=7 xvfb-run -a -s "-screen 0 844x390x24" godot --rendering-method mobile --resolution 844x390 --path . res://tests/runner.tscn -- --test=res://tests/test_w145_first_hour.gd --timeout=2400

const TIMEOUT_SECONDS := 140
const Probe := preload("res://tests/dev_w136_critic.gd")
const Lib := preload("res://tests/w120_reach_lib.gd")
const MissionPlay := preload("res://tests/w145_mission_lib.gd")
const PHONE := Vector2i(844, 390)
var pr                                 ## the critic probe: its frames, notes and view swipes (not its boot: this test boots the LIVE game itself)
var L: Lib
var tree: SceneTree
var shots := ""
var mplay
var said: Array[String] = []
var t_start := 0


func note(s: String) -> void:
	pr.note(s)


func shot(name: String) -> void:
	await pr.shot(name)


func _stamp(what: String) -> void:
	note("first hour %6.1f s wall: %s" % [(Time.get_ticks_msec() - t_start) / 1000.0, what])


func _tap_screen(pos: Vector2) -> void:
	L.fg.down(4, pos)
	await L.f(2)
	L.fg.up(4)
	await L.f(4)


func run(h: Node) -> void:
	tree = h.get_tree()
	t_start = Time.get_ticks_msec()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	pr = Probe.new()
	pr.tree = tree
	pr.shots = shots
	pr.tag = "LOW"
	tree.root.size = PHONE
	await pr._size_settle(h)
	# ---- a fresh profile and the LIVE game
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://save.cfg.old", "user://map.cfg", "user://settings.cfg", "user://snake_missions.cfg", "user://roam_world.cfg"]:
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
	for i in 3000:                                         # the live boot (under a renderer: the LOADING cover and the shader warm-up)
		await tree.process_frame
		if Game.state == &"menu" and is_instance_valid(Game.player) and tree.root.find_child("Hud", true, false) != null and tree.root.find_child("LoadingOverlay", true, false) == null:
			break
	await L.f(20)
	L.p = Game.player as Player
	L.fg = Lib.Fingers.new(h)
	pr.L = L
	if OS.get_environment("C_FPS") != "":
		Engine.max_fps = int(OS.get_environment("C_FPS"))
	for n in tree.root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	_stamp("booted, state %s" % Game.state)
	mplay = MissionPlay.new(pr)
	var booted: bool = await mplay.boot()
	var a = mplay.a
	var r: Dictionary = mplay.r
	var prog := Game.progress as Progress
	var ms := Game.missions as Missions
	var board := ms.board
	Game.message.connect(func(t: String, _s: float) -> void: said.append(t))
	# ---- H1 the title
	var play_card: Dictionary = a.find(a.hud_controls(), "deploy") if booted else {}
	var cont_card: Dictionary = a.find(a.hud_controls(), "continue") if booted else {}
	TestLib.check(booted and Game.state == &"menu" and not play_card.is_empty() and cont_card.is_empty() and str(play_card.get("label", "")) == "PLAY",
		"H1 a fresh profile opens on the title with PLAY (state %s, PLAY %s, CONTINUE %s); the live board runs the game (take-over %s, story %s, world offers %s)" % [Game.state, not play_card.is_empty(),
			not cont_card.is_empty(), board.take_over, board.story_acts, board.world_offers])
	if not booted or play_card.is_empty():
		await _end(was_auto, was_quiet)
		return
	# H1b: the FIRST LAUNCH graphics notice on the title does not lie across the title
	var aq := tree.root.find_children("*", "AutoQuality", true, false)[0] as AutoQuality
	var first_shown := aq.notice_left > 0.0
	if not first_shown:
		aq._show_notice(AutoQuality.first_launch_text(), 6.0)         # set-up: the notice of a first launch again (it ran out while the test booted)
	await L.f(4)
	var lowest := 0.0
	for c: Dictionary in a.hud_controls():
		lowest = maxf(lowest, (c["rect"] as Rect2).end.y)
	var nl: Label = aq._label
	TestLib.check(nl.visible and nl.text.contains("LOW") and nl.position.y >= lowest and nl.position.y + nl.size.y <= aq.get_viewport().get_visible_rect().size.y,          # canvas units (the 844x390 phone is a 720 high canvas), as the label and the buttons are
		"H1b [old fails] the FIRST LAUNCH graphics notice stands at the foot of the title (y %.0f to %.0f), under its buttons (they end at %.0f), not across the emblem and the title plate (shown by the boot itself: %s)" % [nl.position.y,
			nl.position.y + nl.size.y, lowest, first_shown])
	await shot("fh_00_title")
	# ---- H2 PLAY by finger, taps through the prologue
	await a.tap(a.centre_of(play_card))
	await L.f(10)
	var st := Game.story as Story
	var prologue := false
	var cards := 0
	var guard := 0
	while guard < 400 and (Game.state == &"cutscene" or (st != null and st.cards_active())):
		guard += 1
		if not prologue:
			prologue = true
			await L.f(10)
			await shot("fh_01_prologue")
		cards += 1
		await _tap_screen(L.fg.vp() * Vector2(0.5, 0.45))            # a tap anywhere: the next card / skip the scene
		await L.f(12)
	TestLib.check(Game.state == &"play", "H2 a finger on PLAY starts the game and %d tap(s) go through the prologue (state %s, prologue seen %s)" % [cards, Game.state, prologue])
	_stamp("in play after PLAY and %d prologue taps" % cards)
	# ---- H3 the first job starts by itself
	var started: bool = await mplay.until_s(func() -> bool: return board.is_running() and (ms.campaign as CampaignRunner).state == &"active", 25.0)
	await L.f(30)
	var line0 := (ms.campaign as CampaignRunner).hud_line()
	var hinted := false
	for t in said:
		hinted = hinted or t.contains("STICK") or t.contains("DRAG") or t.contains("MOVE")
	r["fh_first_title"] = str(board.active.get("title", ""))
	TestLib.check(started and line0 != "" and hinted, "H3 the first job starts by itself: '%s', objective line '%s', the move hint was said %s" % [r["fh_first_title"], line0, hinted])
	_stamp("first job '%s' runs: %s" % [r["fh_first_title"], line0])
	await shot("fh_01_first_job")
	if not started:
		await _end(was_auto, was_quiet)
		return
	if shots == "":
		L.fast(true)                                       # headless: game time runs 3x so the hour's stages fit the suite's 140 s (a rendered run plays in real time)
	# ---- H4 LANDFALL by finger
	var c0 := prog.credits
	var j1: Dictionary = await mplay.play_job("fh1", 200.0)
	TestLib.check(bool(j1["done"]) and int(j1["steps"]) >= 2 and int(j1["kills"]) >= 1 and float(j1["walked"]) >= 40.0,
		"H4 the first job '%s' is played to its end by finger: done %s, %d steps by play, %d enemies dropped, %d shots, %.0f m by the stick, %.0f game s, hp lost %.0f" % [j1["title"], j1["done"], int(j1["steps"]),
			int(j1["kills"]), int(j1["shots"]), float(j1["walked"]), float(j1["t"]), float(j1["hp_lost"])])
	_stamp("first job done %s" % j1["done"])
	# ---- H5 payoff and the board
	var k1: Dictionary = await mplay.wait_card(20.0)
	if bool(k1.get("open", false)):
		await shot("fh1_card")
	var nexted: bool = await mplay.card_next()
	var board_up: bool = await mplay.until_s(func() -> bool: return a.hud._board_open, 8.0)
	await L.f(10)
	TestLib.check(bool(k1.get("open", false)) and prog.credits > c0 and nexted and board_up,
		"H5 the payoff: the result card opens by itself %s, credits %d -> %d, NEXT by finger closes it %s and the board comes up %s" % [k1.get("open", false), c0, prog.credits, nexted, board_up])
	r["fh_offers"] = board.offers.map(func(o: Dictionary) -> String: return str(o["type"]))
	_stamp("board after the first job: %s (done_count %d, streak %d)" % [str(r["fh_offers"]), board.done_count, board.streak])
	await shot("fh_02_board")
	# ---- H6 / H7 the new job, on the streak
	var fi: int = mplay.offer_index(&"firestorm")
	var offer: Dictionary = board.offers[fi] if fi >= 0 else {}
	var f_started: bool = fi >= 0 and await mplay.start_job("board_pick_%d" % fi)
	TestLib.check(fi >= 0 and f_started, "H6 [old fails] the board after the first job offers FIRESTORM (%s) and a finger on its card starts it" % str(r["fh_offers"]))
	var j2 := {"done": false, "steps": 0, "trucks": 0, "t": 0.0, "kills": 0, "shots": 0, "walked": 0.0, "deaths": 0, "fails": 0}
	var k2 := {}
	if f_started:
		await L.f(6)
		j2 = await mplay.play_job("fh2", 200.0)
		k2 = await mplay.wait_card(20.0)
		if bool(k2.get("open", false)):
			await shot("fh2_card_streak")
		await mplay.card_next()
		await mplay.until_s(func() -> bool: return a.hud._board_open, 8.0)
		await L.f(10)
	TestLib.check(bool(j2["done"]) and int(j2["steps"]) == 3 and int(j2["trucks"]) >= 3 and str(k2.get("streak", "")).contains("STREAK x2"),
		"H7 [old fails] FIRESTORM is played to its end by finger: done %s, %d of 3 steps by play, %d fuel trucks torched, %d guards dropped, %d shots, %.0f game s; its card says '%s'" % [j2["done"], int(j2["steps"]),
			int(j2["trucks"]), int(j2["kills"]), int(j2["shots"]), float(j2["t"]), str(k2.get("streak", ""))])
	_stamp("second job done %s" % j2["done"])
	L.fast(false)
	# ---- H8 FREE ROAM
	var back: Dictionary = a.find(a.hud_controls(), "board_back")
	if not back.is_empty():
		await a.tap(a.centre_of(back))
		await L.f(10)
	TestLib.check(Game.state == &"play" and not a.hud._board_open, "H8 FREE ROAM by finger gives the street back (state %s, button %s)" % [Game.state, not back.is_empty()])
	# ---- H9 / H10 the goals of the first hour
	var map: MapScreen = a.map_screen()
	var mm: Dictionary = a.find(a.touch_controls(), "minimap")
	if not mm.is_empty():
		await a.tap(a.centre_of(mm))
		await L.f(6)
	var map_up := MapScreen.up and map != null and map.is_open()
	var done_ids: Array[String] = []
	var rows: Array = []
	var goals_open := false
	var routed := false
	var closed_list := false
	var route_row := ""
	if map_up:
		await mplay.until_s(func() -> bool: return float(map.get("_open_age")) >= MapScreen.INPUT_QUIET, 5.0)
		var gb: Dictionary = a.find(a.node_controls(), "Goals")
		if not gb.is_empty():
			await a.tap(a.centre_of(gb))
			await L.f(4)
		goals_open = bool(map.get("goals_open"))
		rows = map.get("goal_rows")
		for row: Dictionary in rows:
			if str(row["group"]) == "FIRST STEPS" and bool(row["done"]):
				done_ids.append(str(row["id"]))
		await shot("fh_03_goals")
		var si := -1                                         # the first of the FIRST STEPS still open that has a place on the map
		for i in rows.size():
			var row: Dictionary = rows[i]
			if si < 0 and str(row["group"]) == "FIRST STEPS" and not bool(row["done"]) and (row["pos"] as Vector3).is_finite():
				si = i
		if si >= 0:
			route_row = str((rows[si] as Dictionary)["text"])
			var sb: Dictionary = a.find(a.node_controls(), "Goal_%d" % si)
			if not sb.is_empty():
				await a.tap(a.centre_of(sb))
				await L.f(4)
			var wp: Vector3 = map.get("waypoint")
			var spos: Vector3 = (rows[si] as Dictionary)["pos"]
			routed = wp.is_finite() and Vector2(wp.x - spos.x, wp.z - spos.z).length() < 2.0
			closed_list = not bool(map.get("goals_open"))
			await shot("fh_04_route")
		var cb: Dictionary = a.find(a.node_controls(), "Close")
		if not cb.is_empty():
			await a.tap(a.centre_of(cb))
			await L.f(6)
	TestLib.check(map_up and goals_open and done_ids.has("training") and done_ids.has("job") and done_ids.size() >= 2,
		"H9 the goals of the first hour by finger (minimap %s, GOALS %s): %d of %d FIRST STEPS done by play %s" % [map_up, goals_open, done_ids.size(), (load("res://scripts/ui/goals_list.gd") as GDScript).get_script_constant_map()["FIRST_STEPS"].size(), str(done_ids)])
	TestLib.check(routed and closed_list and not MapScreen.up and Game.state == &"play", "H10 a finger on the next open step with a place ('%s') routes the GPS there (%s) and closes the list (%s); CLOSE by finger gives the street back (%s)" % [route_row, routed, closed_list, not MapScreen.up])
	# ---- H11 the save
	await L.f(30)
	var has_save := bool(prog.call(&"has_save"))          # what the title reads for CONTINUE (the live game's own autosave: the test saves nothing)
	TestLib.check(has_save and not prog.story_done.is_empty() and prog.credits > 0 and board.done_count >= 2 and board.streak >= 2,
		"H11 the hour is on the profile: the autosave is there (CONTINUE on the next launch) %s, story missions done %s, credits %d, jobs finished %d, streak %d" % [has_save, str(prog.story_done.keys()), prog.credits, board.done_count, board.streak])
	# ---- H12 nothing blocked it
	var deaths := int(j1.get("deaths", 0)) + int(j2.get("deaths", 0))
	var fails := int(j1.get("fails", 0)) + int(j2.get("fails", 0))
	TestLib.check(deaths <= 1 and fails <= 2 and float(j1["t"]) < 190.0 and float(j2["t"]) < 190.0,
		"H12 nothing blocked the hour: deaths %d, step fails %d, job times %.0f s and %.0f s (limit 200), wall %.0f s" % [deaths, fails, float(j1["t"]), float(j2["t"]), (Time.get_ticks_msec() - t_start) / 1000.0])
	_stamp("done")
	print("==== FIRST HOUR SUMMARY ====")
	for s in pr.notes:
		print("  ", s)
	print("  said: ", said.slice(0, 60))
	await _end(was_auto, was_quiet)


func _end(was_auto: bool, was_quiet: int) -> void:
	L.fg.up_all()
	L.fast(false)
	Game.autostart = was_auto
	CrateReveal._quiet = was_quiet
	Game.state = &"menu"
	Game.force_touch = false
	Engine.max_fps = 0
	if mplay != null:
		mplay.shutdown()
	L.main.queue_free()
	await L.f(3)
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://save.cfg.old", "user://map.cfg", "user://settings.cfg", "user://snake_missions.cfg", "user://roam_world.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))      # the hour's profile does not stay behind for the next test
