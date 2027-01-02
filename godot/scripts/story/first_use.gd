class_name FirstUse
extends Node
## Icon-based first-use prompts (child of Story: Game.story.first_use). Short imperative labels, one per mechanic, each shown once after its `ready` condition holds, then
## marked seen in Game.progress (cine_seen, id "hint_<id>"). A hint ends when its action is detected or after SHOW_TIME. Never while the tutorial is active.
## OPTIONS > HINTS (replay()) clears the seen marks. The HUD draws current() as a small plate with an icon glyph. Labels go through Tr.
## w137: on a phone every hint NAMES A BUTTON THAT IS ON SCREEN and the HUD rings it (`show`: the action of a row of TouchControls.BUTTONS, or &"stick" / &"minimap" /
## &"pause"; `btn`: the word the button wears, which the label must contain). The old labels named an AIM button the street does not have (FIRE aims), the four powers
## without the ABILITY wheel they live in, "TAKE COVER" for the CROUCH chip and the cut side missions; SWING, ZIP, WEAPON and MORE had no hint at all. The order is no longer
## strict: the first unseen hint whose condition holds is shown, so a hint that waits for a car or an enemy never holds back the ones after it (the queue used to stall).
## w137 (controls audit 8): SCOPE is the hint of the street AIM chip (a scoped weapon in hand, or AIM BUTTON ALWAYS): it waits for a frame that has that chip; the touch layer
## rings the button a hint names (button(), TouchControls.hint_action), the HUD rings what is not a button (the stick, the minimap, PAUSE).

signal shown(id: StringName)

const SHOW_TIME := 6.0
const GAP := 3.0                     ## seconds of quiet between two hints
const HINTS: Array[Dictionary] = [
	{"id": &"move", "kb": "MOVE WITH W A S D", "touch": "DRAG TO MOVE", "show": &"stick", "icon": &"disc", "col": Color(0.4, 0.9, 1.0)},
	{"id": &"aim", "kb": "HOLD RIGHT MOUSE TO AIM", "touch": "HOLD FIRE: IT AIMS FOR YOU", "show": &"fire", "btn": "FIRE", "icon": &"ring", "col": Color(1.0, 0.8, 0.3)},
	{"id": &"scope", "kb": "", "touch": "TAP AIM TO AIM", "show": &"aim", "btn": "AIM", "icon": &"ring", "col": Color(1.0, 0.8, 0.3)},       # w137 (controls): the AIM chip of a scoped weapon on the street
	{"id": &"weapon", "kb": "PRESS %s TO SWITCH WEAPON", "key": &"swap", "touch": "TAP WEAPON TO SWITCH GUNS", "show": &"swap", "btn": "WEAPON", "icon": &"diamond", "col": Color(1.0, 0.8, 0.3)},
	{"id": &"swing", "kb": "", "touch": "HOLD SWING NEAR A BUILDING", "show": &"snake", "btn": "SWING", "icon": &"star", "col": Color(0.6, 1.0, 0.7)},
	{"id": &"zip", "kb": "", "touch": "LOOK AT A LEDGE AND TAP ZIP", "show": &"snake_zip", "btn": "ZIP", "icon": &"diamond", "col": Color(0.6, 1.0, 0.7)},
	{"id": &"teleport", "kb": "HOLD Q TO QUANTUM TELEPORT", "touch": "ABILITY: QUANTUM TELEPORT", "show": &"ability", "btn": "ABILITY", "icon": &"diamond", "col": Color(0.5, 0.8, 1.0)},
	{"id": &"vehicle", "kb": "PRESS F TO ENTER", "touch": "TAP ENTER NEAR A CAR", "show": &"interact", "btn": "ENTER", "icon": &"disc", "col": Color(1.0, 0.8, 0.3)},
	{"id": &"cover", "kb": "CROUCH BEHIND COVER", "touch": "TAP CROUCH TO TAKE COVER", "show": &"crouch", "btn": "CROUCH", "icon": &"ring", "col": Color(0.8, 0.8, 0.9)},
	{"id": &"map", "kb": "PRESS M FOR MAP", "touch": "TAP THE MINIMAP FOR THE MAP", "show": &"minimap", "icon": &"diamond", "col": Color(0.4, 0.9, 1.0)},
	{"id": &"entangle", "kb": "PRESS E TO ENTANGLE", "touch": "ABILITY: ENTANGLE", "show": &"ability", "btn": "ABILITY", "icon": &"star", "col": Color(1.0, 0.5, 0.9)},
	{"id": &"superposition", "kb": "PRESS R FOR SUPERPOSITION", "touch": "ABILITY: SUPERPOSITION", "show": &"ability", "btn": "ABILITY", "icon": &"diamond", "col": Color(0.7, 1.0, 0.7)},
	{"id": &"collapse", "kb": "PRESS C TO COLLAPSE", "touch": "ABILITY: COLLAPSE", "show": &"ability", "btn": "ABILITY", "icon": &"star", "col": Color(1.0, 0.6, 0.3)},
	{"id": &"more", "kb": "", "touch": "MORE: MELEE, THROW, CALL CAR", "show": &"more", "btn": "MORE", "icon": &"ring", "col": Color(0.8, 0.8, 0.9)},
	{"id": &"side", "kb": "ESC, THEN MISSIONS", "touch": "PAUSE, THEN MISSIONS", "show": &"pause", "icon": &"star", "col": Color(1.0, 0.8, 0.3)},
]

