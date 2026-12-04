extends RefCounted
## Wave 137 audio audit (docs/sprint/audit_w137/audio.md), the part that needs no game scene: every check looks at what really PLAYS (Sfx.voice_playing / Sfx.started
## read the voice pool, the loops and the emitters), not at a flag a caller set. Each block fails on the code before the wave.
##   A1  the Android presets carry the VIBRATE permission, the release gate demands it, no pulse is shorter than a phone motor can render
##   A2  the kill thock plays on top of the hit tick (own family), the glass of a hard crash on top of the metal
##   A3  every engine family has its loop pair: helicopters, propeller planes and jets are heard from the cockpit
##   A6  natural ground outside the city has its own steps and landings (height alone no longer makes a roof)
##   A7  no traffic and no city hum 2 km out in the land; leaves and wind instead
##   A10 crashes by severity and kind, never the hit-marker tick       A13 a crash and a hard landing are felt
##   A11 a hovering helicopter and an idling crewed tank are heard with their own engines
##   A15 enemies on foot are heard walking      A16 a boat has the water along its hull      A17 20 positional voices on MED/HIGH, far blasts arrive as a distant boom
## The live wiring (radio and score, vehicle weapons, hull hits, touch horn, dialogue, strips, doors) is in tests/test_w137_audio_scene.gd.
## Run: tools/test.sh tests/test_w137_audio.gd

const STUB_VEHICLES := "extends Node\nvar driven = null\nvar list: Array = []\n"
const STUB_CAR := "extends Node3D\nvar speed := 14.0\nvar slip := 0.0\nvar kind: StringName = &\"sedan\"\nvar active := true\nvar dead := false\nvar wreck := false\nvar ai := false\nvar scripted := false\nvar chasing := false\nvar patrol := false\nvar craft = null\nvar impact_t := 99.0\nvar last_impact := 0.0\n"
const STUB_CRAFT := "extends RefCounted\nvar airborne := true\nvar spool := 1.0\n"
const STUB_HERO := "extends Node3D\nvar velocity := Vector3.ZERO\nvar air_time := 0.0\nvar vehicle = null\nvar body = null\nvar hp := 100.0\nvar max_hp := 100.0\n"
const STUB_ENEMIES := "extends Node\nvar list: Array = []\n"
const STUB_ENEMY := "extends Node3D\nvar dead := false\nvar aware := false\nvar hp := 50.0\nvar type: StringName = &\"operative\"\nfunc threat_charge() -> float:\n\treturn 0.0\n"

var _saved := {}


func _node(host: Node, src: String, base: Object = null) -> Object:
	var gs := GDScript.new()
	gs.source_code = src
	gs.reload()
	var o: Object = base if base != null else Node3D.new()
	o.set_script(gs)
	if o is Node:
		host.add_child(o)
	return o


func _quiet() -> void:
	for p in Sfx._players:
		p.stop()
	for p3 in Sfx._players3d:
		p3.stop()
	Sfx._last_start.clear()


func run(host: Node) -> void:
	_saved = {"muted": Sfx.muted, "vib": UiSettings.s_vibration, "haptic": UiSettings.s_haptic, "rm": UiSettings.s_reduce_motion, "q": Game.quality, "state": Game.state,
		"player": Game.player, "vehicles": Game.vehicles, "enemies": Game.enemies}
	Sfx.muted = false
	UiSettings.s_vibration = true
	UiSettings.s_haptic = 1
	UiSettings.s_reduce_motion = false
	Sfx.stop_ambience()
	_a1_permission()
	_files()
	_a2_layers()
	await _a3_engines(host)
	_a6_surfaces()
	await _a7_ambience(host)
	await _a10_a13_crashes(host)
	await _a11_emitters(host)
	await _a15_enemy_steps(host)
	await _a17_voices(host)
	Sfx.stop_ambience()
	Sfx.reset_world()
	_quiet()
	Sfx.muted = _saved["muted"]
	UiSettings.s_vibration = _saved["vib"]
	UiSettings.s_haptic = _saved["haptic"]
	UiSettings.s_reduce_motion = _saved["rm"]
	Game.quality = _saved["q"]
	Game.state = _saved["state"]
	Game.player = _saved["player"]
	Game.vehicles = _saved["vehicles"]
	Game.enemies = _saved["enemies"]


