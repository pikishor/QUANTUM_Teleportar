extends RefCounted
## WAVE 146 AUDIO VARIETY, CAPTURED (score_w145 gap 2 "Heard and varied": "add ambience / music variety by district and a mix per vehicle"; Audio 6: "music and ambience
## variety unknown"). The real main scene as a phone (844x390), nothing muted, the buses RECORDED (AudioEffectRecord on Master, Music and Ambient at once; the Dummy driver
## mixes in real time, tests/test_w144_audio_capture.gd). What is new and what is measured:
##   V1 rules: the four district weights sum to 1 and a place deep in a district hears that district alone; every vehicle family has a mix row and a mood; no two moods
##      are the same arrangement (pitch + stems); on foot the score rotates through three moods
##   V2 files: the four district beds are mono OGG loops of 10 s or more, the licence note is in art_sources/audio_w146/ and docs/AUDIO_SOURCES.md, and the audio folder is
##      still inside its OLD 27 MB budget (nothing raised)
##   V3 [old fails] the hero stands in each of the four districts in turn: that district's bed plays (its level is read), the opposite district's bed is stopped, at most
##      two district players run, and the RECORDED Ambient bus differs from district to district (brightness = level of the sample-to-sample difference against the level)
##   V4 [old fails] the hero sits in a car, a bike, a tank, a helicopter, a plane and a boat in turn (radio off so the score is heard): the family is right, the Music and
##      Ambient buses stand at the family's mix (read from AudioServer), the cabin low-pass on the Ambient bus is the family's, the score plays the family's mood (pitch and
##      stem targets) and the six RECORDED Music buses differ (brightness spread; old: 1.2 dB)
##   V5 [old fails] on foot, after the rotation time, the score moves to the next mood (pitch glides, the flute comes in) and comes back to pitch 0 for a fight
##   V6 nothing clips: Master bus peak at or under 0 dB and recorded sample peak under -0.3 dBFS in every part; leaving the vehicle gives the plain mix back
## W146_OLD=1 switches the variety off (Sfx.variety_w146 = false): V3, V4 and V5 fail. With W146_AUDIO_DIR set the test writes one WAV per part (mono 22.05 kHz) and
## variety_levels.txt there. Numbers in docs/sprint/progress/w146-audio-store.md.
## Run: tools/test.sh tests/test_w146_audio_variety.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const REC_SEC := 2.0
const SETTLE_SEC := 2.4
const CLIP_DB := -0.3
const PLACES := [Vector3(-170.0, 0.0, -170.0), Vector3(170.0, 0.0, -170.0), Vector3(-170.0, 0.0, 170.0), Vector3(170.0, 0.0, 170.0)]      # market, foundry, slums, towers
const VISIT := [0, 1, 3, 2]            ## the walk round the city: the district across the centre is never the one just left (its bed has faded out by then)
const RIDES := [[&"sedan", &"car"], [&"bike", &"bike"], [&"tank", &"tank"], [&"heli", &"rotor"], [&"jet", &"plane"], [&"boat", &"boat"]]
const BUSES: Array[StringName] = [&"Master", &"Music", &"Ambient"]

var L: Lib
var p: Player
var recs := {}                 ## bus -> AudioEffectRecord
var lines: Array[String] = []
var dir := ""
var master_peak := -200.0
var worst_sample := -200.0


func _db(lin: float) -> float:
	return 20.0 * log(maxf(lin, 1.0e-7)) / log(10.0)


func _real(sec: float) -> void:
	var t0 := Time.get_ticks_usec()
	var mi := AudioServer.get_bus_index(&"Master")
	while float(Time.get_ticks_usec() - t0) / 1.0e6 < sec:
		await L.f(1)
		master_peak = maxf(master_peak, maxf(AudioServer.get_bus_peak_volume_left_db(mi, 0), AudioServer.get_bus_peak_volume_right_db(mi, 0)))


## How many of the (brightness, low share) pairs are unlike every other one by `tol` dB or more in at least one of the two.
func _unlike(a: Array, b: Array, tol: float) -> int:
	var n := 0
	for i in a.size():
		var alone := true
		for j in a.size():
			if i != j and absf(float(a[i]) - float(a[j])) < tol and absf(float(b[i]) - float(b[j])) < tol:
				alone = false
		n += 1 if alone else 0
	return n


