extends RefCounted
## WAVE 137 controls audit: WHAT A FINGER CAN DO IN PLAY. The real main scene as an 844x390 phone, REAL fingers (InputEventScreenTouch / InputEventScreenDrag).
##   3  a scoped weapon can be aimed on the street: the AIM chip, a tap latches it (the scope comes up), the next tap lets go, a hold aims only while it lasts;
##   4  QUANTUM TELEPORT can be AIMED on a phone: a finger held on the TELEPORT chip, or on the QUANTUM TELEPORT disc of the ABILITY wheel, aims (no beacon), the same finger looks, the lift goes;
##   5  a finger held on FLY never shows the debug FPS readout, the readout never eats FLY and never changes the graphics tier; a still hold in the free corner still shows it;
##   7  indoors a finger on AIM turns the camera, and AIM latches on a tap so that the right thumb can look and fire;
##   12 a thumb that stays on the stick / on FIRE through a pause has its role again when the game comes back;
##   15 the press on PAUSE is PAUSE's alone: nothing else gets the event, and a menu button under that finger does not fire.
## Every block fails on the code before wave 137 (no AIM chip, a beacon instead of the aim, the readout up after a held FLY, a frozen view on AIM, a dead stick after a pause,
## the pause menu pressed by the finger that opened it).
## Run: tools/test.sh tests/test_w137_touch_play.gd

const TIMEOUT_SECONDS := 148
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
var a: Audit
var p: Player
var tc: TouchControls


class _Probe extends Node:
	var presses := 0
	func _input(e: InputEvent) -> void:
		if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
			presses += 1


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


func _btn(id: String) -> Dictionary:
	return a.hud_button(id)


func _home() -> void:
	a.release_all_fingers()
	await a.frames(2)
	Game.state = &"play"
	tc.call(&"release_all")
	tc.more_open = false
	if p.snake != null:
		p.snake.cancel()
		p.snake.reset()
	p.teleport_to(STREET)
	p.camera_rig.reset_view(-PI * 0.5, 0.05)
	p.yaw = -PI * 0.5
	p.velocity = Vector3.ZERO
	p.energy = p.max_energy
	await a.pframes(30)


## Waits `seconds` of real time (the long presses of the touch layer count real seconds).
func _wait(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) < seconds * 1000.0:
		await a.tree.process_frame


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137play")
	TestLib.check(ok, "main.tscn boots as an 844x390 phone with the touch controls")
	if not ok:
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	p = Game.player as Player
	tc = a.tc
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	var was_hero := WeaponDefs.hero_mode
	WeaponDefs.hero_mode = true
	await _fly_and_readout()
	await _aim_street()
	await _teleport()
	await _stick_through_pause()
	await _pause_press()
	await _aim_indoors()
	WeaponDefs.hero_mode = was_hero
	await a.shutdown()


# --- 5: FLY and the FPS readout ----------------------------------------------------------------------------------------------------------

