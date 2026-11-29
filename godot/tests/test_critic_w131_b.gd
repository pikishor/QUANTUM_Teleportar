extends RefCounted
## WAVE 131 INDEPENDENT REVIEW, part b (agent w131-critic; part a: test_critic_w131.gd). The real main scene as a phone (touch forced, reward cards on, 844x390, tests/touch_audit_lib.gd),
## REAL fingers (InputEventScreenTouch through Input.parse_input_event in window coordinates):
##   2. Every button of every station panel of the TEST GROUNDS and the END button of a run answer on 44 px or more (the touch rule every other screen keeps) and each panel fits the
##      screen. Before: 64 canvas px = 34.7 px tall at 844x390 (the spawn yard's tabs 31 px, END 34.7 px).
##   3. No street contract is offered on the grounds (before: the offer followed the hero out to sea, "CONTRACT HACK NODE 248 M" and a GPS route over the range); back in the
##      city the offers come again.
##   4. With a station panel open a finger on PAUSE pauses the game (before: the panel lay over PAUSE, MORE and the weapon button and its touch shield ate the finger), and the
##      panel is not drawn over the pause menu nor takes a finger meant for its cards (before: layer 72 over the HUD's 10, a tap on a card under it pressed a station button).
##   5. After END the hero stands before the station's kiosk; the thumb walking him straight back into its ring opens the panel again (HUB is a finger away).
##   6. START at the range and a finger held on FIRE, without turning: the shots hit the 10 m target (before: START faced the gap between the plates, 0 hits, ACC 0%).
##   8. The SNAKE COURSE started by finger and all six gates passed: the strip says the course is DONE with the time and the best, and the clock stops (before: GATE 6 / 6 for
##      1.2 s, then the clock ran on for ever with no result).
##   9. A blast tapped on the BLAST PAD panel goes off where the player sees it (before: GO: BLAST PAD faced him at the kiosk with the pad 62 m behind his back).
##  10. In a helicopter and a car run the run strip (and its END) overlaps no touch button's hit area (before: in the helicopter END sat on DOWN's hit area).
## Fail-first: W131C_OLD=1 tools/test.sh tests/test_critic_w131_b.gd
## Run: tools/test.sh tests/test_critic_w131_b.gd

const TIMEOUT_SECONDS := 150
const Audit := preload("res://tests/touch_audit_lib.gd")
const D := preload("res://scripts/testarea/test_area_data.gd")
const Fingers := preload("res://tests/w116_fingers.gd")
var A: Audit


func run(h: Node) -> void:
	A = Audit.new()
	A.shot_dir = OS.get_environment("W131C_SHOTS")
	Sfx.muted = true
	var ok := await A.boot(h, "w131critb")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	if Encounters.current != null:
		Encounters.current.enabled = false
	await _panel_sizes()
	await _no_contracts()
	await _pause_at_kiosk()
	await _after_end()
	await _range_first_shot()
	await _course_done()
	await _blast_in_view()
	await _strip_clear()
	await A.shutdown()


func _ta_tap(key: String) -> bool:
	var ta := TestArea.instance
	if ta == null or not ta.buttons.has(key) or not is_instance_valid(ta.buttons[key]):
		return false
	await A.tap((ta.buttons[key] as Button).get_global_rect().get_center())
	await A.pframes(4)
	return true


# --- 2. the grounds' panels keep the 44 px touch rule ----------------------------------------------------------------