var force := false                   ## run under Game.autostart (tests)
var touch_override := -1             ## -1 auto, 0 keyboard, 1 touch (tests)
var enabled := true
var cur := -1                        ## index into HINTS of the hint on screen, -1 none
var age := 0.0                       ## seconds the current hint has been up
var _quiet := 2.0
var _play := 0.0
var _weapon0: StringName = &""       ## the weapon in hand when the WEAPON hint came up


func _ready() -> void:
	Game.new_game.connect(_reset)


static func seen_id(id: StringName) -> StringName:
	return StringName("hint_" + str(id))


func is_seen(id: StringName) -> bool:
	var prog := Game.progress as Progress
	return prog != null and prog.cine_seen.has(seen_id(id))


func use_touch() -> bool:
	if touch_override >= 0:
		return touch_override == 1
	return Game.force_touch or DisplayServer.is_touchscreen_available()


func current() -> Dictionary:
	return hint(cur) if cur >= 0 else {}


## w150: what the SIMPLE touch layout says instead (its buttons are TELEPORT and POWERS).
const SIMPLE := {
	&"teleport": {"touch": "TAP TELEPORT: YOU ARE THERE", "show": &"teleport_now", "btn": "TELEPORT"},
	&"entangle": {"touch": "POWERS: ENTANGLE", "btn": "POWERS"},
	&"superposition": {"touch": "POWERS: SUPERPOSITION", "btn": "POWERS"},
	&"collapse": {"touch": "POWERS: COLLAPSE", "btn": "POWERS"},
}


## Row `i` of HINTS as the touch layout in use needs it.
static func hint(i: int) -> Dictionary:
	var h := HINTS[i]
	if not TouchControls.simple() or not SIMPLE.has(h["id"]):
		return h
	var out := h.duplicate()
	out.merge(SIMPLE[h["id"]], true)
	return out


## The label of the hint on screen for the current input method ("" none).
func label() -> String:
	if cur < 0:
		return ""
	return label_of(cur)


## The label of hint `i` for the current input method, translated; a keyboard label with %s carries the key the action is bound to now.
func label_of(i: int) -> String:
	var h := hint(i)
	if use_touch():
		return Tr.t(str(h["touch"]))
	var kb := Tr.t(str(h["kb"]))
	if kb.contains("%s"):
		kb = kb % ControlMap.key_label(ControlMap.key_of(h.get("key", &"")))
	return kb


## Wave 137 (controls audit 8): the action of the touch button the hint on screen names (&"" none, not on touch, or a target that is not a button). TouchControls rings that
## button while the hint is up; tests/test_w137_touch_hints.gd holds every touch line to the labels that are really on the screen.
func button() -> StringName:
	if cur < 0 or not use_touch():
		return &""
	var show: StringName = hint(cur).get("show", &"")
	return &"" if show in [&"stick", &"minimap", &"pause"] else show


## The touch controls of the HUD (null on a desktop without them, and in the unit tests).
func touch_controls() -> TouchControls:
	var hud := get_tree().get_first_node_in_group(&"hud") if is_inside_tree() else null
	var tc: TouchControls = (hud as Hud).touch if hud is Hud else null
	return tc if tc != null and tc.controls_on else null


## What hint `i` points at on a phone: {} nothing on screen now, else {"centre": Vector2, "r": float (canvas px)}. The HUD rings it.
func target(i := -2) -> Dictionary:
	if i == -2:
		i = cur
	var tc := touch_controls()
	if i < 0 or tc == null:
		return {}
	var show: StringName = hint(i).get("show", &"")
	var vp := tc.get_viewport().get_visible_rect().size
	var s := TouchControls.touch_scale(vp)
	match show:
		&"stick":
			return {"centre": Vector2(vp.x - 190.0 * s - UiUtil.insets(vp).y if UiSettings.s_left_hand else 190.0 * s + UiUtil.insets(vp).x, vp.y - 170.0 * s - UiUtil.insets_v(vp).y), "r": TouchControls.STICK_RADIUS * s}
		&"pause":
			return {"centre": TouchControls.pause_at(vp), "r": TouchControls.PAUSE_R * s}
		&"minimap":
			var mm: Rect2 = tc._minimap_rect()
			return {"centre": mm.get_center(), "r": mm.size.x * 0.56} if mm.has_area() else {}
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == show and tc.button_visible(b):
			return {"centre": TouchControls.centre_at(b, vp), "r": tc.draw_radius(b)}
	return {}


## Clears every seen mark so all prompts show again (OPTIONS).
func replay() -> void:
	var prog := Game.progress as Progress
	if prog != null:
		for h in HINTS:
			prog.cine_seen.erase(seen_id(h["id"]))
		prog.call(&"_autosave")
	cur = -1
	_quiet = 2.0