## Records the three buses for REC_SEC of real time. Returns bus -> {rms, peak, bright (dB: the level of the sample-to-sample difference over the level), wav}.
func _capture(tag: String, save_bus: StringName) -> Dictionary:
	for b in BUSES:
		(recs[b] as AudioEffectRecord).set_recording_active(true)
	await _real(REC_SEC)
	var out := {}
	for b in BUSES:
		var r := recs[b] as AudioEffectRecord
		r.set_recording_active(false)
		var wav := r.get_recording()
		var ft := {"rms": -120.0, "peak": -120.0, "bright": 0.0}
		if wav != null and wav.data.size() > 0:
			ft = _features(wav, tag if b == save_bus else "")
		out[b] = ft
	worst_sample = maxf(worst_sample, float(out[&"Master"]["peak"]))
	return out


func _features(wav: AudioStreamWAV, save_as: String) -> Dictionary:
	var ch := 2 if wav.stereo else 1
	var data := wav.data
	var frames := data.size() / (2 * ch)
	var half := PackedByteArray()
	half.resize((frames / 2) * 2)
	var sq := 0.0
	var dsq := 0.0
	var pk := 0.0
	var prev := 0.0
	var acc := 0.0
	var lp := 0.0
	var lsq := 0.0
	var lp_a := 1.0 - exp(-TAU * 300.0 / float(wav.mix_rate))        # a one-pole low-pass at 300 Hz: the share of the sound that is low
	for i in frames:
		var o := i * 2 * ch
		var v := float(data.decode_s16(o)) / 32768.0
		if ch == 2:
			v = (v + float(data.decode_s16(o + 2)) / 32768.0) * 0.5
		sq += v * v
		var d := v - prev
		dsq += d * d
		prev = v
		lp += lp_a * (v - lp)
		lsq += lp * lp
		pk = maxf(pk, absf(v))
		if i % 2 == 0:
			acc = v
		else:
			half.encode_s16((i / 2) * 2, clampi(int((acc + v) * 0.5 * 32767.0), -32768, 32767))
	if save_as != "" and dir != "":
		var out := AudioStreamWAV.new()
		out.format = AudioStreamWAV.FORMAT_16_BITS
		out.stereo = false
		out.mix_rate = wav.mix_rate / 2
		out.data = half
		out.save_to_wav(dir + "/" + save_as + ".wav")
	var n := maxf(float(frames), 1.0)
	return {"rms": _db(sqrt(sq / n)), "peak": _db(pk), "bright": _db(sqrt(dsq / n)) - _db(sqrt(sq / n)), "low": _db(sqrt(lsq / n)) - _db(sqrt(sq / n)), "sec": float(frames) / float(wav.mix_rate)}


func _spread(vals: Array) -> float:
	var lo := 1.0e9
	var hi := -1.0e9
	for v in vals:
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	return hi - lo


func _distinct(vals: Array, tol: float) -> int:
	var seen: Array = []
	for v in vals:
		var is_new := true
		for s in seen:
			if absf(float(s) - float(v)) < tol:
				is_new = false
		if is_new:
			seen.append(v)
	return seen.size()


