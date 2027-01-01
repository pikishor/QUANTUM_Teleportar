class_name FullScore
extends Node
## Wave 150, the game's music (owner: "Also background music"): full-length recorded tracks (assets/audio/score/, CC0, docs/AUDIO_SOURCES.md) instead of 11 to 30 s loops.
## A CUE is what the moment asks for (title, day, night, one per district, drive, fly, sneak, combat, chase, boss); each has one or more tracks. Rules:
##   * nothing restarts at a small change: a calm cue must last SETTLE seconds before the music moves, and a track that gives way to a fight goes on later where it stopped;
##   * every change is an equal-power crossfade (FADE), a fight comes in faster;
##   * a track plays to its end and is followed by another one: never the same track twice running;
##   * it plays on the Music bus, so the ducking under the radio, the voices and the blasts, the low-pass of rooms and the volume slider work as they always did.
## The old five-stem loops stay: they are the fallback when a track is missing (Sfx plays them whenever `live()` is false), and their stings are the layer on top at every turn of the fight.
## Sfx owns one (`Sfx.score`) and steps it. main.gd switches it on for a real run.

const DIR := "res://assets/audio/score/"
const CUES := {
	&"title": [&"score_title"],
	&"day": [&"score_day_0", &"score_day_1", &"score_towers"],
	&"night": [&"score_night_0", &"score_night_1", &"score_night_2"],
	&"market": [&"score_market", &"score_day_0"],
	&"foundry": [&"score_foundry", &"score_day_1"],
	&"slums": [&"score_slums", &"score_night_2"],
	&"towers": [&"score_towers", &"score_day_0"],
	&"drive": [&"score_drive_0", &"score_drive_1"],
	&"fly": [&"score_fly_0", &"score_fly_1"],
	&"sneak": [&"score_sneak", &"score_night_2"],
	&"combat": [&"score_combat_0", &"score_combat_1"],
	&"chase": [&"score_chase", &"score_combat_1"],
	&"boss": [&"score_boss", &"score_combat_0"],
}
const HOT: Array[StringName] = [&"combat", &"chase", &"boss"]
## dB on top of the even loudness of the files: the calm cues lie under the city, a fight stands in front
const LEVEL := {&"title": 0.0, &"day": -4.0, &"night": -4.5, &"market": -4.5, &"foundry": -4.5, &"slums": -4.5, &"towers": -4.5, &"drive": -2.5, &"fly": -2.5, &"sneak": -5.0, &"combat": -1.0, &"chase": -1.0, &"boss": 0.0}
const BASE_DB := -5.0
const FADE := 3.5
const FADE_HOT := 1.2
const FADE_END := 5.0               ## the next track comes in this long before the running one ends (the files fade out over 5 s)
const SETTLE := 12.0                ## s a calm cue must be asked for before the music follows it
const SETTLE_DRIVE := 6.0
const HOT_HOLD := 14.0              ## s a fight's track stays after the last shot
const MIN_PLAY := 45.0              ## s a calm track plays at least before another calm cue may take over

var on := false                     ## switched on by main.gd (a real run) or a test
var cue: StringName = &""           ## the cue that plays
var track: StringName = &""
var played: Array[StringName] = []  ## every track started, in order (tests, the demo menu)
var switches := 0
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _fade := 1.0
var _fade_len := FADE
var _want: StringName = &""
var _want_t := 0.0
var _run_t := 0.0                   ## s this track has run
var _hot_t := 0.0
var _at := {}                       ## track -> the second it was left at (a fight came): it goes on there
var _load: StringName = &""
var _next_cue: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = Sfx.MUSIC_BUS if AudioServer.get_bus_index(Sfx.MUSIC_BUS) >= 0 else &"Master"
		p.volume_db = -80.0
		add_child(p)
		if i == 0:
			_a = p
		else:
			_b = p


static func path_of(t: StringName) -> String:
	return DIR + String(t) + ".ogg"


static func has_track(t: StringName) -> bool:
	return ResourceLoader.exists(path_of(t))


## The full score is playing (the stems are silent under it).
func live() -> bool:
	return on and _a != null and track != &"" and Sfx.demo_track == &"" and (_a.playing or _a.stream_paused)