func _panel_sizes() -> void:
	var ta := TestArea.instance
	if ta == null:
		TestLib.check(false, "the grounds exist")
		return
	await A.to_root(&"play")
	ta.go_station(&"hub")                                            # set-up: at the hub (part 1 reaches it by finger)
	await A.until(func() -> bool: return ta.station == &"hub", 120)
	var worst := INF
	var worst_id := ""
	var off := []
	for st: StringName in [&"range", &"blast", &"track", &"tank", &"air", &"snake", &"spawn", &"hub"]:
		if st != &"hub":
			if not await _ta_tap("go_" + String(st)):
				off.append("no GO " + String(st))
				continue
			await A.until(func() -> bool: return ta.station == st, 120)
		await A.frames(3)
		print("station ", st, " -> ", ta.station, " ", Time.get_ticks_msec())
		for k: String in ta.buttons:
			var b: Button = ta.buttons[k]
			if not is_instance_valid(b) or not b.is_visible_in_tree():
				continue
			var r := b.get_global_rect()
			var m := minf(A.px(r.size.x), A.px(r.size.y))
			if m < worst:
				worst = m
				worst_id = "%s:%s" % [st, k]
		if ta._panel != null and not Rect2(Vector2.ZERO, A.vp()).encloses(ta._panel.get_global_rect()):
			off.append("%s %s" % [st, ta._panel.get_global_rect()])
		if st == &"spawn":
			await A.shot("spawn_panel_w131c")
		if st != &"hub":
			if not await _ta_tap("hub"):
				off.append("no HUB from " + String(st))
			await A.until(func() -> bool: return ta.station == &"hub" and ta.buttons.has("go_range"), 120)
	TestLib.check(worst >= 43.5, "every station button answers on 44 px or more (smallest %.1f px: %s)" % [worst, worst_id])
	TestLib.check(off.is_empty(), "every station panel fits the screen and has its HUB button (%s)" % str(off))
	# a run's END
	await _ta_tap("go_range")
	await A.until(func() -> bool: return ta.station == &"range", 120)
	await _ta_tap("range_start")
	await A.frames(3)
	var eb := ta.end_button()
	var em := minf(A.px(eb.get_global_rect().size.x), A.px(eb.get_global_rect().size.y)) if eb != null else 0.0
	TestLib.check(eb != null and em >= 43.5, "a run's END button answers on 44 px or more (%.1f px)" % em)
	await A.shot("range_run_w131c")
	if eb != null:
		await A.tap(eb.get_global_rect().get_center())
		await A.pframes(4)
	TestLib.check(ta.run == &"", "a finger on END ends the run")
	ta.leave()


# --- 3. no contract offers on the grounds ----------------------------------------------------------------------------

func _no_contracts() -> void:
	var k: Contracts = Game.missions.get(&"contracts") if is_instance_valid(Game.missions) else null
	var ta := TestArea.instance
	if k == null or ta == null:
		TestLib.check(false, "the contracts and the grounds exist")
		return
	await A.to_root(&"play")
	var city := (Game.player as Node3D).global_position
	TestArea.go_there()                                              # set-up: on the grounds (part a reaches them by finger)
	await A.pframes(10)
	k.state = &"idle"
	k._wait = 0.0                                                    # set-up: the 20 s pause before an offer is over
	await A.pframes(90)
	var line := str(k.hud_line())
	TestLib.check(ta.on_island() and k.state != &"offered" and not k.is_active() and line == "", "on the grounds no contract is offered (state %s, line '%s', marker %.0f m off the hub)" % [k.state, line, k.pos.distance_to(D.world(D.HUB)) if k.state == &"offered" else -1.0])
	ta.leave()
	await A.pframes(10)
	(Game.player as Player).teleport_to(city + Vector3(0, 0.5, 0))
	await A.pframes(10)
	k._wait = 0.0
	await A.until(func() -> bool: return k.state == &"offered", 300)
	TestLib.check(not ta.on_island() and k.state == &"offered", "back in the city the next contract is offered (%s)" % k.state)
	k.state = &"idle"


# --- 4. PAUSE at a kiosk; the panel never over the pause menu --------------------------------------------------------

