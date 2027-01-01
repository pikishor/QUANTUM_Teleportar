class_name PowersScreen
extends RefCounted
## Wave 150: HERO POWERS, from the title and the pause menu: every move and power of PowerCatalog with its picture, one plain line of how to do it by touch, and TRY IT, which starts it in a
## safe place with everything unlocked (scripts/demo/power_try.gd, the DEMO sandbox: the real save is not touched). LESSON runs the four moves everybody needs. Pure layout and drawing;
## Hud owns `_powers_open`, this class the tab and the picked card.

const COLS := 4
const ROWS := 4
const TOP := 176.0
const CARD_H := 104.0
const GAP := 10.0

static var tab := 0
static var sel: StringName = &"blink"
static var leave_armed := false            ## TRY IT from a running game: the first tap says what happens, the second goes


static func reset_ui() -> void:
	tab = 0
	sel = &"blink"
	leave_armed = false


static func is_id(sid: String) -> bool:
	return sid.begins_with("pw_") or sid == "powers"


static func key() -> String:
	return "%d%s%s" % [tab, sel, leave_armed]


static func _w(hud: Hud, s: float) -> float:
	var vp := hud.get_viewport().get_visible_rect().size
	var ins := UiUtil.insets(vp)
	return minf(1480.0, (vp.x - ins.x - ins.y) / s - 32.0)


static func cat() -> StringName:
	return PowerCatalog.CATS[clampi(tab, 0, PowerCatalog.CATS.size() - 1)]


static func grid_rect(i: int, cx: float, s: float, w: float) -> Rect2:
	var gw := w * 0.66
	var cw := (gw - GAP * float(COLS - 1)) / float(COLS)
	return Rect2((cx / s - w * 0.5 + float(i % COLS) * (cw + GAP)) * s, (TOP + float(i / COLS) * (CARD_H + GAP)) * s, cw * s, CARD_H * s)


static func panel_rect(cx: float, s: float, w: float) -> Rect2:
	var x := cx / s - w * 0.5 + w * 0.66 + 16.0
	return Rect2(x * s, TOP * s, (w * 0.34 - 16.0) * s, (float(ROWS) * (CARD_H + GAP) - GAP) * s)


static func layout(hud: Hud, cx: float, s: float) -> void:
	var w := _w(hud, s)
	var n := PowerCatalog.CATS.size()
	var tw := (w - GAP * float(n - 1)) / float(n)
	for i in n:
		hud.buttons.append({"id": StringName("pw_tab_%d" % i), "rect": Rect2((cx / s - w * 0.5 + float(i) * (tw + GAP)) * s, 96.0 * s, tw * s, 68.0 * s), "label": PowerCatalog.CAT_NAMES[PowerCatalog.CATS[i]], "on": i == tab, "own": true})
	var list := PowerCatalog.in_cat(cat())
	for i in mini(list.size(), COLS * ROWS):
		hud.buttons.append({"id": StringName("pw_sel_" + String(list[i]["id"])), "rect": grid_rect(i, cx, s, w), "label": str(list[i]["name"]), "on": list[i]["id"] == sel, "own": true})
	var pr := panel_rect(cx, s, w)
	hud.buttons.append({"id": &"pw_try", "rect": Rect2(pr.position.x + 16.0 * s, pr.end.y - 92.0 * s, pr.size.x - 32.0 * s, 76.0 * s), "label": "TRY IT", "on": false, "own": true})
	var by := (TOP + float(ROWS) * (CARD_H + GAP) + 6.0) * s
	hud._add_card(&"pw_back", Rect2((cx / s - w * 0.5) * s, by, 240.0 * s, 68.0 * s), "BACK", &"back", "", false, UiUtil.AMBER)
	hud._add_card(&"pw_lesson", Rect2((cx / s - w * 0.5 + 256.0) * s, by, 420.0 * s, 68.0 * s), "FIRST LESSON", &"play", "Four moves, one minute")


