extends RefCounted
## w137-missions (docs/sprint/audit_w137/missions.md), part A: progression, rewards, save / load and map rules in the REAL main scene (the phone HUD on, Game.force_touch).
## Findings checked here: #1 CONTINUE after quitting a board mission, #2 story progression opens the gates, #5 cleared alien sites survive CONTINUE, #6 the result card counts the board's
## pay, #7 HERO MODE keeps weapon rewards, #8 your own waypoint clears on arrival / on a mission and is not kept, #10 no street job starts during a mission, #11 an idle step is not
## auto-completed, #12 no "chapter 1" weapon for a board mission and no CHAPTER / SECTOR route text, #14 the DEMO leaves the real side saves alone, #15 RESET PROGRESS wipes every
## side file, #16 outskirts markers are discovered where they stand, #21 a respec is saved.
## Every check fails with W137M_OLD=1 (the wave 136 behaviour). Run: tools/test.sh tests/test_missions_w137.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const SAVE := "user://w137_missions_save.cfg"

var L: Lib
var prog: Progress
var m: Missions
var board: MissionBoard
var camp: CampaignRunner
var msgs: Array[String] = []


func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	prog = Game.progress as Progress
	m = Game.missions as Missions
	board = m.board
	camp = m.campaign
	Game.message.connect(func(t: String, _s: float) -> void: msgs.append(t))
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"] + ProfileFiles.SIDE:
		_rm(f)
	prog.path = SAVE
	prog.autosave_enabled = true
	prog.save_gap_ms = 0
	ResultCard.enabled = false
	await _rewards_and_ladder()
	await _street_jobs_and_idle_step()
	await _waypoint()
	_story_gates()
	_hero_mode()
	_outskirts_fog()
	_respec_saved()
	await _continue_after_board()
	await _alien_sites_kept()
	await _demo_side_saves()
	await _reset_wipes_side()
	prog.autosave_enabled = false
	prog.path = Progress.DEFAULT_PATH
	WeaponDefs.hero_mode = false
	for f: String in [SAVE, SAVE + ".bak", SAVE + ".old"]:
		_rm(f)
	await L.finish()


func _rm(f: String) -> void:
	if FileAccess.file_exists(f):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _board_on() -> void:
	board.set_take_over(true)
	board.auto_open = false
	board.world_offers = false
	camp.enabled = true


## Starts a board mission of type `t` built at the hero; returns the offer ({} when it could not start).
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


func _finish_all() -> void:
	for i in 600:
		if board.state != &"running":
			break
		if camp.state == &"active":
			camp.skip_step()
		await L.f(1)


# --- #6 / #12 ------------------------------------------------------------------------------------------------------------------------------

func _rewards_and_ladder() -> void:
	WeaponDefs.reset_unlocked()
	MissionRewards.reset()
	prog.credits = 0
	await L.tp(Vector3(120.0, 0.5, 40.0), 0.0)
	var o := await _start(&"courier")
	TestLib.check(not o.is_empty() and board.state == &"running", "a DELIVERY board mission starts")
	if o.is_empty():
		return
	var pay := int(o.get("reward", 0))
	await _finish_all()
	var lr := MissionRewards.last_result
	var bonus := int(lr.get("bonus", 0))
	TestLib.check(board.state == &"idle" and int(lr.get("credits", 0)) >= pay + bonus, "#6 the result card counts the board's pay: %d credits shown, board pay %d + bonus %d [old fails]" % [int(lr.get("credits", 0)), pay, bonus])
	TestLib.check(not WeaponDefs.unlocked.has(&"revolver"), "#12 a board mission does not drop the 'chapter 1' weapon (revolver owned: %s) [old fails]" % WeaponDefs.unlocked.has(&"revolver"))
	var txt := WeaponLadder.route_text(&"revolver") + " " + WeaponLadder.route_text(&"lance") + " " + " ".join(PackedStringArray(WeaponStats.where(&"auto")))
	TestLib.check(not txt.contains("CHAPTER") and not txt.contains("SECTOR"), "#12 the weapon routes name story missions and bosses the game offers ('%s') [old fails]" % txt)
	board.story.enabled = true
	WeaponDefs.unlocked.erase(&"revolver")                 # checker: on the old code the board mission above already dropped it, which made the next check pass for the wrong reason
	board.story.on_finished({"story_act": true, "story_id": str(StoryActs.mission(0)["id"]), "story_index": 0}, true)
	TestLib.check(WeaponDefs.unlocked.has(&"revolver"), "#12 finishing STORY MISSION 1 grants the revolver it names [old fails]")
	# checker: the BOSS route ("DEFEAT A BOSS") is a real grant: nothing without a boss down, the LANCE with one
	var bosses_was := AlienSites.bosses_down.duplicate()
	var lance_was := WeaponDefs.unlocked.has(&"lance")
	WeaponDefs.unlocked.erase(&"lance")
	AlienSites.bosses_down.clear()
	var none := WeaponLadder.on_boss_down()
	AlienSites.bosses_down[&"w137_test_boss"] = true
	var got := WeaponLadder.on_boss_down()
	TestLib.check(none.is_empty() and got.has(&"lance") and WeaponDefs.unlocked.has(&"lance"), "#12 the BOSS route grants its weapon when a boss is down, not before (%s / %s)" % [none, got])
	if not lance_was:
		WeaponDefs.unlocked.erase(&"lance")
	AlienSites.bosses_down.clear()
	for k: Variant in bosses_was:
		AlienSites.bosses_down[k] = bosses_was[k]
	board.story.enabled = false
	prog.story_done.clear()
	prog.sector = 0


