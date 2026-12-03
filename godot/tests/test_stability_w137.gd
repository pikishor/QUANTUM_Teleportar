extends RefCounted
## WAVE 137 STABILITY, part A: the player's profile (docs/sprint/audit_w137/stability.md rows 1, 2, 3, 5). The real main scene as a phone (tests/touch_audit_lib.gd): CONTINUE,
## OPTIONS > DATA > RESET PROGRESS and EXTRAS > DEMO are pressed by a real finger (InputEventScreenTouch through Input.parse_input_event).
##   1. CONTINUE keeps the cleared alien sites, the bosses down and the alien parts (AlienWorld._on_new_game wiped them on every new_game).
##   2. CONTINUE from a STREET save keeps the interior jobs done, the hints and the rumours, in memory and in the interiors file (only a save made inside kept them).
##   3. RESET PROGRESS deletes every profile file (alien_world, roam_world, world_roam, freedom, outskirts, snake_traversal, snake_war) and clears their memory.
##   5. DEMO MODE writes its own demo_ files: a camp cleared and parts banked in the demo are not in the real profile after QUIT.
##   + NEW GAME (DEPLOY) still forgets the sites and the parts.
## Fail-first: W137S_OLD=1 tools/test.sh tests/test_stability_w137.gd (ProfileFiles.on false: the old new_game, reset and demo paths).
## Run: tools/test.sh tests/test_stability_w137.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const IG_PATH := "user://touch_audit_w137s_interiors.cfg"
var A: Audit
var prog: Progress


func run(h: Node) -> void:
	A = Audit.new()
	Sfx.muted = true
	_clean()
	var ok := await A.boot(h, "w137s")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	prog = Game.progress as Progress
	await _continue_keeps()
	await _reset_clears()
	await _demo_apart()
	await _deploy_forgets()
	await A.shutdown()
	_clean()


func _clean() -> void:
	ProfileFiles.remove(ProfileFiles.FILES)
	ProfileFiles.remove(ProfileFiles.demo_files())
	ProfileFiles.reload_all()


## A drawn menu button (title, options) pressed by the finger. False when it is not on screen.
func _press(id: String) -> bool:
	var c := A.find(A.controls(), id)
	if c.is_empty():
		return false
	await A.tap(A.centre_of(c))
	return true


static func _sections(path: String) -> PackedStringArray:
	var cf := ConfigFile.new()
	return cf.get_sections() if cf.load(path) == OK else PackedStringArray()


static func _cfg_has(path: String, sec: String, key: String) -> bool:
	var cf := ConfigFile.new()
	return cf.load(path) == OK and cf.has_section_key(sec, key)


# --- 1 + 2: CONTINUE ---------------------------------------------------------------------------------------------------------------

func _continue_keeps() -> void:
	await A.to_root(&"play")
	AlienSites.mark_cleared(&"ridge_camp")
	AlienSites.mark_boss(&"broodmother")
	AlienLoot.forget()
	AlienLoot.counts[&"gland"] = 7
	AlienLoot.total = 7
	AlienLoot.milestones = 0
	AlienLoot.save()
	var ig := InteriorGameplay.instance
	TestLib.check(ig != null and not InteriorGameplay.active, "the interiors module is up and the hero is on the street")
	if ig == null:
		return
	ig.save_path = IG_PATH
	ig.autosave = true
	ig.done = {3: true}
	ig.hinted = {5: true}
	ig.rumour_index = 2
	TestLib.check(ig.save_state() and not ig.saved_inside(), "a STREET save of the interiors (job 3 done, hint 5, rumour 2)")
	prog.sector = 1
	TestLib.check(prog.save_file(), "a save to continue from")
	await A.to_root(&"menu")
	await A.frames(3)
	TestLib.check(await _press("continue"), "the title offers CONTINUE and the finger presses it")
	await A.until(func() -> bool: return Game.state == &"play", 120)
	TestLib.check(Game.state == &"play" and not prog.fresh_game and prog.continued, "CONTINUE started a run (state %s)" % Game.state)
	# 1
	TestLib.check(AlienSites.is_cleared(&"ridge_camp") and AlienSites.boss_down(&"broodmother"), "CONTINUE keeps the cleared camp and the boss down in memory")
	var secs := _sections(AlienSites.SAVE_PATH)
	TestLib.check(secs.has("cleared") and secs.has("bosses") and _cfg_has(AlienSites.SAVE_PATH, "cleared", "ridge_camp"), "CONTINUE keeps them in alien_world.cfg (%s)" % str(secs))
	AlienLoot.forget()
	TestLib.check(AlienLoot.all_parts() == 7, "CONTINUE keeps the alien parts banked (%d of 7)" % AlienLoot.all_parts())
	# 2
	TestLib.check(ig.done.has(3) and ig.hinted.has(5) and ig.rumour_index == 2, "CONTINUE from a street save keeps the interior job done, the hint and the rumour (done %s)" % str(ig.done))
	var cf := ConfigFile.new()
	var on_disk: Array = Array(cf.get_value("interiors", "done", PackedInt32Array())) if cf.load(IG_PATH) == OK else []
	TestLib.check(on_disk.has(3), "interiors.cfg still lists job 3 after CONTINUE (%s)" % str(on_disk))
	ig.done = {}
	ig.hinted = {}
	ig.rumour_index = 0
	ig.autosave = false
	ig.save_path = InteriorGameplay.SAVE_PATH


