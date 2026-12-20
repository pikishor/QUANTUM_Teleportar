extends RefCounted
## WAVE 145 THE REAL MIX, CAPTURED (score_w144 gap 3: "a real audio capture of the mix (music, blasts, footsteps)"; Audio 5: "still not heard by a person, no music / mix judgement").
## The real main scene as a phone (844x390), REAL fingers (tests/w116_fingers.gd). Nothing is muted: the score, the ambience, the hero's steps, his carbine and two blasts all play
## through the game's own buses, and the Master bus (after its limiter: what the phone's speaker gets) is RECORDED with an AudioEffectRecord. The Dummy driver still mixes in real
## time (tests/test_w144_audio_capture.gd), so the recording is the game's true output. Four parts, each PART_SEC of real time:
##   music   the hero stands still: the score and the city ambience alone
##   steps   a finger on the stick: he runs up the street (footsteps on the SFX bus over the score)
##   gun     a finger holds FIRE: the carbine
##   blast   a tank shell and then the quantum air bomb 18 m ahead (BlastTable.apply, the call a weapon makes)
## For each part the test reads every frame the peak of every bus (AudioServer.get_bus_peak_volume_*_db: Master, SFX, Music, Ambient, Voice) and, from the recorded samples
## themselves, the part's RMS and sample peak. With W145_AUDIO_DIR set it writes mix.wav (the recording, mono 22.05 kHz 16 bit) and mix_levels.txt (the table) there.
##   M1 every part is heard on its own bus: Music in "music", SFX in "steps", "gun" and "blast" (each above HEARD_DB)
##   M2 the footsteps are not buried under the score: SFX peak in "steps" within STEPS_UNDER_MUSIC dB of the Music bus mean of the same part
##   M3 a blast is the loudest thing in the mix: Master RMS of "blast" at least BLAST_OVER_MUSIC dB over "music", and the Music bus ducks under it
##   M4 the output never clips: recorded sample peak at or under CLIP_DB dBFS in every part, and the Master bus peak at or under 0 dB
##   M5 the score is not a whisper next to the blasts: Master RMS of "music" at most QUIET_SPAN dB under "blast"
##   M6 the recording is real: longer than 3 parts, not silent, and the file is written when a folder is given
##   M7 [old fails] a blast measures LOUDER than the hero's own carbine: the loudest effect bus of "blast" at least BLAST_OVER_GUN dB over the SFX peak of "gun", and the
##      recorded sample peak of "blast" not under that of "gun" (w144 measured: carbine -7.4 dB / -4.5 dBFS, the bombs -10.5 dB / -5.6 dBFS)
## W145_OLD=1 switches the w145 balance off (Sfx.mix_w145 = false): M7 fails. Numbers in docs/sprint/progress/w145-wide-checks.md.
## Run: tools/test.sh tests/test_w145_audio_mix.gd

const TIMEOUT_SECONDS := 300
const Lib := preload("res://tests/w120_reach_lib.gd")
const PARTS: Array[String] = ["music", "steps", "gun", "blast"]
const BUSES: Array[StringName] = [&"Master", &"SFX", &"Music", &"Ambient", &"Voice", &"Blast"]
const PART_SEC := 4.5
const HEARD_DB := -40.0
const STEPS_UNDER_MUSIC := 6.0
const BLAST_OVER_MUSIC := 6.0
const CLIP_DB := -0.3
const QUIET_SPAN := 30.0
const BLAST_OVER_GUN := 1.0
const EDGE_SEC := 0.4

var L: Lib
var p: Player
var rows := {}                              ## part -> {bus -> {"peak": dB, "mean": dB}, "t0": s, "t1": s}
var _t_rec := 0


func _now() -> float:
	return float(Time.get_ticks_usec() - _t_rec) / 1.0e6


func _db(lin: float) -> float:
	return 20.0 * log(maxf(lin, 1.0e-7)) / log(10.0)


