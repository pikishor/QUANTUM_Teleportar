extends RefCounted
## WAVE 131 (plan line 131 "a real TEST AREA: ranges, vehicle track, air course, snake course"): the TEST GROUNDS by REAL FINGERS on the real main scene (InputEventScreenTouch / Drag
## through Input.parse_input_event in window coordinates, never the mouse, never a direct call to act), Game.force_touch on, the phone-only layers on (CrateReveal._quiet = 0).
## Part A (this file): the DEMO menu reaches the grounds; the HUB panel; the WEAPONS RANGE (START, a FIRE hold on the 10 m target gives hits, damage and DPS on the target and the strip, END);
## the BLAST PAD (a blast of page 1, NEXT page, a blast of page 2, the hero unhurt); the SPAWN YARD (a vehicle, an aircraft, an enemy and an animal by their tabs, CLEAR YARD); every panel
## leaves by LEAVE or HUB; LEAVE THE GROUNDS takes the hero back. Part B (test_testarea_w131_b.gd): fast travel, the track, the tank course, the air course, the snake course.
## Run: tools/test.sh tests/test_testarea_w131.gd      (W131T_OLD=1: the old game without the grounds: every check fails)

const TIMEOUT_SECONDS := 140
const D := preload("res://scripts/testarea/test_area_data.gd")
const Fingers := preload("res://tests/w116_fingers.gd")
var host: Node
var dp: DemoPanel
var ta: TestArea


func _tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = host.get_tree().root.get_final_transform() * pos
		e.pressed = down
		Input.parse_input_event(e)
		for i in 2:
			await host.get_tree().physics_frame
			await host.get_tree().process_frame


func _drag(a: Vector2, b: Vector2) -> void:
	var xf := host.get_tree().root.get_final_transform()
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = xf * a
	t.pressed = true
	Input.parse_input_event(t)
	await host.get_tree().process_frame
	for k in range(1, 7):
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = xf * a.lerp(b, float(k) / 6.0)
		d.relative = xf.basis_xform((b - a) / 6.0)
		Input.parse_input_event(d)
		await host.get_tree().process_frame
	t = InputEventScreenTouch.new()
	t.index = 0
	t.position = xf * b
	t.pressed = false
	Input.parse_input_event(t)
	await host.get_tree().process_frame
	await host.get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await host.get_tree().physics_frame


