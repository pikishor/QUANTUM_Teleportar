extends RefCounted
## w148-play MULTI-TOUCH (score_w146: "no flick or multi-touch run"). The real main scene as a phone (844x390), REAL InputEventScreenTouch / Drag only (tests/w116_fingers.gd).
##   T1 three fingers at once: the left thumb walks, the right holds FIRE, a third latches nothing but holds AIM: he moves, shoots and aims together
##   T2 the FIRE thumb drags while the other two stay down: the camera turns, he keeps walking and shooting
##   T3 one finger of the three lifts: only its action stops
##   T4 a finger that slides off FIRE keeps firing until it lifts, then stops (nothing sticks)
##   T5 a flick (down, a long drag, up inside three frames) on open glass turns the camera, presses no button and leaves nothing held
##   T6 [old fails] a finger that slides off WEAPON and lifts elsewhere changes no weapon (W148T_OLD=1: it did); a plain tap still does
##   T7 the stick flicked round to the back and let go: nothing stays pressed
## Run: tools/test.sh tests/test_w148_multitouch.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const Fingers := preload("res://tests/w116_fingers.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
var a
var fg
var p: Player


func _wait(s: float) -> void:
	await a.host.get_tree().create_timer(s, false).timeout


func _none_held() -> bool:
	for act: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"fire", &"aim", &"sprint"]:
		if Input.is_action_pressed(act):
			return false
	return true


func run(h: Node) -> void:
	a = Audit.new()
	var ok: bool = await a.boot(h, "w148mt")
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
	if Encounters.current != null:
		Encounters.current.enabled = false
	var god_was: bool = TestMode.god
	TestMode.god = true
	p = Game.player as Player
	(Game.enemies as EnemyManager).patrol_groups().clear()
	(Game.enemies as EnemyManager).clear()
	p.teleport_to(STREET + Vector3(0, 0.5, 0))
	p.camera_rig.reset_view(-PI * 0.5, -0.05)
	UiSettings.s_touch_aim = true                               # the AIM chip on the street (OPTIONS > CONTROLS > AIM BUTTON ALWAYS)
	await a.pframes(40)
	fg = Fingers.new(h)
	var vp: Vector2 = fg.vp()
	var fire: Vector2 = fg.button(&"fire")
	var aim: Vector2 = fg.button(&"aim")
	TestLib.check(fire != Vector2.INF and aim != Vector2.INF, "FIRE and the AIM chip are on screen")
	# T1
	var from := Vector2(vp.x * 0.16, vp.y * 0.62)
	var at0 := p.global_position
	var shots0 := p.weapon.shots_fired
	fg.down(0, from)
	await a.pframes(2)
	fg.move(0, from + Vector2(0.0, -vp.y * 0.16))
	fg.down(1, fire)
	fg.down(2, aim)
	await _wait(1.0)
	TestLib.check(p.global_position.distance_to(at0) > 2.0 and p.weapon.shots_fired > shots0 and Input.is_action_pressed(&"aim") and p.camera_rig.get_ads_amount() > 0.5,
		"T1 walk + FIRE + AIM together: moved %.1f m, %d shots, ADS %.2f" % [p.global_position.distance_to(at0), p.weapon.shots_fired - shots0, p.camera_rig.get_ads_amount()])
	# T2
	var yaw0 := p.camera_rig.yaw
	var at1 := p.global_position
	var shots1 := p.weapon.shots_fired
	for i in 8:
		fg.move(1, fire + Vector2(-12.0 * float(i + 1), 0.0))
		await a.pframes(3)
	await _wait(0.4)
	TestLib.check(absf(wrapf(p.camera_rig.yaw - yaw0, -PI, PI)) > 0.1 and p.global_position.distance_to(at1) > 0.6 and (p.weapon.shots_fired > shots1 or p.weapon.ammo == 0),
		"T2 the FIRE thumb drags: the view turned %.2f rad while he walked on (%.1f m) and shot (%d)" % [absf(wrapf(p.camera_rig.yaw - yaw0, -PI, PI)), p.global_position.distance_to(at1), p.weapon.shots_fired - shots1])
	# T3
	fg.up(2)
	await a.pframes(4)
	TestLib.check(not Input.is_action_pressed(&"aim") and Input.is_action_pressed(&"fire") and Input.is_action_pressed(&"move_forward"), "T3 the AIM finger lifts: only AIM stops")
	fg.up(0)
	await a.pframes(4)
	await h.get_tree().process_frame                  # the lift is delivered on a drawn frame; on a loaded machine several physics frames share one
	await h.get_tree().process_frame
	TestLib.check(not Input.is_action_pressed(&"move_forward") and Input.is_action_pressed(&"fire"),
		"T3 the stick finger lifts: he stops, FIRE goes on (move %s, fire %s)" % [Input.is_action_pressed(&"move_forward"), Input.is_action_pressed(&"fire")])
	# T4
	fg.move(1, Vector2(vp.x * 0.55, vp.y * 0.25))
	await a.pframes(6)
	TestLib.check(Input.is_action_pressed(&"fire"), "T4 the finger slid off FIRE: still firing while it is down")
	fg.up(1)
	await a.pframes(4)
	TestLib.check(_none_held() and a.tc._held.is_empty(), "T4 it lifts far from the button: nothing stays held")
	# T5
	await _wait(0.3)
	var yaw1 := p.camera_rig.yaw
	var open := Vector2(vp.x * 0.62, vp.y * 0.28)
	fg.down(3, open)
	await a.frames(1)
	fg.move(3, open + Vector2(-vp.x * 0.18, 0.0))
	await a.frames(1)
	fg.up(3)
	await a.pframes(6)
	TestLib.check(absf(wrapf(p.camera_rig.yaw - yaw1, -PI, PI)) > 0.15 and _none_held() and a.tc._held.is_empty(),
		"T5 a flick turns the view %.2f rad and presses nothing" % absf(wrapf(p.camera_rig.yaw - yaw1, -PI, PI)))
	# T6
	var swap: Vector2 = fg.button(&"swap")
	var w0 := p.weapon.current
	fg.down(4, swap)
	await a.pframes(3)
	fg.move(4, swap + Vector2(-vp.x * 0.2, vp.y * 0.25))
	await a.pframes(3)
	fg.up(4)
	await a.pframes(20)
	var after_slide := p.weapon.current
	TestLib.check(swap != Vector2.INF and after_slide == w0 and not a.tc.wheel.is_open, "T6 [old fails] slid off WEAPON and lifted: the weapon is unchanged (%s -> %s)" % [w0, after_slide])
	a.tc.wheel.close()
	fg.down(4, swap)
	await a.pframes(3)
	fg.up(4)
	await a.pframes(20)
	TestLib.check(p.weapon.current != after_slide, "T6 a plain tap on WEAPON changes it (%s -> %s)" % [after_slide, p.weapon.current])
	# T7
	fg.down(0, from)
	await a.frames(1)
	fg.move(0, from + Vector2(0.0, -vp.y * 0.2))
	await a.frames(1)
	fg.move(0, from + Vector2(0.0, vp.y * 0.2))
	await a.frames(1)
	fg.up(0)
	await a.pframes(4)
	TestLib.check(_none_held(), "T7 a stick flick back and let go: nothing stays pressed")
	fg.up_all()
	UiSettings.s_touch_aim = false
	TestMode.god = god_was
	await a.shutdown()
