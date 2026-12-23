extends RefCounted
## WAVE 147 PHONE PROOF, the hot spots of the throttled-CPU frame (docs/sprint/progress/w147-proof-store.md: tests/dev_w147_script_profile.gd, a fight in the city on
## LOW+, 14.7 ms a frame of which 12.4 ms scripts). Three rows of that table were work for nothing while the hero fights in a street:
##   scripts/ui/screen_watchdog.gd          0.81 ms   a search of the WHOLE scene tree for the TEST menu, twice a frame
##   scripts/interiors_gameplay/..          1.09 ms   a copy of every door of the city and the towns, twice per street scan (10 scans a second)
##   scripts/ships/ship_world.gd            1.14 ms   every ship within 2.6 km placed on the water every physics tick, 1 to 2.6 km from the hero
## The checks COUNT the work (a count does not depend on the machine's load), in the real main scene, the hero standing in the city:
##   H1 [old fails] 60 frames: at most 2 whole-tree searches for the TEST menu (old: 120)
##   H2 a TEST menu that enters the tree is found on the very next call, and is forgotten when it leaves (the watchdog's behaviour is unchanged)
##   H3 [old fails] 3 s of street scans: at most 2 copies of the door list (old: 60)
##   H4 the list still follows the world: a door added to the city is in the next list, and the nearest door is the same door a fresh scan of every door finds
##   H5 [old fails] 120 physics ticks: the ships beyond ShipWorld.FULL_STEP_R are stepped a sixth as often (old: every tick), and every one of them still moves or bobs
##   H6 a far lane ship is where its lane says, never more than one far step behind
##   H8 [the first far step fails] a far lane ship that comes into sight is at its place on the lane from its first tick, not up to five ticks later at the place it was last stepped at
##   H7 a ship within FULL_STEP_R of the hero is stepped every tick
## W147P_OLD=1 gives the old work: H1, H3 and H5 fail.
## Run: tools/test.sh tests/test_w147_hotspots.gd

const TIMEOUT_SECONDS := 120

var host: Node


