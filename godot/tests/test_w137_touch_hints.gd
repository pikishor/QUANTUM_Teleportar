extends RefCounted
## WAVE 137 controls audit 8: THE HINTS NAME BUTTONS THE PHONE HAS. The real main scene as an 844x390 phone, on foot on the street.
##   every first-use hint and training step that sends the player to a button says which one (`btn`), that button is on the screen (for ENTER: what the door button reads
##   on the street; for AIM: with a scoped weapon in hand, and the hint WAITS for a frame that has the button), and its touch line carries the button's own label;
##   the ability hints send the player to ABILITY and name a disc of the ability wheel;
##   no touch line names a button that is not there (USE, a QUANTUM TELEPORT button, a bare "HOLD TO AIM");
##   the AIM hint can be DONE with a finger (its condition could never come true: there was no AIM button outdoors);
##   while a hint is up the touch layer knows which button to ring (TouchControls.hint_action).
## Fails on the code before wave 137: no `btn`, "HOLD TO AIM" / "TAP USE TO ENTER" / "TAP QUANTUM TELEPORT ...", no AIM chip to tap.
## Run: tools/test.sh tests/test_w137_touch_hints.gd

const TIMEOUT_SECONDS := 110
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
## hint id -> the action of the button it must send the player to
## (w137 integration: the hint of the street AIM chip is SCOPE; the ui area's AIM hint names FIRE, which aims for the player, and is held by tests/test_w137_ui_rules.gd #5)
const HINT_BTN := {&"scope": &"aim", &"aim": &"fire", &"teleport": &"ability", &"entangle": &"ability", &"superposition": &"ability", &"collapse": &"ability", &"cover": &"crouch", &"vehicle": &"interact"}
const STEP_BTN := {"shoot": &"fire", "blink": &"ability", "car": &"interact"}
const WHEEL_WORD := {&"teleport": "QUANTUM TELEPORT", &"entangle": "ENTANGLE", &"superposition": "SUPERPOSITION", &"collapse": "COLLAPSE"}
var a: Audit
var tc: TouchControls


## The label the button of `action` shows on the street right now ("" when no such button is on the screen). The door button counts whether or not a car is near.
func _label(action: StringName) -> String:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == action and (tc.button_visible(b) or (action == &"interact" and String(b.get("label", "")) != "")):
			return String(tc.call(&"_label_of", b))
	return ""


