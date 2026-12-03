extends RefCounted
## w137-missions (docs/sprint/audit_w137/missions.md), part B: the menus and the board as a phone uses them. The REAL main scene, the phone HUD (Game.force_touch) and REAL FINGERS:
## every press below is an InputEventScreenTouch through Input.parse_input_event at the button the HUD has drawn (tests/w116_fingers.gd); a held press is a finger kept down.
## Findings checked here: #3 EXTRAS > NEW GAME needs a second tap (and keeps save.cfg.old), #4 ARENA from the title keeps the campaign, #13 a skill point brings the SKILLS tab,
## #17 a tapped offer pin opens the board and the offer survives the refresh, #18 a card that cannot start says why, #19 a dropped mission does not throw the board up at once,
## #20 no " K" key hint on the touch HUD, #21 an upgrade card buys on a hold, not on a brush.
## Every check fails with W137M_OLD=1 (the wave 136 behaviour). Run: tools/test.sh tests/test_missions_w137_b.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const SAVE := "user://w137_missions_b_save.cfg"
const FINGER := 7

var L: Lib
var prog: Progress
var m: Missions
var board: MissionBoard
var camp: CampaignRunner
var hud: Hud
var tc: TouchControls
var msgs: Array[String] = []


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	h.get_tree().root.size = Vector2i(1600, 720)
	await L.f(4)
	prog = Game.progress as Progress
	m = Game.missions as Missions
	board = m.board
	camp = m.campaign
	hud = h.get_tree().root.find_child("Hud", true, false) as Hud
	tc = L.fg.tc
	Game.message.connect(func(t: String, _s: float) -> void: msgs.append(t))
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"]:
		_rm(f)
	prog.path = SAVE
	prog.autosave_enabled = true
	prog.save_gap_ms = 0
	ResultCard.enabled = false
	MenuFlags.all_extras = false
	TestLib.check(hud != null and tc != null and tc.controls_on, "the phone HUD is up (touch controls on)")
	if hud == null or tc == null:
		await L.finish()
		return
	await _skip_hint()
	await _dropped_mission()
	await _deny_reason()
	await _offer_pin()
	await _hold_to_buy_and_skills()
	await _new_game_confirm()
	await _arena_keeps_save()
	MenuFlags.all_extras = false
	prog.autosave_enabled = false
	prog.path = Progress.DEFAULT_PATH
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"]:
		_rm(f)
	await L.finish()


func _rm(f: String) -> void:
	if FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _rect(id: StringName) -> Rect2:
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			return b["rect"]
	return Rect2()


## A finger on the HUD button `id`, held `hold` seconds, then lifted. False when the button is not drawn.
func _touch(id: StringName, hold := 0.08) -> bool:
	var r := _rect(id)
	if r.size == Vector2.ZERO:
		return false
	await _finger(r.get_center(), hold)
	return true


func _finger(at: Vector2, hold := 0.08) -> void:
	L.fg.down(FINGER, at)
	await L.f(2)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(hold * 1000.0):
		await L.f(1)
	L.fg.up(FINGER)
	await L.f(3)


func _pause_by_touch() -> void:
	if Game.state != &"play":
		Game.state = &"play"
		await L.f(3)
	await _finger(tc._pause_center())
	await L.f(4)


func _board_on() -> void:
	board.set_take_over(true)
	board.auto_open = false
	board.world_offers = false
	camp.enabled = true


func _start(t: StringName) -> Dictionary:
	_board_on()
	var o := board.build(t, L.p.global_position)
	if o.is_empty() or not board.accept_offer(o):
		return {}
	for i in 120:
		if camp.state == &"active":
			break
		await L.f(1)
	return o


# --- #20 ----------------------------------------------------------------------------------------------------------------------------------

func _skip_hint() -> void:
	await L.tp(Vector3(100.0, 0.5, 60.0), 0.0)
	var o := await _start(&"courier")
	await L.f(3)
	camp.guide.offering = true                                   # the offer as the guide puts it up after STUCK_OFFER idle seconds
	TestLib.check(not o.is_empty() and hud.skip_available() and hud.step_skip_offered(), "a SKIP STEP plate is on the HUD")
	var t := hud.skip_plate_text()
	TestLib.check(t.begins_with("SKIP STEP") and not t.contains(" K"), "#20 the touch HUD's plate reads '%s', no keyboard 'K' [old fails]" % t)
	camp.guide.offering = false
	board.abandon("ABANDONED")
	await L.f(4)