func _rules() -> void:
	var ok := true
	for i in 4:
		var w := AudioDirector.district_weights(PLACES[i].x, PLACES[i].z)
		ok = ok and absf(w[0] + w[1] + w[2] + w[3] - 1.0) < 0.001 and w[i] > 0.999
	var mid := AudioDirector.district_weights(0.0, 0.0)
	var edge := AudioDirector.district_weights(0.0, -170.0)
	TestLib.check(ok and absf(mid[0] - 0.25) < 0.001 and absf(edge[0] - 0.5) < 0.001 and absf(edge[1] - 0.5) < 0.001 and edge[2] < 0.001,
		"V1 the district weights sum to 1, a place deep in a district hears it alone, a district line is half and half, the centre is a quarter each")
	var fams_ok := true
	var arrangements := {}
	for fam: StringName in AudioDirector.VEHICLE_MIX:
		var row: Dictionary = AudioDirector.VEHICLE_MIX[fam]
		fams_ok = fams_ok and float(row["music"]) <= 0.0 and float(row["ambient"]) <= 0.0 and (fam == &"foot" or AudioDirector.MOODS.has(row["mood"]))
	for m: StringName in AudioDirector.MOODS:
		arrangements["%s %s" % [AudioDirector.mood_semitones(m), str(AudioDirector.mood_stems(m, Sfx.MUSIC_STATES[&"driving" if m == &"cruise" else &"explore"]))]] = true
	var rot := {}
	for k in 6:
		rot[AudioDirector.mood_for(&"foot", float(k) * AudioDirector.MOOD_ROTATE_SEC + 1.0)] = true
	var fam_ok := AudioDirector.vehicle_family(null) == &"foot" and AudioDirector.vehicle_family(&"sedan") == &"car" and AudioDirector.vehicle_family(&"t_heavy") == &"tank" \
		and AudioDirector.vehicle_family(&"h_attack") == &"rotor" and AudioDirector.vehicle_family(&"p_jumbo") == &"plane" and AudioDirector.vehicle_family(&"jetski") == &"boat" \
		and AudioDirector.vehicle_family(&"truck") == &"heavy" and AudioDirector.vehicle_family(&"skiff") == &"hover" and AudioDirector.vehicle_family(&"scooter") == &"bike"
	TestLib.check(fams_ok and fam_ok and AudioDirector.VEHICLE_MIX.size() == 9 and arrangements.size() == AudioDirector.MOODS.size() and AudioDirector.MOODS.size() >= 11 and rot.size() == 3,
		"V1 nine vehicle families each have a mix row and a mood, the %d moods are %d different arrangements, the walk rotates through %d moods" % [AudioDirector.MOODS.size(), arrangements.size(), rot.size()])


func _files() -> void:
	var ok := 0
	for bed: StringName in AudioDirector.DISTRICT_BEDS:
		var v := Sfx.variants_of(bed)
		if not v.is_empty() and v[0] is AudioStreamOggVorbis and (v[0] as AudioStreamOggVorbis).get_length() >= 10.0:
			ok += 1
	var total := 0
	for n in DirAccess.get_files_at("res://assets/audio/"):
		if n.ends_with(".wav") or n.ends_with(".ogg"):
			total += FileAccess.open("res://assets/audio/" + n, FileAccess.READ).get_length()
	var lic := FileAccess.get_file_as_string("res://../art_sources/audio_w146/LICENSE.txt")
	var src := FileAccess.get_file_as_string("res://../docs/AUDIO_SOURCES.md")
	TestLib.check(ok == 4 and float(total) / 1048576.0 <= 27.0, "V2 the four district beds are OGG loops of 10 s or more (%d of 4) and the audio folder is %.2f MB, inside the old 27 MB budget" % [ok, float(total) / 1048576.0])
	TestLib.check(lic.contains("CC0") and src.contains("amb_market") and src.contains("make_w146.py"), "V2 the licence note of the new beds is written down (art_sources/audio_w146/LICENSE.txt, docs/AUDIO_SOURCES.md)")


func _dry() -> void:
	if is_instance_valid(Game.atmosphere):
		Game.atmosphere.set(&"rain_enabled", false)
		Game.atmosphere.set(&"rain_out", 0.0)
		Game.atmosphere.set(&"rain_target", 0.0)
		Game.atmosphere.set(&"rain_now", 0.0)
	Sfx._distant_in = 999.0
	Sfx._thunder_in = 999.0


