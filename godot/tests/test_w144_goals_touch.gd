extends RefCounted
## w144-polish: the GOALS list of the map and the first-hour goal line, played with a finger on the real main scene at 844x390 (tests/touch_audit_lib.gd: real
## InputEventScreenTouch, no press functions). score_w143 gap 3: "add a real map of goals, and the first-hour flow a store reviewer sees".
##   G1 a NEW game: the map's GOALS button pulses (the first-hour pointer) until the list was opened once
##   G2 a finger on the minimap opens the map, a finger on GOALS opens the list: NOW, the board's jobs, and the 8 FIRST STEPS with a done count
##   G3 the open list passes the touch audit's geometry (every row at least the minimum finger size, on screen, no overlap) and no legend chip stands under it
##   G4 a finger on a FIRST STEPS row with a place (VISIT A SHOP) routes the GPS there and closes the list; a row with no place (DROP 10 VAEL) answers in the title
##   G5 a finger on NOW gives the route back to the mission (no own waypoint) and closes the list
##   G6 a finger on ENTER beside a car: the first step "ENTER A CAR AND DRIVE" is done by play, and the HUD line says GOAL DONE and the NEXT step
## Fail-first: on origin/main (529d7734) the map has no Goals button (G1, G2 ... fail) and scripts/ui/goals_list.gd does not exist.
## Run: tools/test.sh tests/test_w144_goals_touch.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var a
var said: Array[String] = []
var shots := ""                    ## C_SHOTS=<dir> under xvfb (Vulkan Mobile): 844x390 frames of each step (JPG)


func _shot(name: String) -> void:
	if shots == "":
		return
	await a.frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = a.root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w144_%s.jpg" % [shots, name], 0.85)


func _row_index(ms: MapScreen, id: StringName) -> int:
	var rows: Array = ms.get("goal_rows")
	for i in rows.size():
		if StringName((rows[i] as Dictionary)["id"]) == id:
			return i
	return -1


