extends RefCounted
## Wave 150: the touch audit of the SIMPLE layout (tests/test_touch_audit.gd audits BUTTONS: ALL): every button of every mode pressed by a real finger at 844x390, no two on each other, none off the glass, each
## 44 px and more. Run: tools/test.sh tests/test_w150_touch_audit.gd
const TIMEOUT_SECONDS := 140.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var p: Player


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	if not await a.boot(h, "w150hud"):
		TestLib.check(false, "main.tscn boots as a phone")
		return
	p = Game.player as Player
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	Game.state = &"play"
	await a.pframes(20)
	var ids := a.hud_ids()
	for need in ["fire", "jump", "teleport_now", "snake", "ability", "crouch", "swap", "more", "pause", "minimap"]:
		TestLib.check(ids.has(need), "on foot the SIMPLE HUD shows %s" % need)
	TestLib.check(ids.size() <= 12, "and little else: %s" % str(ids))
	var n := (await a.press_hud_frame("foot", [])).size()
	TestLib.check(n >= 5, "on foot %d buttons answer a finger" % n)
	p.snake.cancel()
	p.teleport_to(Game.SPAWN + Vector3(0.0, 0.1, 0.0))
	await a.pframes(20)
	await a.tap_hud("more")
	n = (await a.press_hud_frame("foot+more", ["fly"])).size()
	TestLib.check(n >= 8, "MORE open: %d" % n)
	a.tc.more_open = false
	# in the air
	p.snake.cancel()
	p.teleport_to(Game.SPAWN + Vector3(0.0, 0.1, 0.0))
	p.global_position += Vector3(0.0, 60.0, 0.0)
	p.velocity = Vector3.ZERO
	await a.until(func() -> bool: return not a.hud_button("fly").is_empty(), 200)
	for g in a.geometry("air", a.touch_controls()):
		a.finding(g)
	TestLib.check(a.hud_ids().has("slam_now") and a.hud_ids().has("fly"), "in the air SLAM and FLY %s" % str(a.hud_ids()))
	a.fast_tap(a.centre_of(a.hud_button("fly")))
	TestLib.check(await a.until(func() -> bool: return p.snake.mode == SnakeTraversal.Mode.FLY, 120), "a quick tap on FLY flies")
	await a.pframes(10)
	n = (await a.press_hud_frame("snake_flight", ["fly", "slam_now"])).size()
	TestLib.check(n >= 5 and p.snake.mode == SnakeTraversal.Mode.FLY, "in flight %d buttons answer and he still flies" % n)
	p.snake.cancel()
	p.teleport_to(Game.SPAWN + Vector3(0.0, 0.1, 0.0))
	var bad: Array[String] = []
	for f in a.findings:
		if not (f.begins_with("garage") or f.begins_with("wheel") or f.begins_with("map") or f.begins_with("pause")):
			bad.append(f)
	TestLib.check(bad.is_empty(), "no button on another, none off the glass, none too small %s" % str(bad))
	for left: bool in [false, true]:
		UiSettings.s_left_hand = left
		TestLib.check(TouchControls.layout_problems(a.vp()).is_empty(), "the table is sound, left hand %s %s" % [left, str(TouchControls.layout_problems(a.vp()))])
	UiSettings.s_left_hand = false
	for c: Array in a.checks:
		TestLib.check(c[0], c[1])
	await a.shutdown()
