class_name PowerCatalog
extends RefCounted
## Wave 150: every move and power of the hero in one list: what the HERO POWERS screen shows (scripts/ui/powers_screen.gd), what the POWERS wheel offers and what TRY IT sets up
## (scripts/demo/power_try.gd). A new move needs a row here and nothing else. Pictures: assets/ui/power_icons.png (own work, art_sources/power_icons), the snake powers use SnakeIcons.
## Row: id, cat, name, icon, how (ONE plain line: how to do it by touch), place (where TRY IT puts him: street, roof, air, wall, range), act (what a pick on the wheel does, "" = not on the wheel).

const ICONS: Array[StringName] = [&"teleport", &"far", &"marker", &"run", &"jump", &"djump", &"superjump", &"glide", &"burst", &"swing", &"zip", &"wallrun", &"climb", &"fly", &"slam", &"slide", &"vault",
	&"dodge", &"grab", &"punch", &"blast", &"web", &"pull", &"net", &"sshield", &"powers", &"bombs", &"superpose", &"entangle", &"collapse", &"shield", &"slip", &"arc", &"pulse", &"phase", &"ult", &"crouch",
	&"takedown", &"wheel", &"throw", &"gadget", &"aim", &"sv_grab", &"sv_disarm", &"sv_yank", &"sv_lash", &"sv_decoy", &"sv_trap", &"sv_guard", &"sb_coil", &"sb_swarm", &"sb_flare", &"sb_freeze",
	&"sb_seeker", &"sb_chain", &"sb_cluster", &"sb_constrict", &"sb_burrow", &"sb_gravity", &"sb_storm", &"sb_mega"]
const ATLAS := "res://assets/ui/power_icons.png"
const CELL := 128.0
const COLS := 8

const CATS: Array[StringName] = [&"move", &"air", &"quantum", &"snake", &"bomb", &"fight"]
const CAT_NAMES := {&"move": "MOVES", &"air": "IN THE AIR", &"quantum": "QUANTUM", &"snake": "SNAKES", &"bomb": "BOMBS", &"fight": "FIGHT"}
const CAT_COLORS := {&"move": Color(0.35, 0.95, 1.0), &"air": Color(0.55, 0.8, 1.0), &"quantum": Color(0.95, 0.45, 1.0), &"snake": Color(0.45, 1.0, 0.5), &"bomb": Color(1.0, 0.72, 0.25), &"fight": Color(1.0, 0.45, 0.4)}

