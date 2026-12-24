extends RefCounted
## W148 MUSIC PER DISTRICT AND RIDE (tools/music/compose_w148.py, AudioDirector.calm_track, Sfx.track_wanted). The score of Wave 146 was one explore track in 11 moods.
##  M1 files: nine tracks of five stems with their MIDI, the measured loudness, peak and seam of the encoded files (tools/music/manifest_w148.json, checked against the files' sizes and lengths)
##  M2 the tracks mixed here by the engine: no sample over full scale, the peak under -5 dBFS, every track unlike every other (tempo and rhythm)
##  M3 [old fails] on foot each district plays its own track after the opening of the main theme; out of the city the theme stays; walking on the line between two districts does not flip it
##  M4 [old fails] each ride plays a track of its kind, the pitch and the mix of Wave 146 stay; the full band comes in after the opening
##  M5 a fight still takes the combat track, and the calm track comes back after it
## Nobody has listened to the tracks: every check is a number. Old behaviour: W148A_OLD=1.

const Lib := preload("res://tests/w120_reach_lib.gd")
const DIR := "res://assets/audio/"
const TIMEOUT_SECONDS := 140.0
const TRACKS := ["spice", "forge", "rain", "glass", "drive", "redline", "iron", "ascent", "undertow"]
const RIDES := {&"sedan": &"drive", &"bike": &"redline", &"tank": &"iron", &"heli": &"ascent", &"jet": &"ascent", &"boat": &"undertow"}
const SPOTS := [Vector3(-100, 0.5, -96), Vector3(100, 0.5, -96), Vector3(-100, 0.5, 96), Vector3(100, 0.5, 96)]
var L: Lib


func _files() -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/music/manifest_w148.json"))
	var bad: Array[String] = []
	var tempos := {}
	for t: String in TRACKS:
		var row: Dictionary = (man["tracks"] as Dictionary).get(t, {})
		if row.is_empty():
			bad.append(t + " missing")
			continue
		tempos[int(row["bpm"])] = true
		if absf(float(row["lufs"]) + 22.0) > 1.0 or float(row["peak_db"]) > -6.0:
			bad.append("%s %.1f LUFS %.1f dB" % [t, row["lufs"], row["peak_db"]])
		var bar := float(row["bar_samples"]) / 44100.0
		if absf(bar - 240.0 / float(row["bpm"])) > 0.01 * bar:
			bad.append("%s tempo" % t)
		for st: String in row["stems"]:
			var r: Dictionary = row["stems"][st]
			var path := DIR + String(r["file"])
			var s := load(path) as AudioStreamOggVorbis
			if s == null or absf(s.get_length() - bar * float(r["bars"])) > 0.0005:
				bad.append("%s length" % r["file"])
			if FileAccess.get_file_as_bytes(path).size() != int(r["bytes"]) or float(r["seam"]) > 1.0 or float(r["lufs"]) < -36.0:
				bad.append("%s size, seam %.2f or level %.1f" % [r["file"], r["seam"], r["lufs"]])
			if FileAccess.get_file_as_bytes("res://tools/music/midi/%s_%s.mid" % [t, st]).size() < 200:
				bad.append("%s_%s.mid" % [t, st])
	TestLib.check(bad.is_empty(), "M1 nine tracks of five stems: about -22 LUFS, peak under -6 dBFS, click-free seams, whole bars, a MIDI source each (bad: %s)" % str(bad))
	TestLib.check(tempos.size() == 9 and man["listened"] == false, "M1 nine different tempos (%s); the manifest says that nobody has listened" % str(tempos.keys()))