# --- #10 / #11 -----------------------------------------------------------------------------------------------------------------------------

func _street_jobs_and_idle_step() -> void:
	var jobs := L.host.get_tree().get_first_node_in_group(&"jobs") as Jobs
	TestLib.check(jobs != null, "the street jobs are in the scene")
	if jobs == null:
		return
	var spot := Vector3.INF
	for mk: Dictionary in jobs.marker_list():
		if mk["kind"] == FreedomData.DELIVERY:
			spot = mk["pos"]
			break
	await L.tp(spot + Vector3(30.0, 0.5, 0.0), 0.0)
	var o := await _start(&"courier")
	TestLib.check(not o.is_empty(), "a board mission runs for the street job check")
	if o.is_empty():
		return
	jobs.stop(false, "", false)
	jobs._cool = 0.0
	L.p.teleport_to(spot + Vector3(0.0, 0.5, 0.0))
	L.p.velocity = Vector3.ZERO
	await L.secs(1.5)
	TestLib.check(jobs.active == &"", "#10 standing on a DELIVERY marker during a board mission starts no street job (active '%s') [old fails]" % jobs.active)
	jobs.stop(false, "", false)
	# #11: hold still on the reach step for 320 s of game time (the guide's own tick, one second at a time)
	var idx := camp.step_index
	var pos0 := camp.pos
	var credits0 := prog.credits
	MissionGuide.auto_recover = true
	for i in 320:
		if camp.state != &"active":
			break
		camp.guide.tick(1.0)
	TestLib.check(camp.step_index == idx and camp.state == &"active", "#11 320 s idle on a step: it is not completed by itself (step %d -> %d, state %s) [old fails]" % [idx, camp.step_index, camp.state])
	TestLib.check(camp.pos.distance_to(pos0) < 0.5 and prog.credits == credits0, "#11 its goal is not moved and nothing is paid (moved %.1f m, +%d credits) [old fails]" % [camp.pos.distance_to(pos0), prog.credits - credits0])
	TestLib.check(camp.guide.offering, "#11 the SKIP STEP offer stays up for the player")
	for i in 240:
		if camp.state == &"active":
			break
		await L.f(1)
	camp.step["reward"] = {"credits": 200}
	camp.guide.offering = true
	var paid0 := prog.credits
	var steps0 := camp.steps_done
	camp.guide.skip_step()
	TestLib.check(camp.steps_done == steps0 + 1 and prog.credits - paid0 < 200, "#11 SKIP STEP finishes the step without its 200 credit step pay (+%d credits) [old fails]" % (prog.credits - paid0))
	board.abandon("ABANDONED")
	await L.f(4)


# --- #8 -----------------------------------------------------------------------------------------------------------------------------------