func _pause_at_kiosk() -> void:
	var ta := TestArea.instance
	await A.to_root(&"play")
	TestArea.go_there()                                              # set-up: at the hub kiosk, its panel opens by itself
	await A.until(func() -> bool: return ta.station == &"hub" and ta._panel != null, 120)
	await A.frames(3)
	var pr: Rect2 = ta._panel.get_global_rect() if ta._panel != null else Rect2()
	var covered: Array[String] = []
	for c: Dictionary in A.touch_controls():
		if c["id"] in ["pause", "more", "swap", "minimap"] and pr.has_point(A.centre_of(c)):
			covered.append(String(c["id"]))
	TestLib.check(ta.station == &"hub" and covered.is_empty(), "the hub panel leaves PAUSE, MORE, the weapon button and the map uncovered (%s under %s)" % [str(covered), pr])
	var pb := A.hud_button("pause")
	if not pb.is_empty():
		await A.tap(A.centre_of(pb))
		await A.frames(3)
	TestLib.check(Game.state == &"paused", "with the panel open a finger on PAUSE pauses the game (%s)" % Game.state)
	if Game.state != &"paused":
		await A.to_root(&"paused")
	var shown := 0
	for k: String in ta.buttons:
		if is_instance_valid(ta.buttons[k]) and (ta.buttons[k] as Button).is_visible_in_tree():
			shown += 1
	TestLib.check(shown == 0, "no station button shows over the pause menu (%d do)" % shown)
	# a finger on every pause card that lay under the panel does what the card says, never a station button
	var p0 := TouchButtons.presses
	var hits: Array[String] = []
	A.hud._ensure_layout()
	for b: Dictionary in A.hud.buttons.duplicate():
		var r: Rect2 = b["rect"]
		if pr.has_point(r.get_center()) and b["id"] in [&"options", &"loadout", &"menu_gear"]:
			hits.append(String(b["id"]))
			await A.tap(r.get_center())
			await A.frames(3)
			await A.to_root(&"paused")
	TestLib.check(TouchButtons.presses == p0, "fingers on the pause cards %s press no station button (%d pressed)" % [str(hits), TouchButtons.presses - p0])
	await A.to_root(&"play")
	ta.leave()


# --- 5. after END, straight back into the ring ----------------------------------------------------------------------

func _after_end() -> void:
	var ta := TestArea.instance
	var fg := Fingers.new(A.host)
	await A.to_root(&"play")
	ta.go_station(&"range")                                          # set-up: at the range kiosk (GO by finger: part 2)
	await A.until(func() -> bool: return ta.station == &"range", 120)
	await _ta_tap("range_start")
	await A.pframes(10)
	var eb := ta.end_button()
	if eb != null:
		await A.tap(eb.get_global_rect().get_center())
		await A.pframes(6)
	var p := Game.player as Player
	var k := D.world(D.RANGE_KIOSK)
	var d0 := Vector2(p.global_position.x - k.x, p.global_position.z - k.z).length()
	TestLib.check(ta.run == &"" and d0 < 12.0, "END by finger: the run is over and the hero stands %.1f m from the range kiosk" % d0)
	fg.stick(Vector2(0.0, -1.0))                                     # the left thumb: straight ahead, at the kiosk he faces
	var opened := await A.until(func() -> bool: return ta.station == &"range", 360)
	fg.stick(Vector2.ZERO)
	var d1 := Vector2(p.global_position.x - k.x, p.global_position.z - k.z).length()
	TestLib.check(opened, "walking straight back into the ring opens the range panel again (%.1f m from the kiosk, station '%s')" % [d1, ta.station])
	TestLib.check(ta.station == &"range" and await _ta_tap("hub") and await A.until(func() -> bool: return ta.station == &"hub", 120), "HUB by finger from there brings the station list")
	ta.leave()


# --- 6. START, then FIRE: the first plate is in the crosshair -------------------------------------------------------

func _range_first_shot() -> void:
	var ta := TestArea.instance
	var fg := Fingers.new(A.host)
	await A.to_root(&"play")
	ta.go_station(&"range")                                          # set-up: at the range kiosk
	await A.until(func() -> bool: return ta.station == &"range", 120)
	await _ta_tap("range_start")
	await A.pframes(20)
	var p := Game.player as Player
	p.weapon.ammo = maxi(p.weapon.ammo, 30)
	var s0 := p.weapon.shots_fired
	var held := fg.press(6, &"fire")
	for i in 90:
		await A.pframes(1)
	fg.up(6)
	await A.pframes(6)
	TestLib.check(held and p.weapon.shots_fired > s0 and ta.range_hits > 0, "START then a finger on FIRE without turning hits a target (%d shots, %d hits: %s)" % [p.weapon.shots_fired - s0, ta.range_hits, ta.run_text().replace("\n", " / ")])
	ta.end_run()
	ta.leave()


# --- 8. a finished course shows its time ------------------------------------------------------------------------------