# --- A1 ---------------------------------------------------------------------------------------------------------------------------------------
func _preset_value(text: String, preset: String, key: String) -> String:
	var at := text.find("name=\"%s\"" % preset)
	if at < 0:
		return "<no preset>"
	var sec := text.find("[preset.", at)                       # this preset's own options section follows its header block
	var nxt := text.find("\n[preset.", sec + 1)
	var body := text.substr(sec, (nxt - sec) if nxt > 0 else -1)
	for line in body.split("\n"):
		if line.begins_with(key + "="):
			return line.substr(key.length() + 1).strip_edges()
	return "<no key>"


func _a1_permission() -> void:
	var text := FileAccess.get_file_as_string("res://export_presets.cfg")
	for preset in ["Android", "Android AAB"]:
		var v := _preset_value(text, preset, "permissions/vibrate")
		TestLib.check(v == "true", "A1 preset '%s' has permissions/vibrate=true (%s): without it Android ignores every haptic" % [preset, v])
	var script := ProjectSettings.globalize_path("res://tools/release/check_release_ready.sh")
	var out: Array = []
	var code := OS.execute("bash", [script], out, true)
	var log := "\n".join(PackedStringArray(out))
	var vib_fail := false
	for line in log.split("\n"):
		if line.contains("FAIL") and line.to_lower().contains("vibrate"):
			vib_fail = true
	TestLib.check(code == 0 and not vib_fail and log.contains("Summary"), "A1 the release gate passes with VIBRATE on (exit %d)" % code)
	var gate := FileAccess.get_file_as_string("res://tools/release/check_release_ready.sh")
	TestLib.check(gate.contains("permissions/vibrate must be on"), "A1 the release gate now FAILS a preset without VIBRATE")
	var shortest := 1000
	for ms in [5, 6, 10, 12, 14, 30]:
		for lvl in 3:
			UiSettings.s_haptic = lvl
			shortest = mini(shortest, int(UiSettings.haptic_plan(ms)["ms"]))
	UiSettings.s_haptic = 1
	TestLib.check(shortest >= 15, "A1 the shortest pulse the game sends is %d ms (a phone motor needs about 15)" % shortest)


func _files() -> void:
	var bad: Array[String] = []
	for surf in ["grass", "dirt", "sand", "snow", "rock"]:
		if Sfx.variants_of(StringName("step_" + surf)).size() < 3:
			bad.append("step_" + surf)
		if Sfx.variants_of(StringName("land_" + surf)).size() < 2:
			bad.append("land_" + surf)
	for n in ["tyre_burst", "air_crash", "hull_wash", "nature_leaves", "npc_blip", "door_open", "door_close", "garage_door", "spike_deploy", "tank_gear"]:
		if Sfx.variants_of(StringName(n)).is_empty():
			bad.append(n)
	for v: StringName in AudioDirector.ENGINE_VARIANTS:
		for ln in AudioDirector.engine_loops(v):
			if Sfx.variants_of(ln).is_empty():
				bad.append(String(ln))
	for k: StringName in WeaponAudio.VEHICLE_ARMS:
		if Sfx.variants_of(WeaponAudio.VEHICLE_ARMS[k][0]).is_empty():
			bad.append(String(WeaponAudio.VEHICLE_ARMS[k][0]))
	TestLib.check(bad.is_empty(), "the wave's sounds exist and load (missing: %s)" % str(bad))