const ROWS: Array[Dictionary] = [
	{"id": &"blink", "cat": &"move", "name": "TELEPORT", "icon": &"teleport", "how": "Tap TELEPORT. You are there at once, where you run or look.", "place": &"street"},
	{"id": &"blink_far", "cat": &"move", "name": "FAR TELEPORT", "icon": &"far", "how": "Hold TELEPORT, drag to aim, let go to go.", "place": &"street"},
	{"id": &"blink_roof", "cat": &"move", "name": "WALL TO ROOF", "icon": &"teleport", "how": "Run at a wall and tap TELEPORT. You go up it.", "place": &"wall"},
	{"id": &"marker", "cat": &"move", "name": "MARKER", "icon": &"marker", "how": "POWERS wheel: MARKER sets a point, MARKER again brings you back to it.", "place": &"street", "act": &"blink"},
	{"id": &"sprint", "cat": &"move", "name": "SPRINT", "icon": &"run", "how": "Push the stick all the way.", "place": &"street"},
	{"id": &"jump", "cat": &"move", "name": "JUMP", "icon": &"jump", "how": "Tap JUMP.", "place": &"street"},
	{"id": &"super_jump", "cat": &"move", "name": "SUPER JUMP", "icon": &"superjump", "how": "Stand still and hold JUMP.", "place": &"street"},
	{"id": &"vault", "cat": &"move", "name": "VAULT AND CLIMB UP", "icon": &"vault", "how": "Run at a low wall or a ledge and tap JUMP.", "place": &"wall"},
	{"id": &"climb", "cat": &"move", "name": "WALL CLIMB", "icon": &"climb", "how": "Stand at a wall and tap CLIMB. The stick climbs, JUMP leaps off.", "place": &"wall"},
	{"id": &"wall_run", "cat": &"move", "name": "WALL RUN", "icon": &"wallrun", "how": "Jump at a wall with the stick held. JUMP kicks off it.", "place": &"wall"},
	{"id": &"crouch", "cat": &"move", "name": "CROUCH AND COVER", "icon": &"crouch", "how": "Hold CROUCH. Beside a wall it is cover.", "place": &"street"},
	{"id": &"slide", "cat": &"move", "name": "SLIDE", "icon": &"slide", "how": "Sprint, then tap CROUCH.", "place": &"street"},
	{"id": &"phase", "cat": &"move", "name": "THROUGH THIN WALLS", "icon": &"phase", "how": "For a second after a teleport, fences and thin walls let you through.", "place": &"street"},
	{"id": &"double_jump", "cat": &"air", "name": "DOUBLE JUMP", "icon": &"djump", "how": "Tap JUMP again on the way up.", "place": &"street"},
	{"id": &"burst", "cat": &"air", "name": "AIR DASH", "icon": &"burst", "how": "Tap JUMP again on the way down.", "place": &"roof"},
	{"id": &"glide", "cat": &"air", "name": "GLIDE", "icon": &"glide", "how": "Hold JUMP while you fall.", "place": &"roof"},
	{"id": &"swing", "cat": &"air", "name": "SWING", "icon": &"swing", "how": "Hold SWING, let go at the top. Hold it again for the next rope.", "place": &"roof"},
	{"id": &"zip", "cat": &"air", "name": "ZIP LINE", "icon": &"zip", "how": "Look at a roof or a ledge and tap ZIP.", "place": &"street", "act": &"snake_zip"},
	{"id": &"fly", "cat": &"air", "name": "FLY", "icon": &"fly", "how": "Tap FLY in the air, or take it from the POWERS wheel. Hold BOOST for speed.", "place": &"roof", "act": &"fly"},
	{"id": &"roll", "cat": &"air", "name": "BARREL ROLL", "icon": &"dodge", "how": "In flight flick the stick left or right twice.", "place": &"air"},
	{"id": &"air_blink", "cat": &"air", "name": "AIR TELEPORT", "icon": &"teleport", "how": "Tap TELEPORT in a jump, a swing or a flight. You keep your speed.", "place": &"roof"},
	{"id": &"slam", "cat": &"air", "name": "GROUND SLAM", "icon": &"slam", "how": "Tap SLAM in the air. Everyone below is thrown.", "place": &"roof"},
	{"id": &"superpose", "cat": &"quantum", "name": "SUPERPOSITION", "icon": &"superpose", "how": "POWERS wheel. Leaves a copy they shoot at. Again: it blows up.", "place": &"range", "act": &"superpose"},
	{"id": &"entangle", "cat": &"quantum", "name": "ENTANGLE", "icon": &"entangle", "how": "Aim at an enemy, POWERS wheel. Two enemies share all damage.", "place": &"range", "act": &"entangle"},
	{"id": &"collapse", "cat": &"quantum", "name": "COLLAPSE", "icon": &"collapse", "how": "POWERS wheel. A wave that stops everyone near you.", "place": &"range", "act": &"collapse"},
	{"id": &"shield", "cat": &"quantum", "name": "PHASE SHIELD", "icon": &"shield", "how": "POWERS wheel. A wall in front of you that throws shots back.", "place": &"range", "act": &"shield"},
	{"id": &"slip", "cat": &"quantum", "name": "TIME SLIP", "icon": &"slip", "how": "POWERS wheel. Everyone near you is slow, you are not.", "place": &"range", "act": &"slip"},
	{"id": &"arc", "cat": &"quantum", "name": "ARC", "icon": &"arc", "how": "POWERS wheel. You strike from enemy to enemy and come back.", "place": &"range", "act": &"arc"},
	{"id": &"pulse", "cat": &"quantum", "name": "PULSE", "icon": &"pulse", "how": "Tap PULSE when it shows. It breaks domes and throws shots back.", "place": &"range", "act": &"pulse"},
	{"id": &"blast", "cat": &"snake", "name": "SNAKE BLAST", "icon": &"blast", "how": "Tap BLAST in a fight, or take it from the POWERS wheel.", "place": &"range", "act": &"blast"},
	{"id": &"species", "cat": &"snake", "name": "SNAKE TYPE", "icon": &"powers", "how": "POWERS wheel, the inner ring: eight types, one slide.", "place": &"range"},
	{"id": &"sv_web", "cat": &"snake", "name": "WEB SHOT", "icon": &"web", "how": "POWERS wheel: WEB. It sticks to walls, streets and enemies.", "place": &"range", "act": &"sv_web"},
	{"id": &"sv_pull", "cat": &"snake", "name": "SNAKE PULL", "icon": &"pull", "how": "Aim at an enemy or a car, POWERS wheel: PULL.", "place": &"range", "act": &"snake_pull"},
	{"id": &"sv_net", "cat": &"snake", "name": "SNAKE NET", "icon": &"net", "how": "POWERS wheel: NET. Everyone in it is stuck and drops the gun.", "place": &"range", "act": &"snake_net"},
	{"id": &"sv_shield", "cat": &"snake", "name": "SNAKE SHIELD", "icon": &"sshield", "how": "POWERS wheel: SNAKE SHIELD. Three snakes circle you.", "place": &"range", "act": &"snake_shield"},
	{"id": &"sv_grab", "cat": &"snake", "name": "SNAKE GRAB", "icon": &"sv_grab", "how": "Wheel, MORE SNAKES: GRAB. Hold FIRE to lift, let go to throw.", "place": &"range", "act": &"sv_grab"},
	{"id": &"sv_disarm", "cat": &"snake", "name": "DISARM", "icon": &"sv_disarm", "how": "Aim at a gunman. Wheel, MORE SNAKES: DISARM.", "place": &"range", "act": &"sv_disarm"},
	{"id": &"sv_yank", "cat": &"snake", "name": "YANK COVER", "icon": &"sv_yank", "how": "Aim at his cover. Wheel, MORE SNAKES: YANK.", "place": &"range", "act": &"sv_yank"},
	{"id": &"sv_lash", "cat": &"snake", "name": "SNAKE LASH", "icon": &"sv_lash", "how": "Wheel, MORE SNAKES: LASH. Then hold FIRE close to them.", "place": &"range", "act": &"sv_lash"},
	{"id": &"sv_decoy", "cat": &"snake", "name": "SNAKE DECOY", "icon": &"sv_decoy", "how": "Wheel, MORE SNAKES: DECOY. They shoot at it.", "place": &"range", "act": &"sv_decoy"},
	{"id": &"sv_trap", "cat": &"snake", "name": "SNAKE TRAP", "icon": &"sv_trap", "how": "Wheel, MORE SNAKES: TRAP. It waits on the ground.", "place": &"range", "act": &"sv_trap"},
	{"id": &"sv_guard", "cat": &"snake", "name": "SNAKE GUARD", "icon": &"sv_guard", "how": "Wheel, MORE SNAKES: GUARD. Three snakes fight for you.", "place": &"range", "act": &"sv_guard"},
	{"id": &"sb_coil", "cat": &"bomb", "name": "COIL BOMB", "icon": &"sb_coil", "how": "Wheel, BOMBS: COIL. Wraps and crushes.", "place": &"range", "act": &"sb_coil"},
	{"id": &"sb_swarm", "cat": &"bomb", "name": "SWARM BOMB", "icon": &"sb_swarm", "how": "Wheel, BOMBS: SWARM. Ten snakes hunt.", "place": &"range", "act": &"sb_swarm"},
	{"id": &"sb_flare", "cat": &"bomb", "name": "FLARE SERPENT", "icon": &"sb_flare", "how": "Wheel, BOMBS: FLARE. Blinds and marks them.", "place": &"range", "act": &"sb_flare"},
	{"id": &"sb_freeze", "cat": &"bomb", "name": "FREEZING VIPER", "icon": &"sb_freeze", "how": "Wheel, BOMBS: FREEZE. Five seconds of ice.", "place": &"range", "act": &"sb_freeze"},
	{"id": &"sb_seeker", "cat": &"bomb", "name": "SEEKER SNAKE", "icon": &"sb_seeker", "how": "Wheel, BOMBS: SEEKER. It finds them behind cover.", "place": &"range", "act": &"sb_seeker"},
	{"id": &"sb_chain", "cat": &"bomb", "name": "CHAIN BOMB", "icon": &"sb_chain", "how": "Wheel, BOMBS: CHAIN. Jumps from one to the next.", "place": &"range", "act": &"sb_chain"},
	{"id": &"sb_cluster", "cat": &"bomb", "name": "CLUSTER BOMB", "icon": &"sb_cluster", "how": "Wheel, BOMBS: CLUSTER. Five bursts in a ring.", "place": &"range", "act": &"sb_cluster"},
	{"id": &"sb_constrict", "cat": &"bomb", "name": "CONSTRICTOR MINE", "icon": &"sb_constrict", "how": "Wheel, BOMBS: MINE. It springs on the first foot.", "place": &"range", "act": &"sb_constrict"},
	{"id": &"sb_burrow", "cat": &"bomb", "name": "BURROWER", "icon": &"sb_burrow", "how": "Wheel, BOMBS: BURROW. Under a car and up.", "place": &"range", "act": &"sb_burrow"},
	{"id": &"sb_gravity", "cat": &"bomb", "name": "GRAVITY SNAKE", "icon": &"sb_gravity", "how": "Wheel, BOMBS: GRAVITY. Pulls them into one knot.", "place": &"range", "act": &"sb_gravity"},
	{"id": &"sb_storm", "cat": &"bomb", "name": "STORM COBRA", "icon": &"sb_storm", "how": "Wheel, BOMBS: STORM. Lightning at everyone near.", "place": &"range", "act": &"sb_storm"},
	{"id": &"sb_mega", "cat": &"bomb", "name": "MEGA PYTHON", "icon": &"sb_mega", "how": "Wheel, BOMBS: MEGA. The whole street goes down.", "place": &"range", "act": &"sb_mega"},
	{"id": &"fire", "cat": &"fight", "name": "SHOOT", "icon": &"aim", "how": "Hold FIRE. It aims for you. Hold WEAPON for your guns.", "place": &"range"},
	{"id": &"melee", "cat": &"fight", "name": "MELEE", "icon": &"punch", "how": "MORE, then MELEE. Three blows and a finisher.", "place": &"range", "act": &"melee"},
	{"id": &"takedown", "cat": &"fight", "name": "TAKEDOWN", "icon": &"takedown", "how": "Stand behind an enemy and tap TAKEDOWN.", "place": &"range"},
	{"id": &"warp_grab", "cat": &"fight", "name": "WARP GRAB", "icon": &"grab", "how": "Hold GRAB at an enemy or a car. Let go to throw it.", "place": &"range"},
	{"id": &"throw", "cat": &"fight", "name": "GRENADES", "icon": &"throw", "how": "MORE, then THROW.", "place": &"range", "act": &"throw_item"},
	{"id": &"gadget", "cat": &"fight", "name": "GADGET", "icon": &"gadget", "how": "MORE, then GADGET. Pick it in GEAR.", "place": &"range", "act": &"gadget"},
	{"id": &"ult", "cat": &"fight", "name": "ULTIMATE", "icon": &"ult", "how": "MORE, then ULT, or take it from the POWERS wheel.", "place": &"range", "act": &"ultimate"},
]

