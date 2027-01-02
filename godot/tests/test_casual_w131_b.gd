extends RefCounted
## WAVE 131 CASUAL PLAY AND HERO MODE (agent w131-casual). The real main scene as a phone (touch forced, reward cards on, 844x390) and a REAL finger (InputEventScreenTouch /
## InputEventScreenDrag through Input.parse_input_event in window coordinates, tests/touch_audit_lib.gd):
##   (parts 1-2, HERO MODE and SAVE ANYWHERE, are in tests/test_casual_w131.gd)
##   3. RELOAD with an empty gun and no spare rounds takes a weapon that shoots (it did nothing before).
##   4. The Arsenal's bottom bar (BACK, the slots, the page chip, the star, GEAR, the action) answers on at least 44 px at 844x390.
##   5. The weapon wheel has a CARRIED wedge: its ring is the loadout's carried weapons, a finger takes one of them.
## Fail-first: W131_OLD=1 tools/test.sh tests/test_casual_w131_b.gd (each part fails).
## Run: tools/test.sh tests/test_casual_w131_b.gd

const TIMEOUT_SECONDS := 150
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit
var pw: PlayerWeapon


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	A = Audit.new()
	A.shot_dir = OS.get_environment("W131_SHOTS")                 # frames to look at (empty: none)
	Sfx.muted = true
	var ok := await A.boot(h, "w131b")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	pw = (Game.player as Player).weapon
	var prog := Game.progress as Progress
	DemoMode._grant_all(prog)                                     # 36 carried weapons for the reload, bar and wheel parts
	await A.frames(2)
	await _reload_swap()
	await _arsenal_bar()
	await _carried_ring()
	CasualW131.set_hero(false)
	await A.shutdown()


func _hud_btn(id: StringName) -> Dictionary:
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons:
		if b["id"] == id:
			return b
	return {}


## The real pixels a menu button answers on, measured with the HUD's own hit test and cut to the screen (a finger cannot press below the glass).
func _answer_px(b: Dictionary) -> Vector2:
	var c := {"src": "hud", "id": String(b["id"]), "rect": b["rect"], "label": str(b.get("label", ""))}
	var t: Rect2 = A.hud_target(c).intersection(Rect2(Vector2.ZERO, A.vp()))
	return Vector2(A.px(t.size.x), A.px(t.size.y))


# --- 3. RELOAD with nothing to reload --------------------------------------------------------------------------------

func _reload_swap() -> void:
	await A.to_root(&"play")
	var gun: StringName = &""
	for id in LoadoutSlots.carried():
		var d: Dictionary = WeaponDefs.def(id)
		if String(d["kind"]) not in ["melee", "throw", "charge"] and int(d.get("reserve", -1)) >= 0 and int(d.get("mag", 1)) > 1:
			gun = id
			break
	TestLib.check(gun != &"", "set-up: a carried gun with finite spare rounds (%s)" % gun)
	if gun == &"":
		return
	pw.switch_to(gun, true)
	await A.pframes(30)
	pw.ammo = 0
	pw.reserve = 0
	var rb := A.hud_button("reload")
	TestLib.check(not rb.is_empty(), "the RELOAD chip is on screen on foot (%s)" % str(A.hud_ids()))
	if not rb.is_empty():
		await A.tap(A.centre_of(rb), 0, 3)
		await A.pframes(4)
	TestLib.check(pw.current != gun and (pw.ammo > 0 or pw.reserve != 0), "a finger on RELOAD with an empty %s and no spare rounds takes a weapon that shoots (%s, %d in the magazine)" % [gun, pw.current, pw.ammo])


# --- 4. the Arsenal's bottom bar --------------------------------------------------------------------------------------