func _waypoint() -> void:
	var ms := L.host.get_tree().root.find_child("MapScreen", true, false) as MapScreen
	TestLib.check(ms != null, "the map screen is in the scene")
	if ms == null:
		return
	await L.tp(Vector3(200.0, 0.5, 120.0), 0.0)
	ms.set_waypoint(L.p.global_position + Vector3(6.0, 0.0, 0.0))
	await L.secs(2.0)
	TestLib.check(not ms.has_waypoint() and msgs.has("WAYPOINT REACHED"), "#8 standing on your own waypoint clears it (still set: %s) [old fails]" % ms.has_waypoint())
	ms.set_waypoint(L.p.global_position + Vector3(400.0, 0.0, 300.0))
	var o := await _start(&"courier")
	var goal := MapRoute.goal(ms.waypoint)
	var wp: Dictionary = camp.waypoint()
	var want: Vector3 = wp.get("pos", Vector3.INF)
	TestLib.check(not o.is_empty() and want.is_finite() and goal.distance_to(want) < 1.0, "#8 accepting a mission gives the route back to the mission (route goal %s, mission %s) [old fails]" % [goal, want])
	board.abandon("ABANDONED")
	ms.set_waypoint(Vector3(300.0, 0.0, -200.0))
	ms._save()
	ms.reload()
	TestLib.check(not ms.has_waypoint(), "#8 your own waypoint is not kept across sessions [old fails]")
	ms.clear_waypoint()
	await L.f(4)


# --- #2 ------------------------------------------------------------------------------------------------------------------------------------

func _story_gates() -> void:
	prog.story_done.clear()
	prog.sector = 0
	prog.unlocked = 1
	board.story.enabled = true
	for i in 4:
		board.story.on_finished({"story_act": true, "story_id": str(StoryActs.mission(i)["id"]), "story_index": i}, true)
	board.story.enabled = false
	var ch := int(Game.story.get("chapter"))
	TestLib.check(prog.sector >= 2 and Safehouses.chapter_ok(prog, &"depot"), "#2 four story missions done: sector %d, the DEPOT safehouse opens [old fails]" % prog.sector)
	TestLib.check(HeistScripts.unlocked(&"vault", ch) and SideMissions.unlocked(&"turf", ch), "#2 the VAULT heist and the TURF side job open with the story (story chapter %d) [old fails]" % ch)
	prog.story_done.clear()
	prog.sector = 0
	prog.unlocked = 1
	Game.story.set("chapter", 0)


# --- #7 ------------------------------------------------------------------------------------------------------------------------------------

func _hero_mode() -> void:
	WeaponDefs.reset_unlocked()
	WeaponDefs.hero_mode = true
	MissionRewards.reset()
	MissionRewards.missions_done = 1                       # the next is mission 2: its scheduled reward is a weapon
	var n := WeaponDefs.unlocked.size()
	var r := MissionRewards.complete(&"chapter", "HERO CHECK")
	var rk: Dictionary = r.get("reward", {})
	TestLib.check(WeaponDefs.unlocked.size() == n + 1 and rk.get("kind", &"") == &"weapon", "#7 HERO MODE: mission 2 still grants its weapon (reward %s, owned %d -> %d) [old fails]" % [rk.get("kind", &""), n, WeaponDefs.unlocked.size()])
	prog.credits = 100000
	TestLib.check(prog.can_buy_weapon(&"minigun"), "#7 HERO MODE: an unowned weapon can still be bought [old fails]")
	WeaponDefs.hero_mode = false
	WeaponDefs.reset_unlocked()
	MissionRewards.reset()
	prog.credits = 0


# --- #16 -----------------------------------------------------------------------------------------------------------------------------------