# --- A2 ---------------------------------------------------------------------------------------------------------------------------------------
func _a2_layers() -> void:
	_quiet()
	var k0 := Sfx.started(&"hit_kill")
	WeaponAudio.hit_marker(&"rifle", true, false)
	TestLib.check(Sfx.voice_playing(&"hit_kill") and Sfx.started(&"hit_kill") == k0 + 1, "A2 a kill: the kill thock really plays on top of the hit tick (same frame)")
	TestLib.check(Sfx.voice_playing(&"hit"), "A2 ... and the hit tick under it")
	_quiet()
	WeaponAudio.hit_marker(&"rifle", true, true)
	TestLib.check(Sfx.voice_playing(&"hit_kill_head"), "A2 a head-shot kill plays its own thock")
	_quiet()
	WeaponAudio.hit_marker(&"rifle", true, false, &"flesh", true)
	TestLib.check(Sfx.voice_playing(&"hit_kill_blast"), "A2 a blast kill plays its own thock")
	TestLib.check(String(Sfx._rule(&"hit_kill")[0]) == "hit_kill" and int(Sfx._rule(&"hit_kill")[1]) > int(Sfx._rule(&"hit")[1]), "A2 the kill confirm has its own family and outranks the tick")
	_quiet()
	Sfx.crash_at(Vector3.ZERO, 0.9)
	TestLib.check(Sfx.voice_playing(&"car_crash") and Sfx.voice_playing(&"impact_metal") and Sfx.voice_playing(&"impact_glass"), "A2 a hard crash: the crash, the metal AND the glass all play")


# --- A3 ---------------------------------------------------------------------------------------------------------------------------------------
func _a3_engines(host: Node) -> void:
	var stub: Node = _node(host, STUB_VEHICLES, Node.new())
	var car: Node3D = _node(host, STUB_CAR)
	Game.vehicles = stub
	Game.state = &"play"
	stub.set(&"driven", car)
	var seen := {}
	for kind: StringName in [&"h_police", &"p_cub", &"jet", &"truck", &"bike", &"hover", &"sedan"]:
		car.set(&"kind", kind)
		var variant: StringName = AudioDirector.engine_for(kind)[0]
		seen[variant] = true
		var loops := AudioDirector.engine_loops(variant)
		for i in 40:
			Sfx._step_vehicle(0.05)
		var own := Sfx._loops.has(loops[0]) and Sfx._loops.has(loops[1]) and Sfx.voice_playing(loops[0]) and Sfx.voice_playing(loops[1])
		var others := 0
		for ln: StringName in Sfx._loops:
			if String(ln).begins_with("engine_") and not loops.has(ln) and (Sfx._loops[ln] as AudioStreamPlayer).playing:
				others += 1
		TestLib.check(own and others == 0, "A3 driving a %s: its engine loops %s play above the off level and no other family does (%d others)" % [kind, str(loops), others])
	for v: StringName in AudioDirector.ENGINE_VARIANTS:
		TestLib.check(seen.has(v), "A3 engine family %s was driven in this test" % v)
	# a boat: the water along the hull, by speed (A16)
	car.set(&"kind", &"boat")
	car.set(&"speed", 14.0)
	for i in 40:
		Sfx._step_vehicle(0.05)
	TestLib.check(AudioDirector.is_boat(null, &"boat") and Sfx.voice_playing(&"hull_wash"), "A16 a boat at speed: the hull-wash loop plays")
	car.set(&"speed", 0.0)
	for i in 60:
		Sfx._step_vehicle(0.05)
	TestLib.check(not Sfx.voice_playing(&"hull_wash"), "A16 ... and falls silent when it drifts")
	car.set(&"kind", &"sedan")
	car.set(&"speed", 14.0)
	for i in 10:
		Sfx._step_vehicle(0.05)
	TestLib.check(not Sfx.voice_playing(&"hull_wash"), "A16 a car has no hull wash")
	stub.set(&"driven", null)
	for i in 40:
		Sfx._step_vehicle(0.05)
	var left := 0
	for ln: StringName in Sfx._loops:
		if String(ln).begins_with("engine_") and (Sfx._loops[ln] as AudioStreamPlayer).playing:
			left += 1
	TestLib.check(left == 0, "A3 leaving the machine silences every engine loop (%d still playing)" % left)
	Game.vehicles = null
	stub.queue_free()
	car.queue_free()
	await TestLib.frames(host, 1)