func _pf(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 30)
	Game.state = &"play"
	TestMode.god = true
	(Game.enemies as EnemyManager).clear()
	var p := Game.player as Player
	await TestLib.frames(host, 20)

	# --- H1, H2: the watchdog
	var wd := host.get_tree().root.find_child("ScreenWatchdog", true, false) as ScreenWatchdog
	TestLib.check(wd != null, "set-up: the screen watchdog is there")
	if wd != null:
		var s0 := ScreenWatchdog.tm_searches
		await TestLib.frames(host, 60)
		var n := ScreenWatchdog.tm_searches - s0
		TestLib.check(n <= 2, "H1 [old fails] 60 frames cost %d whole-tree searches for the TEST menu (at most 2; the old code: 120)" % n)
		var before := wd._test_menu()
		var tm := TestMenu.new()
		tm.name = "TestMenu"
		if before == null:
			host.add_child(tm)
			TestLib.check(wd._test_menu() == tm, "H2 a TEST menu that enters the tree is found on the next call")
			host.remove_child(tm)
			TestLib.check(wd._test_menu() == null, "H2 and it is forgotten when it leaves the tree")
		else:
			TestLib.check(before.is_inside_tree(), "H2 the game's own TEST menu is the one found")
		tm.free()

	# --- H3, H4: the door list
	var ig := InteriorGameplay.instance
	TestLib.check(ig != null and not InteriorGameplay.active and not ig.doors().is_empty(), "set-up: the hero is in the street and the city has doors (%d)" % (ig.doors().size() if ig != null else 0))
	if ig != null:
		var b0 := InteriorGameplay.door_list_builds
		await _pf(180)
		var nb := InteriorGameplay.door_list_builds - b0
		TestLib.check(nb <= 2, "H3 [old fails] 3 s of street scans (every %.1f s) made %d copies of the list of %d doors (at most 2; the old code: 60)" % [InteriorGameplay.SCAN_EVERY, nb, ig.doors().size()])
		var city_doors: Array = Game.world.get("doors")
		var first: Dictionary = city_doors[0]
		var extra := first.duplicate()
		extra["id"] = 999999
		extra["pos"] = p.global_position + Vector3(1.0, 0.0, 0.0)
		extra.erase("walk_in")
		city_doors.append(extra)
		var has := false
		for d in ig.doors():
			has = has or int(d["id"]) == 999999
		var near := ig.nearest_door(p.global_position, 5.0)
		TestLib.check(has and int(near.get("id", -1)) == 999999, "H4 a door added to the city is in the next list (%s) and is the nearest door found (%s)" % [has, near.get("id", "none")])
		city_doors.erase(extra)
		var gone := true
		for d in ig.doors():
			gone = gone and int(d["id"]) != 999999
		TestLib.check(gone, "H4 and it is out of the list when it is taken away")
		await _pf(12)

	# --- H5, H6, H7: the ships
	var sw := ShipWorld.instance
	TestLib.check(sw != null and sw.ships.size() >= 4, "set-up: the ships are there (%d)" % (sw.ships.size() if sw != null else 0))
	if sw != null:
		var hp := p.global_position
		var far: Array[Ship] = []
		for s in sw.ships:
			var d := Vector2(s.sim_pos.x - hp.x, s.sim_pos.z - hp.z).length()
			if s.visible and d > ShipWorld.FULL_STEP_R + 40.0:
				far.append(s)
		var at0 := {}
		for s in far:
			at0[s] = s.global_position
		var st0 := ShipWorld.ship_steps
		var behind := 0.0
		for i in 120:
			await host.get_tree().physics_frame
			for s in far:
				if s.mode == &"lane":
					var want: Vector2 = s.lane_at(s.lane_u + s.lane_speed * sw.clock)[0]
					behind = maxf(behind, want.distance_to(Vector2(s.global_position.x, s.global_position.z)))
		var steps := ShipWorld.ship_steps - st0
		var moved := 0
		for s in far:
			if s.global_position.distance_to(at0[s]) > 0.0005:
				moved += 1
		var per_tick := far.size() * 120
		TestLib.check(far.size() >= 3 and steps <= per_tick / ShipWorld.FAR_STEP_EVERY + far.size() and moved == far.size(),
			"H5 [old fails] %d ships beyond %.0f m: %d steps in 120 ticks (at most %d; every tick would be %d), %d of them moved or bobbed" % [far.size(), ShipWorld.FULL_STEP_R, steps,
				per_tick / ShipWorld.FAR_STEP_EVERY + far.size(), per_tick, moved])
		var step_m := 0.0
		for s in far:
			if s.mode == &"lane":
				step_m = maxf(step_m, s.lane_speed * float(ShipWorld.FAR_STEP_EVERY) / float(Engine.physics_ticks_per_second))
		TestLib.check(behind <= step_m + 0.05, "H6 a far lane ship is never more than one far step behind its lane (%.2f m at the most, a step is %.2f m)" % [behind, step_m])
		# H8: a lane ship that was out of range is hidden with an old place; the tick that shows it must also place it (tried on every phase of the turns)
		var stale := 0
		var tries := 0
		for s in far:
			if s.mode != &"lane":
				continue
			for k in ShipWorld.FAR_STEP_EVERY:
				await host.get_tree().physics_frame
				var old2: Vector2 = s.lane_at(s.lane_u + s.lane_speed * sw.clock - 40.0)[0]
				s.sim_pos = Vector3(old2.x, 0.0, old2.y)
				s.place(0.0)
				s.visible = false
				await host.get_tree().physics_frame
				var at8: Vector2 = s.lane_at(s.lane_u + s.lane_speed * sw.clock)[0]
				tries += 1
				if not s.visible or at8.distance_to(Vector2(s.global_position.x, s.global_position.z)) > step_m + 0.05:
					stale += 1
				await _pf(ShipWorld.FAR_STEP_EVERY - 1)          # seven ticks a try: the next try falls on the next phase
			break
		TestLib.check(tries == ShipWorld.FAR_STEP_EVERY and stale == 0, "H8 a far lane ship that comes into sight is at its place on its first tick (%d of %d tries showed it at its old place)" % [stale, tries])
		# the hero is set down beside a ship: it steps every tick
		var s1: Ship = far[0] if not far.is_empty() else sw.ships[0]
		p.teleport_to(Vector3(s1.sim_pos.x + 60.0, 30.0, s1.sim_pos.z))
		p.velocity = Vector3.ZERO
		await _pf(4)
		var near_n := 0
		for s in sw.ships:
			if Vector2(s.sim_pos.x - p.global_position.x, s.sim_pos.z - p.global_position.z).length() < ShipWorld.FULL_STEP_R - 60.0 and s.mode != &"helm":
				near_n += 1
		var st1 := ShipWorld.ship_steps
		for i in 30:
			p.teleport_to(Vector3(s1.sim_pos.x + 60.0, 30.0, s1.sim_pos.z))
			p.velocity = Vector3.ZERO
			await host.get_tree().physics_frame
		TestLib.check(near_n >= 1 and ShipWorld.ship_steps - st1 >= near_n * 30, "H7 %d ship(s) within %.0f m of the hero: %d steps in 30 ticks (every tick is %d or more)" % [near_n, ShipWorld.FULL_STEP_R - 60.0,
			ShipWorld.ship_steps - st1, near_n * 30])
	Sfx.muted = false
