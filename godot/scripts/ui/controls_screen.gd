class_name ControlsScreen
extends RefCounted
## The CONTROLS screen (options page 2, opened by the BUTTON LAYOUT row of OPTIONS): one tab per way to play.
##   TOUCH (wave 137, a phone or tablet): MOVE BUTTONS opens the editor (every touch button of a mode at its real place: drag one where the thumb wants it; a place that would
##     put it on another button, on PAUSE, on the minimap, in the middle of the picture or off the screen is refused), RESET PLACES, KEEP TOUCH BUTTONS (a controller, or a
##     device that looks like one, never hides them). LEFT HAND and the BUTTONS size stay in OPTIONS.
##   KEYBOARD (not on a touch-only device: there is no key to press there) and CONTROLLER: press a row, then the key or the pad button (LB held first for the second layer):
##     the action that used it swaps places.
## Every row is 64 base px tall on an 82 px pitch: 44 px for the finger on an 844x390 phone. Pure layout and settings math; the live capture comes from ControllerInput.

const PER_PAGE := 12
const PITCH := 82.0                   ## base px from row to row (UiUtil.TOUCH_TARGET: no row answers on less than 44 px at 844x390; it was 68)
const TAB_KEY := 0
const TAB_PAD := 1
const TAB_TOUCH := 2
## The MOVE BUTTONS editor: the sets it shows, one at a time (between them they hold every slot of the table).
const EDIT_MODES := [[&"foot", "ON FOOT"], [&"car", "CAR"], [&"tank", "TANK"], [&"air", "AIRCRAFT"]]
const EDIT_W := 170.0                 ## base px: the editor's own column of buttons in the middle of the screen (no touch button may be moved onto it: that is where the crosshair and the hero are)

static var tab := 0                       ## TAB_KEY, TAB_PAD, TAB_TOUCH
static var page := 0
static var listening: StringName = &""    ## the action waiting for its key / button
static var editing := false               ## the MOVE BUTTONS editor is up
static var edit_mode := 0                 ## index into EDIT_MODES
static var note := ""                     ## one line under the editor's title (NO ROOM THERE)
static var moves := 0                     ## buttons dropped at a new place (tests)
static var refused := 0                   ## drops that were put back (tests)
static var _drag_key := ""                ## the slot under the finger, "" none
static var _drag_b := {}
static var _drag_from := Vector2.ZERO
static var _drag_off := Vector2.ZERO      ## the slot's offset when the finger went down


## The device is played by touch (the TOUCH tab exists).
static func has_touch() -> bool:
	return Game.force_touch or DisplayServer.is_touchscreen_available()