## Waits (max `s` seconds) until cond holds.
func _until(cond: Callable, s := 4.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		if cond.call():
			return true
		await host.get_tree().physics_frame
	return bool(cond.call())


## A finger on the panel button `id` of the test grounds (false when there is no such button on screen).
func _press(id: String) -> bool:
	if ta == null or not ta.buttons.has(id):
		return false
	var b := ta.buttons[id] as Button
	if not is_instance_valid(b) or not b.is_visible_in_tree():
		return false
	await _tap(b.get_global_rect().get_center())
	await TestLib.frames(host, 3)
	return true


func _panel(id: StringName) -> bool:
	return await _until(func() -> bool: return ta != null and ta.station == id and not ta.buttons.is_empty(), 4.0)


## The DEMO menu by fingers: the DEMO badge, the TOOLS tab, the entry (scrolled into view by a drag).
func _demo_entry(label: String) -> bool:
	if not dp.is_open:
		await _tap(dp.entry_rect().get_center())
	if not dp.is_open:
		return false
	var i := DemoPanel.TABS.find("TOOLS")
	await _tap(dp.call(&"_tab_rects")[i].get_center())
	dp.layout()
	var it: Dictionary = {}
	for x: Dictionary in dp.items:
		if String(x.get("label", "")) == label:
			it = x
	if it.is_empty():
		return false
	var r: Rect2 = it["rect"]
	var top := float(dp.call(&"_top"))
	var vis_h := dp._canvas.size.y - top - 20.0
	var guard := 0
	while (r.position.y - dp.scroll < 0.0 or r.end.y - dp.scroll > vis_h) and guard < 12:
		guard += 1
		var x0 := r.get_center().x
		var y0 := top + vis_h * 0.5
		await _drag(Vector2(x0, y0 + 60.0), Vector2(x0, y0 - 60.0))
	await _tap(Vector2(r.get_center().x, r.get_center().y + top - dp.scroll))
	return true


func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.state = &"menu"
	TestLib.check(DemoMode.enter(), "demo mode is on")
	await TestLib.frames(host, 10)
	Game.state = &"play"
	await TestLib.frames(host, 4)
	if Encounters.current != null:
		Encounters.current.enabled = false
	dp = host.get_tree().get_first_node_in_group(&"demo_panel") as DemoPanel
	ta = TestArea.instance
	var p := Game.player as Player
	var start := p.global_position
	# --- reach: the DEMO menu, TOOLS, GO TO THE TEST GROUNDS
	var found := dp != null and await _demo_entry("GO TO THE TEST GROUNDS")
	await _secs(1.0)
	TestLib.check(found and not dp.is_open and Game.state == &"play", "the DEMO menu's TOOLS page has GO TO THE TEST GROUNDS, a finger on it closes the menu")
	TestLib.check(D.inside(p.global_position.x, p.global_position.z), "the hero stands on the test grounds island (%s)" % str(p.global_position))
	if ta == null or not D.inside(p.global_position.x, p.global_position.z):
		await _end(main)
		return
	# --- the hub panel opens by itself (the hero stands in its ring)
	TestLib.check(await _panel(&"hub") and ta.buttons.has("go_range") and ta.buttons.has("leave_grounds"), "the HUB panel is up with GO TO buttons and LEAVE THE GROUNDS")
	var r0: Rect2 = (ta.buttons["go_range"] as Button).get_global_rect()
	TestLib.check(r0.size.y >= 64.0 and host.get_viewport().get_visible_rect().encloses(ta._panel.get_global_rect()), "its buttons are at least 64 px tall and the panel fits the screen")
	# --- a finger on the panel between its buttons is the panel's: the FIRE button drawn under it does not fire (W131TS_OLD=1: it did)
	var fg0 := Fingers.new(host)
	var fire_at := fg0.button(&"fire")
	var tb := host.get_tree().root.get_node_or_null("TouchButtons") as TouchButtons
	var spot := Vector2.INF
	var pr: Rect2 = ta._panel.get_global_rect()
	for yy in range(int(pr.position.y) + 6, int(pr.end.y) - 6, 6):                  # a point of the panel that is no button, as near the FIRE button as there is
		for xx in range(int(pr.position.x) + 6, int(pr.end.x) - 6, 6):
			var q := Vector2(xx, yy)
			if tb.button_at(q) == null and (spot == Vector2.INF or q.distance_to(fire_at) < spot.distance_to(fire_at)):
				spot = q
	var shots_a := p.weapon.shots_fired
	var hp_tc := fg0.tc
	fg0.down(2, spot)
	await _secs(0.6)
	var fired_under := p.weapon.shots_fired > shots_a or (hp_tc != null and Input.is_action_pressed(&"fire"))
	fg0.up(2)
	await TestLib.frames(host, 3)
	TestLib.check(spot != Vector2.INF and fire_at.distance_to(spot) < 120.0 and not fired_under and p.weapon.shots_fired == shots_a and ta.station == &"hub",
		"a finger held on the panel between its buttons (%s, FIRE at %s) does not fire the gun under it (%d shots)" % [str(spot), str(fire_at), p.weapon.shots_fired - shots_a])
	# --- the weapons range
	TestLib.check(await _press("go_range") and await _panel(&"range"), "GO: WEAPONS RANGE by a finger puts the hero at the range and its panel opens")
	TestLib.check(await _press("range_start") and ta.run == &"range" and ta.end_button() != null, "START by a finger opens a range session with the END strip")
	await _secs(0.5)
	var t10: Dictionary = ta._targets[0]
	var aim := (t10["node"] as Node3D).global_position + Vector3(0.0, 1.1 + float(t10["h"]) * 0.4, 0.0)
	var to := aim - p.camera_rig.camera.global_position
	p.yaw = atan2(-to.x, -to.z)                                                  # the hero faces the 10 m target (set-up, as a player turns to it)
	p.camera_rig.reset_view(p.yaw, atan2(to.y, Vector2(to.x, to.z).length()))
	await TestLib.frames(host, 6)
	var fg := Fingers.new(host)
	var s0 := p.weapon.shots_fired
	var held := fg.press(3, &"fire")
	await _secs(1.6)
	fg.up(3)
	await TestLib.frames(host, 6)
	var st := ta.target_stats()
	TestLib.check(held and p.weapon.shots_fired > s0, "a finger on FIRE fires at the range (%d shots)" % (p.weapon.shots_fired - s0))
	TestLib.check(int(st[0]["hits"]) > 0 and float(st[0]["dmg"]) > 0.0, "the 10 m target counts hits and damage (%d hits, %d dmg)" % [int(st[0]["hits"]), int(st[0]["dmg"])])
	TestLib.check(ta.dps() > 0.0 and ta.run_text().contains("DPS %d" % int(ta.dps())), "the strip shows the DPS (%s)" % ta.run_text().replace("\n", " / "))
	TestLib.check((t10["label"] as Label3D).text.contains("HITS"), "the target's own sign shows its hits (%s)" % (t10["label"] as Label3D).text.replace("\n", " / "))
	await _tap(ta.end_button().get_global_rect().get_center() if ta.end_button() != null else Vector2(-100, -100))
	await TestLib.frames(host, 4)
	TestLib.check(ta.run == &"" and ta.end_button() == null, "END by a finger ends the session and the strip goes (run %s)" % ta.run)
	TestLib.check(_near_kiosk(&"range", 12.0) and ta.station == &"", "the hero is back at the range kiosk, the panel stays shut until he steps out of its ring")
	# --- HUB button and the blast pad
	await _walk_into(&"range")
	TestLib.check(await _panel(&"range") and await _press("hub") and await _panel(&"hub"), "walking back into the ring reopens the panel; HUB by a finger brings the station list back")
	var hp0 := p.hp
	TestLib.check(await _press("go_blast") and await _panel(&"blast"), "GO: BLAST PAD opens the blast pad panel")
	var b0 := BlastTable.blasts
	var first: StringName = ta.blast_ids()[0]
	TestLib.check(await _press("blast_" + String(first)) and BlastTable.blasts > b0 and ta.last_blast == first, "a finger on %s sets it off on the pad" % String(first))
	TestLib.check(ta.panel_text().contains("RADIUS") and ta.panel_text().contains("ENEMY DAMAGE"), "the readout says its radius and the damage at each ring (%s)" % ta.panel_text().get_slice("\n", 1))
	TestLib.check(await _press("next") and await _until(func() -> bool: return ta.page == 1 and ta.buttons.has("blast_" + String(ta.blast_ids()[TestArea.PAGE])), 2.0), "NEXT by a finger turns to page 2 (%d pages of %d blasts)" % [ta.page_count(), ta.blast_ids().size()])
	var second: StringName = ta.blast_ids()[TestArea.PAGE]
	var b1 := BlastTable.blasts
	TestLib.check(await _press("blast_" + String(second)) and BlastTable.blasts > b1, "a blast of page 2 goes off too (%s)" % String(second))
	await _secs(1.5)
	TestLib.check(p.hp >= hp0 - 0.01 and p.hp > 0.0, "the hero at the kiosk is unhurt (%.0f -> %.0f)" % [hp0, p.hp])
	TestLib.check(await _press("leave") and ta.station == &"", "LEAVE by a finger closes the panel")
	await _secs(0.6)
	TestLib.check(ta.station == &"", "and it stays closed while the hero stands in the ring")
	# --- the spawn yard: a vehicle, an aircraft, an enemy, an animal
	ta.go_station(&"hub")                                                      # (the same as HUB: tested above)
	TestLib.check(await _panel(&"hub") and await _press("go_spawn") and await _panel(&"spawn"), "GO: SPAWN YARD opens the spawn panel")
	var want := [["tab_0", &"vehicle"], ["tab_1", &"vehicle"], ["tab_2", &"enemy"], ["tab_3", &"animal"]]
	for w: Array in want:
		await _press(w[0])
		await _until(func() -> bool: return ta.buttons.has(w[0]) and (ta.buttons[w[0]] as Button).text.begins_with(">"), 2.0)
		var list := ta.spawn_list(ta.spawn_tab)
		var id: StringName = list[0]["id"]
		var v0 := ta.spawned_vehicles.size()
		var e0 := ta.spawned_enemies.size()
		var a0 := ta.spawned_animals
		var ok := await _press("spawn_" + String(id))
		await TestLib.frames(host, 6)
		var grew := ta.spawned_vehicles.size() > v0 if w[1] == &"vehicle" else (ta.spawned_enemies.size() > e0 if w[1] == &"enemy" else ta.spawned_animals > a0)
		TestLib.check(ok and grew, "%s tab: a finger on %s spawns it (%s)" % [ta.SPAWN_TABS[ta.spawn_tab], String(list[0]["label"]), ta.status])
	TestLib.check(ta.spawn_list(0).size() + ta.spawn_list(1).size() >= VehicleSpecs.SPECS.size() - 12 and ta.spawn_list(2).size() == EnemyTypes.TYPES.size() and ta.spawn_list(3).size() == AnimalSpecies.TABLE.size(),
		"the yard lists every vehicle and aircraft (%d), every enemy (%d) and every animal (%d)" % [ta.spawn_list(0).size() + ta.spawn_list(1).size(), ta.spawn_list(2).size(), ta.spawn_list(3).size()])
	TestLib.check(await _press("clear_yard") and ta.spawned_vehicles.is_empty() and ta.spawned_enemies.is_empty(), "CLEAR YARD by a finger takes the spawned vehicles and enemies away")
	# --- leave the grounds
	TestLib.check(await _press("hub") and await _panel(&"hub") and await _press("leave_grounds"), "HUB, then LEAVE THE GROUNDS by fingers")
	await _secs(0.8)
	TestLib.check(not D.inside(p.global_position.x, p.global_position.z, 200.0) and Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length() < 40.0 and ta.station == &"",
		"the hero is back where he came from (%s, came from %s)" % [str(p.global_position), str(start)])
	await _end(main)


func _near_kiosk(id: StringName, r: float) -> bool:
	var p := Game.player as Player
	var k := D.world(D.kiosk(id))
	return Vector2(p.global_position.x - k.x, p.global_position.z - k.z).length() < r


## Walks the hero into a kiosk's ring with the stick (a finger on the move pad, dragged up): out of the ring first, then in.
func _walk_into(id: StringName) -> void:
	var p := Game.player as Player
	var k := D.world(D.kiosk(id)) + Vector3(D.kiosk_front(id).x, 0.0, D.kiosk_front(id).y) * 10.0
	p.teleport_to(k + Vector3(0.0, 0.5, 0.0))                                  # set-up: a few metres out of the ring, facing it
	p.yaw = D.kiosk_yaw(id)
	p.camera_rig.reset_view(p.yaw, -0.1)
	await _secs(0.5)
	var vp := host.get_viewport().get_visible_rect().size
	var c := Vector2(vp.x * 0.13, vp.y * 0.72)
	var fg := Fingers.new(host)
	fg.down(5, c)
	for i in 6:
		fg.move(5, c + Vector2(0.0, -12.0 * float(i + 1)))
		await TestLib.frames(host, 1)
	await _until(func() -> bool: return _near_kiosk(id, D.KIOSK_R - 1.0), 6.0)
	fg.up(5)
	await TestLib.frames(host, 4)


func _end(main: Node) -> void:
	if ta != null:
		ta._end_run(false)
		ta._close_panel()
	DemoMode.quit()
	TestMode.reset_toggles()
	CrateReveal._quiet = -1
	Game.force_touch = false
	Game.state = &"menu"
	main.queue_free()
	await TestLib.frames(host, 2)