# --- A6 ---------------------------------------------------------------------------------------------------------------------------------------
func _find_ground(want: StringName, min_out := 40.0) -> Vector3:
	for ring in range(1, 40):
		var r := TerrainHeight.CITY_HALF + 60.0 * float(ring)
		for a in 24:
			var ang := TAU * float(a) / 24.0
			var x := cos(ang) * r * 1.3
			var z := sin(ang) * r * 1.3
			if TerrainHeight.city_distance(x, z) < min_out:
				continue
			var h := TerrainHeight.height_at(x, z)
			if h > 3.0 and TerrainWorld.surface_at(x, z) == want:
				return Vector3(x, h, z)
	return Vector3.INF


func _a6_surfaces() -> void:
	Sfx.indoors_override = 0
	var found := 0
	for want: StringName in [&"grass", &"sand", &"rock", &"snow", &"dirt"]:
		var pos := _find_ground(want)
		if not pos.is_finite():
			continue
		found += 1
		var step := Sfx.footstep_surface(pos, false)
		var under := Sfx.surface_under(pos, false)
		var land := Sfx.landing_sound(under)
		TestLib.check(step == want and under == want and land == StringName("land_" + String(want)),
			"A6 on %s at y = %.0f m: steps are %s, the landing is %s (not a roof, not metal)" % [want, pos.y, step, land])
	TestLib.check(found >= 3, "A6 the land outside the city offers at least three natural ground kinds to stand on (%d)" % found)
	var roof := Vector3(40.0, 20.0, 40.0)
	TestLib.check(Sfx.footstep_surface(roof, false) == &"roof" and Sfx.surface_under(roof, false) == &"metal" and Sfx.landing_sound(&"metal") == &"land_metal", "A6 a city roof still sounds like a roof")
	TestLib.check(Sfx.footstep_surface(Vector3(40.0, 0.0, 40.0), false) == &"asphalt" and Sfx.landing_sound(&"asphalt") == &"land_asphalt", "A6 the street is still asphalt")
	var ap := Airport.to_world(Vector3(1150.0, 0.0, -600.0))       # the middle of the airport's apron: outside the city plateau, but paved
	ap.y = TerrainHeight.height_at(ap.x, ap.z)
	TestLib.check(TerrainHeight.city_distance(ap.x, ap.z) > 0.0 and Airport.inside(ap.x, ap.z) and Sfx.footstep_surface(ap, false) == &"asphalt" and Sfx.landing_sound(Sfx.surface_under(ap, false)) == &"land_asphalt",
		"A6 the airport's apron outside the city is paved: steps are %s, the landing %s (not the grass of the land around it)" % [Sfx.footstep_surface(ap, false), Sfx.landing_sound(Sfx.surface_under(ap, false))])
	var g := _find_ground(&"grass")
	if g.is_finite():
		TestLib.check(Sfx.natural_surface(g + Vector3(0.0, 9.0, 0.0)) == &"" , "A6 9 m above the grass (a bridge deck, a roof) the ground kind does not decide")
	Sfx.indoors_override = -1


