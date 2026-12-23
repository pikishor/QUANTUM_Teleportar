extends RefCounted
## WAVE 147 (score_w146 Audio note: "`_step_variety` resets pitch every frame"; HANDOFF wave 146 open list). Sfx._step_variety compared the 32-bit pitch_scale of the
## music player with a 64-bit pow(): unequal on every frame of any mood off pitch 0, so the pitch of the two music players and the five stem layers was written 60 times
## a second for as long as the mood played. The real main scene as a phone (844x390), nothing muted:
##   P1 the street mood (pitch 0) settles and then writes nothing in 90 frames (true on the old code too: 2^0 is exact)
##   P2 [old fails] the drift mood (-2 semitones): the pitch glides there (writes happen while it moves), then 90 frames write NOTHING
##   P3 [old fails] the stride mood (+1 semitone): the same
##   P4 the glide still works and lands: the player's pitch is 2^(semi/12) within 1e-4 in every mood, and back at 1.0 for the combat track
## W147_OLD=1 gives the old exact compare (Sfx.pitch_cmp_old_w147): P2 and P3 fail.
## Run: tools/test.sh tests/test_w147_pitch_idle.gd

const TIMEOUT_SECONDS := 120
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func _real(sec: float) -> void:
	var t0 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t0) / 1.0e6 < sec:
		await L.f(1)


## Waits for the mood's pitch to land (up to 6 s), then counts the frames that write the pitch in 90 frames. Returns [mood, semitones, writes while gliding, idle writes, pitch error].
func _mood(k: int) -> Array:
	Sfx._mood_clock = float(k) * AudioDirector.MOOD_ROTATE_SEC + 1.0       # set-up: where 0, 150 and 300 s of calm walking bring the rotation clock
	var w0 := Sfx.music_pitch_writes
	var t0 := Time.get_ticks_msec()
	await L.f(4)
	var want := AudioDirector.mood_semitones(AudioDirector.FOOT_MOODS[k])
	while Time.get_ticks_msec() - t0 < 6000 and (Sfx.music_mood != AudioDirector.FOOT_MOODS[k] or absf(Sfx.music_pitch_semitones() - want) > 0.0005):
		await L.f(1)
	await L.f(3)
	var glide := Sfx.music_pitch_writes - w0
	var w1 := Sfx.music_pitch_writes
	await L.f(90)
	var idle := Sfx.music_pitch_writes - w1
	return [Sfx.music_mood, Sfx.music_pitch_semitones(), glide, idle, absf(Sfx._music.pitch_scale - pow(2.0, want / 12.0))]


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	Game.set_quality(0)
	Sfx.pitch_cmp_old_w147 = OS.get_environment("W147_OLD") == "1"
	Sfx.muted = false
	Sfx.hour_override = 12.0
	if not Sfx.is_music_playing():
		Sfx.play_music()
	Sfx.set_music_state(&"explore", true)
	await L.f(20)
	var a: Array = await _mood(0)
	TestLib.check(a[0] == &"street" and int(a[3]) == 0 and float(a[4]) < 1.0e-4, "P1 the street mood (pitch %.2f st) rests: %d pitch writes in 90 frames" % [float(a[1]), int(a[3])])
	var b: Array = await _mood(1)
	TestLib.check(b[0] == &"drift" and int(b[2]) > 0 and int(b[3]) == 0, "P2 [old fails] the drift mood (%.2f st): %d writes while the pitch glided, then %d in 90 settled frames (want 0)" % [float(b[1]), int(b[2]), int(b[3])])
	var c: Array = await _mood(2)
	TestLib.check(c[0] == &"stride" and int(c[2]) > 0 and int(c[3]) == 0, "P3 [old fails] the stride mood (%.2f st): %d writes while the pitch glided, then %d in 90 settled frames (want 0)" % [float(c[1]), int(c[2]), int(c[3])])
	TestLib.check(float(b[4]) < 1.0e-4 and float(c[4]) < 1.0e-4 and absf(float(b[1]) + 2.0) < 0.01 and absf(float(c[1]) - 1.0) < 0.01, "P4 the glide lands on the mood's pitch (error %.6f, %.6f)" % [float(b[4]), float(c[4])])
	Game.heat = 4.0
	await _real(1.5)
	var w := Sfx.music_pitch_writes
	await L.f(60)
	TestLib.check(Sfx.music_track == &"combat" and absf(Sfx._music.pitch_scale - 1.0) < 1.0e-4 and Sfx.music_pitch_writes == w, "P4 a fight plays the combat track at pitch 1 and rests (track %s, %d writes in 60 frames)" % [Sfx.music_track, Sfx.music_pitch_writes - w])
	Game.heat = 0.0