static var _by_id := {}
static var _tex: Texture2D


static func row(id: StringName) -> Dictionary:
	if _by_id.is_empty():
		for r in ROWS:
			_by_id[r["id"]] = r
	return _by_id.get(id, {})


static func in_cat(cat: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in ROWS:
		if r["cat"] == cat:
			out.append(r)
	return out


static func atlas() -> Texture2D:
	if _tex == null and ResourceLoader.exists(ATLAS):
		_tex = load(ATLAS) as Texture2D
	return _tex


static func has_icon(id: StringName) -> bool:
	return ICONS.has(id) or SnakeIcons.handles(id)


## The picture `icon` centred on `c`, `r` = half its side.
static func draw_icon(ci: CanvasItem, icon: StringName, c: Vector2, r: float, col: Color) -> void:
	var i := ICONS.find(icon)
	if i < 0:
		if SnakeIcons.handles(icon):
			SnakeIcons.draw(ci, icon, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), col)
		return
	var t := atlas()
	if t != null:
		ci.draw_texture_rect_region(t, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(Vector2(i % COLS, i / COLS) * CELL, Vector2(CELL, CELL)), col)


# ---------------------------------------------------------------------------------------------------------------------
# the POWERS wheel
# ---------------------------------------------------------------------------------------------------------------------