func _outskirts_fog() -> void:
	var ms := L.host.get_tree().root.find_child("MapScreen", true, false) as MapScreen
	if ms == null:
		return
	var mk := {}
	for q: Dictionary in ms.collect_markers():
		var qp: Vector3 = q["pos"]
		if bool(q["fog"]) and (absf(qp.x) > MapScreen.HALF + 300.0 or absf(qp.z) > MapScreen.HALF + 300.0) and bool(ms.filters.get(q["kind"], true)):
			mk = q
			break
	TestLib.check(not mk.is_empty(), "a fogged marker stands outside the city grid (%s)" % str(mk.get("label", "")))
	if mk.is_empty():
		return
	var at: Vector3 = mk["pos"]
	ms.discover(at, MapScreen.DISCOVER_R)
	var shown := ms.visible_markers().any(func(q: Dictionary) -> bool: return (q["pos"] as Vector3).distance_to(at) < 0.5)
	TestLib.check(shown, "#16 standing at the outskirts marker '%s' at %s discovers it [old fails]" % [str(mk["label"]), at])
	var far := Vector3(signf(at.x) * 4200.0 if absf(at.x) > MapScreen.HALF else at.x, 0.0, signf(at.z) * 4200.0 if absf(at.z) > MapScreen.HALF else at.z)
	if Vector2(far.x - at.x, far.z - at.z).length() > 600.0:
		TestLib.check(not ms.is_discovered(far.x, far.z), "#16 a place 600+ m further out is not discovered with it")


# --- #21 -----------------------------------------------------------------------------------------------------------------------------------

func _respec_saved() -> void:
	SkillTree.reset()
	SkillTree.add_xp(SkillTree.xp_for(1) * 4)
	var bought := false
	for id: StringName in SkillTree.NODES:
		if SkillTree.buy(id):
			bought = true
			break
	prog.credits = 5000
	prog.save_file()
	var price := SkillTree.respec_price()
	TestLib.check(bought and price > 0 and prog.respec_skills(), "a skill point is spent and respecced (price %d)" % price)
	var cf := ConfigFile.new()
	cf.load(SAVE)
	var saved := int(cf.get_value("wallet", "credits", -1))
	TestLib.check(saved == 5000 - price, "#21 the respec's credits are in the save file at once (%d, want %d) [old fails]" % [saved, 5000 - price])
	SkillTree.reset()
	prog.credits = 0


# --- #1 ------------------------------------------------------------------------------------------------------------------------------------

func _continue_after_board() -> void:
	board.set_story_acts(true)
	await L.tp(Vector3(-60.0, 0.5, 80.0), 0.0)
	var o := await _start(&"patrol")
	TestLib.check(not o.is_empty(), "a KILL PATROL board mission starts for the CONTINUE check")
	if o.is_empty():
		return
	camp.skip_step()                                        # one step done: the runner stores its checkpoint
	await L.f(6)
	prog.credits = 777
	prog.save_file()
	Game.state = &"menu"
	await L.f(2)
	var won := [false]
	var cb := func(s: StringName) -> void:
		if s == &"win":
			won[0] = true
	Game.state_changed.connect(cb)
	TestLib.check(prog.continue_game(), "CONTINUE loads the save")
	await L.secs(3.0)
	TestLib.check(not camp.is_running() and prog.checkpoint.is_empty(), "#1 CONTINUE after quitting a board mission: free roam, no retired campaign chapter resumed (runner %s, chapter %d) [old fails]" % [camp.state, camp.chapter_index])
	TestLib.check(not won[0] and not camp._win_pending and Game.state == &"play", "#1 no SECTOR win screen is armed")
	Game.state_changed.disconnect(cb)
	camp.abort()
	# checker, #2: CONTINUE with four story missions done: the progression is kept, and the retired campaign's "CHAPTER 3" banner / intro of that number does not play
	var story_was := bool(Game.story.get("enabled"))
	Game.story.set("enabled", true)
	for i in 4:
		prog.story_done[str(StoryActs.mission(i)["id"])] = 1
	prog.sector = 0
	prog.unlocked = 1
	prog.checkpoint.clear()
	prog.save_file()
	Game.state = &"menu"
	await L.f(2)
	TestLib.check(prog.continue_game(), "CONTINUE loads the save with four story missions done")
	await L.f(3)
	var st_ch := int(Game.story.get("chapter"))
	TestLib.check(prog.sector == 2 and st_ch == 2 and Safehouses.chapter_ok(prog, &"depot"), "#2 CONTINUE keeps the story's progression: sector %d, story chapter %d [old fails]" % [prog.sector, st_ch])
	var intro := (Game.story.get("shown") as Array).has("c%d.intro" % (st_ch + 1))
	TestLib.check(prog.sector == 2 and not bool(Game.story.call(&"banner_visible")) and not intro, "#2 that CONTINUE shows no banner or intro of the retired campaign's chapter %d (banner %s, intro queued %s) [old fails]" % [st_ch + 1, Game.story.call(&"banner_visible"), intro])
	var heat_line := bool(Game.story.call(&"trigger_chapter", "heat1"))
	TestLib.check(prog.sector == 2 and not heat_line and not (Game.story.get("shown") as Array).has("c%d.heat1" % (st_ch + 1)), "#2 the retired campaign's chapter %d radio line does not play at one heat star (queued %s) [old fails]" % [st_ch + 1, heat_line])
	Game.story.call(&"_clear_transient")
	Game.story.set("enabled", story_was)
	prog.story_done.clear()
	prog.sector = 0
	prog.unlocked = 1
	Game.story.set("chapter", 0)
	camp.abort()
	board.set_story_acts(false)
	await L.f(2)


