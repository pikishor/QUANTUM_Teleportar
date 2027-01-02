extends RefCounted
## w149-freedom: ANY SNAKE TYPE IN TWO TOUCHES, by real fingers on an 844x390 phone (tests/touch_audit_lib.gd): a flick to the LEFT on BLAST opens the ring of all eight types, one tap picks;
## the name and colour show on the BLAST button and the name pops above it; a flick to the RIGHT throws a WEB SHOT of the type; neither throws a BLAST; the swipe up / down still cycles.
## Fail first: W149S_OLD=1 (flicks do nothing). Run: tools/test.sh tests/test_w149_snake_pick.gd
const TIMEOUT_SECONDS := 140.0
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit
var p: Player
var sb: SnakeBlasts
var tc: TouchControls


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


func _flick(v: Vector2) -> void:
	await a.until(func() -> bool: return not a.hud_button("snake_blast").is_empty(), 60)
	var c := a.centre_of(a.hud_button("snake_blast"))
	a.finger_down(c)
	await a.pframes(2)
	for k in 4:
		a.finger_move(c + v * 20.0 * float(k + 1))
		await a.frames(1)
	a.finger_up()
	await a.pframes(4)


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	a = Audit.new()
	a.quiet = true
	if not _ck(await a.boot(h, "w149pick"), "main.tscn boots as a phone"):
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	p = Game.player as Player
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	(Game.enemies as EnemyManager).clear()
	sb = SnakeBlasts.instance
	tc = h.get_tree().root.find_children("*", "TouchControls", true, false)[0] as TouchControls
	var thrown := sb.thrown
	var picked := 0
	for k in SnakeBlasts.SPECIES.size():
		var want: StringName = SnakeBlasts.SPECIES[(k + 3) % SnakeBlasts.SPECIES.size()]
		await _flick(Vector2.LEFT)
		if not tc.wheel.is_open:
			break
		await a.frames(12)
		var at := Vector2.INF
		for i in tc.wheel.items.size():
			if StringName(str((tc.wheel.items[i] as Dictionary)["id"])) == want:
				at = tc.wheel.item_centre(i)
		if at == Vector2.INF:
			break
		await a.tap(at)
		await a.pframes(4)
		var lbl := str(a.hud_button("snake_blast").get("label", ""))
		if sb.species == want and lbl.begins_with(String(SnakeBlasts.row(want)["short"])) and sb.pop_t > 0.0 and not tc.wheel.is_open:
			picked += 1
	_ck(picked == SnakeBlasts.SPECIES.size(), "a flick left and one tap pick any of the %d types; the button names it (%d) [old fails]" % [SnakeBlasts.SPECIES.size(), picked])
	_ck(sb.thrown == thrown, "choosing throws nothing")
	_ck(SnakeBlasts.ring_items().all(func(it: Dictionary) -> bool: return it.get("color") == SnakeBlasts.color_of(it["id"])), "every type of the ring wears its own colour [old fails]")
	if SnakeSpecies.live():
		var laid := SnakeSpecies.instance.webs.laid
		p.camera_rig.reset_view(p.yaw, -0.5)
		await a.frames(4)
		await _flick(Vector2.RIGHT)
		await a.until(func() -> bool: return SnakeSpecies.instance.webs.laid > laid, 90)
		_ck(SnakeSpecies.instance.webs.laid > laid and sb.thrown == thrown, "a flick right shoots a web of the type")
	else:
		_ck(false, "a flick right shoots a web of the type [old fails]")
	var s0 := sb.species
	await _flick(Vector2.UP)
	_ck(sb.species != s0, "the swipe up still goes to the next type")
	ProfileFiles.remove([SnakeSpecies.SAVE] as Array[String])
	await a.shutdown()