static func draw(hud: Hud, c: Control, vp: Vector2, s: float, font: Font, cx: float) -> void:
	hud.header(c, vp, s, font, "HERO POWERS")
	var w := _w(hud, s)
	var col: Color = PowerCatalog.CAT_COLORS[cat()]
	for b: Dictionary in hud.buttons:
		var sid := String(b["id"])
		var r: Rect2 = b["rect"]
		var on: bool = b["on"]
		var hot: bool = hud._hover == b["id"]
		if sid.begins_with("pw_tab_"):
			var tc: Color = PowerCatalog.CAT_COLORS[PowerCatalog.CATS[sid.substr(7).to_int()]]
			UiKit.panel(c, r, s, tc, on or hot, 8.0, on)
			var tx := Tr.t(str(b["label"]))
			hud._text(c, font, Vector2(r.position.x, r.get_center().y + 8.0 * s), tx, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, UiUtil.fit_size(font, tx, r.size.x - 14.0 * s, int(22.0 * s)), Color(1, 1, 1, 1.0 if on else 0.75))
		elif sid.begins_with("pw_sel_"):
			var row := PowerCatalog.row(StringName(sid.substr(7)))
			UiKit.panel(c, r, s, col, on or hot, 9.0, on)
			var ir := r.size.y * 0.36
			PowerCatalog.draw_icon(c, row["icon"], Vector2(r.position.x + ir + 12.0 * s, r.get_center().y), ir, col.lerp(Color.WHITE, 0.55 if not on else 0.85))
			var x := r.position.x + ir * 2.0 + 20.0 * s
			var tw := r.end.x - x - 8.0 * s
			var lines := Hud._split_label(Tr.t(str(row["name"])))
			if UiUtil.fit_size(font, Tr.t(str(row["name"])), tw, int(20.0 * s)) >= int(19.0 * s) or lines[1] == "":
				lines = [Tr.t(str(row["name"])), ""] as Array[String]
			var fs := mini(UiUtil.fit_size(font, lines[0], tw, int(20.0 * s)), UiUtil.fit_size(font, lines[1], tw, int(20.0 * s)))
			var y := r.get_center().y + (7.0 * s if lines[1] == "" else -4.0 * s)
			hud._text(c, font, Vector2(x, y), lines[0], HORIZONTAL_ALIGNMENT_LEFT, tw, fs, Color(1, 1, 1, 0.97))
			if lines[1] != "":
				hud._text(c, font, Vector2(x, y + float(fs) * 1.2), lines[1], HORIZONTAL_ALIGNMENT_LEFT, tw, fs, Color(1, 1, 1, 0.97))
	var pr := panel_rect(cx, s, w)
	var it := PowerCatalog.row(sel)
	if it.is_empty():
		return
	UiKit.panel(c, pr, s, col, false, 14.0, true)
	var bob := sin(hud._t * 2.2) * 4.0 * s
	var mid := Vector2(pr.get_center().x, pr.position.y + 92.0 * s + bob)
	c.draw_circle(mid, 76.0 * s, Color(col, 0.12))
	c.draw_arc(mid, 76.0 * s, 0.0, TAU, 48, Color(col, 0.8), 3.0 * s)
	PowerCatalog.draw_icon(c, it["icon"], mid, 58.0 * s, col.lerp(Color.WHITE, 0.6))
	var nm := Tr.t(str(it["name"]))
	hud._text(c, font, Vector2(pr.position.x, pr.position.y + 206.0 * s), nm, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, UiUtil.fit_size(font, nm, pr.size.x - 28.0 * s, int(30.0 * s)), col.lerp(Color.WHITE, 0.4))
	var how := UiKit.wrap_text(hud, font, Tr.t(str(it["how"])), pr.size.x - 36.0 * s, int(21.0 * s), 5)
	for i in how.size():
		hud._text(c, font, Vector2(pr.position.x, pr.position.y + (242.0 + float(i) * 27.0) * s), how[i], HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, int(21.0 * s), Color(1, 1, 1, 0.95))
	for b: Dictionary in hud.buttons:
		if b["id"] == &"pw_try":
			var r: Rect2 = b["rect"]
			UiKit.button(hud, c, r, Tr.t("TRY IT"), UiUtil.MAGENTA if not leave_armed else UiUtil.AMBER, 2, s, font, 32.0)
			if leave_armed:
				hud._text(c, font, Vector2(pr.position.x, r.position.y - 12.0 * s), Tr.t("Your game is saved first. Tap again."), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, int(18.0 * s), Color(UiUtil.AMBER, 1.0))


## A press on one of the screen's buttons. True when it did something.
static func press(hud: Hud, sid: String) -> bool:
	if sid == "powers":
		if Game.state != &"menu" and Game.state != &"paused":
			return false
		hud.set(&"_powers_open", true)
		leave_armed = false
		Sfx.play(&"ui_confirm")
		return true
	if not bool(hud.get(&"_powers_open")):
		return false
	if sid.begins_with("pw_tab_"):
		tab = sid.substr(7).to_int()
		sel = PowerCatalog.in_cat(cat())[0]["id"]
		leave_armed = false
		Sfx.play(&"ui_tap")
		return true
	if sid.begins_with("pw_sel_"):
		sel = StringName(sid.substr(7))
		leave_armed = false
		Sfx.play(&"ui_tap")
		Haptics.play(&"ui")
		return true
	match sid:
		"pw_back":
			hud.set(&"_powers_open", false)
			Sfx.play(&"ui_back")
			return true
		"pw_try", "pw_lesson":
			if Game.state == &"paused" and not DemoMode.active and not leave_armed:
				leave_armed = true                             # the sandbox is the DEMO: a running game is saved and left
				Sfx.play(&"ui_tap")
				return true
			leave_armed = false
			hud.set(&"_powers_open", false)
			Sfx.play(&"ui_confirm")
			return PowerTry.open(sel if sid == "pw_try" else &"", sid == "pw_lesson")
	return false