# --- #19 ----------------------------------------------------------------------------------------------------------------------------------

func _dropped_mission() -> void:
	var o := await _start(&"courier")
	TestLib.check(not o.is_empty(), "a board mission runs for the drop check")
	if o.is_empty():
		return
	board.auto_open = true
	for i in MissionBoard.MAX_FAILS:
		if board.state != &"running":
			break
		camp._fail("TEST")
	TestLib.check(board.state == &"idle" and board.last_result.get("reason", "") == "TOO MANY TRIES", "five failures drop the mission")
	TestLib.check(not hud._board_open and Game.state == &"play", "#19 the full-screen board does not open in the same frame as the drop (open %s, state %s) [old fails]" % [hud._board_open, Game.state])
	await L.secs(MissionBoard.DROP_REOPEN + 0.6)
	TestLib.check(hud._board_open, "the board comes up a moment later (no fight near)")
	board.auto_open = false
	Game.state = &"play"
	await L.f(4)


# --- #18 ----------------------------------------------------------------------------------------------------------------------------------

func _deny_reason() -> void:
	board.generate()
	await _pause_by_touch()
	TestLib.check(Game.state == &"paused", "a finger on PAUSE pauses the game")
	TestLib.check(await _touch(&"board_open") and hud._board_open, "a finger on MISSIONS opens the board")
	InteriorGameplay.active = true
	msgs.clear()
	await _touch(&"board_pick_0")
	# checker: the toast is not drawn over a menu screen, so the reason must be ON the board (its head line) and the cards grey
	var head := str(MissionBoardScreen.head_line(board)[0])
	_rect(&"board_pick_0")
	var card: Dictionary = {}
	for bt: Dictionary in hud.buttons:
		if bt["id"] == &"board_pick_0":
			card = bt
	TestLib.check(hud._board_open and head.contains("LEAVE THE BUILDING"), "#18 the board's own head line says why no card starts ('%s') [old fails]" % head)
	TestLib.check(not card.is_empty() and (card.get("tint", Color.WHITE) as Color).is_equal_approx(MissionBoardScreen.BLOCKED_TINT) and not bool(card.get("primary", false)), "#18 the cards that cannot start are grey [old fails]")
	InteriorGameplay.active = false
	TestLib.check(board.state == &"idle", "the card did not start inside a building")
	TestLib.check(board.deny_reason.contains("LEAVE THE BUILDING") and msgs.has(board.deny_reason), "#18 the card says why it cannot start ('%s') [old fails]" % board.deny_reason)
	_rect(&"board_pick_0")
	var free: Dictionary = {}
	for bt: Dictionary in hud.buttons:
		if bt["id"] == &"board_pick_0":
			free = bt
	TestLib.check(not str(MissionBoardScreen.head_line(board)[0]).contains("CANNOT START") and not free.is_empty() and not (free.get("tint", Color.WHITE) as Color).is_equal_approx(MissionBoardScreen.BLOCKED_TINT), "out of the building the cards are in colour again and no reason is shown")
	Game.state = &"play"
	await L.f(4)


# --- #17 ----------------------------------------------------------------------------------------------------------------------------------

func _offer_pin() -> void:
	await L.tp(Vector3(-200.0, 0.5, 200.0), 0.0)
	board.pinned_id = -1
	board.generate()
	TestLib.check(board.offers.size() >= 2, "the board has offers to pin")
	if board.offers.size() < 2:
		return
	var o1: Dictionary = board.offers[1]
	var oid := int(o1["id"])
	var op: Vector3 = o1["pos"]
	await _finger(tc._minimap_rect().get_center())
	await L.secs(0.6)
	var ms := tc.get_node_or_null("MapScreen") as MapScreen
	TestLib.check(ms != null and ms.is_open(), "a finger on the minimap opens the map")
	if ms == null or not ms.is_open():
		return
	ms.set_zoom(1)
	await L.f(4)
	var local := ms.world_to_map(op.x, op.z)
	var at := ms._map.get_global_rect().position + local
	await _finger(at, 0.06)
	await L.f(6)
	TestLib.check(board.pinned_id == oid and hud._board_open and not ms.is_open(), "#17 a finger on the offer's pin opens the board on it (pinned %d of %d, board %s) [old fails]" % [board.pinned_id, oid, hud._board_open])
	Game.state = &"play"
	await L.f(3)
	await L.tp(L.p.global_position + Vector3(0.0, 0.0, -230.0), 0.0)
	await _pause_by_touch()
	await _touch(&"board_open")
	var still := board.offers.any(func(o: Dictionary) -> bool: return int(o["id"]) == oid)
	TestLib.check(hud._board_open and still, "#17 230 m later the board refreshes but keeps the routed offer (still there: %s) [old fails]" % still)
	if ms.has_waypoint():
		ms.clear_waypoint()
	Game.state = &"play"
	await L.f(4)