func _districts() -> void:
	var bright: Array = []
	var low: Array = []
	var levels_ok := true
	var players_ok := true
	lines.append("district | bed dB (market foundry slums towers) | players on | Ambient rec RMS dBFS | brightness / low share dB | Master rec RMS")
	for i: int in VISIT:
		await L.tp(PLACES[i] + Vector3(0.0, 0.5, 0.0), 0.0)
		_dry()
		Sfx._place_t = 0.0
		await _real(SETTLE_SEC)
		_dry()
		var cap: Dictionary = await _capture("district_%s" % Sfx.DISTRICTS[i], &"Ambient")
		var on := 0
		for bed: StringName in AudioDirector.DISTRICT_BEDS:
			on += 1 if (Sfx._amb[bed] as AudioStreamPlayer).playing else 0
		var own := Sfx.district_bed_db(i)
		var far := Sfx.district_bed_db(3 - i)
		levels_ok = levels_ok and own > -12.0 and far <= Sfx.OFF_DB and (Sfx._amb[AudioDirector.DISTRICT_BEDS[i]] as AudioStreamPlayer).playing and not (Sfx._amb[AudioDirector.DISTRICT_BEDS[3 - i]] as AudioStreamPlayer).playing
		players_ok = players_ok and on >= 1 and on <= 2
		bright.append(float(cap[&"Ambient"]["bright"]))
		low.append(float(cap[&"Ambient"]["low"]))
		lines.append("%-8s | %6.1f %6.1f %6.1f %6.1f | %d | %6.1f | %6.1f / %6.1f | %6.1f" % [Sfx.DISTRICTS[i], Sfx.district_bed_db(0), Sfx.district_bed_db(1), Sfx.district_bed_db(2), Sfx.district_bed_db(3), on,
			float(cap[&"Ambient"]["rms"]), float(cap[&"Ambient"]["bright"]), float(cap[&"Ambient"]["low"]), float(cap[&"Master"]["rms"])])
	TestLib.check(levels_ok and players_ok, "V3 [old fails] in each district its own bed plays (over -12 dB) and the opposite district's is stopped; one or two district players run at a time (%s, %s)" % [levels_ok, players_ok])
	var f1 := func(v: float) -> float: return snappedf(v, 0.1)
	TestLib.check(_spread(bright) >= 3.0 and _unlike(bright, low, 1.0) == 4, "V3 [old fails] the recorded Ambient bus is a different sound in each district: brightness %s dB (spread %.1f, want 3 or more), low share %s dB, %d of 4 unlike every other by 1 dB or more" % [
		str(bright.map(f1)), _spread(bright), str(low.map(f1)), _unlike(bright, low, 1.0)])