func _fly_and_readout() -> void:
	await _home()
	var fly := _btn("fly")
	if not _ck(not fly.is_empty() and str(fly["label"]) == "FLY", "on the street FLY is on screen"):
		return
	var at: Vector2 = (fly["centre"] as Vector2) + Vector2(0.0, -30.0)          # the upper half of FLY: where the old 360 x 90 readout box lay
	var tier0 := Game.tier_index()
	tc.show_perf(false)
	a.finger_down(at)
	await _wait(0.9)
	var held := Input.is_action_pressed(&"fly") or p.snake.mode == SnakeTraversal.Mode.FLY
	a.finger_up()
	await a.frames(4)
	_ck(held, "a finger held on the upper half of FLY flies")
	_ck(not tc.perf_shown, "a 0.9 s hold on FLY does not show the debug FPS readout")
	p.snake.cancel()
	p.snake.reset()
	p.teleport_to(STREET)
	await a.pframes(30)
	await a.tap(at)
	await a.frames(4)
	_ck(Game.tier_index() == tier0, "a tap there afterwards leaves the graphics tier alone (%d -> %d)" % [tier0, Game.tier_index()])
	Game.set_tier_index(tier0)
	p.snake.cancel()
	p.snake.reset()
	p.teleport_to(STREET)
	await a.pframes(30)
	fly = _btn("fly")
	var seen := [false]
	var watch := func() -> void:
		if Input.is_action_pressed(&"fly"):
			seen[0] = true
	a.tree.physics_frame.connect(watch)
	a.finger_down(at)
	await a.frames(2)
	await a.pframes(8)
	a.tree.physics_frame.disconnect(watch)
	a.finger_up()
	await a.frames(4)
	_ck(seen[0], "the second press on FLY still holds fly (the readout does not eat it)")
	# with the readout up (the owner's own FPS check), FLY still answers and the tier still stays
	p.snake.cancel()
	p.snake.reset()
	p.teleport_to(STREET)
	await a.pframes(30)
	tc.show_perf(true)
	await a.frames(3)
	var box: Rect2 = tc.call(&"_perf_box")
	var clear := true
	for c: Dictionary in a.touch_controls():
		if c["kind"] == "disc" and c.has("hit") and (c["hit"] as Rect2).intersects(box):
			clear = false
	_ck(clear, "the readout strip lies clear of every button's answering area (%s)" % str(box))
	seen[0] = false
	a.tree.physics_frame.connect(watch)
	a.finger_down(at)
	await a.frames(2)
	await a.pframes(8)
	a.tree.physics_frame.disconnect(watch)
	a.finger_up()
	await a.frames(4)
	_ck(seen[0] and Game.tier_index() == tier0, "with the readout up FLY still flies and the tier stays (fly %s, tier %d -> %d)" % [seen[0], tier0, Game.tier_index()])
	Game.set_tier_index(tier0)
	tc.show_perf(false)
	# the readout is still reachable: a STILL hold in the free part of its corner
	await _home()
	var corner := Vector2(box.end.x - 60.0, box.get_center().y)
	a.finger_down(corner)
	await _wait(0.9)
	a.finger_up()
	await a.frames(3)
	_ck(tc.perf_shown, "a still hold in the free part of the FPS corner still shows the readout")
	tc.show_perf(false)


# --- 3: AIM on the street ----------------------------------------------------------------------------------------------------------------

func _aim_street() -> void:
	await _home()
	var w0: StringName = p.weapon.current
	p.weapon.switch_to(&"lance", true)
	await a.pframes(20)
	_ck(p.camera_rig.ads_fov <= ScopeView.SCOPED_FOV, "the Pulse Lance is a scoped weapon (aimed view %.0f degrees)" % p.camera_rig.ads_fov)
	var aim := _btn("aim")
	if not _ck(not aim.is_empty(), "on foot outdoors there is an AIM control on screen (%s)" % str(a.hud_ids())):
		return
	_ck(bool((aim["b"] as Dictionary).get("chip", false)) and (aim["centre"] as Vector2).x < a.vp().x * 0.5, "it is an edge chip for the left thumb, not a sixth circle of the action cluster")
	a.fast_tap(a.centre_of(aim))
	var ticks := 0
	while ticks < 120 and not (p.aiming and ScopeView.amount(p) > 0.5):
		await a.tree.physics_frame
		ticks += 1
	_ck(p.aiming and ScopeView.amount(p) > 0.5 and ticks <= 60, "a tap on AIM aims and the scope is up within a second (aiming %s, scope %.2f after %d ticks)" % [p.aiming, ScopeView.amount(p), ticks])
	_ck(tc.get(&"aim_latched") == true and Input.is_action_pressed(&"aim"), "AIM stays on with no finger on it (latched)")
	# the right thumb looks and fires while the scope is up
	var yaw0 := p.camera_rig.yaw
	a.finger_down(Vector2(a.vp().x * 0.62, a.vp().y * 0.34), 1)
	await a.frames(2)
	a.finger_move(Vector2(a.vp().x * 0.62 + 120.0, a.vp().y * 0.34), 1)
	await a.frames(3)
	a.finger_up(1)
	await a.frames(3)
	_ck(absf(p.camera_rig.yaw - yaw0) > 0.01 and p.aiming, "the other thumb turns the scoped view (yaw %.3f -> %.3f)" % [yaw0, p.camera_rig.yaw])
	a.fast_tap(a.centre_of(aim))
	await a.frames(4)
	await a.pframes(4)
	_ck(tc.get(&"aim_latched") != true and not Input.is_action_pressed(&"aim") and not p.aiming, "the next tap on AIM lets go")
	# a hold aims only while it lasts
	a.finger_down(a.centre_of(aim))
	await _wait(0.5)
	await a.pframes(3)
	var during := p.aiming
	a.finger_up()
	await a.frames(4)
	await a.pframes(4)
	_ck(during and not p.aiming and tc.get(&"aim_latched") != true, "a held AIM aims while the finger is down and lets go on the lift (during %s, after %s)" % [during, p.aiming])
	p.weapon.switch_to(w0, true)
	await a.pframes(10)
	_ck(p.weapon.current == w0 and p.camera_rig.ads_fov > ScopeView.SCOPED_FOV, "the hero's own weapon (%s) is back in hand and has no scope" % w0)
	# the default play frame keeps its 16 controls: with a weapon that has no scope the chip stays away, unless the player asks for it (OPTIONS > CONTROLS > TOUCH > AIM BUTTON)
	var us: Script = UiSettings
	_ck(_btn("aim").is_empty(), "with a weapon that has no scope the street frame has no AIM chip")
	us.set(&"s_touch_aim", true)
	await a.pframes(4)
	_ck(not _btn("aim").is_empty(), "AIM BUTTON ALWAYS shows the chip with every weapon")
	us.set(&"s_touch_aim", false)
	await a.pframes(4)


