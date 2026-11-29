extends RefCounted
## WAVE 131 INTEGRATION (agent w131-integrator). The real main scene as a phone (touch forced, reward cards on, 844x390) and a REAL finger (InputEventScreenTouch through
## Input.parse_input_event in window coordinates, tests/touch_audit_lib.gd):
##   1. Pause > EXTRAS with ALL EXTRAS on (Options > GAME, and the DEMO): wave 131 put ACTIVITIES and HERO MODE in front of the cut screens, the page grew to 5 rows and the last row
##      (ARENA, MENU, BACK) ran below the screen's footer, off the glass at 844x390. Every card is on screen above the footer, none overlaps, each answers on 44 px+, and a finger on
##      BACK (the last card) closes the page. A finger on ACTIVITIES still opens its page and BACK returns.
## Fail-first: W131I_OLD=1 tools/test.sh tests/test_integ_w131.gd (part 1 fails).
## Run: tools/test.sh tests/test_integ_w131.gd

const TIMEOUT_SECONDS := 120
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit


func run(h: Node) -> void:
	A = Audit.new()
	A.shot_dir = OS.get_environment("W131I_SHOTS")                # frames to look at in a rendering run (empty: none)
	Sfx.muted = true
	var ok := await A.boot(h, "w131i")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	await _extras_all()
	await A.shutdown()


func _btn(id: StringName) -> Dictionary:
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons:
		if b["id"] == id:
			return b
	return {}


func _extras_all() -> void:
	var was := MenuFlags.all_extras
	MenuFlags.all_extras = true
	var prog := Game.progress as Progress
	var was_unl := prog.unlocked
	prog.unlocked = 3                                                # a player who has played two chapters: CHAPTERS is on the page too (the debug APK adds TEST with ALL EXTRAS)
	await A.to_root(&"paused")
	await A.frames(3)
	var gear := _btn(&"menu_gear")
	TestLib.check(not gear.is_empty(), "the pause menu shows EXTRAS")
	if gear.is_empty():
		MenuFlags.all_extras = was
		return
	await A.tap((gear["rect"] as Rect2).get_center())
	await A.frames(3)
	var back := _btn(&"more_back")
	TestLib.check(not back.is_empty() and not _btn(&"acts_open").is_empty() and not _btn(&"hero_mode").is_empty() and not _btn(&"arena_open").is_empty(),
			"a finger on EXTRAS opens the page with ACTIVITIES, HERO MODE and the cut screens (ARENA) (%d cards)" % A.hud.buttons.size())
	var vp := A.vp()
	var s := UiUtil.ui_scale(vp)
	var foot := vp.y - 40.0 * s - 18.0 * s
	var lowest := 0.0
	for b: Dictionary in A.hud.buttons:
		lowest = maxf(lowest, (b["rect"] as Rect2).end.y)
	var tr: Rect2 = A.hud.more_test_rect()                          # the TEST cell (drawn by TestMenu, part of the grid) when it is shown
	if tr.has_area():
		lowest = maxf(lowest, tr.end.y)
	TestLib.check(not _btn(&"chapters").is_empty(), "CHAPTERS is on the page (%d cards%s)" % [A.hud.buttons.size(), " + TEST" if tr.has_area() else ""])
	TestLib.check(lowest <= foot, "every EXTRAS card ends above the footer (lowest %.0f, footer %.0f, screen %.0f)" % [lowest, foot, vp.y])
	var bad := A.geometry("pause EXTRAS all", A.hud_controls())
	await A.shot("extras_all_w131i")
	TestLib.check(bad.is_empty(), "the full EXTRAS page is clean: on screen, no overlap, 44 px+ (%s)" % str(bad))
	if back.is_empty():
		MenuFlags.all_extras = was
		return
	var acts := _btn(&"acts_open")
	if not acts.is_empty():
		await A.tap((acts["rect"] as Rect2).get_center())
		await A.frames(3)
		TestLib.check(CasualW131.acts_page, "a finger on ACTIVITIES opens its page")
		var b2 := _btn(&"more_back")
		if not b2.is_empty():
			await A.tap((b2["rect"] as Rect2).get_center())
			await A.frames(3)
		TestLib.check(not CasualW131.acts_page and not _btn(&"more_back").is_empty(), "BACK on ACTIVITIES returns to EXTRAS")
	back = _btn(&"more_back")
	var c := (back["rect"] as Rect2).intersection(Rect2(Vector2.ZERO, vp)).get_center()        # a finger cannot press below the glass
	await A.tap(c)
	await A.frames(3)
	TestLib.check(_btn(&"more_back").is_empty() and not _btn(&"menu_gear").is_empty(), "a finger on BACK (the last card) closes EXTRAS")
	MenuFlags.all_extras = was
	prog.unlocked = was_unl
	Game.state = &"play"
	await A.frames(2)
