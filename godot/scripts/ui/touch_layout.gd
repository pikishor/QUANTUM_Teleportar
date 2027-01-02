class_name TouchLayout
extends RefCounted
## w137: the TOUCH LAYOUT editor (OPTIONS > CONTROLS > BUTTON LAYOUT on a phone; ControlsScreen tab 2). The row promised "move and resize buttons" and opened a keyboard remap
## screen. Here every touch button of a mode stands where it stands in play: drag one to move it, tap it and press SMALLER / BIGGER to size it, RESET puts all back.
## A SLOT is a place of the table TouchControls.BUTTONS (FIRE and GAS share the big one): buttons that share a slot move and grow together, in every mode, so the thumb finds
## the same place on foot and in a car. The saved layout is UiSettings.touch_layout {slot key: [dx, dy, size]} (offsets in base px from the table's place, size a multiplier);
## TouchControls reads it through entry() and radius(), so play, the hit test and the drawing all follow. A move or a size that would put a button over another one it can
## be on screen with (or over PAUSE) is taken back when the finger lifts; a button never leaves the screen.

const K_MIN := 0.8
const K_MAX := 1.4
const K_STEP := 0.1
const SHIFT_MAX := 1400.0            ## base px: a saved offset beyond this is a damaged file
const MODES: Array[StringName] = [&"foot", &"flight", &"interior", &"car", &"tank", &"air", &"boat"]
const MODE_NAMES := {&"foot": "ON FOOT", &"flight": "SNAKE FLIGHT", &"interior": "INDOORS", &"car": "CAR", &"boat": "BOAT", &"tank": "TANK", &"air": "AIRCRAFT"}
const FIXED: Array[StringName] = [&"skip_piece"]         ## needs that are not edited (a prompt-like button that stands under the editor's own panel)
const HINT := "DRAG A BUTTON TO MOVE IT. TAP IT, THEN SMALLER OR BIGGER."

static var mode: StringName = &"foot"
static var sel := ""                 ## the slot the size buttons act on
static var denied := 0               ## moves and sizes taken back (tests)
static var note := ""                ## the editor's answer to the last move or size: NO_ROOM when it was taken back, "" otherwise
const NO_ROOM := "NO ROOM THERE"
static var _drag_key := ""
static var _before: Array = []
static var _grab := Vector2.ZERO


static func reset_ui() -> void:
	mode = &"foot"
	sel = ""
	note = ""
	_drag_key = ""


static func key_of(b: Dictionary) -> String:
	b = TouchControls.spot(b)
	var moved := bool(b.get("simple", false))
	return ("S" if moved else "") + "%s%s%d_%d" % ["L" if b.get("side", &"") == &"left" else "R", "T" if b.get("top", false) else "B", int(b["dx"]), int(b["dy"])]


## [dx, dy, size] of the slot of `b` in `layout`.
static func entry_in(b: Dictionary, layout: Dictionary) -> Array:
	if layout.is_empty():
		return [0.0, 0.0, 1.0]
	var e: Variant = layout.get(key_of(b))
	return e if e is Array and (e as Array).size() == 3 else [0.0, 0.0, 1.0]


## [dx, dy, size] of the slot of `b` in the live layout.
static func entry(b: Dictionary) -> Array:
	return entry_in(b, UiSettings.s_touch_layout)


## The radius of `b` in base px as play draws it: the table's, the slot's own size and the BUTTONS option as far as the neighbours leave room (TouchControls.draw_radius
## without the screen scale). `vp` the screen, the live one when left out.
static func radius(b: Dictionary, vp := Vector2.ZERO) -> float:
	return TouchControls.base_r(b) * TouchControls.size_factor(b, vp if vp != Vector2.ZERO else _vp())


static func _vp() -> Vector2:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_visible_rect().size if ml != null else Vector2(TouchControls.BASE_H * 2.164, TouchControls.BASE_H)


## The scale of the touch buttons on a screen of `vp` (TouchControls.touch_scale: HUD SIZE under 100 % does not shrink them).
static func _s(vp: Vector2) -> float:
	return TouchControls.touch_scale(vp)