## A phone or tablet with no keyboard to remap: the KEYBOARD tab is not offered (a row there asked a phone to PRESS A KEY).
static func touch_only() -> bool:
	return Game.force_touch or (DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"))


## The tabs on this device, left to right: [id, label, tab].
static func tabs() -> Array:
	var out: Array = []
	if has_touch():
		out.append([&"ctl_tab_touch", "TOUCH", TAB_TOUCH])
	if not touch_only():
		out.append([&"ctl_tab_key", "KEYBOARD", TAB_KEY])
	out.append([&"ctl_tab_pad", "CONTROLLER", TAB_PAD])
	return out


static func reset_state() -> void:
	tab = TAB_PAD if ControllerInput.pad_ui else (TAB_TOUCH if has_touch() else TAB_KEY)
	page = 0
	listening = &""
	editing = false
	note = ""
	_drag_key = ""


static func actions() -> Array[StringName]:
	if tab == TAB_TOUCH:
		return []
	return ControlMap.KEY_ACTIONS if tab == TAB_KEY else ControlMap.PAD_ACTIONS


static func pages() -> int:
	return maxi(ceili(float(actions().size()) / float(PER_PAGE)), 1)


static func page_actions() -> Array[StringName]:
	var all := actions()
	var out: Array[StringName] = []
	for i in range(page * PER_PAGE, mini((page + 1) * PER_PAGE, all.size())):
		out.append(all[i])
	return out


static func binding_text(a: StringName) -> String:
	if tab == TAB_KEY:
		return ControlMap.key_label(ControlMap.key_of(a))
	var slot := ControlMap.slot_of(ControlMap.pad_binds, a)
	return "-" if slot == "" else ControlMap.slot_label(slot)


static func row_label(a: StringName) -> String:
	if listening == a:
		return Tr.t("PRESS A KEY") if tab == TAB_KEY else Tr.t("PRESS A BUTTON")
	return "%s  %s" % [Tr.t(ControlMap.action_name(a)), binding_text(a)]


static func is_id(id: StringName) -> bool:
	return String(id).begins_with("ctl_")


## Cell `i` of the screen's grid: three columns, rows PITCH apart.
static func cell_rect(i: int, cx: float, s: float) -> Rect2:
	var col := i % 3
	var row := i / 3
	return Rect2(cx - (OptionsScreen.COL_W * 1.5 + OptionsScreen.GAP) * s + col * (OptionsScreen.COL_W + OptionsScreen.GAP) * s, (OptionsScreen.TOP + row * PITCH) * s, OptionsScreen.COL_W * s, OptionsScreen.ROW_H * s)


static func layout(hud: Hud, st: UiSettings, cx: float, s: float) -> void:
	if editing:
		_layout_editor(hud)
		return
	var tl := tabs()
	var known := false
	for t: Array in tl:
		known = known or int(t[2]) == tab
	if not known:
		tab = int(tl[0][2])                                   # the tab of another device (a keyboard tab on a phone): the first one this device has
	for i in tl.size():
		hud._add(tl[i][0], cell_rect(i, cx, s), tl[i][1], tab == int(tl[i][2]))
	var w := (OptionsScreen.COL_W * 2.0 + OptionsScreen.GAP - 2.0 * OptionsScreen.GAP) / 3.0
	var x0 := cx - (OptionsScreen.COL_W + OptionsScreen.GAP * 0.5) * s
	var y := OptionsScreen.BACK_Y * s
	if tab == TAB_TOUCH:
		var n := st.touch_offsets.size()
		hud._add(&"ctl_touch_move", cell_rect(3, cx, s), "MOVE BUTTONS", false)
		hud._add(&"ctl_touch_reset", cell_rect(4, cx, s), "RESET PLACES" if n == 0 else "RESET PLACES  %d" % n, false)
		hud._add(&"ctl_touch_keep", cell_rect(5, cx, s), "KEEP TOUCH BUTTONS  %s" % Tr.t("ON" if st.touch_always else "OFF"), st.touch_always)
		hud._add(&"ctl_touch_aim", cell_rect(6, cx, s), "%s  %s" % [Tr.t("AIM BUTTON"), Tr.t("ALWAYS" if st.touch_aim else "SCOPED")], st.touch_aim)                  # the two buttons a default play frame leaves out
		hud._add(&"ctl_touch_tp", cell_rect(7, cx, s), "%s  %s" % [Tr.t("TELEPORT BUTTON"), Tr.t("ON" if st.touch_teleport else "OFF")], st.touch_teleport)       # (16 controls: tests/test_hud_declutter.gd)
	else:
		var acts := page_actions()
		for j in acts.size():
			hud._add(StringName("ctl_row_" + String(acts[j])), cell_rect(3 + j, cx, s), row_label(acts[j]), listening == acts[j])
		hud._add(&"ctl_page", Rect2(x0, y, w * s, OptionsScreen.ROW_H * s), "PAGE %d/%d" % [page + 1, pages()], false)
		hud._add(&"ctl_reset", Rect2(x0 + (w + OptionsScreen.GAP) * s, y, w * s, OptionsScreen.ROW_H * s), "RESET", false)
	hud._add(&"ctl_back", Rect2(x0 + (w + OptionsScreen.GAP) * 2.0 * s, y, w * s, OptionsScreen.ROW_H * s), "BACK", false)


static func draw(hud: Hud, c: Control, vp: Vector2, s: float, font: Font) -> void:
	if editing:
		_draw_editor(hud, c, vp, font)
		return
	if listening == &"":
		hud.header(c, vp, s, font, "CONTROLS")                       # the one screen title of every kit screen
		if tab == TAB_TOUCH:
			var y := (OptionsScreen.TOP + 2.0 * PITCH + 34.0) * s
			for line: String in ["MOVE BUTTONS: DRAG EACH BUTTON WHERE YOUR THUMB WANTS IT", "KEEP TOUCH BUTTONS: A CONTROLLER NEVER HIDES THEM", "LEFT HAND AND THE BUTTON SIZE ARE IN OPTIONS"]:
				hud._text(c, font, Vector2(0.0, y), line, HORIZONTAL_ALIGNMENT_CENTER, vp.x, int(22.0 * s), Color(1, 1, 1, 0.82))
				y += 34.0 * s
		return
	var title := "PRESS A KEY  (ESC CANCELS)" if tab == TAB_KEY else "PRESS A BUTTON  (LB FIRST FOR LB+)"
	var tw := hud._text_width(font, Tr.t(title), int(32.0 * s)) + 60.0 * s
	var r := Rect2(vp.x * 0.5 - tw * 0.5, 38.0 * s, tw, 58.0 * s)
	UiKit.panel(c, r, s, UiUtil.AMBER, true, 12.0, true)             # the prompt waits in a lit plate until a key arrives
	hud._text(c, font, Vector2(0.0, 78.0 * s), title, HORIZONTAL_ALIGNMENT_CENTER, vp.x, int(32.0 * s), Color(UiUtil.AMBER, 1.0), 1.5 * s)


## Presses one of the screen's buttons. Returns true when it changed something.
static func press(st: UiSettings, id: StringName) -> bool:
	var sid := String(id)
	if sid == "ctl_tab_key" or sid == "ctl_tab_pad" or sid == "ctl_tab_touch":
		tab = TAB_KEY if sid == "ctl_tab_key" else (TAB_PAD if sid == "ctl_tab_pad" else TAB_TOUCH)
		page = 0
		listening = &""
		return true
	if sid == "ctl_touch_move":
		editing = true
		edit_mode = 0
		note = ""
		return true
	if sid == "ctl_touch_reset" or sid == "ctl_edit_reset":
		var had := not st.touch_offsets.is_empty()
		st.touch_offsets = {}
		TouchControls.touch_offsets = {}
		note = ""
		return had
	if sid == "ctl_touch_keep":
		st.touch_always = not st.touch_always
		return true
	if sid == "ctl_touch_aim":
		st.touch_aim = not st.touch_aim
		return true
	if sid == "ctl_touch_tp":
		st.touch_teleport = not st.touch_teleport
		return true
	if sid == "ctl_edit_mode":
		edit_mode = (edit_mode + 1) % EDIT_MODES.size()
		note = ""
		return true
	if sid == "ctl_edit_back":
		editing = false
		note = ""
		_drag_key = ""
		return true
	if sid == "ctl_page":
		page = (page + 1) % pages()
		listening = &""
		return true
	if sid == "ctl_back":
		listening = &""
		editing = false
		UiSettings.s_opt_page = 0
		return true
	if sid == "ctl_reset":
		listening = &""
		if tab == TAB_KEY:
			ControlMap.reset_keys()
			st.key_binds = {}
		elif tab == TAB_PAD:
			st.pad_binds = ControlMap.default_pad()
			ControlMap.pad_binds = st.pad_binds.duplicate()
		return true
	if sid.begins_with("ctl_row_"):
		var a := StringName(sid.substr(8))
		if not actions().has(a):
			return false
		listening = &"" if listening == a else a
		return true
	return false


## A key arrived while a keyboard row waits. Returns true when it was used (ESC cancels).
static func capture_key(st: UiSettings, code: int) -> bool:
	if listening == &"" or tab != TAB_KEY:
		return false
	if code == KEY_ESCAPE:
		listening = &""
		return true
	if ControlMap.RESERVED_KEYS.has(code):
		return true
	ControlMap.rebind_key(st.key_binds, listening, code)
	listening = &""
	return true


## A pad button arrived while a controller row waits: `slot` is "0:a" / "1:rt" style. Returns true when it was used.
static func capture_pad(st: UiSettings, slot: String) -> bool:
	if listening == &"" or tab != TAB_PAD or not ControlMap.slot_valid(slot):
		return false
	ControlMap.rebind_pad(st.pad_binds, listening, slot)
	ControlMap.pad_binds = st.pad_binds.duplicate()
	listening = &""
	return true


# ---------------------------------------------------------------------------------------------------------------------
# the MOVE BUTTONS editor
# ---------------------------------------------------------------------------------------------------------------------

static func _vp(hud: Hud) -> Vector2:
	return hud.get_viewport().get_visible_rect().size


## The editor's own column in the middle of the screen (its three buttons and the words above them): no touch button may stand on it.
static func keep_out(vp: Vector2) -> Rect2:
	var ts := TouchControls.touch_scale(vp)
	return Rect2(vp.x * 0.5 - (EDIT_W * 0.5 + 4.0) * ts, 236.0 * ts, (EDIT_W + 8.0) * ts, 340.0 * ts)


## The slots the editor shows for its mode: one button of the table per slot (the first that stands there), [{key, b}].
static func edit_slots(vp: Vector2) -> Array:
	var out: Array = []
	var seen := {}
	var mid := keep_out(vp)
	for b: Dictionary in TouchControls.buttons_of(EDIT_MODES[edit_mode][0]):
		var k := TouchControls.offset_key(b)
		if not TouchControls.touch_offsets.has(k) and mid.grow(float(b["r"]) * TouchControls.touch_scale(vp)).has_point(TouchControls.centre_at(b, vp)):
			continue                                              # the prompts of the middle of the screen (GRAB, TAKEDOWN) stay where the hero is: they are not offered
		if not seen.has(k):
			seen[k] = true
			out.append({"key": k, "b": b})
	return out


static func _layout_editor(hud: Hud) -> void:
	var vp := _vp(hud)
	var ts := TouchControls.touch_scale(vp)
	var x := vp.x * 0.5 - EDIT_W * 0.5 * ts
	var rows := [[&"ctl_edit_mode", "%s  >" % Tr.t(String(EDIT_MODES[edit_mode][1]))], [&"ctl_edit_reset", "RESET"], [&"ctl_edit_back", "DONE"]]
	for i in rows.size():
		hud._add(rows[i][0], Rect2(x, (330.0 + float(i) * PITCH) * ts, EDIT_W * ts, OptionsScreen.ROW_H * ts), rows[i][1], false)


static func _draw_editor(hud: Hud, c: Control, vp: Vector2, font: Font) -> void:
	var ts := TouchControls.touch_scale(vp)
	c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.03, 0.05, 0.9))
	hud._text(c, font, Vector2(0.0, 262.0 * ts), Tr.t("DRAG A BUTTON TO MOVE IT"), HORIZONTAL_ALIGNMENT_CENTER, vp.x, int(22.0 * ts), Color(1, 1, 1, 0.95))
	if note != "":
		hud._text(c, font, Vector2(0.0, 300.0 * ts), Tr.t(note), HORIZONTAL_ALIGNMENT_CENTER, vp.x, int(22.0 * ts), Color(UiUtil.AMBER, 1.0))
	var mm := TouchControls.minimap_at(vp)                         # what does not move: the minimap, PAUSE and the stick's ring
	c.draw_rect(mm, Color(1, 1, 1, 0.08))
	c.draw_rect(mm, Color(1, 1, 1, 0.35), false, 2.0 * ts)
	hud._text(c, font, Vector2(mm.position.x, mm.get_center().y + 8.0 * ts), "MAP", HORIZONTAL_ALIGNMENT_CENTER, mm.size.x, int(20.0 * ts), Color(1, 1, 1, 0.5))
	var pc := TouchControls.pause_at(vp)
	c.draw_arc(pc, TouchControls.PAUSE_R * ts, 0.0, TAU, 28, Color(1, 1, 1, 0.35), 2.0 * ts, false)
	hud._text(c, font, Vector2(pc.x - 40.0 * ts, pc.y + 6.0 * ts), "II", HORIZONTAL_ALIGNMENT_CENTER, 80.0 * ts, int(20.0 * ts), Color(1, 1, 1, 0.5))
	var ins := UiUtil.insets(vp)
	var sx := vp.x - 190.0 * ts - ins.y if UiSettings.s_left_hand else 190.0 * ts + ins.x
	c.draw_arc(Vector2(sx, vp.y - 170.0 * ts - UiUtil.insets_v(vp).y), TouchControls.STICK_RADIUS * ts, 0.0, TAU, 48, Color(1, 1, 1, 0.16), 2.0 * ts, false)
	for e: Dictionary in edit_slots(vp):
		var b: Dictionary = e["b"]
		var at := TouchControls.centre_at(b, vp)
		var r := float(b["r"]) * ts * TouchControls.size_factor(b, vp)
		var held: bool = e["key"] == _drag_key
		var moved := TouchControls.touch_offsets.has(e["key"])
		var col := UiUtil.AMBER if held else (UiUtil.GREEN if moved else UiUtil.CYAN)
		if b.get("chip", false):
			var cr := Rect2(at - Vector2(r * 1.12, r), Vector2(r * 2.24, r * 2.0))
			c.draw_rect(cr, Color(0.02, 0.05, 0.09, 0.85))
			c.draw_rect(cr, Color(col, 0.95), false, 2.0 * ts)
		else:
			c.draw_circle(at, r, Color(0.02, 0.05, 0.09, 0.85))
			c.draw_arc(at, r, 0.0, TAU, 40, Color(col, 0.95), (4.0 if held else 2.5) * ts, false)
		var label := String(b["label"])
		var fs := mini(int(b.get("fs", 26)), int(UiUtil.fit_size(font, label, r * 2.0 - 8.0 * ts, int(22.0 * ts)) / ts))
		hud._text(c, font, Vector2(at.x - r, at.y + float(fs) * 0.36 * ts), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(float(fs) * ts), Color(1, 1, 1, 0.95))