# --- A7 ---------------------------------------------------------------------------------------------------------------------------------------
func _a7_ambience(host: Node) -> void:
	var hero: Node3D = _node(host, STUB_HERO)
	Game.player = hero
	Game.state = &"play"
	Sfx.indoors_override = 0
	Sfx.stop_ambience()
	Sfx.start_ambience()
	hero.global_position = Vector3(0.0, 0.0, 0.0)
	for i in 80:
		Sfx._step_ambience(0.1)
	var city_traffic := float(Sfx._amb_vol[&"traffic_far"])
	var city_hum := float(Sfx._amb_vol[&"city_hum"])
	var city_leaves := float(Sfx._amb_vol[&"nature_leaves"])
	TestLib.check(city_traffic > 0.5 and city_hum > 0.4 and city_leaves < 0.05 and Sfx.city_k > 0.99, "A7 in the city: traffic %.2f and hum %.2f play, no leaves (%.2f)" % [city_traffic, city_hum, city_leaves])
	var out := _find_ground(&"grass", 800.0)
	TestLib.check(out.is_finite(), "A7 there is grassland more than 800 m outside the city")
	if not out.is_finite():
		out = Vector3(TerrainHeight.CITY_HALF + 2000.0, 0.0, 0.0)
	out.y = TerrainHeight.height_at(out.x, out.z)
	hero.global_position = out
	for i in 50:                                                  # 5 s
		Sfx._step_ambience(0.1)
	var t := float(Sfx._amb_vol[&"traffic_far"])
	var h := float(Sfx._amb_vol[&"city_hum"])
	TestLib.check(t < 0.2 and h < 0.2, "A7 far outside the city (%.0f m) after 5 s: traffic %.2f and city hum %.2f are below 0.2" % [TerrainHeight.city_distance(out.x, out.z), t, h])
	if TerrainWorld.surface_at(out.x, out.z) == &"grass":
		TestLib.check(float(Sfx._amb_vol[&"nature_leaves"]) > 0.05 and (Sfx._amb[&"nature_leaves"] as AudioStreamPlayer).playing, "A7 ... and the leaves and grass are heard instead (%.2f)" % float(Sfx._amb_vol[&"nature_leaves"]))
	Sfx._distant_in = 0.05
	Sfx._thunder_in = 999.0                                       # thunder (and its far rumble) is weather, not city gunfire: keep it out of this count
	for i in Sfx.PENDING:
		Sfx._pend_t[i] = -1.0
	var d0 := Sfx.started(&"distant_")
	var one := 0
	for p in Sfx._oneshots:
		p.stop()
	for i in 30:
		Sfx._step_ambience(0.1)
	for p in Sfx._oneshots:
		one += 1 if p.playing else 0
	TestLib.check(one == 0 and d0 == Sfx.started(&"distant_"), "A7 no far city gunfire out in the land")
	TestLib.check(AudioDirector.city_presence(0.0, 0.0) == 1.0 and AudioDirector.city_presence(0.0, 600.0) < 0.25 and AudioDirector.city_presence(700.0, 0.0) == 0.0, "A7 the city fades with distance and with height")
	Sfx.stop_ambience()
	Sfx.indoors_override = -1
	Game.player = null
	hero.queue_free()
	await TestLib.frames(host, 1)


# --- A10 / A13 --------------------------------------------------------------------------------------------------------------------------------
func _a10_a13_crashes(host: Node) -> void:
	_quiet()
	var hit0 := Sfx.started(&"hit")
	var b0 := UiSettings.buzzed
	Sfx.crash_at(Vector3.ZERO, 0.1)
	TestLib.check(Sfx.last_crash == &"car_bump" and Sfx.voice_playing(&"car_bump"), "A10 a light knock is a bump")
	_quiet()
	Sfx.crash_at(Vector3.ZERO, 1.0, &"air")
	TestLib.check(Sfx.voice_playing(&"air_crash") and Sfx.voice_playing(&"impact_metal"), "A10 an aircraft into the ground: the airframe crash and metal")
	_quiet()
	Sfx.crash_at(Vector3.ZERO, 0.6, &"tyre")
	TestLib.check(Sfx.voice_playing(&"tyre_burst"), "A10 a blow-out is a tyre burst")
	TestLib.check(Sfx.started(&"hit") == hit0 and UiSettings.buzzed == b0, "A10 none of them plays the hit-marker tick, and a crash in the world does not buzz the phone")
	# the hero's own car through the real path (Sfx._step_vehicle reads the car's impact)
	var stub: Node = _node(host, STUB_VEHICLES, Node.new())
	var car: Node3D = _node(host, STUB_CAR)
	Game.vehicles = stub
	Game.state = &"play"
	stub.set(&"driven", car)
	Sfx._step_vehicle(0.05)
	_quiet()
	Sfx._crash_cd = 0.0
	car.set(&"last_impact", 20.0)                              # severity 0.8
	car.set(&"impact_t", 0.0)
	var b1 := UiSettings.buzzed
	Sfx._step_vehicle(0.05)
	TestLib.check(UiSettings.buzzed == b1 + 1 and int(UiSettings.last_plan["ms"]) >= 60, "A13 a hard crash of the driven car buzzes the phone (%d ms)" % int(UiSettings.last_plan.get("ms", 0)))
	TestLib.check(Sfx.voice_playing(&"car_crash") and Sfx.voice_playing(&"impact_glass"), "A13 ... with the crash and the glass")
	stub.set(&"driven", null)
	Sfx._step_vehicle(0.05)
	Game.vehicles = null
	stub.queue_free()
	car.queue_free()
	# a hard landing on foot
	var hero: Node3D = _node(host, STUB_HERO)
	Game.player = hero
	hero.set(&"air_time", 1.0)
	Sfx._step_hero(0.05)
	hero.set(&"air_time", 0.0)
	var b2 := UiSettings.buzzed
	_quiet()
	Sfx._step_hero(0.05)
	TestLib.check(UiSettings.buzzed == b2 + 1 and Sfx.voice_playing(&"land_"), "A13 a hard landing is heard and felt")
	hero.set(&"air_time", 0.35)
	Sfx._step_hero(0.05)
	hero.set(&"air_time", 0.0)
	var b3 := UiSettings.buzzed
	Sfx._step_hero(0.05)
	TestLib.check(UiSettings.buzzed == b3, "A13 a small hop does not buzz")
	TestLib.check(not GameFeel.PROFILES.has(&"sprint"), "A13 the dead `sprint` profile is gone")
	Game.player = null
	hero.queue_free()
	await TestLib.frames(host, 1)