# --- 3: RESET PROGRESS -------------------------------------------------------------------------------------------------------------

func _reset_clears() -> void:
	for f: String in ProfileFiles.FILES:
		var fa := FileAccess.open(f, FileAccess.WRITE)
		fa.store_string("[x]\na=1\n")
		fa.close()
	AlienSites.mark_cleared(&"peak_camp")
	AlienLoot.counts[&"core"] = 3
	AlienLoot.total += 3
	AlienLoot.save()
	SnakeMissions.tutorial_done = true
	SnakeMissions.save_flags()
	var rw := RoamWorld.instance
	if rw != null:
		rw.races_done[&"w137_race"] = 61.0
		rw.save_now()
	await A.to_root(&"menu")
	await A.frames(2)
	var ok := await _press("options")
	ok = ok and await _press("opt_tab_4")
	ok = ok and await _press("opt_reset")
	ok = ok and OptionsScreen.reset_armed
	ok = ok and await _press("opt_reset")
	TestLib.check(ok and not OptionsScreen.reset_armed, "title > OPTIONS > DATA > RESET PROGRESS, pressed twice by the finger")
	var left: Array[String] = []
	for f: String in ProfileFiles.FILES:
		if FileAccess.file_exists(f):
			left.append(f)
	TestLib.check(left.is_empty(), "RESET PROGRESS deletes every profile file (left: %s)" % str(left))
	TestLib.check(AlienLoot.total == 0 and AlienLoot.all_parts() == 0 and AlienLoot.credits_paid == 0, "RESET PROGRESS clears the alien parts in memory (%d)" % AlienLoot.total)
	TestLib.check(AlienSites.cleared_count() == 0 and not AlienSites.is_cleared(&"peak_camp"), "RESET PROGRESS clears the cleared sites in memory")
	TestLib.check(not SnakeMissions.is_tutorial_done(), "RESET PROGRESS shows the snake tutorial again")
	if rw != null:
		TestLib.check(rw.races_done.is_empty(), "RESET PROGRESS clears the race bests in memory")
	await _press("options_back")


# --- 5: DEMO MODE ------------------------------------------------------------------------------------------------------------------

func _demo_apart() -> void:
	await A.to_root(&"play")
	AlienSites.mark_cleared(&"peak_camp")
	AlienLoot.counts[&"chitin"] = 4
	AlienLoot.total = 4
	AlienLoot.save()
	var real_before := FileAccess.get_md5(AlienSites.SAVE_PATH)
	await A.to_root(&"menu")
	TestLib.check(await A.goto(&"menu", ["menu_gear", "demo"]) and DemoMode.active, "title > EXTRAS > DEMO enters the demo by the finger")
	if not DemoMode.active:
		return
	TestLib.check(AlienSites.cleared_count() == 0 and AlienLoot.all_parts() == 0, "the demo starts with its own empty alien profile (%d sites, %d parts)" % [AlienSites.cleared_count(), AlienLoot.all_parts()])
	AlienSites.mark_cleared(&"east_camp")
	AlienSites.mark_boss(&"storm_drake")
	AlienLoot.counts[&"core"] = 9
	AlienLoot.total = 9
	AlienLoot.save()
	await A.to_root(&"menu")                                      # QUIT DEMO (DemoMode.quit)
	TestLib.check(not DemoMode.active, "the demo is over")
	TestLib.check(not AlienSites.is_cleared(&"east_camp") and not AlienSites.boss_down(&"storm_drake"), "a camp cleared in the demo is NOT cleared in the real profile")
	TestLib.check(AlienSites.is_cleared(&"peak_camp"), "the real cleared camp is back")
	TestLib.check(AlienLoot.all_parts() == 4, "the real alien parts are back, the demo's are not kept (%d of 4)" % AlienLoot.all_parts())
	TestLib.check(FileAccess.get_md5(AlienSites.SAVE_PATH) == real_before, "the real alien_world.cfg is byte for byte untouched by the demo")


# --- NEW GAME still forgets ----------------------------------------------------------------------------------------------------------

func _deploy_forgets() -> void:
	AlienSites.mark_cleared(&"gorge_camp")
	AlienLoot.counts[&"gland"] = 2
	AlienLoot.total = 6
	AlienLoot.save()
	for f: String in [prog.path, prog.path + ".bak", prog.path + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))   # no save: the title offers DEPLOY (a NEW game)
	await A.to_root(&"menu")
	await A.frames(3)
	TestLib.check(await _press("deploy"), "the title offers DEPLOY and the finger presses it")
	await A.until(func() -> bool: return Game.state == &"play", 120)
	TestLib.check(prog.fresh_game, "a NEW game (fresh)")
	TestLib.check(AlienSites.cleared_count() == 0 and AlienLoot.all_parts() == 0, "NEW GAME forgets the cleared sites and the alien parts (%d, %d)" % [AlienSites.cleared_count(), AlienLoot.all_parts()])
