extends RefCounted
## w144-polish: the GOALS list of the map (score_w143 gap 3: "add a real map of goals, and the first-hour flow a store reviewer sees"). Pure data, no nodes: MapScreen draws it
## as the GOALS panel (a GOALS button in the map's right column, a finger opens it; a tap on a row routes the GPS there and closes the panel).
## Rows, in order:
##   NOW          what to do right now: the campaign step, else the side contract, else the Mission Board / core line (the same words the pause screen says), routed to MapRoute.goal
##   JOB          the Mission Board offers that wait on the map (at most MAX_JOBS), each routed to its pin
##   FIRST STEPS  the first-hour checklist (FIRST_STEPS): each has a done test on the save and, where a place fits, the nearest map marker of its kind as the target
## Every row: {id, group, text, done, pos (Vector3.INF = no place), kind (map marker kind for the icon colour)}.
## Progress of steps that the save has no field for (drove a car, opened the goals) is kept as Progress.cine_seen marks ("goal_<id>"), saved with the rest.

const MAX_JOBS := 3
## w145: PLACE rows, the nearest map marker of each kind (a tap routes the GPS there). The list was cut at 12 rows on a phone; it scrolls by a finger now (MapScreen.goals_scroll).
const PLACES: Array[Array] = [[&"garage", "NEAREST GARAGE"], [&"weapon", "NEAREST WEAPON SHOP"], [&"shop", "NEAREST SHOP"], [&"armour", "NEAREST TANK OR AIRCRAFT"], [&"home", "NEAREST SAFEHOUSE"],
	[&"interior", "NEAREST INTERIOR"], [&"site", "NEAREST SITE"]]
static var places_on := true                ## false = the wave 144 list (tests/test_w145_wide.gd)
const FIRST_STEPS: Array[Dictionary] = [
	{"id": &"training", "text": "FINISH TRAINING: MOVE, LOOK, SHOOT", "kind": &"mission"},
	{"id": &"job", "text": "TAKE A JOB FROM THE MISSION BOARD", "kind": &"side"},
	{"id": &"drive", "text": "ENTER A CAR AND DRIVE", "kind": &"garage"},
	{"id": &"kills", "text": "DROP 10 VAEL", "kind": &"mission"},
	{"id": &"credits", "text": "EARN 1000 CREDITS", "kind": &"job"},
	{"id": &"shop", "text": "VISIT A SHOP", "kind": &"shop"},
	{"id": &"chart", "text": "CHART A QUARTER OF THE CITY", "kind": &"items"},
	{"id": &"safehouse", "text": "OWN A SAFEHOUSE", "kind": &"home"},
]
const KILLS_NEED := 10
const CREDITS_NEED := 1000
const CHART_NEED := 0.25
const SHOP_NEAR := 9.0                 ## metres from a shop door that count as a visit


## The mark a step without a save field keeps in Progress.cine_seen.
static func mark_id(step: StringName) -> StringName:
	return StringName("goal_%s" % step)


static func _prog() -> Progress:
	return Game.progress as Progress


static func _seen(step: StringName) -> bool:
	var p := _prog()
	return p != null and p.cine_seen.has(mark_id(step))


## Records a step the save has no field for (once; Progress autosaves it).
static func mark(step: StringName) -> bool:
	var p := _prog()
	return p != null and p.mark_cine(mark_id(step))


static func _board() -> MissionBoard:
	var m: Node = Game.missions if is_instance_valid(Game.missions) else null
	var bd: Variant = m.get("board") if m != null else null
	return bd as MissionBoard if bd is MissionBoard else null


## Done test of one first step.
static func step_done(step: StringName, map: Object = null) -> bool:
	var p := _prog()
	if p == null:
		return false
	match step:
		&"training":
			return p.tutorial_done or _job_done(p) or _seen(&"training")
		&"job":
			return _job_done(p)
		&"drive":
			return _seen(&"drive")
		&"kills":
			return p.achievements != null and int(p.achievements.stats.get("kills", 0)) >= KILLS_NEED
		&"credits":
			return p.achievements != null and int(p.achievements.stats.get("earned", 0)) >= CREDITS_NEED
		&"shop":
			return _seen(&"shop") or _bought(p)
		&"chart":
			return map != null and map.has_method(&"charted_fraction") and float(map.call(&"charted_fraction")) >= CHART_NEED
		&"safehouse":
			return Safehouses.owned_count(p) > 0
	return false


static func _job_done(p: Progress) -> bool:
	var bd := _board()
	return p.contracts_done > 0 or not p.side_done.is_empty() or not p.story_done.is_empty() or (bd != null and bd.done_count > 0)