# --- A11 --------------------------------------------------------------------------------------------------------------------------------------
func _a11_emitters(host: Node) -> void:
	var hero: Node3D = _node(host, STUB_HERO)
	Game.player = hero
	hero.global_position = Vector3.ZERO
	var stub: Node = _node(host, STUB_VEHICLES, Node.new())
	var heli: Node3D = _node(host, STUB_CAR)
	heli.set(&"kind", &"h_police")
	heli.set(&"speed", 0.0)
	heli.set(&"craft", _node(host, STUB_CRAFT, RefCounted.new()))
	heli.global_position = Vector3(20.0, 12.0, 0.0)
	(stub.get(&"list") as Array).append(heli)
	Game.vehicles = stub
	Game.state = &"play"
	Sfx.start_ambience()
	Sfx._poll_emitters()
	Sfx._step_emitters()
	TestLib.check(Sfx._emitter_car[0] == heli and Sfx.voice_playing(&"engine_rotor"), "A11 a helicopter hovering 20 m away is heard, with a rotor loop (not the car loop)")
	var em := Sfx._emitters[0]
	TestLib.check(em.playing and em.stream == Sfx._get(&"engine_rotor_low") and em.max_distance > 200.0, "A11 its emitter carries the rotor stream over an aircraft's range")
	# a tank standing with its crew in
	var tank: Node3D = _node(host, STUB_CAR)
	tank.set(&"kind", &"t_heavy")
	tank.set(&"speed", 0.0)
	tank.set(&"ai", true)
	tank.global_position = Vector3(-15.0, 0.0, 0.0)
	(stub.get(&"list") as Array).append(tank)
	Sfx._poll_emitters()
	Sfx._step_emitters()
	TestLib.check(Sfx._emitter_car.has(tank) and Sfx.voice_playing(&"engine_heavy"), "A11 an idling crewed tank is heard with the heavy diesel")
	# a parked, empty car stays silent; a parked helicopter with a still rotor too
	var parked: Node3D = _node(host, STUB_CAR)
	parked.set(&"speed", 0.0)
	parked.global_position = Vector3(5.0, 0.0, 5.0)
	(stub.get(&"list") as Array).append(parked)
	var cold: Node3D = _node(host, STUB_CAR)
	cold.set(&"kind", &"h_police")
	cold.set(&"speed", 0.0)
	var cc: Object = _node(host, STUB_CRAFT, RefCounted.new())
	cc.set(&"airborne", false)
	cc.set(&"spool", 0.0)
	cold.set(&"craft", cc)
	cold.global_position = Vector3(6.0, 0.0, -6.0)
	(stub.get(&"list") as Array).append(cold)
	Sfx._poll_emitters()
	TestLib.check(not Sfx._emitter_car.has(parked) and not Sfx._emitter_car.has(cold), "A11 a parked car and a cold helicopter stay silent")
	# a moving car keeps the traffic loop
	parked.set(&"speed", 12.0)
	(stub.get(&"list") as Array).erase(heli)
	(stub.get(&"list") as Array).erase(tank)
	Sfx._poll_emitters()
	Sfx._step_emitters()
	TestLib.check(Sfx._emitter_car[0] == parked and Sfx.voice_playing(&"traffic_loop") and not Sfx.voice_playing(&"engine_rotor"), "A11 a passing car still hums with the traffic loop")
	Sfx.stop_ambience()
	Sfx.reset_world()
	Game.vehicles = null
	Game.player = null
	for n in [stub, heli, tank, parked, cold, hero]:
		(n as Node).queue_free()
	await TestLib.frames(host, 1)