func _rides() -> void:
	var mgr := Game.vehicles as VehicleManager
	var was_radio := UiSettings.s_radio_off
	UiSettings.s_radio_off = true                      # the player's own RADIO OFF choice: the score is what is heard in the vehicle
	Sfx.director_on = false                            # the weather / hour offsets off: the stem targets are the mood's own row
	var mi := AudioServer.get_bus_index(&"Music")
	var ai := AudioServer.get_bus_index(&"Ambient")
	var user_m := float(Sfx._user_db.get(&"Music", 0.0))
	var user_a := float(Sfx._user_db.get(&"Ambient", 0.0))
	var fam_ok := true
	var bus_ok := true
	var cab_ok := true
	var mood_ok := true
	var rms: Array = []
	var bright: Array = []
	var low: Array = []
	var semis := {}
	lines.append("ride     | family | Music bus dB | Ambient bus dB | cabin Hz | mood   | pitch st | stem targets dB (pad pulse bass perc lead) | Music rec RMS | brightness | Master rec RMS / peak")
	await L.tp(Vector3(100.0, 0.5, 96.0), 0.0)
	for ride: Array in RIDES:
		while mgr.list.size() >= mgr.cap():                # set-up: room in the vehicle pool for the ride
			mgr._release(mgr.list[mgr.list.size() - 1])
		var car := mgr.spawn_parked(ride[0], Vector3(100.0, 0.0, 100.0), 0.0)
		await L.f(4)
		mgr.enter(car)
		_dry()
		await _real(SETTLE_SEC)
		var row := AudioDirector.vehicle_mix(ride[1])
		var mood: StringName = row["mood"]
		var want_stems: Array = AudioDirector.mood_stems(mood, Sfx.MUSIC_STATES[&"driving"])
		var cap: Dictionary = await _capture("ride_%s" % ride[1], &"Master")
		var st_ok := true
		for k in 5:
			st_ok = st_ok and absf(Sfx._stem_target[k] - float(want_stems[k])) < 0.6
		fam_ok = fam_ok and Sfx.vehicle_family == ride[1] and mgr.driven == car
		bus_ok = bus_ok and absf(AudioServer.get_bus_volume_db(mi) - (user_m + float(row["music"]) + Sfx._duck_db(&"Music"))) < 0.3 \
			and absf(AudioServer.get_bus_volume_db(ai) - (user_a + float(row["ambient"]) + Sfx._duck_db(&"Ambient"))) < 0.3 and absf(Sfx.vehicle_mix_db(&"Music") - float(row["music"])) < 0.05 \
			and absf(Sfx.vehicle_mix_db(&"Ambient") - float(row["ambient"])) < 0.05                    # a sting's duck (the first drive) comes on top of the family's mix
		var lp_a := Sfx._find_lowpass(&"Ambient")
		cab_ok = cab_ok and absf(Sfx.ambient_cutoff_hz() - minf(float(row["cabin_hz"]), lerpf(20500.0, 900.0, Sfx._muffle))) < 60.0 and lp_a != null and absf(lp_a.cutoff_hz - Sfx.ambient_cutoff_hz()) < 60.0
		mood_ok = mood_ok and Sfx.music_mood == mood and absf(Sfx.music_pitch_semitones() - AudioDirector.mood_semitones(mood)) < 0.05 and st_ok and Sfx.music_state == &"driving" \
			and absf(Sfx._music.pitch_scale - pow(2.0, AudioDirector.mood_semitones(mood) / 12.0)) < 0.002 and Sfx.score_audible()
		semis[Sfx.music_pitch_semitones()] = true
		rms.append(float(cap[&"Music"]["rms"]))
		bright.append(float(cap[&"Music"]["bright"]))
		low.append(float(cap[&"Music"]["low"]))
		lines.append("%-8s | %-6s | %6.1f | %6.1f | %6.0f | %-6s | %+5.1f | %s | %6.1f | %6.1f | %6.1f / %6.1f" % [ride[0], Sfx.vehicle_family, AudioServer.get_bus_volume_db(mi), AudioServer.get_bus_volume_db(ai), Sfx.ambient_cutoff_hz(),
			Sfx.music_mood, Sfx.music_pitch_semitones(), str(Array(Sfx._stem_target).map(func(v: float) -> float: return snappedf(v, 0.1))), float(cap[&"Music"]["rms"]), float(cap[&"Music"]["bright"]), float(cap[&"Master"]["rms"]),
			float(cap[&"Master"]["peak"])])
		mgr.exit_vehicle()
		await L.f(6)
		mgr._release(car)
		await L.f(4)
	TestLib.check(fam_ok, "V4 [old fails] the mix knows what the hero rides: car, bike, tank, rotor, plane, boat")
	TestLib.check(bus_ok and cab_ok, "V4 [old fails] the Music and Ambient buses stand at each family's mix (read from AudioServer) %s and the cabin low-pass on the Ambient bus is the family's %s" % [bus_ok, cab_ok])
	TestLib.check(mood_ok and semis.size() == 6, "V4 [old fails] each ride plays its own mood of the score: %d different keys / tempos, the stem targets are the mood's" % semis.size())
	var f1 := func(v: float) -> float: return snappedf(v, 0.1)
	var pairs := 0                                       # rides whose recorded Music bus is unlike every other ride's: level, brightness or low share 0.6 dB or more apart
	for i in rms.size():
		var alone := true
		for j in rms.size():
			if i != j and absf(float(rms[i]) - float(rms[j])) < 0.6 and absf(float(bright[i]) - float(bright[j])) < 0.6 and absf(float(low[i]) - float(low[j])) < 0.6:
				alone = false
		pairs += 1 if alone else 0
	TestLib.check(pairs >= 5 and _spread(bright) >= 3.0, "V4 the recorded Music bus is a different sound per ride (%d of 6 unlike every other; brightness spread %.1f dB, want 3 or more): RMS %s, brightness %s, low share %s" % [pairs, _spread(bright),
		str(rms.map(f1)), str(bright.map(f1)), str(low.map(f1))])
	await _real(1.2)
	TestLib.check(Sfx.vehicle_family == &"foot" and absf(AudioServer.get_bus_volume_db(mi) - user_m) < 0.3 and absf(AudioServer.get_bus_volume_db(ai) - user_a) < 0.3 and Sfx.ambient_cutoff_hz() > 20000.0,
		"V6 out of the vehicle the plain mix is back (Music %.1f dB, Ambient %.1f dB, no cabin)" % [AudioServer.get_bus_volume_db(mi), AudioServer.get_bus_volume_db(ai)])
	UiSettings.s_radio_off = was_radio