func _reset() -> void:
	cur = -1
	_quiet = 2.0
	_play = 0.0


func _physics_process(delta: float) -> void:
	if Game.is_playing():
		tick(delta)


func _active_tutorial() -> bool:
	var st := Game.story
	var t: Variant = st.get(&"tutorial") if is_instance_valid(st) else null
	return t != null and (t as Object).get(&"active") == true


## Polls the player (physics process while playing; tests call it directly).
func tick(delta: float) -> void:
	var p := Game.player
	var prog := Game.progress as Progress
	if not enabled or prog == null or not is_instance_valid(p) or (Game.autostart and not force) or _active_tutorial() or PowerTry.up():       # w150: one teacher at a time
		return
	_play += delta
	if cur >= 0:
		age += delta
		if _done(HINTS[cur]["id"], p) or age >= SHOW_TIME:
			prog.mark_cine(seen_id(HINTS[cur]["id"]))
			cur = -1
			_quiet = GAP
		return
	_quiet -= delta
	if _quiet > 0.0:
		return
	for i in HINTS.size():
		var id: StringName = HINTS[i]["id"]
		if is_seen(id) or not _usable(i) or not _is_ready(id, p):
			continue                   # w137: a hint that waits (no car near, no enemy yet, its button not on screen) never holds back the ones after it
		cur = i
		age = 0.0
		var w: Variant = p.get("weapon")
		_weapon0 = WeaponDefs.last_used if w != null else &""
		shown.emit(id)
		return


## False for a hint the current input method has no words for, or (on a phone) whose button is not on screen right now.
func _usable(i: int) -> bool:
	var h := hint(i)
	if str(h["touch" if use_touch() else "kb"]) == "":
		return false
	if use_touch() and touch_controls() != null and h.has("show"):
		return not target(i).is_empty()
	return true


func _q(p: Node) -> Object:
	var q: Variant = p.get("quantum")
	return q as Object if q != null else null


func _is_ready(id: StringName, p: Node) -> bool:
	match id:
		&"move", &"aim":
			return true
		&"scope":
			return use_touch() and TouchControls.aim_shown          # on a phone the hint waits for a frame that HAS an AIM button (a scoped weapon in hand, AIM BUTTON ALWAYS)
		&"teleport":
			return _q(p) != null
		&"entangle", &"superposition":
			return _q(p) != null and is_seen(&"teleport")
		&"collapse":
			return _q(p) != null and _play > 40.0
		&"weapon":
			return _play > 8.0 and p.get("weapon") != null
		&"swing", &"zip":
			var sn: Variant = p.get("snake")
			return sn is SnakeTraversal and (sn as SnakeTraversal).button_shown()
		&"more":
			return _play > 45.0
		&"cover":
			return not get_tree().get_nodes_in_group(&"enemy").is_empty()
		&"vehicle":
			return p.get("vehicle") == null and _starter_dist(p) < 25
		&"map":
			return _play > 30.0
		&"side":
			return _play > 60.0 and MissionBoardScreen.board() != null
	return false


func _starter_dist(p: Node) -> int:
	var v := Game.vehicles
	if not is_instance_valid(v):
		return 999
	var s: Variant = v.get("starter")
	if s is Node3D and is_instance_valid(s):
		return int((s as Node3D).global_position.distance_to((p as Node3D).global_position))
	return 999


func _done(id: StringName, p: Node) -> bool:
	var q := _q(p)
	match id:
		&"move":
			return (p as Node3D).global_position.distance_to(_pos0(p)) > 3.0
		&"aim":
			return p.get("aiming") == true or (use_touch() and age > 0.5 and Input.is_action_pressed(&"fire"))
		&"scope":
			return p.get("aiming") == true
		&"weapon":
			return age > 0.5 and _weapon0 != &"" and WeaponDefs.last_used != _weapon0
		&"swing", &"zip":
			var sn: Variant = p.get("snake")
			return sn is SnakeTraversal and (sn as SnakeTraversal).mode != SnakeTraversal.Mode.NONE
		&"more":
			var tc := touch_controls()
			return tc != null and tc.more_open
		&"map":
			return MapScreen.up
		&"teleport":
			return q != null and (q.get("aiming") == true or q.get("last_fix") != "" or (p is Player and (p as Player).quick_blink.count > 0))
		&"entangle":
			return q != null and not (q.get("links") as Array).is_empty()
		&"superposition":
			return q != null and q.get("clone") != null
		&"collapse":
			return q != null and float(q.get("collapse_fx")) > 0.0
		&"cover":
			var c: Variant = p.get("cover")
			return c != null and ((c as Object).get("in_cover") == true or (c as Object).get("crouching") == true)
		&"vehicle":
			return p.get("vehicle") != null
	return false


var _p0 := Vector3.ZERO
var _p0_set := false


func _pos0(p: Node) -> Vector3:
	if not _p0_set or age < 0.02:
		_p0 = (p as Node3D).global_position
		_p0_set = true
	return _p0
