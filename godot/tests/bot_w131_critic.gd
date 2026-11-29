extends RefCounted
## w131-critic REVIEW BOT: a casual phone player with REAL FINGERS only (InputEventScreenTouch / Drag through Input.parse_input_event, tests/touch_audit_lib.gd + tests/w116_fingers.gd),
## Game.force_touch, phone-only layers on (CrateReveal._quiet = 0). Phases (C_PHASE, comma list): start (title, EXTRAS, HERO MODE, PLAY), acts (pause > EXTRAS > ACTIVITIES, every card
## played by finger), ta (the TEST GROUNDS: hub, range, blast pad, track, tank, air, snake, spawn yard, leave). Saves frames and prints what it saw.
##   C_OUT=<dir> C_PHASE=start,acts,ta QUALITY=1 BOT_RES=1200x540 BOT_USER_ARGS="--touch" BOT_TIMEOUT=1500 XDG_DATA_HOME=<fresh> tools/bot.sh res://tests/bot_w131_critic.gd /tmp/x 100000 1
const Audit := preload("res://tests/touch_audit_lib.gd")
const Fingers := preload("res://tests/w116_fingers.gd")
var _started := false
var _done := false
var A: Audit
var fg: Fingers
var tree: SceneTree
var out := ""
var p: Player
var n_shot := 0


func step(_t: float, _dt: float) -> bool:
	if _started:
		return _done
	tree = Engine.get_main_loop() as SceneTree
	if tree.get_first_node_in_group(&"hud") == null or not is_instance_valid(Game.player):
		return false
	_started = true
	_run()
	return false


func _f(n: int) -> void:
	for i in n:
		await tree.physics_frame
		await tree.process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0 / Engine.time_scale):
		await tree.process_frame


func _shot(name: String) -> void:
	await tree.process_frame
	await RenderingServer.frame_post_draw
	n_shot += 1
	var fn := "%02d_%s" % [n_shot, name]
	tree.root.get_texture().get_image().save_png("%s/%s.png" % [out, fn])
	var dr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("SHOT %s state=%s pos=%s hp=%.0f/%.0f draws=%d say='%s' fps=%.1f" % [fn, Game.state, p.global_position.snapped(Vector3.ONE), p.hp, p.max_hp, dr, _say(), Engine.get_frames_per_second()])


func _say() -> String:
	var h := A.hud
	for k in ["_say_text", "say_text", "_msg"]:
		if k in h:
			return str(h.get(k))
	return ""


func _ids() -> String:
	var ids: Array[String] = []
	for c: Dictionary in A.controls():
		ids.append("%s'%s'" % [c["id"], str(c.get("label", "")).left(18)])
	return ", ".join(ids)


func _tap_id(id: String) -> bool:
	var c := A.find(A.controls(), id)
	if c.is_empty():
		print("NO CONTROL ", id, " on ", Game.state, " :: ", _ids())
		return false
	await A.tap(A.centre_of(c))
	await _f(4)
	return true


func _tap_btn(key: String) -> bool:
	var ta := TestArea.instance
	if ta == null or not ta.buttons.has(key) or not is_instance_valid(ta.buttons[key]):
		print("NO TA BUTTON ", key, " have ", ta.buttons.keys() if ta != null else [])
		return false
	var b: Button = ta.buttons[key]
	var r := b.get_global_rect()
	print("TA BTN %s rect=%s real_px_h=%.0f" % [key, r, A.px(r.size.y)])
	await A.tap(r.get_center())
	await _f(6)
	return true


func _hold(action: StringName, frames: int, finger := 6) -> bool:
	if not fg.press(finger, action):
		print("NO BUTTON ", action, " label='", fg.button_label(action), "'")
		return false
	await _f(frames)
	fg.up(finger)
	await _f(2)
	return true


func _run() -> void:
	out = OS.get_environment("C_OUT") if OS.get_environment("C_OUT") != "" else "/tmp/w131c"
	DirAccess.make_dir_recursive_absolute(out)
	for q in tree.root.find_children("*", "AutoQuality", true, false):
		(q as AutoQuality).enabled = false
	p = Game.player as Player
	A = Audit.new()
	var ok := await A.boot(tree.root, "w131crit", false)
	print("BOOT ", ok)
	fg = Fingers.new(tree.root)
	Game.force_touch = true
	CrateReveal._quiet = 0
	Engine.time_scale = float(OS.get_environment("C_TS")) if OS.get_environment("C_TS") != "" else 1.0
	var t0 := Time.get_ticks_msec()
	for ph in OS.get_environment("C_PHASE").split(","):
		print("=== PHASE ", ph, " at ", (Time.get_ticks_msec() - t0) / 1000, " s")
		await call("_ph_" + ph)
	print("BOT DONE after ", (Time.get_ticks_msec() - t0) / 1000, " s")
	_done = true
	tree.quit()