# --- 4: QUANTUM TELEPORT, aimed ----------------------------------------------------------------------------------------------------------

func _teleport() -> void:
	await _home()
	var q: Object = p.get("quantum")
	if not _ck(q != null, "the hero has the quantum module"):
		return
	# through the ABILITY wheel (the path the audit names): tap ABILITY, then keep a finger on the QUANTUM TELEPORT disc
	var ab := _btn("ability")
	a.fast_tap(a.centre_of(ab))
	await a.frames(4)
	var disc := a.find(a.touch_controls(), "blink", "wheel")
	if _ck(tc.wheel.is_open and not disc.is_empty(), "a tap on ABILITY leaves the wheel open with a QUANTUM TELEPORT disc"):
		var pos0 := p.global_position
		a.finger_down(a.centre_of(disc))
		await a.frames(2)
		var ticks := 0
		while ticks < 60 and q.get("aiming") != true:
			await a.tree.physics_frame
			ticks += 1
		await a.pframes(6)
		_ck(q.get("aiming") == true and q.get("has_beacon") != true, "a finger kept on the QUANTUM TELEPORT disc aims a destination (aiming %s, beacon thrown %s)" % [q.get("aiming"), q.get("has_beacon")])
		var yaw0 := p.camera_rig.yaw
		a.finger_move(a.centre_of(disc) + Vector2(90.0, 0.0))
		await a.frames(3)
		_ck(absf(p.camera_rig.yaw - yaw0) > 0.01, "the same finger turns the view while it aims (yaw %.3f -> %.3f)" % [yaw0, p.camera_rig.yaw])
		a.finger_up()
		await a.frames(4)
		await a.pframes(20)
		_ck(q.get("aiming") != true and p.global_position.distance_to(pos0) > 1.5 and q.get("has_beacon") != true, "the lift teleports there in one go (moved %.1f m)" % p.global_position.distance_to(pos0))
	if q.get("has_beacon") == true:
		q.set("has_beacon", false)
	Engine.time_scale = 1.0
	await _home()
	await a.pframes(40)
	# ONE gesture through the wheel: the thumb goes down on ABILITY, slides to the QUANTUM TELEPORT disc and rests there: it aims; the lift teleports
	var ab2 := _btn("ability")
	var from := a.centre_of(ab2)
	var pos2 := p.global_position
	a.finger_down(from)
	await a.frames(3)
	var disc2 := a.find(a.touch_controls(), "blink", "wheel")
	if _ck(tc.wheel.is_open and not disc2.is_empty(), "a finger down on ABILITY opens the wheel under it"):
		a.finger_move(from + (a.centre_of(disc2) - tc.wheel.centre))
		await a.frames(2)
		var ticks3 := 0
		while ticks3 < 90 and q.get("aiming") != true:
			await a.tree.physics_frame
			ticks3 += 1
		await a.pframes(6)
		_ck(q.get("aiming") == true and not tc.wheel.is_open and q.get("has_beacon") != true, "the thumb that rests on the QUANTUM TELEPORT disc aims (aiming %s, wheel open %s)" % [q.get("aiming"), tc.wheel.is_open])
		a.finger_up()
		await a.frames(4)
		await a.pframes(20)
		_ck(p.global_position.distance_to(pos2) > 1.5 and q.get("has_beacon") != true, "and the lift teleports: one gesture (moved %.1f m)" % p.global_position.distance_to(pos2))
	else:
		a.finger_up()
	if tc.wheel.is_open:
		tc.wheel.close()
	if q.get("has_beacon") == true:
		q.set("has_beacon", false)
	await _home()
	await a.pframes(40)
	# the TELEPORT chip of its own (OPTIONS > CONTROLS > TOUCH > TELEPORT BUTTON: the default play frame keeps its 16 controls without it): one touch
	var us: Script = UiSettings
	_ck(_btn("blink").is_empty(), "by default the street frame has no TELEPORT chip")
	us.set(&"s_touch_teleport", true)
	await a.pframes(4)
	var chip := _btn("blink")
	if not _ck(not chip.is_empty() and str(chip["label"]).contains("TELEPORT"), "with TELEPORT BUTTON on there is a TELEPORT control of its own (%s)" % str(a.hud_ids())):
		us.set(&"s_touch_teleport", false)
		return
	var pos1 := p.global_position
	a.finger_down(a.centre_of(chip))
	await a.frames(2)
	var ticks2 := 0
	while ticks2 < 60 and q.get("aiming") != true:
		await a.tree.physics_frame
		ticks2 += 1
	await a.pframes(6)
	_ck(q.get("aiming") == true, "a finger held on TELEPORT aims a destination")
	a.finger_up()
	await a.frames(4)
	await a.pframes(20)
	_ck(p.global_position.distance_to(pos1) > 1.5 and q.get("has_beacon") != true, "the lift teleports (moved %.1f m)" % p.global_position.distance_to(pos1))
	us.set(&"s_touch_teleport", false)
	Engine.time_scale = 1.0