## One part: `act` runs for PART_SEC of real time while every bus is read each frame.
func _part(name: String, begin: Callable, tick: Callable = Callable()) -> void:
	var acc := {}
	for b in BUSES:
		acc[b] = {"peak": -200.0, "pow": 0.0, "low": 200.0}
	var t0 := _now()
	if begin.is_valid():
		await begin.call()
	var last := Time.get_ticks_usec()
	var sum_t := 0.0
	while _now() - t0 < PART_SEC:
		await L.f(1)
		if tick.is_valid():
			tick.call(_now() - t0)
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1.0e6
		last = now
		sum_t += dt
		for b in BUSES:
			var i := AudioServer.get_bus_index(b)
			if i < 0:
				continue
			var pk := maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0))
			var a: Dictionary = acc[b]
			a["peak"] = maxf(float(a["peak"]), pk)
			a["low"] = minf(float(a["low"]), pk)
			var lin := db_to_linear(maxf(pk, -120.0))
			a["pow"] = float(a["pow"]) + lin * lin * dt
	var out := {"t0": t0, "t1": _now()}
	for b in BUSES:
		var a: Dictionary = acc[b]
		out[b] = {"peak": float(a["peak"]), "mean": _db(sqrt(float(a["pow"]) / maxf(sum_t, 0.001))), "low": float(a["low"])}
	rows[name] = out


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	p = L.p
	if OS.get_environment("W145_OLD") == "1":
		Sfx.mix_w145 = false
	WeaponDefs.hero_mode = true
	AirArms.ensure_blast(&"ord_air_qbomb")
	Sfx.muted = false
	if not Sfx.is_music_playing():
		Sfx.play_music()
	await L.f(30)
	var master := AudioServer.get_bus_index(&"Master")
	TestLib.check(master >= 0 and AudioServer.get_bus_index(&"SFX") >= 0 and AudioServer.get_bus_index(&"Music") >= 0, "the Master, SFX and Music buses exist")
	TestLib.check(Sfx.is_music_playing(), "the score is playing")
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(master, rec)               # last on the Master bus: after the limiter, what the speaker gets
	var rec_at := AudioServer.get_bus_effect_count(master) - 1
	rec.set_recording_active(true)
	_t_rec = Time.get_ticks_usec()
	await _part("music", Callable())
	await _part("steps", func() -> void: L.fg.stick(Vector2(0.0, -1.0)))
	L.fg.stick(Vector2.ZERO)
	L.fg.up_all()
	await L.f(6)
	p.weapon.switch_to(&"carbine", true)
	await _part("gun", func() -> void: L.fg.press(6, &"fire"), func(_t: float) -> void:
		if p.weapon.ammo <= 0:
			p.weapon.ammo = int(WeaponDefs.def(&"carbine").get("mag", 30)))
	L.fg.up(6)
	await L.f(6)
	var fwd := -Game.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spot := p.global_position + fwd * 18.0
	spot.y = BlastFx.ground_y(spot + Vector3(0.0, 3.0, 0.0))
	var fired := {"n": 0}
	await _part("blast", func() -> void: BlastTable.apply(&"ord_tank_he", spot, p, {"by_hero": true}), func(t: float) -> void:
		if t > 1.8 and int(fired["n"]) == 0:
			fired["n"] = 1
			BlastTable.apply(&"ord_air_qbomb", spot, p, {"by_hero": true}))
	rec.set_recording_active(false)
	var wav := rec.get_recording()
	AudioServer.remove_bus_effect(master, rec_at)
	TestLib.check(wav != null and wav.data.size() > 0, "M6 the Master bus was recorded (%d bytes)" % (wav.data.size() if wav != null else 0))
	var lines: Array[String] = []
	if wav != null and wav.data.size() > 0:
		_analyse(wav, lines)
	WeaponDefs.hero_mode = false
	Sfx.mix_w145 = true
	Sfx.muted = true
	await L.finish()