func _walk_moods() -> void:
	lines.append("on foot  | mood   | pitch st | stem targets dB | Music rec RMS | brightness")
	var seen := {}
	var lead_in := false
	for k in 3:
		Sfx._mood_clock = float(k) * AudioDirector.MOOD_ROTATE_SEC + 1.0          # set-up: the rotation clock is put where 0, 150 and 300 s of calm walking bring it
		await _real(1.6)
		var cap: Dictionary = await _capture("foot_%s" % Sfx.music_mood, &"Master")
		seen[Sfx.music_mood] = Sfx.music_pitch_semitones()
		lead_in = lead_in or (Sfx.music_mood == &"drift" and Sfx._stem_target[4] > -20.0 and Sfx.stem_db(4) > -30.0)
		lines.append("foot     | %-6s | %+5.1f | %s | %6.1f | %6.1f" % [Sfx.music_mood, Sfx.music_pitch_semitones(), str(Array(Sfx._stem_target).map(func(v: float) -> float: return snappedf(v, 0.1))), float(cap[&"Music"]["rms"]),
			float(cap[&"Music"]["bright"])])
	TestLib.check(seen.size() == 3 and absf(float(seen.get(&"street", 9.0))) < 0.05 and absf(float(seen.get(&"drift", 9.0)) + 2.0) < 0.05 and absf(float(seen.get(&"stride", 9.0)) - 1.0) < 0.05 and lead_in,
		"V5 [old fails] on foot the score rotates street, drift, stride (pitch %s) and the flute comes in for drift (%s)" % [str(seen), lead_in])
	Game.heat = 4.0
	await _real(1.5)
	TestLib.check(Sfx.music_track == &"combat" and absf(Sfx.music_pitch_semitones()) < 0.05 and absf(Sfx._music.pitch_scale - 1.0) < 0.002, "V5 a fight plays the combat track at its own pitch (track %s, %.2f st)" % [Sfx.music_track, Sfx.music_pitch_semitones()])
	Game.heat = 0.0


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	dir = OS.get_environment("W146_AUDIO_DIR")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	p = L.p
	Sfx.variety_w146 = OS.get_environment("W146_OLD") != "1"
	Sfx.muted = false
	Sfx.hour_override = 12.0
	if not Sfx.is_music_playing():
		Sfx.play_music()
	Sfx.set_music_state(&"explore", true)
	await L.f(20)
	for b in BUSES:
		var rec := AudioEffectRecord.new()
		rec.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(AudioServer.get_bus_index(b), rec)       # last on each bus
		recs[b] = rec
	_rules()
	_files()
	await _districts()
	await _rides()
	await _walk_moods()
	TestLib.check(master_peak <= 0.0 and worst_sample <= CLIP_DB, "V6 nothing clips in any part: Master bus peak %.1f dB, recorded sample peak %.2f dBFS (at most %.1f)" % [master_peak, worst_sample, CLIP_DB])
	for b in BUSES:
		var bi := AudioServer.get_bus_index(b)
		for k in range(AudioServer.get_bus_effect_count(bi) - 1, -1, -1):
			if AudioServer.get_bus_effect(bi, k) == recs[b]:
				AudioServer.remove_bus_effect(bi, k)
	for s in lines:
		print("  ", s)
	if dir != "":
		var f := FileAccess.open(dir + "/variety_levels.txt", FileAccess.WRITE)
		if f != null:
			for s in lines:
				f.store_line(s)
			f.close()
	Sfx.variety_w146 = true
	Sfx.director_on = true
	Sfx.hour_override = -1.0
	Sfx.muted = true
	await L.finish()