func _course_done() -> void:
	var ta := TestArea.instance
	await A.to_root(&"play")
	ta.go_station(&"snake")                                          # set-up: at the snake kiosk (GO by finger: part 2)
	await A.until(func() -> bool: return ta.station == &"snake", 120)
	await _ta_tap("snake_start")
	await A.pframes(4)
	TestLib.check(ta.run == &"snake", "START THE COURSE by finger starts the snake course (%s)" % ta.run)
	var p := Game.player as Player
	for g: Vector4 in D.snake_gates():                               # set-up: the hero passes each gate in order (the flying itself is the snake tests' subject)
		p.teleport_to(Vector3(D.CENTRE.x + g.x, D.DECK_Y + g.z, D.CENTRE.y + g.y))
		p.velocity = Vector3.ZERO
		await A.pframes(16)
	await A.pframes(10)
	var t1 := ta.run_text()
	await A.pframes(120)
	var t2 := ta.run_text()
	TestLib.check(ta.next_i == D.snake_gates().size() and t2.contains("DONE") and t2.contains("BEST"), "after the last gate the strip says DONE with the time and the best (%s)" % t2.replace("\n", " / "))
	TestLib.check(t1 == t2, "the course clock stops at the last gate (%s -> %s)" % [t1.replace("\n", " / "), t2.replace("\n", " / ")])
	ta.end_run()
	ta.leave()


# --- 9. the blast pad in view ----------------------------------------------------------------------------------------

func _blast_in_view() -> void:
	var ta := TestArea.instance
	await A.to_root(&"play")
	ta.go_station(&"hub")                                            # set-up: at the hub (part 2 checks the GO buttons by finger)
	await A.until(func() -> bool: return ta.station == &"hub", 120)
	await _ta_tap("go_blast")
	await A.until(func() -> bool: return ta.station == &"blast", 120)
	var keys := ta.buttons.keys().filter(func(k: String) -> bool: return k.begins_with("blast_"))
	if keys.is_empty():
		TestLib.check(false, "the blast pad lists blasts")
		return
	await _ta_tap(keys[0])
	await A.pframes(8)
	var cam := (Game.player as Player).camera_rig.camera
	var pad := D.world(D.BLAST_PAD, 2.0)
	var on := cam.is_position_in_frustum(pad) and Rect2(Vector2.ZERO, A.vp()).has_point(cam.unproject_position(pad))
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, pad)              # nothing solid between the eye and the pad (a 2.4 m blast wall stood 6 m in front of the kiosk)
	q.exclude = [(Game.player as Player).get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	var blocked := not hit.is_empty() and (hit["position"] as Vector3).distance_to(pad) > 6.0
	TestLib.check(ta.blasts > 0 and on and not blocked, "a blast tapped by finger goes off in plain view (pad at %s, %s, %d blasts)" % [str(cam.unproject_position(pad)) if cam.is_position_in_frustum(pad) else "behind the camera", ("hidden by %s %.0f m off" % [hit["collider"], cam.global_position.distance_to(hit["position"])]) if blocked else "nothing in the way", ta.blasts])
	ta.leave()


# --- 10. the run strip clear of the driving / flying buttons ---------------------------------------------------------

func _strip_clear() -> void:
	var ta := TestArea.instance
	var bad: Array[String] = []
	for run: Array in [[&"air", "heli_heli"], [&"track", "track_sport"]]:
		await A.to_root(&"play")
		ta.go_station(run[0])                                        # set-up: at the kiosk
		await A.until(func() -> bool: return ta.station == run[0], 120)
		await _ta_tap(run[1])
		await A.until(func() -> bool: return ta.end_button() != null and (Game.player as Player).vehicle != null, 120)
		await A.frames(4)
		if ta._strip == null:
			bad.append("%s: no strip" % run[1])
			continue
		var sr: Rect2 = ta._strip.get_global_rect()
		for c: Dictionary in A.touch_controls():
			var hr: Rect2 = c.get("hit", c["rect"])
			if sr.intersects(hr):
				bad.append("%s: %s %s vs strip %s" % [run[1], c["id"], hr, sr])
		ta.end_run()
		await A.pframes(4)
	TestLib.check(bad.is_empty(), "the run strip and END overlap no touch button in a helicopter or a car (%s)" % str(bad))
	ta.leave()
