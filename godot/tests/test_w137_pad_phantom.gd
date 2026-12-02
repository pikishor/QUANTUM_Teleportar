extends RefCounted
## WAVE 137 controls audit 9: ONLY A PLAYER ON A CONTROLLER TAKES THE TOUCH BUTTONS AWAY. The real main scene as an 844x390 phone; the device is simulated (pad.sim) or its
## events are fed to the real handler.
##   a stick that rests off centre (0.6), an axis that is at full deflection from the moment the device shows, and a button that is down from that moment leave the touch
##   buttons up, and the finger that comes then still presses its button;
##   an axis event, or a button of a device the engine has no controller mapping for, never switches;
##   a real press (a button from rest, a stick pushed from rest) still brings the controller UI, and the next finger takes it back AND presses its button with the same tap;
##   KEEP TOUCH BUTTONS (OPTIONS > CONTROLS > TOUCH) refuses the controller UI outright.
## Fails on the code before wave 137: any axis over 0.5 and any held button hid the touch buttons, any joypad event of any device did too, and there was no switch.
## Run: tools/test.sh tests/test_w137_pad_phantom.gd

const TIMEOUT_SECONDS := 110
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
var a: Audit
var tc: TouchControls
var pad: ControllerInput
var _jump_at := Vector2.ZERO


func _step(n := 1) -> void:
	for i in n:
		pad._process(1.0 / 60.0)


func _fresh() -> void:
	pad.sim_buttons = {}
	pad.sim_axes = {}
	pad.set(&"sim_rested", true)
	pad.set(&"_rested", {})
	_step(2)
	pad.set_pad_ui(false)
	Game.state = &"play"
	await a.pframes(3)


## A real finger on JUMP: true when the tap pressed `jump` while it was down.
func _jump_tap() -> bool:
	var b := a.hud_button("jump")
	if not b.is_empty():
		_jump_at = a.centre_of(b)                    # under the controller UI the button is not drawn: the finger goes where it was
	if _jump_at == Vector2.ZERO:
		return false
	var at := _jump_at
	a.finger_down(at, 0)
	await a.pframes(3)
	var held := Input.is_action_pressed(&"jump")
	a.finger_up(0)
	await a.pframes(3)
	return held


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137pad")
	TestLib.check(ok, "main.tscn boots as an 844x390 phone with the touch controls")
	if not ok:
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	var p := Game.player as Player
	tc = a.tc
	pad = a.hud.pad
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	(Game.enemies as EnemyManager).clear()
	p.teleport_to(STREET)
	await a.pframes(30)
	var us: Script = UiSettings                                # the switch is a static of wave 137: read and set by name
	var keep_before: bool = us.get(&"s_touch_always") == true
	pad.sim = true
	await _fresh()
	TestLib.check(tc.controls_on and not pad.pad_ui, "the phone starts on its touch buttons")

	# 1. a stick that rests off centre
	pad.sim_axes = {JOY_AXIS_LEFT_X: 0.6, JOY_AXIS_RIGHT_Y: -0.55, JOY_AXIS_TRIGGER_LEFT: 0.6}
	_step(20)
	TestLib.check(tc.controls_on and not pad.pad_ui, "a device whose axes rest at 0.6 leaves the touch buttons up")
	TestLib.check(await _jump_tap(), "and a finger on JUMP jumps")

	# 2. an axis that is at full deflection from the moment the device shows (it was never seen at rest)
	await _fresh()
	pad.set(&"sim_rested", false)
	pad.set(&"_rested", {})
	pad.sim_axes = {JOY_AXIS_LEFT_Y: 1.0, JOY_AXIS_TRIGGER_RIGHT: 1.0}
	_step(20)
	TestLib.check(tc.controls_on and not pad.pad_ui, "an axis stuck at 1.0 from the start leaves the touch buttons up")

	# 3. a button that is down from the moment the device shows
	await _fresh()
	pad.set(&"sim_rested", false)
	pad.set(&"_rested", {})
	pad.sim_buttons = {JOY_BUTTON_A: true}
	_step(20)
	TestLib.check(tc.controls_on and not pad.pad_ui, "a button that is down from the start leaves the touch buttons up")
	TestLib.check(not Input.is_action_pressed(&"jump"), "and it presses nothing")

	# 4. events: an axis event never switches, nor does a button of a device with no controller mapping
	await _fresh()
	pad.sim = false
	var mo := InputEventJoypadMotion.new()
	mo.device = 7
	mo.axis = JOY_AXIS_LEFT_X
	mo.axis_value = 1.0
	pad.note_event(mo)
	TestLib.check(tc.controls_on and not pad.pad_ui, "a joypad axis event does not hide the touch buttons")
	var jb := InputEventJoypadButton.new()
	jb.device = 7
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	TestLib.check(not Input.is_joy_known(7), "device 7 is not a controller the engine knows")
	pad.note_event(jb)
	TestLib.check(tc.controls_on and not pad.pad_ui and pad.device != 7, "a button of an unknown device does not hide the touch buttons and is not adopted")
	TestLib.check(await _jump_tap(), "the finger still jumps")
	pad.sim = true

	# 5. a real player on a controller still gets the controller UI: a button pressed from rest, a stick pushed from rest
	await _fresh()
	_step(2)
	pad.sim_buttons = {JOY_BUTTON_X: true}
	_step(1)
	TestLib.check(pad.pad_ui and not tc.controls_on, "a button pressed from rest brings the controller UI")
	pad.sim_buttons = {}
	_step(2)
	TestLib.check(await _jump_tap(), "the finger that takes the screen back presses its button with the same tap")
	TestLib.check(tc.controls_on and not pad.pad_ui, "and the touch buttons are back")
	pad.sim_axes = {JOY_AXIS_LEFT_X: 0.1}
	_step(2)
	pad.sim_axes = {JOY_AXIS_LEFT_X: 0.95}
	_step(2)
	TestLib.check(pad.pad_ui, "a stick pushed from rest brings the controller UI")
	pad.sim_axes = {}

	# 6. KEEP TOUCH BUTTONS refuses the controller UI
	await _fresh()
	us.set(&"s_touch_always", true)
	pad.sim_buttons = {JOY_BUTTON_X: true}
	_step(3)
	TestLib.check(tc.controls_on and not pad.pad_ui and int(pad.get(&"refused")) > 0, "KEEP TOUCH BUTTONS: a controller press does not hide the touch buttons")
	pad.sim_buttons = {}
	_step(2)
	us.set(&"s_touch_always", keep_before)
	pad.sim = false
	pad.set_pad_ui(false)
	await a.shutdown()