## The outer ring, clockwise from the top. `verbs` and `bombs` open a ring of their own under the same finger.
const WHEEL: Array[StringName] = [&"fly", &"zip", &"blast", &"sv_web", &"sv_pull", &"sv_net", &"sv_shield", &"verbs", &"bombs", &"ult", &"superpose", &"entangle", &"collapse", &"shield", &"slip", &"arc", &"marker"]
const SHORT := {&"superpose": "SUPERPOSE", &"sv_shield": "SNAKE SHIELD", &"shield": "PHASE SHIELD", &"sv_pull": "PULL", &"sv_net": "NET", &"sv_web": "WEB", &"zip": "ZIP", &"blast": "BLAST", &"ult": "ULTIMATE",
	&"verbs": "MORE SNAKES", &"bombs": "BOMBS"}
## Snake powers that are held: a pick puts them in the hand (FIRE casts), the others are cast at once.
const HELD: Array[StringName] = [&"sv_grab", &"sv_lash"]


static func _state(id: StringName) -> Dictionary:
	var p := Game.player as Player if is_instance_valid(Game.player) else null
	if p == null:
		return {"ready": false, "active": false, "cd": 0.0}
	var sn := p.snake
	match id:
		&"fly":
			return {"ready": SnakePower.flight_unlocked() and sn != null and sn.button_shown(), "active": sn != null and sn.mode == SnakeTraversal.Mode.FLY, "cd": 0.0}
		&"zip":
			return {"ready": sn != null and sn.button_shown(), "active": false, "cd": clampf(sn.zip_cd, 0.0, 1.0) if sn != null else 0.0}
		&"blast":
			var sb := SnakeBlasts.instance
			return {"ready": is_instance_valid(sb) and sb.charges > 0, "active": false, "cd": 0.0}
		&"ult":
			return {"ready": BlastOps.ultimates_open(), "active": false, "cd": 0.0}
		&"marker":
			return UiUtil.ability_state(p, UiUtil.ABILITIES[0])
		&"superpose":
			return UiUtil.ability_state(p, UiUtil.ABILITIES[2])
		&"entangle":
			return UiUtil.ability_state(p, UiUtil.ABILITIES[1])
		&"collapse":
			return UiUtil.ability_state(p, UiUtil.ABILITIES[3])
		&"shield", &"slip", &"arc":
			return p.qverbs.ui_state(id) if p.qverbs != null else {"ready": false, "active": false, "cd": 0.0}
		&"verbs", &"bombs":
			return {"ready": true, "active": false, "cd": 0.0}
	if SnakeRows.has(id):
		var war := SnakeWar.instance if is_instance_valid(SnakeWar.instance) else null
		if war == null:
			return {"ready": false, "active": false, "cd": 0.0}
		return {"ready": SnakeRows.unlocked(id) and war.cd_left(id) <= 0.0 and (SnakePower.unlimited() or war.energy() >= war.cost_of(id)), "active": war.armed == id, "cd": war.cd_fraction(id)}
	return {"ready": true, "active": false, "cd": 0.0}


