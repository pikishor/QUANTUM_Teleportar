extends RefCounted
## Wave 137 audio audit (docs/sprint/audit_w137/audio.md), the live wiring: a real Player, a real VehicleManager with its radio, real vehicles and their weapons, the
## touch overlay driven with real touch events. Like tests/test_w137_audio.gd every check reads what really plays (Sfx.voice_playing / Sfx.started) and what the
## haptic layer was really asked for. Each block fails on the code before the wave.
##   A4  the score keeps running under the car radio and is there after a death, a respawn and leaving the car
##   A5  a wanted level, a chase or a boss takes the score over the radio; no radio by itself in tanks and aircraft; the OFF choice is remembered
##   A8  a hit on the hull of the driven vehicle is heard, shaken and felt      A9  vehicle weapons use their own recordings and kick
##   A10 aircraft crashes and blow-outs at their real call sites               A11 air traffic is heard flying by
##   A12 pausing with the radio on does not start the score under the pause menu
##   A13 touch buttons tick      A14 the touch HORN is the same horn as the key (cooldown, the traffic hears one blast once)
##   A16 dialogue, spike strips, the garage, the boat run, doors and the walker's feet have their cues
## Run: tools/test.sh tests/test_w137_audio_scene.gd

const Env := preload("res://tests/player_env.gd")
const Fixture := preload("res://tests/player_fixture.gd")
const STUB_HERO := "extends Node3D\nvar velocity := Vector3.ZERO\nvar air_time := 0.0\nvar vehicle = null\nvar body = null\nvar hp := 100.0\nvar max_hp := 100.0\n"

var e := Env.new()
var p: Player
var mgr: VehicleManager
var root: Node3D
var host_n: Node


func _pf(n: int) -> void:
	for i in n:
		await host_n.get_tree().process_frame


func _until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await host_n.get_tree().process_frame
	return cond.call()


func _exact(n: StringName) -> int:
	return int(Sfx._started.get(n, 0))


func run(host: Node) -> void:
	host_n = host
	seed(137)
	var saved := {"vib": UiSettings.s_vibration, "haptic": UiSettings.s_haptic, "rm": UiSettings.s_reduce_motion, "radio_off": UiSettings.s_radio_off, "auto": Sfx.auto_music,
		"headless": CarRadio.auto_headless, "last": CarRadio.last_station}
	await e.setup(host)
	p = e.p
	root = e.root
	Fixture.add_floor(root, 400.0)
	mgr = (load("res://scenes/vehicle_manager.tscn") as PackedScene).instantiate() as VehicleManager
	root.add_child(mgr)
	await e.frames(3)
	Sfx.muted = false
	UiSettings.s_vibration = true
	UiSettings.s_haptic = 1
	UiSettings.s_reduce_motion = false
	UiSettings.s_radio_off = false
	Sfx.auto_music = true
	Sfx.boss_active = false
	Sfx.chase_active = false
	Game.heat = 0.0
	await _radio_and_score()
	_radio_choice_file()
	await _hull_hits()
	await _blast_feel()
	await _vehicle_weapons()
	await _crash_sites()
	await _touch()
	await _world_cues()
	await _flyby()
	# --- leave everything as it was
	Game.heat = 0.0
	Sfx.stop_ambience()
	Sfx.stop_music()
	Sfx.reset_world()
	Sfx.radio_on_air = false
	UiSettings.s_vibration = saved["vib"]
	UiSettings.s_haptic = saved["haptic"]
	UiSettings.s_reduce_motion = saved["rm"]
	UiSettings.s_radio_off = saved["radio_off"]
	Sfx.auto_music = saved["auto"]
	CarRadio.auto_headless = saved["headless"]
	CarRadio.last_station = saved["last"]
	Sfx.muted = true
	await e.teardown()


