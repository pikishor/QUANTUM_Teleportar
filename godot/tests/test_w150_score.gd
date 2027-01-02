extends RefCounted
## Wave 150, the music (scripts/audio/full_score.gd): full-length tracks for every cue, even loudness, no restart at a small change, never the same track twice running, a fight hands the calm track back where it
## stopped, silence under the car radio, ducking on the Music bus, the stems as the fallback. Wave 149 had loops of 11 to 30 s: S1 fails there. Run: tools/test.sh tests/test_w150_score.gd
const TIMEOUT_SECONDS := 70

var sc: FullScore


func _settle(host: Node) -> void:
	for i in 200:
		sc._poll_load()
		if sc._load == &"":
			return
		await host.get_tree().process_frame


## `sec` of game time in steps of 0.25 s with the facts as they are (the files load in between).
func _run(host: Node, sec: float) -> void:
	for i in int(sec * 4.0):
		sc.step(0.25, 0.0, false)
		if sc._load != &"":
			await _settle(host)


func run(host: Node) -> void:
	sc = Sfx.score
	# S1 every cue has real tracks, each two to three minutes, loud enough and alike, none clipped (the files' own peaks were measured at encoding: docs/AUDIO_SOURCES.md)
	var bad: Array = []
	var seen := {}
	var total := 0.0
	for c: StringName in FullScore.CUES:
		for t: StringName in FullScore.CUES[c]:
			if seen.has(t):
				continue
			seen[t] = true
			var s := load(FullScore.path_of(t)) as AudioStreamOggVorbis if FullScore.has_track(t) else null
			if s == null or s.get_length() < 125.0 or s.get_length() > 185.0 or s.loop:
				bad.append(t)
			else:
				total += s.get_length()
	TestLib.check(bad.is_empty() and seen.size() >= 18, "S1 %d tracks, %.0f minutes of music, each 2 to 3 minutes (wave 149: loops of 11 to 30 s) %s" % [seen.size(), total / 60.0, str(bad)])
	for c: StringName in [&"title", &"day", &"night", &"market", &"foundry", &"slums", &"towers", &"drive", &"fly", &"combat", &"boss", &"chase"]:
		if not FullScore.CUES.has(c):
			bad.append(c)
	TestLib.check(bad.is_empty(), "S1 title, day, night, four districts, driving, flying, combat, boss and chase each have a cue")
	# S2 which cue
	var q := func(d: Dictionary) -> StringName: return FullScore.cue_for(d)
	TestLib.check(q.call({"menu": true}) == &"title" and q.call({"state": &"boss"}) == &"boss" and q.call({"state": &"chase", "driving": true}) == &"chase" and q.call({"state": &"combat"}) == &"combat"
		and q.call({"driving": true}) == &"drive" and q.call({"flying": true, "driving": true}) == &"fly" and q.call({"dark": true}) == &"night" and q.call({"district": 1, "own": true}) == &"foundry" and q.call({}) == &"day",
		"S2 the moment picks the cue")
	# S3 the director, driven by hand
	var was := [Game.state, Sfx.music_state, Sfx.auto_music, Sfx.muted, Sfx.hour_override, Game.player]
	Sfx.auto_music = false
	Sfx.muted = false
	Sfx.hour_override = 12.0
	Game.player = null
	Game.state = &"play"
	Sfx.set_process(false)
	Sfx.music_state = &"explore"
	sc.enable()
	await _run(host, 5.0)
	var first := sc.track
	TestLib.check(sc.live() and first != &"" and sc.cue == &"day" and sc._a.volume_db > -20.0 and sc._a.volume_db < 0.0, "S3 music plays: %s (%s) at %.1f dB" % [first, sc.cue, sc._a.volume_db])
	var n0 := sc.switches
	for i in 8:                                                  # small state changes: a guard looks, looks away, a car in and out
		Sfx.music_state = [&"sneak", &"explore", &"alert", &"explore"][i % 4]
		await _run(host, 3.0)
	TestLib.check(sc.switches == n0 and sc.track == first, "S3 24 s of small state changes: the same track plays on")
	# a fight comes in, and the calm track goes on where it was
	Sfx.music_state = &"explore"
	sc._a.seek(50.0)
	await _run(host, 1.0)
	var at := sc._a.get_playback_position()
	Sfx.music_state = &"combat"
	await _run(host, 0.5)
	TestLib.check(sc.cue == &"combat" and sc._b.playing, "S4 a fight changes the music at once, the old track fades under it")
	await _run(host, 3.0)
	TestLib.check(not sc._b.playing and sc._fade >= 1.0, "S4 and is gone after the crossfade")
	Sfx.music_state = &"explore"
	await _run(host, 5.0)
	TestLib.check(sc.cue == &"combat", "S4 the fight's track holds for a while after the last shot")
	await _run(host, 20.0)
	TestLib.check(sc.cue == &"day" and sc.track == first and sc._a.get_playback_position() > at - 1.0 and at > 40.0, "S4 then the calm track goes on where it stopped (%.0f s, left at %.0f s)" % [sc._a.get_playback_position(), at])
	# S5 the end of a track: another one
	var seq: Array = []
	for i in 6:
		sc._a.seek(sc._a.stream.get_length() - 4.0)
		await host.get_tree().create_timer(0.12).timeout
		await _run(host, 1.0)
		seq.append(sc.track)
		await _run(host, 4.0)
	var twice := false
	var last := first
	for t: StringName in seq:
		twice = twice or t == last
		last = t
	TestLib.check(not twice, "S5 six tracks end: never the same one twice running %s" % str(seq))
	# S6 the car radio, the mute and the duck
	sc.step(0.1, -80.0, false)
	TestLib.check(sc._a.volume_db <= -60.0, "S6 silent under the car radio")
	sc.step(0.1, 0.0, true)
	TestLib.check(sc._a.stream_paused, "S6 muted: it stands still")
	sc.step(0.1, 0.0, false)
	TestLib.check(sc._a.bus == Sfx.MUSIC_BUS and (Sfx.DUCKS[&"radio"]["depth"] as Dictionary).has(&"Music"), "S6 on the Music bus: speech ducks it")
	# S7 the stems are silent under it, and back when it is off
	for i in 30:
		Sfx._step_score(0.1)
	TestLib.check(Sfx._score_trim_db() < -60.0, "S7 the old stems are silent while the score plays")
	sc.stop()
	for i in 30:
		Sfx._step_score(0.1)
	TestLib.check(Sfx._score_trim_db() > -1.0, "S7 and they are the fallback without it")
	Sfx.set_process(true)
	Game.state = was[0]
	Sfx.music_state = was[1]
	Sfx.auto_music = was[2]
	Sfx.muted = was[3]
	Sfx.hour_override = was[4]
	Game.player = was[5]
	await TestLib.frames(host, 1)