func _arsenal_bar() -> void:
	var opened := await A.goto(&"paused", ["loadout"])
	TestLib.check(opened and A.hud._loadout_open, "a finger on PAUSE then LOADOUT opens the Arsenal")
	if not A.hud._loadout_open:
		return
	var small: Array[String] = []
	var n := 0
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons:
		var id := String(b["id"])
		if not (id.begins_with("ars_slot") or id in ["loadout_back", "ars_star", "loadout_gear"] or (b["rect"] as Rect2).position.y >= Arsenal.ACTION_Y * UiUtil.ui_scale(A.vp()) - 1.0):
			continue
		n += 1
		var sz := _answer_px(b)
		if minf(sz.x, sz.y) < 43.5:
			small.append("%s %.1fx%.1f" % [id, sz.x, sz.y])
	TestLib.check(n >= 7 and small.is_empty(), "every target of the Arsenal's bottom bar answers on at least 44 px at 844x390 (%d targets; under: %s)" % [n, str(small)])
	var bad: Array[String] = []
	for g in A.geometry("arsenal", A.hud_controls()):
		if g.contains("overlap"):
			bad.append(g)
	TestLib.check(bad.is_empty(), "nothing on the Arsenal overlaps (%s)" % str(bad))
	await A.shot("arsenal_w131")
	# a finger on slot 2 makes it the active slot (the bar still works)
	var s1 := _hud_btn(StringName("ars_slot_%d" % (LoadoutSlots.page * LoadoutSlots.PAGE + 1)))
	if not s1.is_empty():
		await A.tap((s1["rect"] as Rect2).get_center())
	TestLib.check(LoadoutSlots.active == LoadoutSlots.page * LoadoutSlots.PAGE + 1, "a finger on a slot of the bar selects it (active %d)" % LoadoutSlots.active)
	await A.to_root(&"play")


# --- 5. the CARRIED ring --------------------------------------------------------------------------------------------

func _carried_ring() -> void:
	await A.to_root(&"play")
	var car := LoadoutSlots.carried()
	var target: StringName = car[car.size() - 3] if car.size() >= 3 else &""
	if pw.current == target:
		pw.switch_to(car[0], true)
	await A.pframes(4)
	var b := A.hud_button("swap")
	TestLib.check(not b.is_empty(), "the WEAPON button is on screen")
	if b.is_empty():
		return
	var c := A.centre_of(b)
	A.finger_down(c)
	var opened := await A.until(func() -> bool: return A.tc.wheel.is_open, 120)
	var wi := -1
	if opened:
		for i in A.tc.wheel.items.size():
			if StringName(A.tc.wheel.items[i]["id"]) == &"carried":
				wi = i
	TestLib.check(opened and wi >= 0, "holding WEAPON opens the wheel with a CARRIED wedge (%s)" % str(A.tc.wheel.items.map(func(it: Dictionary) -> String: return str(it["label"])) if opened else "closed"))
	if wi < 0:
		A.finger_up()
		await A.to_root(&"play")
		return
	var bad: Array[String] = A.geometry("wheel", A.touch_controls())
	TestLib.check(bad.is_empty(), "the wheel's discs stay clear of each other and on screen with CARRIED (%s)" % str(bad))
	await A.shot("wheel_w131")
	var to := c + (A.tc.wheel.item_centre(wi) - A.tc.wheel.centre)        # the wheel reads the drag from where the thumb went down (TouchControls: wheel.wedge of the drag direction)
	for k in 6:
		A.finger_move(c.lerp(to, float(k + 1) / 6.0))
		await A.frames(1)
	A.finger_up()
	await A.frames(3)
	var ring_ok := A.tc.wheel.is_open
	var all_carried := true
	var stray: Array[String] = []
	var hit_ok := false
	for page in 12:
		if not A.tc.wheel.is_open:
			break
		var hit := -1
		var nxt := -1
		for i in A.tc.wheel.items.size():
			var it: Dictionary = A.tc.wheel.items[i]
			var ty := StringName(it.get("type", &""))
			if ty == &"weapon":
				if not LoadoutSlots.carried().has(StringName(it["id"])):
					all_carried = false
					stray.append("%s/%s/%s" % [it["id"], it.get("tab", ""), WeaponWheel.carried_list().has(StringName(it["id"]))])
				if StringName(it["id"]) == target:
					hit = i
			elif ty == &"page":
				nxt = i
		if hit >= 0:
			await A.tap(A.tc.wheel.item_centre(hit))
			await A.pframes(3)
			hit_ok = true
			break
		if nxt < 0:
			break
		await A.tap(A.tc.wheel.item_centre(nxt))
	TestLib.check(ring_ok and all_carried, "the CARRIED wedge opens a ring of the carried weapons only (not carried: %s)" % str(stray))
	TestLib.check(hit_ok and pw.current == target, "a finger takes %s (carried slot %d) from the CARRIED ring (hand %s)" % [target, LoadoutSlots.slot_of(target) + 1, pw.current])
	await A.to_root(&"play")