func _has_words(text: String, label: String) -> bool:
	return label != "" and (" " + text.replace(",", " ").replace(":", " ") + " ").contains(" " + label + " ")


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137hints")
	TestLib.check(ok, "main.tscn boots as an 844x390 phone with the touch controls")
	if not ok:
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	var p := Game.player as Player
	tc = a.tc
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	(Game.enemies as EnemyManager).clear()
	p.teleport_to(STREET)
	await a.pframes(30)
	var fu := Game.story.get(&"first_use") as FirstUse
	var tut := Game.story.get(&"tutorial") as Tutorial
	fu.touch_override = 1
	tut.touch_override = 1
	TestLib.check(tc.controls_on and not InteriorGameplay.active, "the hero stands on the street with the touch buttons up")

	# 0. the AIM hint waits for a frame that has an AIM button
	TestLib.check(a.hud_button("aim").is_empty() and not bool(fu.call(&"_is_ready", &"scope", p)), "with no AIM button on the screen (the rifle, the street) the AIM hint waits")
	var w0: StringName = p.weapon.current
	var was_hero := WeaponDefs.hero_mode
	WeaponDefs.hero_mode = true                                   # every weapon is the hero's
	TestLib.check(p.weapon.switch_to(&"lance", true), "the Pulse Lance comes to hand")      # a scoped weapon: its AIM chip comes
	await a.pframes(20)
	TestLib.check(not a.hud_button("aim").is_empty() and bool(fu.call(&"_is_ready", &"scope", p)), "with a scoped weapon in hand the AIM chip is there and the hint may come")

	# 1. the first-use hints (the scoped weapon stays in hand: its AIM chip is on the screen)
	for hint: Dictionary in FirstUse.HINTS:
		var id: StringName = hint["id"]
		var text := String(hint["touch"])
		TestLib.check(not _has_words(text, "USE"), "hint %s does not send the player to a USE button (%s)" % [id, text])
		TestLib.check(not text.contains("QUANTUM TELEPORT") or text.contains("ABILITY"), "hint %s names QUANTUM TELEPORT only as a disc of ABILITY (%s)" % [id, text])
		if not HINT_BTN.has(id):
			continue
		var act: StringName = hint.get("show", &"")       # the action of the button the hint points at (w137 integration: `show`; `btn` is the word it wears)
		TestLib.check(act == HINT_BTN[id], "hint %s says which button it means: %s (%s)" % [id, HINT_BTN[id], act])
		var label := _label(HINT_BTN[id])
		TestLib.check(label != "", "hint %s: the %s button is on the phone's screen on the street" % [id, HINT_BTN[id]])
		TestLib.check(_has_words(text, label), "hint %s carries the label of its button, %s: '%s'" % [id, label, text])
		if WHEEL_WORD.has(id):
			var disc := false
			for d: Dictionary in TouchControls.WHEEL_ABILITIES:
				disc = disc or String(d["label"]) == WHEEL_WORD[id]
			TestLib.check(disc and text.contains(WHEEL_WORD[id]), "hint %s names the %s disc of the ability wheel: '%s'" % [id, WHEEL_WORD[id], text])
		TestLib.check(Tr.has_tr("es", text) and Tr.has_tr("hi", text), "hint %s is translated: '%s'" % [id, text])

	# 2. the training steps
	for step: Dictionary in StoryData.TUTORIAL:
		var sid := String(step["id"])
		for key: String in ["touch", "touch2"]:
			if not step.has(key):
				continue
			var text := String(step[key])
			TestLib.check(not _has_words(text, "USE") and (not text.contains("QUANTUM TELEPORT") or text.contains("ABILITY")), "training %s names no button the phone lacks: '%s'" % [sid, text])
			TestLib.check(text.length() <= StoryData.PROMPT_MAX, "training %s fits its plate (%d of %d letters)" % [sid, text.length(), StoryData.PROMPT_MAX])
			if STEP_BTN.has(sid):
				var label := _label(STEP_BTN[sid])
				TestLib.check(step.get("btn", &"") == STEP_BTN[sid] and _has_words(text, label), "training %s carries the label of its button, %s: '%s'" % [sid, label, text])

	# 3. the AIM hint can be done with a finger, and the touch layer rings the button the hint names
	var aim_i := -1
	for i in FirstUse.HINTS.size():
		if FirstUse.HINTS[i]["id"] == &"scope":
			aim_i = i
	fu.cur = aim_i
	fu.age = 0.0
	var named: Variant = tc.call(&"hint_action") if tc.has_method(&"hint_action") else &""
	TestLib.check(named == &"aim", "while the AIM hint is up the touch layer rings AIM (%s)" % named)
	TestLib.check(not bool(fu.call(&"_done", &"scope", p)), "before the tap the AIM hint is not done")
	var chip := a.hud_button("aim")
	TestLib.check(not chip.is_empty(), "the AIM chip is on the street screen")
	if not chip.is_empty():
		await a.fast_tap(a.centre_of(chip))
		await a.pframes(6)
		TestLib.check(p.aiming and bool(fu.call(&"_done", &"scope", p)), "a tap on AIM does what the hint asked: the hero aims and the hint is done")
		await a.fast_tap(a.centre_of(chip))
		await a.pframes(4)
	fu.cur = -1
	p.weapon.switch_to(w0, true)
	WeaponDefs.hero_mode = was_hero
	await a.pframes(6)
	TestLib.check(tc.has_method(&"hint_action") and tc.call(&"hint_action") == &"", "no hint, no ring")
	await a.shutdown()