func position() -> float:
	return _a.get_playback_position() if _a != null and _a.playing else 0.0


## The cue of this moment. `f`: {state (Sfx.music_state), menu, driving, flying, district (0..3), city (bool), hour, since_drive}.
static func cue_for(f: Dictionary) -> StringName:
	if bool(f.get("menu", false)):
		return &"title"
	match StringName(f.get("state", &"explore")):
		&"boss":
			return &"boss"
		&"chase":
			return &"chase"
		&"combat":
			return &"combat"
		&"sneak", &"suspect", &"alert":
			return &"sneak"
	if bool(f.get("flying", false)):
		return &"fly"
	if bool(f.get("driving", false)):
		return &"drive"
	if bool(f.get("dark", false)):
		return &"night"
	if bool(f.get("city", true)) and int(f.get("district", -1)) >= 0 and bool(f.get("own", false)):
		return Sfx.DISTRICTS[int(f["district"]) % Sfx.DISTRICTS.size()]
	return &"day"


func facts() -> Dictionary:
	var p := Game.player as Player if is_instance_valid(Game.player) else null
	var out := {"state": Sfx.music_state, "menu": Game.state == &"menu", "driving": false, "flying": false, "district": -1, "city": true, "own": false, "dark": false}
	if p != null:
		var v := p.get(&"vehicle") as Vehicle if is_instance_valid(p.get(&"vehicle")) else null
		if v != null:
			out["driving"] = true
			out["flying"] = v.cls in [&"heli", &"plane"]
		elif p.snake != null and p.snake.mode == SnakeTraversal.Mode.FLY:
			out["flying"] = true
		var at := p.global_position
		out["city"] = maxf(absf(at.x), absf(at.z)) < AudioDirector.TRACK_CITY
		out["district"] = Sfx.district_at(at)
	var h: float = Sfx.hour_now()
	if h >= 0.0:
		out["dark"] = h >= 20.0 or h < 5.5
	# the districts' own tracks take turns with the day track: each calm track that ends hands over (see _pick)
	out["own"] = _own
	return out


var _own := true


## One frame (Sfx._process). `gain_db` is the trim of the car radio (silent under it), `muted` the switch of the sound.
func step(delta: float, gain_db: float, muted: bool) -> void:
	if not on or _a == null:
		return
	var off := muted or Sfx.demo_track != &""                 # a song picked in the demo menu is one of the stem tracks: the score waits
	_a.stream_paused = off
	_b.stream_paused = off
	if off:
		return
	_poll_load()
	_run_t += delta
	if pinned != &"":                                            # a track picked in the demo menu: it plays and starts again, whatever happens
		if track != pinned and _load == &"":
			_request(pinned, cue if cue != &"" else &"day")
		elif track == pinned and not _a.playing and _load == &"":
			_a.play()
		_mix(delta, gain_db)
		return
	var want := cue_for(facts())
	if Game.state == &"paused" or Game.state == &"dead":
		want = cue if cue != &"" else want                       # a pause and a death change nothing
	if want != _want:
		_want = want
		_want_t = 0.0
	_want_t += delta
	var hot := HOT.has(want)
	if hot:
		_hot_t = HOT_HOLD
	else:
		_hot_t = maxf(0.0, _hot_t - delta)
	if want != cue and _load == &"" and (cue == &"" or _may_change(want, hot)):
		go(want)
	elif _a.playing and _load == &"" and _a.stream != null and _fade >= 1.0:
		var left := _a.stream.get_length() - _a.get_playback_position()
		if left <= FADE_END:                                     # the end of the track: another one, never the same
			if not HOT.has(cue) and cue != &"title":
				_own = not _own
			_at.erase(track)
			go(cue if HOT.has(cue) or cue == &"title" else cue_for(facts()), true)
	elif not _a.playing and _load == &"" and cue != &"":
		go(cue, true)
	_mix(delta, gain_db)