# --- 12: a thumb that never left the glass ------------------------------------------------------------------------------------------------

func _stick_through_pause() -> void:
	await _home()
	var vp := a.vp()
	var from := Vector2(vp.x * 0.17, vp.y * 0.80)
	a.finger_down(from, 1)
	await a.frames(2)
	a.finger_move(from + Vector2(0.0, -80.0), 1)
	await a.frames(3)
	_ck(Input.is_action_pressed(&"move_forward"), "the stick pushed up walks forward")
	var fire := _btn("fire")
	a.finger_down(a.centre_of(fire), 2)
	await a.frames(3)
	_ck(Input.is_action_pressed(&"fire"), "a thumb on FIRE fires")
	Game.state = &"paused"
	await a.frames(4)
	_ck(not Input.is_action_pressed(&"move_forward") and not Input.is_action_pressed(&"fire"), "the pause lets go of walking and firing")
	Game.state = &"play"
	await a.frames(3)
	_ck(Input.is_action_pressed(&"fire"), "back in play the thumb that stayed on FIRE fires again")
	a.finger_move(from + Vector2(6.0, -86.0), 1)
	await a.frames(3)
	_ck(Input.is_action_pressed(&"move_forward"), "back in play the thumb that stayed on the stick walks again when it moves")
	a.finger_up(1)
	a.finger_up(2)
	await a.frames(4)
	await a.pframes(4)
	_ck(not Input.is_action_pressed(&"move_forward") and not Input.is_action_pressed(&"fire"), "lifting both thumbs stops everything")
	# a finger on a one-shot button (JUMP) is not pressed a second time by the return
	var jump := _btn("jump")
	a.finger_down(a.centre_of(jump), 2)
	await a.frames(3)
	Game.state = &"paused"
	await a.frames(3)
	Game.state = &"play"
	await a.frames(3)
	_ck(not Input.is_action_pressed(&"jump"), "a finger still on JUMP after a pause does not jump a second time")
	a.finger_up(2)
	await a.frames(4)


# --- 15: PAUSE takes its press ------------------------------------------------------------------------------------------------------------

func _pause_press() -> void:
	await _home()
	var probe := _Probe.new()
	a.host.add_child(probe)
	a.host.move_child(probe, 0)                                 # the first node of the scene: _input reaches it last, and only when nobody took the event
	var pc: Vector2 = tc.call(&"_pause_center")
	var planted := [false]
	var plant := func(st: StringName) -> void:                  # the pause menu puts a button under the finger that pressed PAUSE (nothing stands there today: the audit's guard)
		if st == &"paused" and not planted[0]:
			planted[0] = true
			a.hud._ensure_layout()
			a.hud.buttons.append({"id": &"resume", "rect": Rect2(pc - Vector2(60.0, 60.0), Vector2(120.0, 120.0)), "label": "GUARD", "on": false})
	Game.state_changed.connect(plant)
	await a.frames(2)
	probe.presses = 0
	a.finger_down(pc)
	await a.frames(1)
	var after_down := Game.state
	a.finger_up()
	await a.frames(3)
	Game.state_changed.disconnect(plant)
	_ck(planted[0], "a finger on PAUSE opens the pause menu")
	_ck(probe.presses == 0, "the press on PAUSE is handled: no other node gets it (%d reached the scene)" % probe.presses)
	_ck(after_down == &"paused" and Game.state == &"paused", "a menu button under that finger does not fire: the game stays paused (%s, then %s)" % [after_down, Game.state])
	a.hud._layout_key = ""
	probe.queue_free()
	# the minimap takes its press too
	Game.state = &"play"
	await a.frames(4)
	var probe2 := _Probe.new()
	a.host.add_child(probe2)
	a.host.move_child(probe2, 0)
	await a.frames(2)
	var mm: Rect2 = tc.call(&"_minimap_rect")
	a.finger_down(mm.get_center())
	await a.frames(2)
	a.finger_up()
	await a.frames(3)
	_ck(MapScreen.up and probe2.presses == 0, "a finger on the minimap opens the map and the press is handled (map %s, %d reached the scene)" % [MapScreen.up, probe2.presses])
	var ms := a.map_screen()
	if ms != null and ms.is_open():
		ms.close_screen()
	probe2.queue_free()
	await a.frames(3)