static func _item(id: StringName) -> Dictionary:
	var r := row(id)
	var st := _state(id)
	var icon: StringName = r.get("icon", id)
	if id == &"verbs":
		icon = &"powers"
	elif id == &"bombs":
		icon = &"bombs"
	var nm := String(SHORT.get(id, r.get("name", "")))
	if SnakeRows.has(id) and not SHORT.has(id):
		nm = SnakeUi.short_name(id)
	return {"id": id, "ring": 1, "icon": icon, "label": nm, "how": String(r.get("how", "Ten snake powers" if id == &"verbs" else "Twelve snake bombs")), "ready": bool(st["ready"]), "active": bool(st["active"]), "cd": float(st["cd"]),
			"current": false, "color": CAT_COLORS.get(r.get("cat", &"snake" if id == &"verbs" else &"bomb"), UiUtil.CYAN), "opens": id == &"verbs" or id == &"bombs"}


## The discs: the outer ring (`page`: &"" the powers, &"verbs" the snake powers, &"bombs" the bombs), then the eight snake types on the inner ring.
static func wheel_items(page: StringName = &"") -> Array:
	var out: Array = []
	var ids: Array[StringName] = WHEEL
	if page == &"verbs":
		ids = SnakeUi.ids_of(SnakeUi.TAB_VERBS)
	elif page == &"bombs":
		ids = SnakeUi.ids_of(SnakeUi.TAB_BOMBS)
	for id: StringName in ids:
		out.append(_item(id))
	for s: Dictionary in SnakeBlasts.ring_items():
		s["ring"] = 0
		s["icon"] = &"powers"
		s["how"] = "Your snakes, nets, ropes and bullets become this type"
		s["type"] = &"species"
		if not s.has("color"):
			s["color"] = SnakeBlasts.color_of(s["id"])
		out.append(s)
	return out


## What a pick does: {"press": action} to hold for a moment, {"page": ring to open}, {} when it is done.
static func pick(id: StringName) -> Dictionary:
	if id == &"verbs" or id == &"bombs":
		return {"page": id}
	if SnakeBlasts.ROWS.has(id):
		if is_instance_valid(SnakeBlasts.instance):
			SnakeBlasts.instance.select(id)
		return {}
	if id == &"blast":
		if is_instance_valid(SnakeBlasts.instance):
			SnakeBlasts.instance.throw()
		return {}
	if SnakeRows.has(id):
		var war := SnakeWar.of()
		if war == null:
			return {}
		if HELD.has(id):
			war.arm(id)
		else:
			war.cast(id)
		return {}
	var act: StringName = row(id).get("act", &"")
	return {"press": act} if act != &"" else {}