# --- start: title, HERO MODE, PLAY -------------------------------------------------------------------------------------

func _ph_start() -> void:
	await A.to_root(&"menu")
	await _f(10)
	await _shot("title")
	print("TITLE ", _ids())
	await _tap_id("menu_gear")
	await _shot("title_extras")
	print("EXTRAS ", _ids())
	await _tap_id("hero_mode")
	await _shot("title_hero")
	print("HERO ON=", CasualW131.hero_on(), " taken=", HeroPower.f("taken"), " diff=", Difficulty.mode_name())
	print("EXTRAS2 ", _ids())
	# back to the title by the page's back control or the phone BACK key
	var back := ""
	for c: Dictionary in A.controls():
		if String(c["id"]).contains("back") or String(c["id"]) == "close":
			back = c["id"]
	if back != "":
		await _tap_id(back)
	else:
		A.back_key()
		await _f(4)
	await _shot("title_back")
	print("TITLE2 ", _ids())
	if not await _tap_id("deploy"):
		await _tap_id("continue")
	for i in 40:
		await _f(10)
		if Game.state == &"play":
			break
	await _f(60)
	await _shot("new_game")
	print("NEWGAME state=", Game.state, " hero=", CasualW131.hero_on(), " pos=", p.global_position, " weapon=", p.weapon.current, " hud=", A.hud_ids())
	await _secs(6.0)
	await _shot("new_game_6s")
	print("PLAY HUD ", A.hud_ids())


# --- acts: the ACTIVITIES page ------------------------------------------------------------------------------------------

func _open_acts() -> bool:
	if Game.state != &"play":
		await A.to_root(&"play")
	await _f(3)
	if not await A.tap_hud("pause"):
		print("NO PAUSE")
		return false
	await _f(4)
	await _tap_id("menu_gear")
	await _tap_id("acts_open")
	return not A.find(A.controls(), "act_range").is_empty()


func _ph_acts() -> void:
	for id in ["act_range", "act_arena", "act_parkour", "act_drift", "act_race", "act_stunt"]:
		var up := await _open_acts()
		if not up:
			print("ACTS PAGE NOT UP")
			continue
		if id == "act_range":
			await _shot("acts_page")
		await _tap_id(id)
		await _f(30)
		await _shot(id + "_start")
		print("ACT %s state=%s vehicle=%s last=%s" % [id, Game.state, p.vehicle, CasualW131.last_started])
		await call("_play_" + id.trim_prefix("act_"))
		await _shot(id + "_end")
		var acts := tree.get_first_node_in_group(&"activities") as Activities
		print("ACT %s after: active=%s credits=%d hp=%.0f" % [id, acts.active if acts else "-", (Game.progress as Progress).credits, p.hp])


func _fire_for(frames: int) -> void:
	fg.press(6, &"fire")
	for k in frames / 20:
		await _f(20)
	fg.up(6)


func _play_range() -> void:
	for k in 3:
		fg.look(randf_range(-120, 120), randf_range(-10, 10))
		await _fire_for(60)
	await _shot("range_mid")


func _play_arena() -> void:
	for k in 4:
		fg.look(randf_range(-200, 200), 0)
		await _fire_for(60)
		if k == 2:
			await _shot("arena_mid")


func _play_parkour() -> void:
	fg.stick(Vector2(0, -1))
	for k in 6:
		await _hold(&"jump", 6)
		await _f(40)
	fg.stick(Vector2.ZERO)
	await _shot("parkour_mid")


func _drive(frames: int, steer := 0.0) -> void:
	var gas := A.hud_button("move_forward")
	if gas.is_empty():
		fg.stick(Vector2(steer, -1))
		await _f(frames)
		fg.stick(Vector2.ZERO)
		return
	A.finger_down(A.centre_of(gas), 7)
	if steer != 0.0:
		fg.stick(Vector2(steer, 0))
	await _f(frames)
	A.finger_up(7)
	fg.stick(Vector2.ZERO)


