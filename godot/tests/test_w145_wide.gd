extends RefCounted
## WAVE 145 WIDE CHECKS (score_w144 gap 3 and its notes), played with a finger on the real main scene at 844x390 (tests/touch_audit_lib.gd: real InputEventScreenTouch / Drag).
##   W1 [old fails] the HUD's grab poll before the hero is set up: HeroVerbs.find_target() answers {} and logs nothing (was SCRIPT ERROR hero_verbs.gd:346 at every boot)
##   W2 [old fails] the map's legend chips and its right column buttons are each at least 44 real px tall on the 390 px phone (were 35), on screen, and overlap nothing
##   W3 the column still works by finger at that size: GOALS (the lowest button) opens the list, BACK closes it
##   W4 [old fails] the GOALS list is longer than the panel now (PLACE rows: the nearest garage, weapon shop ...) and SCROLLS: a finger dragged up over the panel brings the
##      last rows on screen, the release presses no row, and a finger on the last row (a PLACE) routes the GPS to it
##   W5 the first screen of the list is what wave 144 showed: NOW first, the 8 FIRST STEPS all on the first screen
##   W6 [old fails] a Cars v2 vehicle that is freed with the game lets go of its VehicleVisual, its CarV2 and its paint material (they held each other: 4 shader materials and their GPU
##      uniform buffers leaked per car until the quit: "UniformBuffer leaked at exit")
##   W7 [old fails] the hero's snake kit is freed with him (SnakeTraversal and its swing / zip / climb / flight held each other: "GodotShape3D leaked at exit")
##   W8 [old fails] a hero deleted while he FLIES (wings out) leaves no kit behind either: the wing ropes held the kit through their origin lambdas (W145_OLD_ROPES=1 alone
##      switches this fix off: the FLY probe's quit printed "1 GodotShape3D leaked at exit", "9 resources still in use")
## W145_OLD=1 switches the fixes off (MapScreen.map_btn_min = 0, goals_scrolls = false, MapScreen.GoalsList.places_on = false, CarV2.weak_vis = false, SnakeTraversal.dispose_on_free =
## false): W2, W4, W6, W7 fail. W1 has no switch: it fails with scripts/player/hero_verbs.gd of e28a7645 (recorded in docs/sprint/progress/w145-wide-checks.md).
## C_SHOTS=<dir> under xvfb (Vulkan Mobile) saves 844x390 frames.
## Run: tools/test.sh tests/test_w145_wide.gd

const TIMEOUT_SECONDS := 200
const Audit := preload("res://tests/touch_audit_lib.gd")
const COLUMN: Array[String] = ["Close", "Missions", "Zoom", "RouteMode", "Locate", "Goal", "Clear", "Goals"]
var a
var shots := ""


class ErrLog extends Logger:
	var n := 0
	var last := ""
	func _log_error(function: String, _fi: String, _l: int, code: String, rationale: String, _e: bool, _t: int, _bt: Array[ScriptBacktrace]) -> void:
		n += 1
		last = "%s %s %s" % [function, code, rationale]
	func _log_message(_m: String, _e: bool) -> void:
		pass


func _shot(name: String) -> void:
	if shots == "":
		return
	await a.frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = a.root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w145_%s.jpg" % [shots, name], 0.85)


func _visible_goal_ids() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in a.node_controls():
		if str(c["id"]).begins_with("Goal_"):
			out.append(str(c["id"]))
	return out