# --- A15 --------------------------------------------------------------------------------------------------------------------------------------
func _a15_enemy_steps(host: Node) -> void:
	var hero: Node3D = _node(host, STUB_HERO)
	Game.player = hero
	hero.global_position = Vector3.ZERO
	var mgr: Node = _node(host, STUB_ENEMIES, Node.new())
	var foe: Node3D = _node(host, STUB_ENEMY)
	foe.global_position = Vector3(0.0, 0.0, 8.0)
	(mgr.get(&"list") as Array).append(foe)
	Game.enemies = mgr
	Game.state = &"play"
	Sfx.reset_world()
	_quiet()
	var s0 := Sfx.started(&"step_", true)
	var hero0 := Sfx.started(&"step_") - s0
	for i in 20:                                                  # 2 s at 10 Hz, 5 m/s: a trooper running past 8 m behind the hero
		foe.global_position += Vector3(0.5, 0.0, 0.0)
		Sfx._poll_enemies()
		await TestLib.frames(host, 2)                             # the family's gap is real time
	var n := Sfx.started(&"step_", true) - s0
	TestLib.check(n >= 2, "A15 an enemy running 8 m behind the hero is heard: %d positional step voices in 2 s" % n)
	TestLib.check(Sfx.started(&"step_") - Sfx.started(&"step_", true) == hero0, "A15 ... as 3D sounds only (never the hero's flat step voices)")
	TestLib.check(String(Sfx._rule(&"estep")[0]) == "estep" and int(Sfx._rule(&"estep")[1]) == 0 and int(Sfx._rule(&"estep")[2]) <= 3, "A15 enemy steps are a low-priority family of their own (at most 3 voices)")
	# a drone does not walk; a far trooper is not heard
	foe.set(&"type", &"sentinel")
	var s1 := Sfx.started(&"step_", true)
	for i in 10:
		foe.global_position += Vector3(0.5, 0.0, 0.0)
		Sfx._poll_enemies()
		await TestLib.frames(host, 2)
	TestLib.check(Sfx.started(&"step_", true) == s1, "A15 a drone makes no footsteps")
	foe.set(&"type", &"operative")
	foe.global_position = Vector3(0.0, 0.0, 80.0)
	Sfx._poll_enemies()
	for i in 10:
		foe.global_position += Vector3(0.5, 0.0, 0.0)
		Sfx._poll_enemies()
		await TestLib.frames(host, 2)
	TestLib.check(Sfx.started(&"step_", true) == s1, "A15 a trooper 80 m away is not heard walking")
	Game.enemies = null
	Game.player = null
	mgr.queue_free()
	foe.queue_free()
	hero.queue_free()
	Sfx.reset_world()
	await TestLib.frames(host, 1)


# --- A17 --------------------------------------------------------------------------------------------------------------------------------------
func _playing_3d() -> int:
	var n := 0
	for p in Sfx._players3d:
		n += 1 if p.playing else 0
	return n