func _play_drift() -> void:
	await _drive(70)
	await _drive(60, 1.0)
	await _shot("drift_mid")
	await _drive(60, -0.6)


func _play_race() -> void:
	await _drive(90)
	await _shot("race_mid")
	await _drive(90, 0.3)


func _play_stunt() -> void:
	await _drive(140)
	await _shot("stunt_mid")


# --- ta: the TEST GROUNDS -----------------------------------------------------------------------------------------------

func _ph_ta() -> void:
	if Game.state != &"play":
		await A.to_root(&"play")
	var rw: RoamWorld = Freedom.current.roam_world if Freedom.current != null else null
	print("TESTAREA PAD KNOWN in this game: ", rw.pad_known(&"testarea") if rw != null else "no roam world")
	# how a player gets there: pause > MAP? the pad list? print what the pause menu and its EXTRAS offer
	await A.tap_hud("pause")
	await _f(4)
	print("PAUSE ", _ids())
	await _tap_id("menu_gear")
	print("PAUSE EXTRAS ", _ids())
	await A.to_root(&"play")
	await A.to_root(&"play")
	var by_finger := false
	if await _open_acts() and not A.find(A.controls(), "act_testarea").is_empty():
		await _tap_id("act_testarea")
		by_finger = true
	else:
		await A.to_root(&"play")
		print("SETUP: TestArea.go_there() (harness: no finger path in a new game)")
		TestArea.go_there()
	print("TA by finger: ", by_finger)
	await _f(120)
	var ta := TestArea.instance
	await _shot("ta_arrive")
	print("TA station=%s built=%s" % [ta.station, ta.built])
	await _f(30)
	await _shot("ta_hub")
	print("TA HUB buttons ", ta.buttons.keys(), " text: ", ta.panel_text().replace("\n", " | "))
	var only := OS.get_environment("C_TA_ONLY")                    # e.g. "air,snake,spawn": skip the other stations
	if only == "" or only.contains("range"):
		await _ta_range()
	if only == "" or only.contains("blast"):
		await _ta_blast()
	if only == "" or only.contains("track"):
		await _ta_track()
	if only == "" or only.contains("tank"):
		await _ta_tank()
	if only == "" or only.contains("air"):
		await _ta_air()
	if only == "" or only.contains("snake"):
		await _ta_snake()
	await _ta_spawn_leave()


func _ta_range() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_range")
	await _f(40)
	await _shot("ta_range_kiosk")
	await _tap_btn("range_start")
	await _f(20)
	await _shot("ta_range_run")
	for k in 4:
		await _fire_for(80)
		fg.look(40, 0)
	await _shot("ta_range_after")
	print("RANGE ", ta.run_text().replace("\n", " | "))
	if ta.end_button() != null:
		await A.tap(ta.end_button().get_global_rect().get_center())
		await _f(20)
	print("after END station=", ta.station, " run=", ta.run)
	await _shot("ta_range_end")
	await _to_hub()


func _ta_blast() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_blast")
	await _f(40)
	await _shot("ta_blast_kiosk")
	var keys := ta.buttons.keys().filter(func(k: String) -> bool: return k.begins_with("blast_"))
	if not keys.is_empty():
		await _tap_btn(keys[0])
		await _f(40)
		await _shot("ta_blast_boom")
		print("BLAST ", ta.panel_text().replace("\n", " | "), " hp=", p.hp)
		await _tap_btn("next")
		await _f(10)
		keys = ta.buttons.keys().filter(func(k: String) -> bool: return k.begins_with("blast_"))
		if not keys.is_empty():
			await _tap_btn(keys[3])
			await _f(40)
			await _shot("ta_blast_boom2")
	await _to_hub()


func _ta_track() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_track")
	await _f(40)
	await _shot("ta_track_kiosk")
	await _tap_btn("track_sport")
	await _f(30)
	await _shot("ta_track_seat")
	print("TRACK run=", ta.run, " veh=", p.vehicle, " HUD ", A.hud_ids())
	await _drive(100)
	await _shot("ta_track_drive")
	await _drive(100, 0.4)
	print("TRACK ", ta.run_text().replace("\n", " | "), " speed=", p.vehicle.speed if p.vehicle else -1.0)
	await _shot("ta_track_drive2")
	if ta.end_button() != null:
		await A.tap(ta.end_button().get_global_rect().get_center())
		await _f(30)
	print("after track END station=", ta.station, " veh=", p.vehicle)
	await _shot("ta_track_end")
	await _to_hub()