# --- A4 / A5 / A12 ------------------------------------------------------------------------------------------------------------------------------
func _radio_and_score() -> void:
	var r := mgr.radio
	CarRadio.auto_headless = true
	r.muted_by_player = false
	r.song_secs = 600.0                                         # one long song: no talk or ad segment during the test
	Sfx.stop_music()
	Sfx.play_music()
	Sfx.set_music_state(&"explore", true)
	await _pf(3)
	TestLib.check(Sfx.is_music_playing() and Sfx.score_audible(), "on foot the score plays and is heard")
	var car := mgr.spawn_parked(&"sedan", Vector3(100.0, 0.0, 100.0), 0.0)
	await e.prep(car.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	mgr.enter(car)
	var on_air := await _until(func() -> bool: return r.is_audible() and r._player.playing, 1200)       # the station is rendered on a worker thread
	TestLib.check(r.on and on_air, "getting into a car tunes the radio in and it plays")
	var held := await _until(func() -> bool: return not Sfx.score_audible() and Sfx._music.volume_db < -45.0, 240)
	TestLib.check(held and Sfx.is_music_playing() and Sfx.radio_on_air, "A4 under the radio the score keeps RUNNING, held silent (%.0f dB), it is never stopped" % Sfx._music.volume_db)

	# A12: a pause keeps things as they are
	var stream0 := Sfx._music.stream
	Game.state = &"paused"
	await e.frames(3)
	await _pf(40)
	TestLib.check(Sfx.is_music_playing() and not Sfx.score_audible() and Sfx._music.volume_db < -45.0 and Sfx.radio_on_air and r._player.stream_paused,
		"A12 paused with the radio on: the score does not come up under the pause menu (%.0f dB), the radio is paused" % Sfx._music.volume_db)
	Game.state = &"play"
	await e.frames(3)
	await _pf(10)
	TestLib.check(r.is_audible() and not Sfx.score_audible() and Sfx._music.stream == stream0, "A12 resuming: the radio is back, the score was not restarted")

	# A5: the action takes the score over the radio
	Game.heat = 2.0
	var chase := await _until(func() -> bool: return Sfx.music_state == &"chase" and Sfx.score_audible() and r._player.volume_db < -45.0, 600)
	TestLib.check(chase and Sfx.is_music_playing() and Sfx.music_track == &"chase",
		"A5 wanted in a car with the radio on: the chase music plays and is heard (state %s, track %s), the radio steps back (%.0f dB)" % [Sfx.music_state, Sfx.music_track, r._player.volume_db])
	Sfx._sting.stop()
	Sfx._sting_t = -100.0
	Sfx._sting_step = 0
	Game.heat = 3.5
	var combat := await _until(func() -> bool: return Sfx.music_state == &"combat", 600)
	TestLib.check(combat and Sfx.score_audible() and Sfx.music_track == &"combat", "A5 heat 3+: the combat track over the radio (state %s)" % Sfx.music_state)
	TestLib.check(Sfx._sting_step > 0, "A5 ... and the intensity stings fire again (step %d)" % Sfx._sting_step)
	Game.heat = 0.0
	Sfx._state_since = Sfx._state_clock - 30.0
	var back := await _until(func() -> bool: return not Sfx.score_audible() and r._player.volume_db > -20.0, 900)
	TestLib.check(back and r.is_audible(), "A5 the heat is gone: the radio is back on top (%.0f dB), the score steps under it again" % r._player.volume_db)
	Sfx.boss_active = true
	var boss := await _until(func() -> bool: return Sfx.score_audible() and Sfx.music_state == &"boss", 600)
	TestLib.check(boss, "A5 a boss takes the score over the radio too")
	Sfx.boss_active = false
	Sfx._state_since = Sfx._state_clock - 30.0
	await _until(func() -> bool: return not Sfx.score_audible(), 900)

	# A4: death with the radio on, then respawn and out of the car
	TestLib.check(r.is_audible() and mgr.driven == car, "still driving with the radio on before the death")
	Game.die()
	await e.frames(3)
	var death := await _until(func() -> bool: return Sfx.score_audible() and Sfx.music_state == &"death", 300)
	TestLib.check(Game.state == &"dead" and death and Sfx.is_music_playing(), "A4 dying with the radio on: the death music is heard (state %s)" % Sfx.music_state)
	Game.state = &"play"
	Game.do_respawn()
	await e.frames(3)
	if mgr.driven != null:
		mgr.exit_vehicle()
	await e.frames(3)
	var alive := await _until(func() -> bool: return Sfx.score_audible() and not Sfx.radio_on_air and Sfx._music.volume_db > -20.0, 300)
	TestLib.check(alive and Sfx.is_music_playing() and Sfx._music.volume_db > -20.0, "A4 after the death, the respawn and leaving the car the score PLAYS and is heard (%.0f dB)" % Sfx._music.volume_db)
	Game.state = &"menu"
	await e.frames(2)
	await _pf(3)
	TestLib.check(Sfx.is_music_playing() and Sfx.score_audible() and Sfx.music_state == &"menu", "A4 ... and the menu has its music")
	Game.state = &"play"
	await e.frames(2)

	# A5: no radio by itself in tanks and aircraft; OFF is remembered
	TestLib.check(CarRadio.has_radio(&"sedan") and CarRadio.has_radio(&"boat") and not CarRadio.has_radio(&"t_heavy") and not CarRadio.has_radio(&"h_police") and not CarRadio.has_radio(&"p_cub"),
		"A5 cars and boats have a radio that tunes in; tanks, helicopters and planes do not")
	p.hp = p.max_hp
	p.invuln = 0.0
	r.turn_off()
	r.muted_by_player = false
	var tank := mgr.spawn_parked(&"t_heavy", Vector3(130.0, 0.0, 100.0), 0.0)
	await e.prep(tank.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
	mgr.enter(tank)
	await e.frames(3)
	await _pf(3)
	TestLib.check(mgr.driven == tank and not r.on and not Sfx.radio_on_air and Sfx.score_audible(), "A5 in a tank the radio stays off and the score plays")
	mgr.exit_vehicle()
	await e.frames(3)
	car = mgr.spawn_parked(&"sedan", Vector3(100.0, 0.0, 130.0), 0.0)        # (the respawn cleared the first car)
	await e.prep(car.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	mgr.enter(car)
	await e.frames(3)
	TestLib.check(r.on, "back in the car it tunes in again (driven %s, muted %s, off %s)" % [str(mgr.driven == car), str(r.muted_by_player), str(UiSettings.s_radio_off)])
	mgr.exit_vehicle()
	await e.frames(3)
	await e.prep(tank.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
	mgr.enter(tank)
	await e.frames(3)
	TestLib.check(not r.on, "A5 the car's automatic radio does not follow the hero into the tank")
	mgr.exit_vehicle()
	await e.frames(3)
	await e.prep(car.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	mgr.enter(car)
	await e.frames(3)
	var guard := 0
	while r.on and guard < 8:
		r.cycle()                                               # the player cycles through the stations to OFF
		guard += 1
	TestLib.check(not r.on and UiSettings.s_radio_off, "A5 cycling to OFF is remembered as the player's choice")
	mgr.exit_vehicle()
	await e.frames(3)
	var fresh := CarRadio.new()                                # the next world load builds a new radio
	mgr.add_child(fresh)
	fresh.auto_tune(&"sedan")
	TestLib.check(not fresh.on, "A5 a new world's radio does not tune in by itself after the player chose OFF")
	fresh.cycle()
	TestLib.check(fresh.on and not UiSettings.s_radio_off, "A5 switching it on by hand clears the OFF choice")
	fresh.turn_off()
	fresh.queue_free()
	var st := UiSettings.new("user://w137_radio_test.cfg")
	st.radio_off = true
	st.save()
	var st2 := UiSettings.new("user://w137_radio_test.cfg")
	TestLib.check(st2.radio_off and UiSettings.s_radio_off, "A5 the OFF choice is written to and read from the settings file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://w137_radio_test.cfg"))
	UiSettings.s_radio_off = false
	r.turn_off()
	r.muted_by_player = true                                   # the rest of the test drives without the radio
	UiSettings.s_radio_off = true
	car.set_meta(&"w137", true)


# --- A5: the OFF choice and the settings file -------------------------------------------------------------------------------------------------
## The player's OFF choice goes to the settings file through the HUD's live settings object. The test suite (headless, one shared user:// folder) must not write it:
## a test that cycles the radio to OFF in the real scene would leave OFF behind and the next test's automatic tune-in would fail.
func _radio_choice_file() -> void:
	var path := "user://w137_radio_hud_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var st := UiSettings.new(path)
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar settings\n"
	gs.reload()
	var hud := Node.new()
	hud.set_script(gs)
	hud.set(&"settings", st)
	root.add_child(hud)
	hud.add_to_group(&"hud")
	var us: Script = UiSettings
	TestLib.check(host_n.get_tree().get_first_node_in_group(&"hud") == hud, "the test's HUD stand-in is the HUD the settings are saved through")
	UiSettings.s_radio_off = false
	us.set(&"radio_persist_headless", false)
	UiSettings.remember_radio_off(true)
	TestLib.check(UiSettings.s_radio_off and not FileAccess.file_exists(path), "A5 in a headless test run the OFF choice is kept for the session but NOT written to the shared settings file")
	UiSettings.s_radio_off = false
	us.set(&"radio_persist_headless", true)
	UiSettings.remember_radio_off(true)
	var back := UiSettings.new(path)
	TestLib.check(FileAccess.file_exists(path) and back.radio_off and st.radio_off, "A5 on a device (here: forced) the OFF choice is written through the HUD's settings and read back")
	UiSettings.remember_radio_off(false)
	TestLib.check(not UiSettings.new(path).radio_off, "A5 ... and switching the radio on again is written too")
	us.set(&"radio_persist_headless", false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	hud.remove_from_group(&"hud")
	hud.queue_free()
	UiSettings.s_radio_off = true                              # as _radio_and_score left it: the rest of the test drives without the radio


# --- A13: a blast the hero stands in ------------------------------------------------------------------------------------------------------------
func _blast_feel() -> void:
	await e.prep(Vector3(-20.0, 0.0, -20.0), 0.0)
	await e.frames(2)
	var at := p.global_position
	var f0 := GameFeel.fired
	var b0 := UiSettings.buzzed
	WeaponAudio.explosion(at + Vector3(2.0, 0.0, 0.0), 4.0)
	TestLib.check(Game.is_playing() and GameFeel.fired == f0 + 1 and GameFeel.last == &"explosion" and UiSettings.buzzed > b0 and int(UiSettings.last_plan.get("ms", 0)) >= 60,
		"A13 a blast the hero stands in fires the `explosion` game-feel profile: the camera kicks and the phone thumps (%d ms)" % int(UiSettings.last_plan.get("ms", 0)))
	await e.secs(0.3)
	WeaponAudio.explosion(at + Vector3(3.0, 0.0, 0.0), 30.0)
	var inside_ms := int(UiSettings.last_plan.get("ms", 0))
	await e.secs(0.3)
	var f1 := GameFeel.fired
	var b1 := UiSettings.buzzed
	WeaponAudio.explosion(at + Vector3(80.0, 0.0, 0.0), 30.0)
	var outside_ms := int(UiSettings.last_plan.get("ms", 0))
	TestLib.check(GameFeel.fired == f1 and UiSettings.buzzed == b1 + 1, "A13 a huge blast 80 m away is felt (a buzz) but does not kick the camera")
	TestLib.check(inside_ms >= outside_ms and outside_ms > 0, "A13 a huge blast is felt at least as strongly from inside it (%d ms) as from 80 m away (%d ms)" % [inside_ms, outside_ms])
	await e.secs(0.3)
	var f2 := GameFeel.fired
	var b2 := UiSettings.buzzed
	WeaponAudio.explosion(at + Vector3(60.0, 0.0, 0.0), 4.0)
	TestLib.check(GameFeel.fired == f2 and UiSettings.buzzed == b2, "A13 a small blast 60 m away is neither felt nor shaken")
	p.hp = p.max_hp


# --- A8 -----------------------------------------------------------------------------------------------------------------------------------------
func _hull_hits() -> void:
	var car := mgr.spawn_parked(&"sedan", Vector3(60.0, 0.0, 60.0), 0.0)
	await e.prep(car.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	mgr.enter(car)
	await e.frames(3)
	p.invuln = 0.0
	var b0 := UiSettings.buzzed
	var m0 := _exact(&"impact_metal")
	var hurt0 := _exact(&"hurt")
	var f0 := GameFeel.fired
	var hp0: float = car.hp
	p.damage(20.0, car.global_position + Vector3(10.0, 0.0, 0.0))
	TestLib.check(car.hp < hp0, "a hit while driving goes to the vehicle")
	TestLib.check(UiSettings.buzzed == b0 + 1 and _exact(&"impact_metal") == m0 + 1 and Sfx.voice_playing(&"impact_metal") and GameFeel.fired == f0 + 1 and GameFeel.last == &"vehicle_hurt",
		"A8 taking 20 damage in a car: the hull rings (impact_metal plays), the camera shakes and the phone buzzes")
	TestLib.check(_exact(&"hurt") == hurt0, "A8 ... without the on-foot hurt grunt")
	p.damage(20.0, car.global_position + Vector3(10.0, 0.0, 0.0))
	TestLib.check(UiSettings.buzzed == b0 + 1 and GameFeel.fired == f0 + 1, "A8 automatic fire is throttled: a second hit in the same instant adds nothing")
	await e.secs(0.3)
	p.invuln = 0.0
	p.damage(40.0, car.global_position + Vector3(10.0, 0.0, 0.0))
	TestLib.check(GameFeel.last == &"vehicle_heavy_hurt" and UiSettings.buzzed == b0 + 2 and int(UiSettings.last_plan["ms"]) >= 50, "A8 a heavy hit is a heavier reaction (%d ms)" % int(UiSettings.last_plan["ms"]))
	mgr.exit_vehicle()
	await e.frames(3)


# --- A9 -----------------------------------------------------------------------------------------------------------------------------------------
func _vehicle_weapons() -> void:
	var tank := mgr.spawn_parked(&"t_heavy", Vector3(-60.0, 0.0, 60.0), 0.0)
	await e.prep(tank.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
	mgr.enter(tank)
	await e.frames(3)
	TestLib.check(mgr.driven == tank and tank.weapons != null, "the hero drives a tank with weapons")
	if tank.weapons == null:
		return
	var shot0 := _exact(&"shot")
	var flux0 := _exact(&"shot_flux")
	# the main gun
	var v0 := WeaponAudio.vehicle_shots
	var b0 := UiSettings.buzzed
	var fired := false
	for i in 240:
		if tank.weapons.tick(1.0 / 60.0, true):
			fired = true
			break
	TestLib.check(fired and WeaponAudio.vehicle_shots > v0 and not [&"shot", &"shot_flux", &"boom"].has(WeaponAudio.last_vehicle) and Sfx.voice_playing(WeaponAudio.last_vehicle),
		"A9 the tank's main gun plays its own recording (%s)" % WeaponAudio.last_vehicle)
	TestLib.check(UiSettings.buzzed > b0, "A9 ... and kicks in the hand")
	# the coax machine gun
	var ta: TankArms = tank.weapons.tarms
	if ta != null and ta.select(&"coax"):
		var mg0 := Sfx.started(&"shot_v3_rotary")
		var b1 := UiSettings.buzzed
		var n := 0
		for i in 6:
			ta._cd = 0.0
			if ta.fire_now():
				n += 1
			await e.frames(4)
		TestLib.check(n >= 3 and Sfx.started(&"shot_v3_rotary") > mg0 and WeaponAudio.last_vehicle == &"shot_v3_rotary", "A9 the coax machine gun plays the rotary gun (%d rounds, %d voices)" % [n, Sfx.started(&"shot_v3_rotary") - mg0])
		TestLib.check(UiSettings.buzzed > b1 and UiSettings.buzzed - b1 < n, "A9 ... and kicks on every third round, not on each")
	else:
		TestLib.check(false, "A9 the heavy tank has a coax machine gun to test")
	# an aircraft rocket and a bomb through the real launcher
	var r0 := Sfx.started(&"shot_v4_rocket")
	var b2 := UiSettings.buzzed
	var ok := AirRockets.launch(tank, AirArms.ARMS[&"rocket"], tank.global_position + Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.2, -1.0).normalized(), null)
	TestLib.check(ok and Sfx.started(&"shot_v4_rocket") == r0 + 1 and Sfx.voice_playing(&"shot_v4_rocket") and UiSettings.buzzed == b2 + 1, "A9 a rocket leaves with the rocket launch sound and a haptic kick")
	await e.frames(6)
	var g0 := Sfx.started(&"tank_gear", true)
	AirRockets.launch(tank, AirArms.ARMS[&"bomb"], tank.global_position + Vector3(0.0, 6.0, 0.0), Vector3(0.0, 0.0, -1.0), null)
	TestLib.check(Sfx.started(&"tank_gear", true) == g0 + 1 and WeaponAudio.last_vehicle == &"tank_gear", "A9 a bomb leaves the rack with a release clunk")
	TestLib.check(_exact(&"shot") == shot0 and _exact(&"shot_flux") == flux0, "A9 none of the vehicle weapons played the rifle `shot` or `shot_flux` (%d %d)" % [_exact(&"shot") - shot0, _exact(&"shot_flux") - flux0])
	var placeholder := 0
	for path in ["res://scripts/vehicles/air_rockets.gd", "res://scripts/vehicles/tank_arms.gd", "res://scripts/vehicles/air_arms.gd", "res://scripts/vehicles/vehicle_weapons.gd"]:
		var src := FileAccess.get_file_as_string(path)
		for bad in ["play_at(&\"shot\"", "play_at(&\"shot_flux\"", "play_at(&\"boom\""]:
			placeholder += src.count(bad)
	TestLib.check(placeholder == 0, "A9 no vehicle weapon script plays a placeholder shot, flux or boom any more (%d left)" % placeholder)
	mgr.exit_vehicle()
	await e.frames(3)
	# someone else's rocket: heard, not felt
	var b3 := UiSettings.buzzed
	var r1 := Sfx.started(&"shot_v4_rocket")
	AirRockets.launch(tank, AirArms.ARMS[&"rocket"], tank.global_position + Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.2, -1.0).normalized(), null)
	TestLib.check(Sfx.started(&"shot_v4_rocket") == r1 + 1 and UiSettings.buzzed == b3, "A9 a rocket from a machine the hero does not drive is heard but does not buzz")
	if AirRockets.instance != null:                             # the test's rockets do not outlive the test
		for row: Dictionary in AirRockets.instance._live:
			(row["mi"] as Node3D).visible = false
		AirRockets.instance._live.clear()


# --- A10 ----------------------------------------------------------------------------------------------------------------------------------------
func _crash_sites() -> void:
	var heli := mgr.spawn_parked(&"heli", Vector3(-60.0, 0.0, -60.0), 0.0)
	await e.prep(heli.global_position + Vector3(5.0, 0.0, 0.0), 0.0)
	await e.frames(3)
	var hit0 := _exact(&"hit")
	var a0 := Sfx.started(&"air_crash")
	var b0 := UiSettings.buzzed
	AircraftFlight._crash_fx(heli)
	TestLib.check(Sfx.started(&"air_crash") == a0 + 1 and Sfx.voice_playing(&"air_crash") and Sfx.voice_playing(&"impact_metal") and Sfx.last_crash == &"air_crash",
		"A10 an aircraft crash plays the airframe crash and metal")
	TestLib.check(UiSettings.buzzed == b0, "A10 ... somebody else's crash does not buzz")
	await e.secs(0.4)
	heli.driver_is_player = true
	AircraftFlight._crash_fx(heli)
	TestLib.check(UiSettings.buzzed == b0 + 1, "A13 the hero's own aircraft crash is felt")
	heli.driver_is_player = false
	var car := mgr.spawn_parked(&"sedan", Vector3(-70.0, 0.0, -50.0), 0.0)
	await e.frames(2)
	var t0 := Sfx.started(&"tyre_burst")
	car.blow_tires()
	TestLib.check(car.tires_flat > 0.0 and Sfx.started(&"tyre_burst") == t0 + 1 and Sfx.voice_playing(&"tyre_burst"), "A10 a spike strip's blow-out is a tyre burst")
	TestLib.check(_exact(&"hit") == hit0, "A10 no vehicle impact plays the hit-marker tick")
	for path in ["res://scripts/vehicles/aircraft_flight.gd", "res://scripts/vehicles/vehicle_craft.gd", "res://scripts/vehicles/vehicle.gd", "res://scripts/vehicles/vehicle_manager.gd", "res://scripts/freedom/hijack.gd",
			"res://scripts/ambient/near_traffic.gd", "res://scripts/ambient/road_traffic.gd", "res://scripts/roam/roam_runs.gd", "res://scripts/freedom/jobs.gd", "res://scripts/world/city_colliders.gd", "res://scripts/vehicles/air_rockets.gd"]:
		TestLib.check(not FileAccess.get_file_as_string(path).contains("play_at(&\"hit\""), "A10 %s no longer plays the marker tick for an impact" % path.get_file())


# --- A13 / A14 ----------------------------------------------------------------------------------------------------------------------------------
func _touch_at(tc: TouchControls, pos: Vector2, pressed: bool, index := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.pressed = pressed
	ev.position = pos
	tc._input(ev)


func _touch() -> void:
	var car := mgr.spawn_parked(&"sedan", Vector3(60.0, 0.0, -60.0), 0.0)
	await e.prep(car.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	mgr.enter(car)
	await e.frames(3)
	var tc := TouchControls.new()
	root.add_child(tc)
	tc.controls_on = true
	tc.hold_fast_taps = false
	await e.frames(2)
	var horn_b: Dictionary = {}
	for b: Dictionary in TouchControls.BUTTONS:
		if b.get("fn", &"") == &"horn":
			horn_b = b
	TestLib.check(not horn_b.is_empty() and tc.button_visible(horn_b), "the HORN button is on the screen while driving")
	if horn_b.is_empty() or not tc.button_visible(horn_b):
		tc.queue_free()
		return
	var at := tc._button_center(horn_b)
	Sfx._horn_cd = 0.0
	var heard0 := int(mgr.heard.get(&"horn", 0))
	var horn0 := Sfx.started(&"horn")
	var taps0 := tc.horns
	var ticks0 := tc.press_ticks
	var b0 := UiSettings.buzzed
	for i in 5:                                                  # five taps inside half a second
		_touch_at(tc, at, true)
		_touch_at(tc, at, false)
		await e.frames(3)
	TestLib.check(tc.horns == taps0 + 5, "five real touch taps reached the HORN button")
	TestLib.check(int(mgr.heard.get(&"horn", 0)) == heard0 + 1 and Sfx.started(&"horn") == horn0 + 1,
		"A14 five taps in 0.25 s: ONE horn blast (%d) and the traffic hears it once (%d)" % [Sfx.started(&"horn") - horn0, int(mgr.heard.get(&"horn", 0)) - heard0])
	TestLib.check(tc.press_ticks == ticks0 + 5 and UiSettings.buzzed >= b0 + 5 and int(UiSettings.last_plan["ms"]) >= 15, "A13 every touch button press gives a short haptic tick")
	await e.secs(1.1)
	_touch_at(tc, at, true)
	_touch_at(tc, at, false)
	TestLib.check(int(mgr.heard.get(&"horn", 0)) == heard0 + 2 and Sfx.started(&"horn") == horn0 + 2, "A14 a second later the horn sounds again")
	# FIRE does not double the weapon's own kick
	var fire_b: Dictionary = {}
	for b: Dictionary in TouchControls.BUTTONS:
		if b.get("action", &"") == &"fire" and tc.button_visible(b):
			fire_b = b
	if not fire_b.is_empty():
		var t1 := tc.press_ticks
		_touch_at(tc, tc._button_center(fire_b), true, 3)
		_touch_at(tc, tc._button_center(fire_b), false, 3)
		TestLib.check(tc.press_ticks == t1, "A13 FIRE has no extra tick (every shot kicks already)")
	Fixture.release_inputs()
	tc.queue_free()
	mgr.exit_vehicle()
	await e.frames(3)


# --- A16 ----------------------------------------------------------------------------------------------------------------------------------------
func _world_cues() -> void:
	# a citizen's line
	var life: RefCounted = (load("res://scripts/npc/npc_life.gd") as GDScript).new()
	var n0 := Sfx.started(&"npc_blip")
	life.call(&"_say", "NICE NIGHT FOR IT", 2.0)
	TestLib.check(int(life.get(&"lines_said")) == 1 and Sfx.started(&"npc_blip") == n0 + 1 and Sfx.voice_playing(&"npc_blip"), "A16 a spoken line opens with its blip")
	# a spike strip
	var s0 := Sfx.started(&"spike_deploy")
	await e.prep(Vector3(20.0, 0.0, 20.0), 0.0)
	mgr.spikes.lay(p.global_position + Vector3(0.0, 0.0, -8.0), Vector3.FORWARD)
	TestLib.check(Sfx.started(&"spike_deploy") == s0 + 1 and Sfx.voice_playing(&"spike_deploy"), "A16 a spike strip is heard unrolling")
	# the garage
	var car := mgr.spawn_parked(&"sedan", Vector3(40.0, 0.0, 20.0), 0.0)
	await e.prep(car.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	mgr.enter(car)
	await e.frames(3)
	var g0 := Sfx.started(&"garage_door")
	var kept := mgr.save_driven()
	TestLib.check(kept and Sfx.started(&"garage_door") == g0 + 1, "A16 saving the car to the garage runs the shutter")
	mgr.exit_vehicle()
	await e.frames(3)
	# the boat run
	var run := BoatRun.new()
	root.add_child(run)
	run.set_physics_process(false)
	var m0 := Sfx.started(&"mission_start")
	run.begin()
	TestLib.check(run.running and Sfx.started(&"mission_start") == m0 + 1, "A16 the boat run starts with a cue")
	var f0 := Sfx.started(&"ui_contract_fail")
	run.cancel("TEST")
	TestLib.check(not run.running and Sfx.started(&"ui_contract_fail") == f0 + 1, "A16 ... and ends with one")
	await e.secs(0.2)
	run.begin()
	run.elapsed = 30.0
	var c0 := Sfx.started(&"ui_contract_complete")
	run._finish(true)
	TestLib.check(Sfx.started(&"ui_contract_complete") == c0 + 1, "A16 a finished boat run plays the completion cue")
	run.queue_free()
	# the walker's feet
	var walker := mgr.spawn_parked(&"t_walker", Vector3(20.0, 0.0, 60.0), 0.0)
	await e.frames(2)
	if walker != null and TankMoves.mode(walker) == &"walker":
		var st0 := TankMoves.steps
		var w0 := Sfx.started(&"tank_gear", true)
		for i in 60:
			TankMoves.velocity(walker, Vector3.FORWARD, 4.0, 1.0 / 30.0)                 # 8 m of walking
		TestLib.check(TankMoves.steps > st0 and Sfx.started(&"tank_gear", true) > w0, "A16 a walking tank's feet are heard (%d footfalls)" % (TankMoves.steps - st0))
	else:
		TestLib.check(false, "A16 the roster has a walker to test")
	# doors: the building door has its own sounds
	var src := FileAccess.get_file_as_string("res://scripts/interiors_gameplay/interior_gameplay.gd")
	TestLib.check(src.contains("Sfx.play(&\"door_open\"") and src.contains("Sfx.play(&\"door_close\"") and not src.contains("Sfx.play(&\"car_door\""), "A16 entering and leaving a building plays a building door, not a car door")
	var d0 := Sfx.started(&"door_")
	Sfx.play(&"door_open", -4.0)
	Sfx.play(&"door_close", -4.0)
	TestLib.check(Sfx.started(&"door_") == d0 + 1 and Sfx.voice_playing(&"door_open"), "A16 the door sounds play (and never stack inside 0.1 s)")


# --- A11 ----------------------------------------------------------------------------------------------------------------------------------------
func _flyby() -> void:
	var at := AirTraffic.new()
	root.add_child(at)
	await e.frames(2)
	at.fast_forward(240.0)
	var pick: AirTraffic.Flight = null
	for f in at.flights:
		if f.airborne and f.vehicle == null and f.gone <= 0.0:
			pick = f
			break
	TestLib.check(pick != null, "the air traffic has a flight in the air (%d flights)" % at.flights.size())
	if pick == null:
		at.queue_free()
		return
	at.set_physics_process(false)
	var gs := GDScript.new()
	gs.source_code = STUB_HERO
	gs.reload()
	var stub := Node3D.new()
	stub.set_script(gs)
	root.add_child(stub)
	var wp := at.world_pos(pick)
	stub.global_position = Vector3(wp.x + 60.0, wp.y - 80.0, wp.z)
	var real := Game.player
	Game.player = stub
	Sfx.start_ambience()
	Sfx._poll_emitters()
	Sfx._step_emitters()
	var fe := Sfx._fly_emitters[0]
	TestLib.check(Sfx._fly_target[0] == pick and fe.playing and fe.volume_db > -30.0 and Sfx.voice_playing(&"engine_") and fe.global_position.distance_to(wp) < 1.0,
		"A11 an aircraft of the air traffic 100 m away is heard flying by (%s, %s)" % [pick.kind, Sfx._fly_name[0]])
	stub.global_position = Vector3(wp.x + 3000.0, 0.0, wp.z)
	Sfx._poll_emitters()
	Sfx._step_emitters()
	TestLib.check(Sfx._fly_target[0] != pick, "A11 ... and not from 3 km away")
	Game.player = real
	Sfx.stop_ambience()
	Sfx.reset_world()
	stub.queue_free()
	at.queue_free()
	await e.frames(2)