# --- 7: AIM indoors ---------------------------------------------------------------------------------------------------------------------

func _aim_indoors() -> void:
	await _home()
	InteriorTestActions.enter(&"shop")
	if not _ck(await a.until(func() -> bool: return InteriorGameplay.active, 300), "the hero is inside a shop"):
		return
	await a.pframes(40)
	var aim := _btn("aim")
	if not _ck(not aim.is_empty() and not bool((aim["b"] as Dictionary).get("chip", false)), "indoors AIM is a circle of the cluster"):
		InteriorTestActions.leave()
		return
	var yaw0 := p.camera_rig.yaw
	a.finger_down(a.centre_of(aim))
	await a.frames(3)
	a.finger_move(a.centre_of(aim) + Vector2(100.0, 0.0))
	await a.frames(3)
	_ck(Input.is_action_pressed(&"aim") and absf(p.camera_rig.yaw - yaw0) > 0.01, "a finger held on AIM and dragged 100 px turns the camera (yaw %.3f -> %.3f)" % [yaw0, p.camera_rig.yaw])
	a.finger_up()
	await a.frames(4)
	await a.pframes(4)
	_ck(not Input.is_action_pressed(&"aim"), "a look drag from AIM is a hold: the lift lets go")
	a.fast_tap(a.centre_of(aim))
	await a.frames(4)
	await a.pframes(4)
	_ck(Input.is_action_pressed(&"aim") and tc.get(&"aim_latched") == true, "a tap on AIM latches it: the thumb is free for FIRE and the look")
	InteriorTestActions.leave()
	await a.until(func() -> bool: return not InteriorGameplay.active, 300)
	await a.pframes(10)
	p.snake.cancel()
	p.snake.reset()
	await a.pframes(4)
	var kept: bool = tc.get(&"aim_latched") == true              # the street has an AIM chip of its own: the latch may come along, and that chip lets it go
	if kept and not _btn("aim").is_empty():
		a.fast_tap(a.centre_of(_btn("aim")))
		await a.frames(4)
		await a.pframes(4)
	_ck(not Input.is_action_pressed(&"aim") and tc.get(&"aim_latched") != true, "out on the street a tap on the AIM chip lets the latch go (it was %s)" % ("still on" if kept else "off"))
	# in a car there is no latching AIM: the latch never follows the hero into another set of buttons (aim is ROCKET in a tank)
	var us: Script = UiSettings
	us.set(&"s_touch_aim", true)                                 # AIM BUTTON ALWAYS: the street has its chip with the hero's own weapon (no scope) too
	await a.pframes(4)
	if _ck(not _btn("aim").is_empty(), "the street has an AIM chip to latch (AIM BUTTON ALWAYS)"):
		a.fast_tap(a.centre_of(_btn("aim")))
		await a.frames(4)
		await a.pframes(4)
	us.set(&"s_touch_aim", false)
	var latched: bool = tc.get(&"aim_latched") == true
	var vm := Game.vehicles as VehicleManager
	DemoMenu.spawn_vehicle(&"sedan")
	var car: Vehicle = null
	for v: Vehicle in vm.list:
		if is_instance_valid(v) and v.kind == &"sedan" and (car == null or v.global_position.distance_to(p.global_position) < car.global_position.distance_to(p.global_position)):
			car = v
	if _ck(car != null, "a car to get into"):
		vm.enter(car)
		await a.pframes(20)
		_ck(latched and tc.get(&"aim_latched") != true and not Input.is_action_pressed(&"aim"), "getting into a car drops the AIM latch (was latched %s)" % latched)
		vm.exit_vehicle()
		await a.pframes(10)