## [peak dB, clipped samples, brightness dB, low share dB, loudness of every 50 ms] of 12 s of a track with all five stems up, mixed by the engine's own decoder.
func _measure(track: StringName) -> Array:
	var st := Sfx._build_track(track)
	if st == null:
		return []
	var vols: Array[float] = []
	for i in 5:
		vols.append(st.get_sync_stream_volume(i))
		st.set_sync_stream_volume(i, 0.0)
	var pb := st.instantiate_playback()
	pb.start(0.0)
	var peak := 0.0
	var clipped := 0
	var e := 1.0e-9
	var hi := 1.0e-9
	var lo := 1.0e-9
	var last := 0.0
	var slow := 0.0
	var env := PackedFloat32Array()
	for _k in 240:
		var buf := pb.mix_audio(1.0, 2205)
		var e0 := e
		for i in range(0, buf.size(), 2):                       # every other sample: enough for level and colour
			var x := buf[i].x
			var a := absf(x)
			peak = maxf(peak, a)
			clipped += 1 if a >= 0.999 else 0
			e += x * x
			hi += (x - last) * (x - last)
			slow += (x - slow) * 0.04
			lo += slow * slow
			last = x
		env.append(e - e0)
	for i in 5:
		st.set_sync_stream_volume(i, vols[i])
	return [linear_to_db(peak), clipped, 10.0 * log(hi / e) / log(10.0), 10.0 * log(lo / e) / log(10.0), env]


## Pearson correlation of two loudness curves: 1 = the same rhythm.
func _alike(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var ma := 0.0
	var mb := 0.0
	for i in a.size():
		ma += a[i] / a.size()
		mb += b[i] / b.size()
	var ab := 0.0
	var aa := 1.0e-9
	var bb := 1.0e-9
	for i in a.size():
		ab += (a[i] - ma) * (b[i] - mb)
		aa += (a[i] - ma) * (a[i] - ma)
		bb += (b[i] - mb) * (b[i] - mb)
	return ab / sqrt(aa * bb)


func _mix() -> void:
	var rows := {}
	var ok := true
	for t: String in ["explore"] + TRACKS:
		var m := _measure(StringName(t))
		if m.is_empty():
			ok = false
			continue
		rows[t] = m
		print("W148MUSIC %-9s peak %.1f dBFS, %d clipped, brightness %.1f dB, low share %.1f dB" % [t, m[0], m[1], m[2], m[3]])
		ok = ok and float(m[0]) < -5.0 and float(m[0]) > -20.0 and int(m[1]) == 0
	TestLib.check(ok and rows.size() == 10, "M2 all five stems together, mixed by the engine: no clipped sample, peak between -20 and -5 dBFS in all %d tracks" % rows.size())
	var twins: Array[String] = []
	for a: String in rows:
		for b: String in rows:
			if a < b and Sfx.TRACK_BPM[StringName(a)] == Sfx.TRACK_BPM[StringName(b)]:
				twins.append(a + "=" + b)
			if a < b and _alike(rows[a][4], rows[b][4]) > 0.6:
				twins.append(a + "~" + b)
	TestLib.check(twins.is_empty(), "M2 no two tracks share a tempo or a rhythm (loudness curves of 12 s correlate under 0.6; twins: %s)" % str(twins))


func _settle(want: StringName, sec := 4.0) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0) and (Sfx.music_track != want or Sfx._xfade < 1.0):
		await L.f(1)


func _foot() -> void:
	var got: Array = []
	for d in 4:
		await L.tp(SPOTS[d], 0.0)
		Sfx._mood_clock = 2.0                                      # set-up: the start of a block
		await _settle(&"explore")
		var theme := Sfx.music_track == &"explore" and Sfx.wanted_layer() == StringName("music_district_%d" % d)
		Sfx._mood_clock = 60.0
		Sfx._district_t = 100.0
		await _settle(AudioDirector.DISTRICT_TRACKS[d])
		got.append(Sfx.music_track if theme and Sfx._music.playing and Sfx._music.stream == Sfx._track_streams.get(Sfx.music_track) else &"theme missing")
	TestLib.check(got == Array(AudioDirector.DISTRICT_TRACKS), "M3 [old fails] the theme opens, then each district plays its own track: %s" % str(got))
	TestLib.check(Sfx.wanted_layer() == &"" and is_zero_approx(Sfx.music_pitch_semitones()), "M3 a district's track plays at its own pitch without the theme's colour layer")
	var row0: Array = Array(Sfx._stem_target)
	Sfx._track_t = AudioDirector.ARRANGE_SEC + 1.0
	Sfx._poll_music_state()
	TestLib.check(Array(Sfx._stem_target) != row0, "M3 the arrangement changes after %.0f s (%s -> %s)" % [AudioDirector.ARRANGE_SEC, str(row0), str(Sfx._stem_target)])
	Sfx._district_t = 0.0
	(Game.player as Node3D).global_position = Vector3(-3.0, 0.5, 96.0)
	Sfx._step_music_district(0.5)
	var held := Sfx.track_wanted(&"explore")
	Sfx._step_music_district(AudioDirector.ARRANGE_SEC)
	TestLib.check(held == &"glass" and Sfx.track_wanted(&"explore") == &"rain", "M3 [old fails] three metres over the line the track holds (%s) and follows after %.0f s (%s)" % [held, Sfx.DISTRICT_HOLD, Sfx.track_wanted(&"explore")])
	TestLib.check(AudioDirector.calm_track(&"foot", 60.0, 2, false) == &"explore", "M3 out of the city the main theme stays")


