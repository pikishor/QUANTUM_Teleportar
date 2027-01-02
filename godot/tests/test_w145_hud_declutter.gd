extends RefCounted
## w145-city-world: the combat HUD is lighter (score_w144: "the ULT frame shows about 16 buttons plus the floating label"), played with real fingers on the real main
## scene at 844x390 (tests/touch_audit_lib.gd: InputEventScreenTouch, no press functions).
##   H1 the play frame on foot: the discs on screen are counted (the base)
##   H2 a finger on MORE opens the tray: ULT and the other extras show (more discs than the base)
##   H3 a finger on ULT casts the hero's ultimate; 1 s later the tray has folded itself: the blast frame shows the base set again, not the tray [old fails]
##   H4 nothing is lost: a finger on MORE brings ULT back, and a finger on it casts again
##   H5 a tray nobody touches folds by itself after TouchControls.MORE_IDLE_FOLD s; a finger on a tray button keeps it open while it is down [old fails]
## Fail-first: W145H_OLD=1 (the wave 144 tray, which stays open until MORE is tapped again) fails H3 and H5.
## Run: tools/test.sh tests/test_w145_hud_declutter.gd     frames: C_SHOTS=<dir> under xvfb

const TIMEOUT_SECONDS := 420          ## rendered runs (xvfb, lavapipe, C_SHOTS) are slow; headless takes about 40 s
const Audit := preload("res://tests/touch_audit_lib.gd")
var a
var shots := ""


func _shot(name: String) -> void:
	if shots == "":
		return
	await a.frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = a.root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w145_hud_%s.jpg" % [shots, name], 0.88)


func _discs() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in a.touch_controls():
		if c["kind"] == "disc":
			out.append(String(c["id"]))
	return out


func _seconds(s: float) -> void:
	await a.host.get_tree().create_timer(s, false).timeout


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: the tray's own test: the set of buttons under it is the wave 149 one (in the SIMPLE set BLAST comes and goes with the fight)
	a = Audit.new()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var ok: bool = await a.boot(h, "w145hud")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	var board := (Game.missions as Missions).board
	board.auto_open = false
	board.first_pending = false
	var god_was: bool = TestMode.god
	TestMode.god = true                             # checker w145: two ULT casts draw the squads; a hero shot dead on the street hides the HUD and stops the tray clock (H5 failed that way)
	WeaponDefs.hero_mode = true                     # ULT shows (BlastOps.ultimates_open) and the hero is not hurt by his own blast
	var ops := BlastOps.shared(a.host.get_tree())
	await a.frames(20)
	var tc: TouchControls = a.tc
	tc.more_open = false
	await a.pframes(4)
	# H1
	var base := _discs()
	TestLib.check(base.has("fire") and base.has("more") and not base.has("ultimate"), "H1 the play frame: FIRE and MORE, no ULT (%d discs: %s)" % [base.size(), ", ".join(base)])
	await _shot("1_base")
	# H2
	TestLib.check(await a.tap_hud("more"), "H2 MORE is on screen and takes a finger")
	await a.pframes(3)
	var open := _discs()
	TestLib.check(tc.more_open and open.has("ultimate") and open.size() > base.size(), "H2 a finger on MORE opens the tray: %d discs with ULT (%s)" % [open.size(), ", ".join(open)])
	await _shot("2_tray")
	# H3
	var c0: int = ops.casts
	TestLib.check(await a.tap_hud("ultimate"), "H3 ULT takes a finger")
	var w := 0
	while ops.casts <= c0 and w < 60:
		await a.pframes(1)
		w += 1
	TestLib.check(ops.casts > c0, "H3 the finger on ULT cast the ultimate (%s)" % str(ops.last_id))
	await _seconds(1.0)
	var after := _discs()
	TestLib.check(not tc.more_open and not after.has("ultimate"), "H3 1 s after the cast the tray has folded itself (open %s, %d discs: %s) [old fails]" % [tc.more_open, after.size(), ", ".join(after)])
	TestLib.check(after.size() < open.size() and after.size() <= base.size(), "H3 the blast frame shows %d discs, not the %d of the open tray (base %d) [old fails]" % [after.size(), open.size(), base.size()])
	await _shot("3_blast_1s")
	# H4
	if tc.more_open:
		await a.tap_hud("more")                     # the old tray: closed by hand, so H4 and H5 still run
		await a.pframes(3)
	await _seconds(2.5)                             # the ULT cool-down of hero mode
	TestLib.check(await a.tap_hud("more"), "H4 MORE takes a finger again")
	await a.pframes(3)
	TestLib.check(tc.more_open and _discs().has("ultimate"), "H4 every tray button is back after one finger on MORE")
	var c1: int = ops.casts
	await a.tap_hud("ultimate")
	w = 0
	while ops.casts <= c1 and w < 60:
		await a.pframes(1)
		w += 1
	TestLib.check(ops.casts > c1, "H4 ULT casts again from the reopened tray")
	await _seconds(1.0)
	# H5
	if tc.more_open:
		await a.tap_hud("more")
		await a.pframes(3)
	await a.tap_hud("more")
	await a.pframes(3)
	TestLib.check(tc.more_open, "H5 the tray is open")
	var melee: Dictionary = a.hud_button("melee")
	TestLib.check(not melee.is_empty(), "H5 MELEE is in the tray")
	if not melee.is_empty():
		a.finger_down(a.centre_of(melee), 3)        # a finger held on a tray button ...
		await _seconds(TouchControls.MORE_IDLE_FOLD + 1.0)
		TestLib.check(tc.more_open, "H5 ... keeps the tray open while it is down")
		a.finger_up(3)
		await a.pframes(3)
	var f0: int = tc.more_folds
	await _seconds(TouchControls.MORE_IDLE_FOLD * 0.5)
	TestLib.check(tc.more_open, "H5 half the idle time later the tray is still open")
	await _seconds(TouchControls.MORE_IDLE_FOLD * 0.5 + 1.0)
	TestLib.check(Game.is_playing(), "H5 the hero is still in play for the idle fold (state %s)" % Game.state)
	TestLib.check(not tc.more_open and tc.more_folds > f0 and not _discs().has("melee"), "H5 a tray nobody touches folds by itself after %.0f s [old fails]" % TouchControls.MORE_IDLE_FOLD)
	WeaponDefs.hero_mode = false
	TestMode.god = god_was
	await a.shutdown()