func _analyse(wav: AudioStreamWAV, lines: Array[String]) -> void:
	var ch := 2 if wav.stereo else 1
	var rate := wav.mix_rate
	var data := wav.data
	var frames := data.size() / (2 * ch)
	var secs := float(frames) / float(rate)
	# mono, half rate (pairs averaged): the file a scorer can open; and the per-part RMS / peak from the samples
	var half := PackedByteArray()
	half.resize((frames / 2) * 2)
	var part_sq := {}
	var part_pk := {}
	var part_n := {}
	for nm in PARTS:
		part_sq[nm] = 0.0
		part_pk[nm] = 0.0
		part_n[nm] = 0
	var bounds: Array = []
	for nm in PARTS:
		bounds.append([nm, int((float((rows[nm] as Dictionary)["t0"]) + EDGE_SEC) * rate), int((float((rows[nm] as Dictionary)["t1"]) - EDGE_SEC) * rate)])     # EDGE_SEC off both ends: the recording runs a mix buffer or two behind the clock (the first carbine rounds fell into the end of "steps")
	var bi := 0
	var all_pk := 0.0
	var acc := 0.0
	for i in frames:
		var v := 0.0
		var o := i * 2 * ch
		for c in ch:
			v += float(data.decode_s16(o + c * 2)) / 32768.0
		v /= float(ch)
		var av := absf(v)
		if av > all_pk:
			all_pk = av
		while bi < bounds.size() and i >= int(bounds[bi][2]):
			bi += 1
		if bi < bounds.size() and i >= int(bounds[bi][1]):
			var nm: String = bounds[bi][0]
			part_sq[nm] = float(part_sq[nm]) + v * v
			part_n[nm] = int(part_n[nm]) + 1
			if av > float(part_pk[nm]):
				part_pk[nm] = av
		if i % 2 == 0:
			acc = v
		else:
			half.encode_s16((i / 2) * 2, clampi(int((acc + v) * 0.5 * 32767.0), -32768, 32767))
	lines.append("w145 mix: Master bus recorded %.1f s at %d Hz, %d channel(s), sample peak %.1f dBFS" % [secs, rate, ch, _db(all_pk)])
	lines.append("part    | rec RMS dBFS | rec peak dBFS | Master peak | SFX peak / mean | Music peak / mean / low | Ambient peak | Voice peak | Blast bus peak")
	var rms := {}
	for nm in PARTS:
		var r: Dictionary = rows[nm]
		rms[nm] = _db(sqrt(float(part_sq[nm]) / maxf(float(part_n[nm]), 1.0)))
		lines.append("%-7s | %12.1f | %13.1f | %11.1f | %7.1f / %6.1f | %6.1f / %6.1f / %6.1f | %12.1f | %10.1f | %8.1f" % [nm, float(rms[nm]), _db(float(part_pk[nm])), float(r[&"Master"]["peak"]),
			float(r[&"SFX"]["peak"]), float(r[&"SFX"]["mean"]), float(r[&"Music"]["peak"]), float(r[&"Music"]["mean"]), float(r[&"Music"]["low"]), float(r[&"Ambient"]["peak"]), float(r[&"Voice"]["peak"]), float(r[&"Blast"]["peak"])])
	for s in lines:
		print("  ", s)
	var mu: Dictionary = rows["music"]
	var stp: Dictionary = rows["steps"]
	var bl: Dictionary = rows["blast"]
	TestLib.check(float(mu[&"Music"]["peak"]) > HEARD_DB, "M1 the score is heard on the Music bus (%.1f dB)" % float(mu[&"Music"]["peak"]))
	for nm: String in ["steps", "gun", "blast"]:
		TestLib.check(float(rows[nm][&"SFX"]["peak"]) > HEARD_DB, "M1 %s is heard on the SFX bus (%.1f dB)" % [nm, float(rows[nm][&"SFX"]["peak"])])
	var gn: Dictionary = rows["gun"]
	var pk_over := _db(float(part_pk["blast"])) - _db(float(part_pk["gun"]))
	var loud_over := maxf(float(bl[&"SFX"]["peak"]), float(bl[&"Blast"]["peak"])) - float(gn[&"SFX"]["peak"])
	TestLib.check(loud_over >= BLAST_OVER_GUN and pk_over >= 0.0, "M7 [old fails] a tank shell and the quantum air bomb measure louder than the hero's carbine: effect buses +%.1f dB (want +%.1f), recorded sample peak %+.1f dB (want 0 or more)" % [loud_over, BLAST_OVER_GUN, pk_over])
	var gap := float(stp[&"Music"]["mean"]) - float(stp[&"SFX"]["peak"])
	TestLib.check(gap <= STEPS_UNDER_MUSIC, "M2 the footsteps are not buried under the score: SFX peak %.1f dB against a Music mean of %.1f dB (the steps are %+.1f dB over it, at least %.1f)" % [float(stp[&"SFX"]["peak"]), float(stp[&"Music"]["mean"]), -gap, -STEPS_UNDER_MUSIC])
	TestLib.check(float(rms["blast"]) - float(rms["music"]) >= BLAST_OVER_MUSIC, "M3 the blasts are the loudest part: recorded RMS %.1f dBFS against %.1f for the score alone (want +%.1f)" % [float(rms["blast"]), float(rms["music"]), BLAST_OVER_MUSIC])
	TestLib.check(float(bl[&"Music"]["low"]) < float(mu[&"Music"]["mean"]) - 2.0, "M3 the score ducks under a blast (Music bus down to %.1f dB, mean %.1f before)" % [float(bl[&"Music"]["low"]), float(mu[&"Music"]["mean"])])
	for nm in PARTS:
		TestLib.check(_db(float(part_pk[nm])) <= CLIP_DB and float(rows[nm][&"Master"]["peak"]) <= 0.0, "M4 %s does not clip: sample peak %.2f dBFS (at most %.1f), Master bus peak %.1f dB" % [nm, _db(float(part_pk[nm])), CLIP_DB, float(rows[nm][&"Master"]["peak"])])
	TestLib.check(float(rms["blast"]) - float(rms["music"]) <= QUIET_SPAN, "M5 the score is not a whisper next to the blasts (%.1f dB apart, at most %.1f)" % [float(rms["blast"]) - float(rms["music"]), QUIET_SPAN])
	TestLib.check(secs > PART_SEC * 3.0 and all_pk > 0.01, "M6 the recording is real: %.1f s, peak %.1f dBFS" % [secs, _db(all_pk)])
	var dir := OS.get_environment("W145_AUDIO_DIR")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		var out := AudioStreamWAV.new()
		out.format = AudioStreamWAV.FORMAT_16_BITS
		out.stereo = false
		out.mix_rate = rate / 2
		out.data = half
		var err := out.save_to_wav(dir + "/mix.wav")
		var f := FileAccess.open(dir + "/mix_levels.txt", FileAccess.WRITE)
		if f != null:
			for s in lines:
				f.store_line(s)
			f.close()
		TestLib.check(err == OK and FileAccess.file_exists(dir + "/mix.wav"), "M6 mix.wav written to %s" % dir)