## The crossfade: equal power, in real time.
func _mix(delta: float, gain_db: float) -> void:
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta / maxf(_fade_len, 0.05))
		if _fade >= 1.0:
			_b.stop()
			_b.stream = null
	var lvl := BASE_DB + float(LEVEL.get(cue, -3.0)) + gain_db
	_a.volume_db = maxf(lvl + linear_to_db(maxf(sin(_fade * PI * 0.5), 0.0001)), -80.0)
	if _b.playing:
		_b.volume_db = maxf(_out_db + gain_db + linear_to_db(maxf(cos(_fade * PI * 0.5), 0.0001)), -80.0)


var _out_db := BASE_DB


func _may_change(want: StringName, hot: bool) -> bool:
	if want == &"title" or cue == &"title":
		return true
	if hot:
		return true if not HOT.has(cue) else _want_t >= 2.0
	if HOT.has(cue):
		return _hot_t <= 0.0
	if _want_t < (SETTLE_DRIVE if want in [&"drive", &"fly"] else SETTLE):
		return false
	return _run_t >= MIN_PLAY or want in [&"drive", &"fly", &"sneak"]


## The track for `c`: the one that was left in the middle when it belongs to the cue, else the first of its list that is not the one playing and not the last one played.
func _pick(c: StringName, fresh := false) -> StringName:
	var list: Array = CUES.get(c, [])
	var ok: Array[StringName] = []
	for t: StringName in list:
		if t != track and has_track(t):
			ok.append(t)
	if ok.is_empty():
		for t: StringName in CUES[&"day"] + CUES[&"night"] + CUES[&"fly"]:       # one track only (the title): something else before it comes back
			if t != track and has_track(t):
				ok.append(t)
				break
	if ok.is_empty():
		return &""
	if not fresh:
		for t in ok:
			if _at.has(t):
				return t
	var best := ok[0]
	var best_age := -1
	for t in ok:                                                  # the one not heard for the longest time; the cue's own first when none was heard
		var k := played.rfind(t)
		var age := 1000000 if k < 0 else played.size() - k
		if age > best_age:
			best_age = age
			best = t
	return best


## Starts the cue: the file is read on a worker thread, the crossfade begins when it is there.
func go(c: StringName, fresh := false) -> bool:
	var t := _pick(c, fresh)
	if t == &"":
		return false
	return _request(t, c)


func _request(t: StringName, c: StringName) -> bool:
	_next_cue = c
	_load = t
	if not has_track(t) or ResourceLoader.load_threaded_request(path_of(t)) != OK:
		_load = &""
		return false
	return true


var pinned: StringName = &""        ## the demo menu's SONGS: this track only (&"" = the score picks)


## Every track, once.
static func tracks() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: StringName in CUES:
		for t: StringName in CUES[c]:
			if not out.has(t):
				out.append(t)
	return out


func _poll_load() -> void:
	if _load == &"":
		return
	var st := ResourceLoader.load_threaded_get_status(path_of(_load))
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var t := _load
	_load = &""
	if st != ResourceLoader.THREAD_LOAD_LOADED:
		return
	_start(ResourceLoader.load_threaded_get(path_of(t)) as AudioStream, t, _next_cue)


func _start(s: AudioStream, t: StringName, c: StringName) -> void:
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	if _a.playing and track != &"":
		var left := _a.stream.get_length() - _a.get_playback_position()
		if left > FADE_END + 10.0 and not HOT.has(cue):
			_at[track] = _a.get_playback_position()               # it goes on here when its cue comes back
		else:
			_at.erase(track)
	_out_db = BASE_DB + float(LEVEL.get(cue, -3.0))
	var old := _a
	_a = _b
	_b = old
	_fade = 0.0 if _b.playing else 0.999
	_fade_len = FADE_HOT if HOT.has(c) else FADE
	_a.stop()
	_a.stream = s
	_a.volume_db = -80.0
	_a.play(float(_at.get(t, 0.0)))
	_at.erase(t)
	track = t
	cue = c
	played.append(t)
	if played.size() > 60:
		played.pop_front()
	switches += 1
	_run_t = 0.0


func enable() -> void:
	on = has_track(&"score_title")


func stop() -> void:
	on = false
	if _a != null:
		_a.stop()
		_b.stop()
	cue = &""
	track = &""
	_load = &""
	pinned = &""