## A saved layout made safe: known shape, finite numbers, sizes inside K_MIN..K_MAX.
static func sanitize(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for k: Variant in v as Dictionary:
		var e: Variant = (v as Dictionary)[k]
		if not (k is String) or not (e is Array) or (e as Array).size() != 3:
			continue
		var ok := true
		for x: Variant in e as Array:
			ok = ok and (x is float or x is int) and is_finite(float(x))
		if ok:
			out[k] = [clampf(float(e[0]), -SHIFT_MAX, SHIFT_MAX), clampf(float(e[1]), -SHIFT_MAX, SHIFT_MAX), clampf(float(e[2]), K_MIN, K_MAX)]
	return out


## The slots of `m`: [{key, b (the first button of the slot), all (every button of it in this mode), label}].
static func slots(m: StringName) -> Array:
	var out: Array = []
	var at := {}
	for b: Dictionary in TouchControls.buttons_of(m):
		if FIXED.has(b["need"]):
			continue
		var k := key_of(b)
		if at.has(k):
			((out[at[k]] as Dictionary)["all"] as Array).append(b)
			continue
		at[k] = out.size()
		out.append({"key": k, "b": b, "all": [b], "label": str(b["label"])})
	return out


static func _slot(key: String, m: StringName) -> Dictionary:
	for sl: Dictionary in slots(m):
		if sl["key"] == key:
			return sl
	return {}


## The slot under `pos` in the edited mode ("" none): the nearest centre whose disc (never smaller than a finger) holds the point.
## With `drawn` only the disc as it is drawn counts (a button that was put under the editor's own panel is still taken by the finger that is on it).
static func hit(pos: Vector2, vp: Vector2, drawn := false) -> String:
	var s := _s(vp)
	var best := ""
	var best_d := 1.0e9
	for sl: Dictionary in slots(mode):
		var d := pos.distance_to(TouchControls.centre_at(sl["b"], vp))
		var reach := radius(sl["b"], vp) * s if drawn else maxf(radius(sl["b"], vp), UiUtil.TOUCH_MIN * 0.5) * s * 1.15
		if d <= reach and d < best_d:
			best_d = d
			best = sl["key"]
	return best


## A finger went down on the editor outside its own buttons: takes the slot under it. Returns true when there is one.
static func begin_drag(st: UiSettings, pos: Vector2, vp: Vector2) -> bool:
	var k := hit(pos, vp)
	if k == "":
		return false
	sel = k
	_drag_key = k
	var sl := _slot(k, mode)
	_before = entry_in(sl["b"], st.touch_layout).duplicate()
	_grab = TouchControls.centre_at(sl["b"], vp) - pos
	return true


static func dragging() -> bool:
	return _drag_key != ""


## The finger moved: the slot follows it (kept whole on the screen).
static func drag_to(st: UiSettings, pos: Vector2, vp: Vector2) -> void:
	if _drag_key == "":
		return
	var sl := _slot(_drag_key, mode)
	if sl.is_empty():
		return
	var b: Dictionary = sl["b"]
	var s := _s(vp)
	var ins := UiUtil.insets(vp)
	var insv := UiUtil.insets_v(vp)
	var e := entry_in(b, st.touch_layout).duplicate()
	var r := radius(b, vp) * s
	var p := pos + _grab
	p.x = clampf(p.x, ins.x + r, maxf(vp.x - ins.y - r, ins.x + r))
	p.y = clampf(p.y, insv.x + r, maxf(vp.y - insv.y - r, insv.x + r))
	var off := TouchControls.to_offset(b, p - TouchControls.centre_at(b, vp), vp)       # the travel in the table's own terms (either hand: the top rows stay on the right)
	e[0] = float(e[0]) + off.x
	e[1] = float(e[1]) + off.y
	_store(st, _drag_key, e)


## The finger lifted. Returns true when the slot stays where it was put, false when the move was taken back (over another button, or over PAUSE).
static func end_drag(st: UiSettings, vp: Vector2) -> bool:
	if _drag_key == "":
		return false
	var k := _drag_key
	_drag_key = ""
	if valid(k, st, vp, _before):
		note = ""
		return true
	_store(st, k, _before)
	denied += 1
	note = NO_ROOM
	return false


## SMALLER (-1) / BIGGER (+1) for the selected slot. Returns true when the size changed.
static func resize(st: UiSettings, dir: int, vp: Vector2) -> bool:
	var sl := _slot(sel, mode)
	if sl.is_empty():
		return false
	var before := entry_in(sl["b"], st.touch_layout).duplicate()
	var e := before.duplicate()
	e[2] = clampf(snappedf(float(e[2]) + float(dir) * K_STEP, 0.01), K_MIN, K_MAX)
	if is_equal_approx(float(e[2]), float(before[2])):
		return false
	_store(st, sel, e)
	if dir > 0 and not valid(sel, st, vp, before):
		_store(st, sel, before)
		denied += 1
		note = NO_ROOM
		return false
	note = ""
	return true


static func reset(st: UiSettings) -> void:
	st.touch_layout = {}
	UiSettings.s_touch_layout = {}
	sel = ""
	_drag_key = ""


static func next_mode() -> void:
	mode = MODES[(maxi(MODES.find(mode), 0) + 1) % MODES.size()]
	sel = ""
	_drag_key = ""


static func _store(st: UiSettings, key: String, e: Array) -> void:
	if is_zero_approx(float(e[0])) and is_zero_approx(float(e[1])) and is_equal_approx(float(e[2]), 1.0):
		st.touch_layout.erase(key)
	else:
		st.touch_layout[key] = e.duplicate()
	UiSettings.s_touch_layout = st.touch_layout.duplicate(true)          # live at once: the editor draws through the same functions as the game


## True when slot `key` as it stands now is no closer to any button it can share the screen with (in any mode), nor to PAUSE, than their discs allow, or than it
## was with the entry `was` (the table itself packs a few chips tightly: only a change for the worse is refused).
static func valid(key: String, st: UiSettings, vp: Vector2, was: Array) -> bool:
	var s := _s(vp)
	var now := (st.touch_layout.get(key, [0.0, 0.0, 1.0]) as Array).duplicate()
	_store(st, key, was)
	var faults0 := TouchControls.layout_problems(vp)
	_store(st, key, now)
	var ok := true
	for f: String in TouchControls.layout_problems(vp):              # w137 (controls #10): the rule the table itself is held to: two buttons that share a screen do not touch,
		if not faults0.has(f):                                          # nothing is on PAUSE or the minimap, nothing leaves the screen. Only a NEW fault refuses the change
			ok = false
	for m: StringName in MODES:
		var mine := _slot(key, m)
		if mine.is_empty():
			continue
		var b: Dictionary = mine["b"]
		_store(st, key, was)
		var c0 := TouchControls.centre_at(b, vp)
		var r0 := radius(b, vp) * s
		_store(st, key, now)
		var c1 := TouchControls.centre_at(b, vp)
		var r1 := radius(b, vp) * s
		var pc := TouchControls.pause_at(vp)
		var pr := TouchControls.PAUSE_R * s
		if c1.distance_to(pc) < r1 + pr and c1.distance_to(pc) - r1 < c0.distance_to(pc) - r0 - 0.5:
			ok = false
		var mm := minimap_at(vp)                                        # the minimap is a button too (a tap opens the map): nothing is put on it
		if _disc_on(c1, r1, mm) and not _disc_on(c0, r0, mm):
			ok = false
		for other: Dictionary in slots(m):
			if other["key"] == key or not _together(mine["all"], other["all"]):
				continue
			var oc := TouchControls.centre_at(other["b"], vp)
			var orad := radius(other["b"], vp) * s
			if c1.distance_to(oc) < r1 + orad and c1.distance_to(oc) - r1 < c0.distance_to(oc) - r0 - 0.5:
				ok = false
	return ok


## The minimap of the play HUD on a screen of `vp` (TouchControls._minimap_rect).
static func minimap_at(vp: Vector2) -> Rect2:
	return TouchControls.minimap_at(vp)


static func _disc_on(c: Vector2, r: float, rect: Rect2) -> bool:
	return c.distance_to(c.clamp(rect.position, rect.end)) < r


static func _together(a: Array, b: Array) -> bool:
	for x: Dictionary in a:
		for y: Dictionary in b:
			if not TouchControls.exclusive(x, y):
				return true
	return false


# ---------------------------------------------------------------------------------------------------------------------
# the editor's own buttons and picture (ControlsScreen tab 2)
# ---------------------------------------------------------------------------------------------------------------------

const PANEL_W := 196.0
const PANEL_GAP := 8.0
const CELL_H := 84.0                 ## base px: 45 real px on the smallest phone (a finger)


## Rect of the editor's panel cell (`col` 0..1, `row` 0..): top left, or top right in the left-handed layout (where the action buttons stand on the left).
static func cell(col: int, row: int, vp: Vector2, s: float) -> Rect2:
	var ins := UiUtil.insets(vp)
	var x0 := ins.x + 16.0 * s
	if UiSettings.s_left_hand:
		x0 = vp.x - ins.y - (16.0 + 2.0 * PANEL_W + PANEL_GAP) * s
	return Rect2(x0 + float(col) * (PANEL_W + PANEL_GAP) * s, UiUtil.insets_v(vp).x + (12.0 + float(row) * (CELL_H + 8.0)) * s, PANEL_W * s, CELL_H * s)


static func mode_label() -> String:
	return "%s  %s" % [Tr.t("MODE"), Tr.t(str(MODE_NAMES.get(mode, "ON FOOT")))]


static func layout(hud: Hud, vp: Vector2, s: float, with_tabs: bool) -> void:
	hud._add(&"ctl_tl_mode", cell(0, 0, vp, s).merge(cell(1, 0, vp, s)), mode_label(), false)
	hud._add(&"ctl_tl_minus", cell(0, 1, vp, s), "SMALLER", false)
	hud._add(&"ctl_tl_plus", cell(1, 1, vp, s), "BIGGER", false)
	hud._add(&"ctl_tl_reset", cell(0, 2, vp, s), "RESET", false)
	hud._add(&"ctl_back", cell(1, 2, vp, s), "BACK", false)
	if with_tabs:
		hud._add(&"ctl_tab_key", cell(0, 3, vp, s), "KEYBOARD", false)
		hud._add(&"ctl_tab_pad", cell(1, 3, vp, s), "CONTROLLER", false)


## The picture: every button of the mode where it stands in play, the selected one lit.
static func draw(c: Control, vp: Vector2, font: Font) -> void:
	var s := _s(vp)
	var pc := TouchControls.pause_at(vp)
	c.draw_arc(pc, TouchControls.PAUSE_R * s, 0.0, TAU, 28, Color(1, 1, 1, 0.3), 2.0 * s, false)
	for sl: Dictionary in slots(mode):
		var b: Dictionary = sl["b"]
		var centre := TouchControls.centre_at(b, vp)
		var r := radius(b, vp) * s
		var on: bool = sl["key"] == sel
		c.draw_texture_rect(UiUtil.sprite(&"button"), Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(UiUtil.AMBER if on else UiUtil.CYAN, 1.0 if on else 0.85))
		if on:
			c.draw_arc(centre, r + 5.0 * s, 0.0, TAU, 40, Color(UiUtil.AMBER, 0.95), 3.0 * s, false)
		var lb := Tr.t(str(sl["label"]))
		var fs := UiUtil.fit_size(font, lb, r * 1.8, int(float(b.get("fs", 22)) * s))
		c.draw_string(font, centre + Vector2(-r, float(fs) * 0.36), lb, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 1, 1, 0.97))
	var ms := UiUtil.menu_scale(vp)
	var hw := vp.x * 0.42
	var size := int(20.0 * ms)
	var lines := StoryView.wrap_text(font, Tr.t(HINT), hw, size)
	for i in lines.size():
		c.draw_string(font, Vector2(vp.x * 0.5 - hw * 0.5, vp.y * 0.46 + float(i) * float(size) * 1.3), lines[i], HORIZONTAL_ALIGNMENT_CENTER, hw, size, Color(1, 1, 1, 0.85))
	if note != "":                                                      # a move or a size that was taken back says why
		c.draw_string(font, Vector2(vp.x * 0.5 - hw * 0.5, vp.y * 0.46 + float(lines.size()) * float(size) * 1.3 + float(size) * 0.4), Tr.t(note), HORIZONTAL_ALIGNMENT_CENTER, hw, size, Color(UiUtil.AMBER, 0.95))