static func dragging() -> bool:
	return _drag_key != ""


## A finger went down in the editor: on one of its three buttons (false: the press is theirs) or on a touch button, which it now holds.
static func begin_drag(hud: Hud, pos: Vector2) -> bool:
	if not editing or not hud._options_open or UiSettings.s_opt_page != 2:
		return false
	if hud._button_at(pos) != &"":
		return false
	var vp := _vp(hud)
	var best := {}
	var best_d := INF
	for e: Dictionary in edit_slots(vp):
		var d := pos.distance_to(TouchControls.centre_at(e["b"], vp))
		if d <= TouchControls.hit_radius_at(e["b"], vp) and d < best_d:
			best = e
			best_d = d
	if best.is_empty():
		return true                                             # the empty screen of the editor: nothing under it gets the press
	_drag_key = best["key"]
	_drag_b = best["b"]
	_drag_from = pos
	_drag_off = TouchControls.touch_offsets.get(_drag_key, Vector2.ZERO)
	note = ""
	hud._screen.queue_redraw()
	return true


static func drag_to(hud: Hud, pos: Vector2) -> void:
	if _drag_key == "":
		return
	var vp := _vp(hud)
	var off := _drag_off + TouchControls.to_offset(_drag_b, pos - _drag_from, vp)
	off = Vector2(clampf(off.x, -UiSettings.OFFSET_MAX, UiSettings.OFFSET_MAX), clampf(off.y, -UiSettings.OFFSET_MAX, UiSettings.OFFSET_MAX))
	_put(_drag_key, off)
	hud._screen.queue_redraw()


## The finger lifted: the new place stays when nothing is wrong with the layout there, else the button goes back to where it was.
static func end_drag(hud: Hud) -> void:
	if _drag_key == "":
		return
	var key := _drag_key
	_drag_key = ""
	var vp := _vp(hud)
	var now: Vector2 = TouchControls.touch_offsets.get(key, Vector2.ZERO)
	if now.is_equal_approx(_drag_off):
		hud._screen.queue_redraw()
		return
	var bad := TouchControls.layout_problems(vp, keep_out(vp))
	if not bad.is_empty():
		_put(key, _drag_off)
		note = "NO ROOM THERE"
		refused += 1
		Sfx.play(&"ui_deny")
	else:
		note = ""
		moves += 1
		Sfx.play(&"ui_confirm")
	hud.settings.touch_offsets = TouchControls.touch_offsets.duplicate()
	hud.settings.save()
	hud._layout_key = ""
	hud._screen.queue_redraw()


static func _put(key: String, off: Vector2) -> void:
	if off.length() < 0.5:
		TouchControls.touch_offsets.erase(key)
	else:
		TouchControls.touch_offsets[key] = off