static func _bought(p: Progress) -> bool:
	for k: Variant in p.levels:
		if int(p.levels[k]) > 0:
			return true
	return false


## The first steps with their done state: [{id, text, done, kind}].
static func first_steps(map: Object = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in FIRST_STEPS:
		out.append({"id": d["id"], "group": "FIRST STEPS", "text": d["text"], "kind": d["kind"], "done": step_done(d["id"], map), "pos": Vector3.INF})
	return out


static func done_count(map: Object = null) -> int:
	var n := 0
	for r: Dictionary in first_steps(map):
		if r["done"]:
			n += 1
	return n


## The first first step not done yet ({} when all are done).
static func next_step(map: Object = null) -> Dictionary:
	for r: Dictionary in first_steps(map):
		if not r["done"]:
			return r
	return {}


## The nearest marker of `kind` to `from` among `markers` (MapScreen.collect_markers), Vector3.INF when none.
static func nearest(markers: Array[Dictionary], kind: StringName, from: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for m: Dictionary in markers:
		if StringName(m.get("kind", &"")) != kind:
			continue
		var p: Vector3 = m.get("pos", Vector3.INF)
		if not p.is_finite():
			continue
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < bd:
			bd = d
			best = p
	return best


## The whole list for the GOALS panel. `now_line` is the line the pause screen says (Hud.pause_goal_line), `goal` the GPS goal of the mission (MapRoute.goal).
static func rows(map: Object, markers: Array[Dictionary], now_line: String, goal: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from: Vector3 = Game.player.global_position if is_instance_valid(Game.player) else Vector3.ZERO
	out.append({"id": &"now", "group": "NOW", "text": now_line if now_line != "" else "FREE ROAM", "done": false, "pos": goal, "kind": &"mission"})
	var bd := _board()
	if bd != null and not bd.is_running():
		var n := 0
		for o: Dictionary in bd.offers:
			if n >= MAX_JOBS:
				break
			var op: Vector3 = o.get("pos", Vector3.INF)
			out.append({"id": StringName("offer_%d" % int(o.get("id", n))), "group": "JOBS", "text": str(o.get("title", "JOB")), "done": false, "pos": op, "kind": &"side", "offer_id": int(o.get("id", -1))})
			n += 1
	for r: Dictionary in first_steps(map):
		if not r["done"]:
			match StringName(r["id"]):
				&"job": r["pos"] = nearest(markers, &"side", from)
				&"shop": r["pos"] = nearest(markers, &"shop", from)
				&"drive": r["pos"] = nearest(markers, &"garage", from)
				&"safehouse": r["pos"] = _safehouse_pos(from)
		out.append(r)
	if places_on:                                             # w145: the list scrolls now, so it can also say where the nearest place of each kind is (after the first steps: they keep their rows)
		for pk: Array in PLACES:
			var pp := nearest(markers, pk[0], from)
			if pp.is_finite():
				out.append({"id": StringName("place_%s" % pk[0]), "group": "PLACES", "text": str(pk[1]), "done": false, "pos": pp, "kind": pk[0]})
	return out


static func _safehouse_pos(from: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for id: StringName in Safehouses.IDS:
		var p := Safehouses.door_pos(id)
		if not p.is_finite():
			continue
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < bd:
			bd = d
			best = p
	return best


## The step marks that come from play (called by MapScreen twice a second while the map is closed): a seat in a vehicle, a stand at a shop door.
static func watch() -> void:
	if not is_instance_valid(Game.player) or not Game.is_playing():
		return
	if _prog() == null:
		return
	if not _seen(&"drive") and Game.player.get("vehicle") != null:
		mark(&"drive")
	if not _seen(&"shop") and near_shop(Game.player.global_position):
		mark(&"shop")


## True when `at` is within SHOP_NEAR metres of a shop door (a walk-in street shop or a vendor room), read from the city's door list (no marker build).
static func near_shop(at: Vector3) -> bool:
	if not is_instance_valid(Game.world):
		return false
	var doors: Variant = Game.world.get("doors")
	if not doors is Array:
		return false
	for d: Dictionary in doors as Array:
		if d.get("tower", false):
			continue
		if not ((d.get("walk_in", false) and ShopFronts.enabled) or InteriorData.has_vendor(d.get("type", &""))):
			continue
		var p: Vector3 = d.get("pos", Vector3.INF)
		if p.is_finite() and Vector2(p.x - at.x, p.z - at.z).length() <= SHOP_NEAR:
			return true
	return false