func _tap_node(id: String) -> bool:
	var c: Dictionary = a.find(a.node_controls(), id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	await a.frames(3)
	return true


func run(h: Node) -> void:
	a = Audit.new()
	shots = OS.get_environment("C_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var ok: bool = await a.boot(h, "w144goals")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	var gl: GDScript = load("res://scripts/ui/goals_list.gd") if ResourceLoader.exists("res://scripts/ui/goals_list.gd") else null
	TestLib.check(gl != null, "the goals list exists (scripts/ui/goals_list.gd) [old fails]")
	Game.message.connect(func(t: String, _s: float) -> void: said.append(t))
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	var board := (Game.missions as Missions).board
	board.auto_open = false
	board.first_pending = false
	await a.frames(20)
	var ms: MapScreen = a.map_screen()
	TestLib.check(ms != null, "the map screen is there")
	if ms == null:
		await a.shutdown()
		return
	MapScreen.goal_announce = true
	MapScreen.goals_last_said = ""
	TestLib.check(ms.has_method(&"goals_pulsing") and bool(ms.call(&"goals_pulsing")), "G1 a NEW game: the GOALS button pulses (first-hour pointer) [old fails]")
	# G2: minimap by finger, then GOALS by finger
	var mm: Dictionary = a.find(a.touch_controls(), "minimap")
	TestLib.check(not mm.is_empty(), "the minimap is on the play HUD")
	await a.tap(a.centre_of(mm))
	await a.frames(6)
	TestLib.check(MapScreen.up and ms.is_open(), "G2 a finger on the minimap opens the map")
	await a.until(func() -> bool: return float(ms.get("_open_age")) >= MapScreen.INPUT_QUIET, 600)
	await _shot("1_map_goals_pulse")
	var gb: Dictionary = a.find(a.node_controls(), "Goals")
	TestLib.check(not gb.is_empty(), "G2 the map has a GOALS button [old fails]")
	if gb.is_empty():
		await a.shutdown()
		return
	await a.tap(a.centre_of(gb))
	await a.frames(4)
	TestLib.check(bool(ms.get("goals_open")), "G2 a finger on GOALS opens the list")
	TestLib.check(not bool(ms.call(&"goals_pulsing")), "G1 the pulse stops once the list was opened")
	var rows: Array = ms.get("goal_rows")
	var firsts := 0
	var jobs := 0
	for r: Dictionary in rows:
		if str(r["group"]) == "FIRST STEPS":
			firsts += 1
		elif str(r["group"]) == "JOBS":
			jobs += 1
	TestLib.check(rows.size() >= 9 and str((rows[0] as Dictionary)["group"]) == "NOW", "G2 the list: NOW first, then the jobs and the first steps (%d rows)" % rows.size())
	TestLib.check(firsts == 8, "G2 the 8 FIRST STEPS are listed (%d)" % firsts)
	print("w144 goals rows: ", rows.map(func(r: Dictionary) -> String: return "%s|%s|%s|%s" % [r["group"], r["text"], r["done"], (r["pos"] as Vector3).is_finite()]))
	var now_btn: Dictionary = a.find(a.node_controls(), "Goal_0")
	TestLib.check(not now_btn.is_empty() and str(now_btn["label"]).begins_with("NOW:"), "G2 the first row is labelled NOW on screen ('%s') [checker: the row had no label]" % str(now_btn.get("label", "")))
	var shown := 0
	for c: Dictionary in a.node_controls():
		if str(c["id"]).begins_with("Goal_"):
			shown += 1
		if str(c["id"]).begins_with("F_"):
			TestLib.check(false, "G3 no legend chip is live under the open list (%s)" % c["id"])
	TestLib.check(shown >= 7, "G3 at least 7 goal rows are on the phone screen at once (%d)" % shown)
	var bad: Array[String] = []
	for line: String in a.geometry("goals", a.node_controls()):
		if line.contains("Goal_"):
			bad.append(line)                                # the map's own 64 px column is 35 px on this phone (old, not this test's): only the goal rows are judged here
	TestLib.check(bad.is_empty(), "G3 every goal row is finger size, on screen and overlaps nothing (%s)" % str(bad))
	await _shot("2_goals_open")
	# G4: VISIT A SHOP routes there
	var si := _row_index(ms, &"shop")
	var spos: Vector3 = (rows[si] as Dictionary)["pos"] if si >= 0 else Vector3.INF
	TestLib.check(si >= 0 and spos.is_finite(), "G4 VISIT A SHOP has a place on the map (%s)" % spos)
	if si >= 0:
		var tapped: bool = await _tap_node("Goal_%d" % si)
		var wp: Vector3 = ms.get("waypoint")
		TestLib.check(tapped and wp.is_finite() and Vector2(wp.x - spos.x, wp.z - spos.z).length() < 2.0, "G4 a finger on VISIT A SHOP routes the GPS to the shop (waypoint %s)" % wp)
		TestLib.check(not bool(ms.get("goals_open")), "G4 the list closes on the route")
		await _shot("3_route_to_shop")
		TestLib.check((ms.route_points() as PackedVector3Array).size() >= 2 or ms.route_goal().is_finite(), "G4 the route to the shop is drawn")
	# a row with no place keeps the list and answers in its title
	await _tap_node("Goals")
	var ki := _row_index(ms, &"kills")
	if ki >= 0:
		await _tap_node("Goal_%d" % ki)
		TestLib.check(bool(ms.get("goals_open")) and str(ms.get("goals_hint")).contains("VAEL"), "G4 a finger on DROP 10 VAEL (no place) keeps the list and says it is done anywhere ('%s')" % ms.get("goals_hint"))
	# G5: NOW gives the route back to the mission
	await _tap_node("Goal_0")
	TestLib.check(not (ms.get("waypoint") as Vector3).is_finite() and not bool(ms.get("goals_open")), "G5 a finger on NOW clears the own waypoint (route back to the mission) and closes the list")
	await _tap_node("Close")
	TestLib.check(not MapScreen.up and Game.state == &"play", "a finger on CLOSE closes the map")
	# G6: ENTER a car by finger: the first step is done by play and the next one is named
	said.clear()
	var p: Node3D = Game.player
	var yaw := float(p.camera_rig.yaw)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var vm := Game.vehicles as VehicleManager
	vm._fixed_n += 1
	var car := vm.spawn_parked(&"sedan", p.global_position + fwd * 3.0 + Vector3(0, 0.3, 0), yaw + PI * 0.5)
	vm._count_fixed()
	await a.frames(20)
	var entered := false
	for i in 90:
		var en: Dictionary = a.find(a.touch_controls(), "interact")
		if not en.is_empty() and str(en["label"]).contains("ENTER"):
			await a.tap(a.centre_of(en))
			for k in 20:
				if p.get("vehicle") != null:
					break
				await a.frames(1)
			if p.get("vehicle") != null:
				entered = true
				break
		await a.frames(2)
	TestLib.check(entered, "G6 a finger on ENTER seats the hero in the car")
	# one poll a frame from the seat on (the toast stays 2 s at most: on a 7 fps software renderer three waits in a row missed it)
	var done := false
	var toast_up := false
	for i in 400:
		done = done or (gl != null and bool(gl.call(&"step_done", &"drive", ms)))
		if a.hud.message_text.contains("GOAL DONE") and a.hud.message_left > 0.0:
			toast_up = true
			await _shot("4_goal_done_line")
			break
		await a.frames(1)
	TestLib.check(done, "G6 ENTER A CAR AND DRIVE is done by play")
	var line := MapScreen.goals_last_said
	var on_hud := false
	for t in said:
		on_hud = on_hud or (t.contains("GOAL DONE") and t.contains("NEXT"))
	TestLib.check(line.contains("GOAL DONE") and line.contains("NEXT"), "G6 the goal line names the next step: '%s'" % line)
	TestLib.check(on_hud, "G6 the line is sent to the HUD (%s)" % str(said))
	TestLib.check(toast_up, "G6 the HUD toast shows the goal line (an important toast: never dropped behind the car's own lines) ('%s')" % a.hud.message_text)
	if car != null and is_instance_valid(car):
		await a.frames(2)
	MapScreen.goal_announce = false
	await a.shutdown()