func _ta_tank() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_tank")
	await _f(40)
	await _tap_btn("tank_tank")
	await _f(30)
	await _shot("ta_tank_seat")
	await _drive(100)
	await _hold(&"fire", 10)
	await _f(30)
	await _shot("ta_tank_drive")
	print("TANK ", ta.run_text().replace("\n", " | "))
	if ta.end_button() != null:
		await A.tap(ta.end_button().get_global_rect().get_center())
		await _f(30)
	await _to_hub()


func _ta_air() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_air")
	await _f(40)
	await _shot("ta_air_kiosk")
	await _tap_btn("heli_heli")
	await _f(30)
	await _shot("ta_heli_seat")
	print("HELI HUD ", A.hud_ids())
	for k in 3:
		await _hold(&"jump", 40)
	fg.stick(Vector2(0, -1))
	await _f(100)
	fg.stick(Vector2.ZERO)
	await _shot("ta_heli_fly")
	print("HELI ", ta.run_text().replace("\n", " | "), " alt=", p.global_position.y)
	if ta.end_button() != null:
		await A.tap(ta.end_button().get_global_rect().get_center())
		await _f(30)
	await _to_hub()
	await _tap_btn("go_air")
	await _f(40)
	await _tap_btn("plane_plane")
	await _f(30)
	await _shot("ta_plane_seat")
	print("PLANE HUD ", A.hud_ids())
	await _drive(140)
	await _shot("ta_plane_roll")
	print("PLANE ", ta.run_text().replace("\n", " | "), " alt=", p.global_position.y, " speed=", p.vehicle.speed if p.vehicle else -1.0)
	if ta.end_button() != null:
		await A.tap(ta.end_button().get_global_rect().get_center())
		await _f(30)
	await _to_hub()


func _ta_snake() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_snake")
	await _f(40)
	await _shot("ta_snake_kiosk")
	await _tap_btn("snake_start")
	await _f(30)
	await _shot("ta_snake_start")
	print("SNAKE HUD ", A.hud_ids())
	fg.stick(Vector2(0, -1))
	for k in 4:
		await _hold(&"snake_zip" if fg.button(&"snake_zip") != Vector2.INF else &"snake", 10)
		await _f(60)
	fg.stick(Vector2.ZERO)
	await _shot("ta_snake_mid")
	print("SNAKE ", ta.run_text().replace("\n", " | "))
	if ta.end_button() != null:
		await A.tap(ta.end_button().get_global_rect().get_center())
		await _f(30)
	await _to_hub()


func _ta_spawn_leave() -> void:
	var ta := TestArea.instance
	await _tap_btn("go_spawn")
	await _f(40)
	await _shot("ta_spawn_kiosk")
	for t in 4:
		await _tap_btn("tab_%d" % t)
		await _f(6)
		var sk := ta.buttons.keys().filter(func(k: String) -> bool: return k.begins_with("spawn_"))
		if not sk.is_empty():
			await _tap_btn(sk[0])
			await _f(20)
	await _shot("ta_spawn_after")
	print("SPAWN ", ta.panel_text().replace("\n", " | "))
	await _tap_btn("clear_yard")
	await _f(10)
	await _to_hub()
	await _tap_btn("leave_grounds")
	await _f(120)
	await _shot("ta_left")
	print("LEFT on_island=", ta.on_island() if is_instance_valid(ta) else "freed", " pos=", p.global_position)


## Back to the station list as a player does: HUB on the open panel, or (after END) the thumb walks into the kiosk ring first.
func _to_hub() -> void:
	var ta := TestArea.instance
	if ta.station == &"" and p.vehicle == null:
		fg.stick(Vector2(0, -1))
		for i in 60:
			await _f(2)
			if ta.station != &"":
				break
		fg.stick(Vector2.ZERO)
		print("WALKED BACK INTO RING: station=", ta.station)
	if not await _tap_btn("hub"):
		print("no HUB")
	for i in 30:
		await _f(2)
		if ta.station == &"hub":
			break