func _a17_voices(host: Node) -> void:
	var cam := Camera3D.new()
	host.add_child(cam)
	cam.global_position = Vector3.ZERO
	cam.make_current()
	await TestLib.frames(host, 1)
	var names: Array[StringName] = [&"impact_metal", &"impact_glass", &"ricochet_metal", &"whizz", &"enemy_shot", &"trooper_alert", &"drone_alert", &"car_crash", &"air_crash", &"horn",
		&"tyre_burst", &"alien_bark_0", &"door_open", &"spike_deploy", &"tank_gear", &"garage_door", &"hero_pain", &"snk_fire", &"pickup", &"heartbeat"]
	Game.quality = 1
	_quiet()
	for nm in names:
		Sfx.play_at(nm, Vector3(3.0, 0.0, 0.0), -20.0)
	var med := _playing_3d()
	TestLib.check(Sfx.voices_3d() == 20 and Sfx._players3d.size() >= 20 and med > 12, "A17 MED mixes %d positional voices at once (12 before; pool %d)" % [med, Sfx.voices_3d()])
	Game.quality = 0
	_quiet()
	for nm in names:
		Sfx.play_at(nm, Vector3(3.0, 0.0, 0.0), -20.0)
	var low := _playing_3d()
	TestLib.check(Sfx.voices_3d() == 12 and low == 12, "A17 LOW keeps 12 (%d)" % low)
	# a full pool of blasts is never robbed by a lesser sound
	Game.quality = 0
	_quiet()
	for i in Sfx.voices_3d():
		var p := Sfx._players3d[i]
		p.stream = Sfx._get(&"bm_large")
		p.play()
		Sfx._prio_3d[i] = 4
		Sfx._fam_3d[i] = "fam%d" % i
		Sfx._name_3d[i] = &"bm_large"
		Sfx._t_3d[i] = Sfx._now()
	var i0 := Sfx.started(&"impact_metal")
	Sfx.play_at(&"impact_metal", Vector3(3.0, 0.0, 0.0))
	var all_blast := true
	for i in Sfx.voices_3d():
		all_blast = all_blast and Sfx._name_3d[i] == &"bm_large" and Sfx._players3d[i].playing
	TestLib.check(all_blast and Sfx.started(&"impact_metal") == i0, "A17 twelve priority-4 voices: a bullet impact does not steal one")
	# far blasts
	Game.quality = 1
	_quiet()
	Sfx.reset_world()
	Sfx._far_blast_t = -100.0
	var b0 := Sfx.started(&"bm_")
	Sfx.play_at(&"bm_huge", Vector3(300.0, 0.0, 0.0))
	TestLib.check(Sfx.pending_count(&"distant_boom") == 1 and Sfx.started(&"bm_") == b0, "A17 an explosion 300 m away: no 3D voice, a distant boom is queued")
	var delay := 0.0
	for i in Sfx.PENDING:
		if Sfx._pend_t[i] >= 0.0 and Sfx._pend_name[i] == &"distant_boom":
			delay = Sfx._pend_t[i]
	TestLib.check(delay > 0.6 and delay < 1.2, "A17 ... arriving with the speed of sound (%.2f s for 300 m)" % delay)
	Sfx.reset_world()
	Sfx._far_blast_t = -100.0
	Sfx.play_at(&"bm_huge", Vector3(100.0, 0.0, 0.0))
	TestLib.check(Sfx.pending_count(&"distant_boom") == 0 and Sfx.started(&"bm_") == b0 + 1, "A17 a blast 100 m away keeps its own 3D voice")
	Sfx.reset_world()
	Sfx._far_blast_t = -100.0
	Sfx.play_at(&"impact_metal", Vector3(300.0, 0.0, 0.0))
	Sfx.play_at(&"bm_huge", Vector3(4000.0, 0.0, 0.0))
	TestLib.check(Sfx.pending_count(&"distant_boom") == 0, "A17 a far bullet impact and a blast 4 km away queue nothing")
	cam.queue_free()
	await TestLib.frames(host, 1)