# --- #5 ------------------------------------------------------------------------------------------------------------------------------------

func _alien_sites_kept() -> void:
	var sid: StringName = AlienSites.DEFS[0]["id"]
	AlienSites.mark_cleared(sid)
	prog.credits = 500
	prog.save_file()
	var n := AlienSites.cleared_count()
	Game.state = &"menu"
	await L.f(2)
	prog.continue_game()
	await L.f(6)
	TestLib.check(n >= 1 and AlienSites.cleared_count() == n and AlienSites.is_cleared(sid), "#5 a cleared alien site stays cleared after CONTINUE (%d -> %d) [old fails]" % [n, AlienSites.cleared_count()])


# --- #14 -----------------------------------------------------------------------------------------------------------------------------------

func _demo_side_saves() -> void:
	OutskirtsSites.reset_found()
	if WorldRoam.instance != null:
		WorldRoam.instance.reset()
	var wr := WorldRoam.instance
	prog.credits = 300
	prog.save_file()
	Game.state = &"menu"
	await L.f(2)
	TestLib.check(DemoMode.enter(), "the DEMO starts")
	var oid: StringName = OutskirtsSites.DEFS[1]["id"]
	OutskirtsSites.mark_found(oid)
	if wr != null:
		wr._collect(0)
	DemoMode.quit()
	await L.f(4)
	var cf := ConfigFile.new()
	var on_disk := cf.load("user://outskirts.cfg") == OK and bool(cf.get_value("found", String(oid), false))
	TestLib.check(not OutskirtsSites.is_found(oid) and not on_disk, "#14 an outskirts find made in the DEMO is not in the real profile (memory %s, file %s) [old fails]" % [OutskirtsSites.is_found(oid), on_disk])
	TestLib.check(wr == null or not wr.found.has(0), "#14 a treasure cache found in the DEMO is not found in the real profile [old fails]")
	Game.state = &"menu"


# --- #15 -----------------------------------------------------------------------------------------------------------------------------------

func _reset_wipes_side() -> void:
	OutskirtsSites.mark_found(OutskirtsSites.DEFS[0]["id"])
	SnakeMissions.tutorial_done = true
	SnakeMissions.save_flags()
	var jobs := L.host.get_tree().get_first_node_in_group(&"jobs") as Jobs
	if jobs != null:
		jobs.stunts[0] = 1.5
		jobs._save()
	Game.state = &"menu"
	prog.reset_progress()
	Game.start_new_game()
	await L.f(4)
	var left: Array[String] = []
	for f: String in ["user://outskirts.cfg", "user://snake_traversal.cfg", "user://freedom.cfg"]:
		if FileAccess.file_exists(f):
			left.append(f)
	var found := OutskirtsSites.DEFS.filter(func(d: Dictionary) -> bool: return OutskirtsSites.is_found(d["id"])).size()
	TestLib.check(found == 0 and left.is_empty(), "#15 RESET PROGRESS + NEW GAME: no outskirts find and no side file left (%d found, files %s) [old fails]" % [found, str(left)])
	TestLib.check(not SnakeMissions.tutorial_done and (jobs == null or jobs.stunts.is_empty()), "#15 the snake and stunt progress is forgotten too [old fails]")