func run(h: Node) -> void:
	var old := OS.get_environment("W145_OLD") == "1"
	if old:
		MapScreen.map_btn_min = 0.0
		MapScreen.goals_scrolls = false
		MapScreen.GoalsList.places_on = false
		CarV2.weak_vis = false
		SnakeTraversal.dispose_on_free = false
	if old or OS.get_environment("W145_OLD_ROPES") == "1":
		SnakeTraversal.dispose_ropes = false
	# W1: the poll on a kit that has no hero yet
	var lg := ErrLog.new()
	OS.add_logger(lg)
	var hv := HeroVerbs.new()
	var got: Variant = hv.call(&"find_target")
	OS.remove_logger(lg)
	TestLib.check(got is Dictionary and (got as Dictionary).is_empty() and lg.n == 0, "W1 [old fails] the grab poll with no hero yet answers {} and logs nothing (%s, %d errors: %s)" % [str(got), lg.n, lg.last])
	a = Audit.new()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var ok: bool = await a.boot(h, "w145wide")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	var board := (Game.missions as Missions).board
	board.auto_open = false
	board.first_pending = false
	await a.frames(20)
	var ms: MapScreen = a.map_screen()
	var mm: Dictionary = a.find(a.touch_controls(), "minimap")
	TestLib.check(ms != null and not mm.is_empty(), "the map screen and the minimap are there")
	await a.tap(a.centre_of(mm))
	await a.frames(6)
	TestLib.check(MapScreen.up and ms.is_open(), "a finger on the minimap opens the map")
	await a.until(func() -> bool: return float(ms.get("_open_age")) >= MapScreen.INPUT_QUIET, 600)
	# W2: the size of every chip and column button
	var list: Array[Dictionary] = a.node_controls()
	var small: Array[String] = []
	var seen := 0
	var chips := 0
	var low := 1.0e9
	for c: Dictionary in list:
		var id := str(c["id"])
		if not (COLUMN.has(id) or id.begins_with("F_")):
			continue
		seen += 1
		if id.begins_with("F_"):
			chips += 1
		var hpx: float = a.px((c["rect"] as Rect2).size.y)
		low = minf(low, hpx)
		if hpx < 44.0 - 0.5:
			small.append("%s %.0f px" % [id, hpx])
	TestLib.check(seen >= COLUMN.size() + 3 and chips >= 3, "W2 the map shows its 8 column buttons and its legend chips (%d controls, %d chips)" % [seen, chips])
	TestLib.check(small.is_empty(), "W2 [old fails] every chip and column button is at least 44 real px tall (lowest %.0f px; under: %s)" % [low, str(small)])
	var bad: Array[String] = []
	for line: String in a.geometry("map", list):
		bad.append(line)
	TestLib.check(bad.is_empty(), "W2 [old fails] the open map passes the touch audit's geometry: finger size, on screen, no overlap (%s)" % str(bad))
	await _shot("1_map_44px")
	# W3: GOALS by finger
	var gb: Dictionary = a.find(a.node_controls(), "Goals")
	await a.tap(a.centre_of(gb))
	await a.frames(4)
	TestLib.check(bool(ms.get("goals_open")), "W3 a finger on GOALS (the lowest column button) opens the list")
	var rows: Array = ms.get("goal_rows")
	var places := 0
	var firsts_on := 0
	for r: Dictionary in rows:
		if str(r["group"]) == "PLACES":
			places += 1
	var vis0 := _visible_goal_ids()
	for i in rows.size():
		if str((rows[i] as Dictionary)["group"]) == "FIRST STEPS" and vis0.has("Goal_%d" % i):
			firsts_on += 1
	TestLib.check(str((rows[0] as Dictionary)["group"]) == "NOW" and vis0.has("Goal_0") and firsts_on == 8, "W5 the first screen is the wave 144 list: NOW first and the 8 FIRST STEPS on it (%d of 8, %d rows on screen)" % [firsts_on, vis0.size()])
	TestLib.check(places >= 3 and rows.size() > 12, "W4 [old fails] the list is longer than a phone screen: %d rows, %d of them PLACES" % [rows.size(), places])
	var last_i := rows.size() - 1
	TestLib.check(not vis0.has("Goal_%d" % last_i), "W4 the last row (%s) is below the panel at first" % str((rows[last_i] as Dictionary)["text"]))
	var bad2: Array[String] = []
	for line: String in a.geometry("goals", a.node_controls()):
		bad2.append(line)
	TestLib.check(bad2.is_empty(), "W4 the open list passes the touch audit's geometry (%s)" % str(bad2))
	await _shot("2_goals_top")
	# the drag: a finger up the panel, three times at most
	var gr: Rect2 = ms.get("_goals_rect")
	var wp0: Vector3 = ms.get("waypoint")
	var from := Vector2(gr.get_center().x, gr.end.y - gr.size.y * 0.15)
	var to := Vector2(gr.get_center().x, gr.position.y + gr.size.y * 0.15)
	for k in 4:
		if _visible_goal_ids().has("Goal_%d" % last_i):
			break
		await a.drag(from, to, 8)
		await a.frames(3)
	var vis1 := _visible_goal_ids()
	TestLib.check(int(ms.get("goals_scroll")) > 0 and vis1.has("Goal_%d" % last_i), "W4 [old fails] a finger dragged up the panel scrolls the list to its last row (scroll %d rows, last row on screen %s)" % [int(ms.get("goals_scroll")), vis1.has("Goal_%d" % last_i)])
	TestLib.check(bool(ms.get("goals_open")) and str(ms.get("waypoint")) == str(wp0), "W4 the drag's release pressed no row (list open %s, waypoint %s)" % [ms.get("goals_open"), ms.get("waypoint")])
	TestLib.check(not vis1.has("Goal_0"), "W4 the first row has scrolled off the top")
	var bad3: Array[String] = []
	for line: String in a.geometry("goals_scrolled", a.node_controls()):
		bad3.append(line)
	TestLib.check(bad3.is_empty(), "W4 the scrolled list passes the touch audit's geometry (%s)" % str(bad3))
	await _shot("3_goals_scrolled")
	# and back down by a finger
	await a.drag(to, from, 8)
	await a.frames(3)
	var back := int(ms.get("goals_scroll"))
	await a.drag(from, to, 8)
	await a.frames(3)
	for k in 3:
		if _visible_goal_ids().has("Goal_%d" % last_i):
			break
		await a.drag(from, to, 8)
	TestLib.check(back < int(ms.get("goals_scroll")) or old, "W4 a finger dragged down scrolls back (%d rows, then %d again)" % [back, int(ms.get("goals_scroll"))])
	var lp: Vector3 = (rows[last_i] as Dictionary)["pos"]
	var lc: Dictionary = a.find(a.node_controls(), "Goal_%d" % last_i)
	if not lc.is_empty():
		await a.tap(a.centre_of(lc))
		await a.frames(4)
	var wp: Vector3 = ms.get("waypoint")
	var lim := (TerrainHeight.WORLD_HALF - 60.0) if TerrainMap.ready else MapScreen.HALF          # MapScreen.set_waypoint keeps a waypoint inside the charted world
	var want := Vector2(clampf(lp.x, -lim, lim), clampf(lp.z, -lim, lim))
	TestLib.check(not lc.is_empty() and wp.is_finite() and lp.is_finite() and Vector2(wp.x - want.x, wp.z - want.y).length() < 2.0 and not bool(ms.get("goals_open")),
		"W4 [old fails] a finger on the last row (%s) routes the GPS to it and closes the list (waypoint %s, place %s)" % [str((rows[last_i] as Dictionary)["text"]), wp, lp])
	await _shot("4_route_to_place")
	var cl: Dictionary = a.find(a.node_controls(), "Close")
	await a.tap(a.centre_of(cl))
	await a.frames(6)
	TestLib.check(not MapScreen.up, "W3 a finger on CLOSE closes the map")
	# W6: a Cars v2 vehicle lets go of its visual
	var vm := Game.vehicles as VehicleManager
	var p := Game.player as Player
	var car := vm.spawn_parked(&"sedan", p.global_position + Vector3(6.0, 0.3, 0.0), 0.0)
	await a.frames(4)
	TestLib.check(car != null and car.visual != null and car.visual.v2 != null, "W6 a sedan is a Cars v2 vehicle")
	var w_vis: WeakRef = weakref(car.visual) if car != null else null
	var w_v2: WeakRef = weakref(car.visual.v2) if car != null and car.visual != null else null
	var w_mat: WeakRef = weakref(car.visual.v2.paint_mat) if w_v2 != null and w_v2.get_ref() != null else null
	TestLib.check(w_v2 != null and car.visual.v2.vis == car.visual, "W6 the CarV2 still finds its VehicleVisual")
	car = null
	# W7: the snake kit goes with the hero
	var w_snake: WeakRef = weakref(p.snake)
	var w_swing: WeakRef = weakref(p.snake.swing)
	# W8: the hero is deleted IN THE AIR, wings out (the FLY probe quits like this)
	var hero_was := WeaponDefs.hero_mode
	WeaponDefs.hero_mode = true
	p.global_position += Vector3(0.0, 30.0, 0.0)
	p.velocity = Vector3.ZERO
	await a.frames(2)
	var flying: bool = p.snake.flight.begin(p, Vector3(0.0, 0.2, -1.0))
	await a.frames(12)
	var wings_out: int = p.snake.flight.wings.size()
	var w_flight: WeakRef = weakref(p.snake.flight)
	TestLib.check(flying and wings_out == 2 and p.snake.flight.active, "W8 the hero flies with his two snake wings out (%s, %d wings)" % [flying, wings_out])
	WeaponDefs.hero_mode = hero_was
	p = null
	await a.shutdown()
	await a.frames(4)
	TestLib.check(w_mat != null and w_vis.get_ref() == null and w_v2.get_ref() == null and w_mat.get_ref() == null, "W6 [old fails] the freed game lets go of the car's VehicleVisual (%s), CarV2 (%s) and paint material (%s)" % [w_vis != null and w_vis.get_ref() == null, w_v2 != null and w_v2.get_ref() == null, w_mat != null and w_mat.get_ref() == null])
	TestLib.check(w_snake.get_ref() == null and w_swing.get_ref() == null and SnakeTraversal.instance == null, "W7 [old fails] the hero's snake kit is freed with him (traversal %s, swing %s, static instance %s)" % [w_snake.get_ref() == null, w_swing.get_ref() == null, SnakeTraversal.instance == null])
	TestLib.check(w_snake.get_ref() == null and w_flight.get_ref() == null, "W8 [old fails] a hero deleted in flight leaves no snake kit behind (traversal freed %s, flight freed %s)" % [w_snake.get_ref() == null, w_flight.get_ref() == null])
	SnakeTraversal.dispose_ropes = true
	MapScreen.map_btn_min = 44.0
	MapScreen.goals_scrolls = true
	MapScreen.GoalsList.places_on = true
	CarV2.weak_vis = true
	SnakeTraversal.dispose_on_free = true