# --- #21 / #13 ----------------------------------------------------------------------------------------------------------------------------

func _hold_to_buy_and_skills() -> void:
	prog.credits = 100000
	prog.levels = Upgrades.set_levels({})
	SkillTree.reset()
	await _pause_by_touch()
	TestLib.check(await _touch(&"hero_open") and hud._shop_open, "a finger on UPGRADES opens the hero hub")
	var lv0 := prog.level(&"damage")
	await _touch(&"buy_damage", 0.05)
	TestLib.check(prog.level(&"damage") == lv0 and prog.credits == 100000, "#21 a brush over the DAMAGE card buys nothing (level %d -> %d) [old fails]" % [lv0, prog.level(&"damage")])
	await _touch(&"buy_damage", Hud.HOLD_BUY + 0.35)
	TestLib.check(prog.level(&"damage") == lv0 + 1 and prog.credits < 100000, "#21 holding the card buys one level (level %d -> %d)" % [lv0, prog.level(&"damage")])
	# #13: a level-up's skill point
	msgs.clear()
	SkillTree.add_xp(SkillTree.xp_for(1) * 3)
	TestLib.check(SkillTree.points() > 0, "the hero has a skill point (%d)" % SkillTree.points())
	var has_tab := _rect(&"hero_tab_skills").size != Vector2.ZERO
	TestLib.check(has_tab, "#13 with a point to spend the hero hub shows the SKILLS tab (ALL EXTRAS off) [old fails]")
	if has_tab:
		await _touch(&"hero_tab_skills")
		TestLib.check(hud._skills_open, "#13 a finger on SKILLS opens the skill tree [old fails]")
	SkillTree.reset()
	Game.state = &"play"
	await L.f(4)


# --- #3 -----------------------------------------------------------------------------------------------------------------------------------

func _new_game_confirm() -> void:
	prog.credits = 900
	prog.save_file()
	Game.state = &"menu"
	await L.f(4)
	TestLib.check(await _touch(&"menu_gear") and hud._gear_open, "a finger on EXTRAS opens the extras page")
	TestLib.check(await _touch(&"deploy"), "a finger on NEW GAME")
	var cf := ConfigFile.new()
	cf.load(SAVE)
	var on_disk := int(cf.get_value("wallet", "credits", -1))
	TestLib.check(Game.state == &"menu" and prog.credits == 900 and on_disk == 900, "#3 one tap on NEW GAME erases nothing (state %s, credits %d, file %d) [old fails]" % [Game.state, prog.credits, on_disk])
	TestLib.check(hud.new_armed and String((hud.buttons.filter(func(b: Dictionary) -> bool: return b["id"] == &"deploy").front() as Dictionary).get("label", "")).contains("AGAIN"), "#3 the button asks for a second tap [old fails]")
	await _touch(&"deploy")
	await L.f(6)
	var old_cf := ConfigFile.new()
	var kept := old_cf.load(SAVE + ".old") == OK and int(old_cf.get_value("wallet", "credits", -1)) == 900
	TestLib.check(Game.state == &"play" and prog.credits == 0, "the second tap starts a fresh game")
	TestLib.check(kept, "#3 the old save is kept as save.cfg.old [old fails]")


# --- #4 -----------------------------------------------------------------------------------------------------------------------------------

func _arena_keeps_save() -> void:
	MenuFlags.all_extras = true
	prog.credits = 800
	prog.save_file()
	Game.state = &"menu"
	await L.f(4)
	await _touch(&"menu_gear")
	TestLib.check(await _touch(&"arena_open") and hud._arena_open, "a finger on ARENA (all extras on) opens the arena screen")
	await _touch(&"arena_go")
	await L.f(10)
	TestLib.check(Game.state != &"menu" and prog.credits >= 800, "#4 ARENA from the title keeps the campaign's credits (%d) [old fails]" % prog.credits)
	var ar := ArenaBoard.runner()
	if ar != null and ar.is_running():
		ar.abort("LEFT")
	MenuFlags.all_extras = false
	await L.f(4)