## Set-up: no boss that wandered in (his theme rightly beats every other), no men about.
func _calm() -> void:
	(Game.enemies as EnemyManager).clear()
	Sfx.boss_active = false


func _rides() -> void:
	var mgr := Game.vehicles as VehicleManager
	var was := UiSettings.s_radio_off
	UiSettings.s_radio_off = true                                  # the player's own RADIO OFF: the score is what is heard in the vehicle
	await L.tp(SPOTS[3], 0.0)
	TestMode.no_heat = true                                        # a passer-by who saw the car taken called the patrol once: alert music for 4 s, rightly
	Game.heat = 0.0
	_calm()
	var t1 := Time.get_ticks_msec()
	while not Sfx.music_state in [&"explore", &"driving"] and Time.get_ticks_msec() - t1 < 12000:       # set-up: an alert of the walk before is held for MUSIC_MIN_HOLD (6 s)
		await L.f(1)
	var bad: Array[String] = []
	var full := true
	for kind: StringName in RIDES:
		while mgr.list.size() >= mgr.cap():
			mgr._release(mgr.list[mgr.list.size() - 1])
		_calm()
		var car := mgr.spawn_parked(kind, Vector3(100.0, 0.0, 100.0), 0.0)
		await L.f(3)
		mgr.enter(car)
		await _settle(RIDES[kind])
		if Sfx.music_track != RIDES[kind] or Sfx.music_state != &"driving":
			bad.append("%s %s in %s, heat %.1f, %s" % [kind, Sfx.music_track, Sfx.music_state, Game.heat, Sfx.vehicle_family])
		Sfx._track_t = AudioDirector.RIDE_OPEN_SEC + 1.0
		Sfx._poll_music_state()
		full = full and Sfx._stem_target[4] > -12.0 and Sfx._stem_target[3] > -12.0
		mgr.exit_vehicle()
		await L.f(4)
		mgr._release(car)
	TestLib.check(bad.is_empty(), "M4 [old fails] car, bike, tank, helicopter, plane and boat each play the track of their kind (wrong: %s)" % str(bad))
	TestLib.check(full, "M4 [old fails] after the opening the full band plays, drums and melody, in every ride")
	UiSettings.s_radio_off = was
	TestMode.no_heat = false


func _fight() -> void:
	Sfx._mood_clock = 60.0
	Sfx._district_t = 100.0
	_calm()
	Game.heat = 4.0
	await _settle(&"combat")
	var fight := Sfx.music_track
	Game.heat = 0.0
	_calm()
	await _settle(&"glass", 16.0)
	TestLib.check(fight == &"combat" and Sfx.music_track == &"glass", "M5 [old fails] a fight takes the combat track and the district's track comes back after it (%s, %s)" % [fight, Sfx.music_track])
	var stream := Sfx._music.stream
	Game.state = &"paused"
	await L.f(40)
	var held := Sfx._music.stream
	Game.state = &"play"
	await L.f(20)
	TestLib.check(held == stream and Sfx._music.stream == stream and Sfx.music_track == &"glass", "M5 a pause keeps the district's track running, it is not swapped or restarted")


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	_files()
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	_mix()
	Sfx.muted = false
	Sfx.hour_override = 12.0
	if not Sfx.is_music_playing():
		Sfx.play_music()
	Sfx.set_music_state(&"explore", true)
	await L.f(10)
	await _foot()
	await _rides()
	await _fight()
	Sfx.hour_override = -1.0
