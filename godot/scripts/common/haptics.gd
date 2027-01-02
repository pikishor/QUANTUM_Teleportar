class_name Haptics
extends Node
## Wave 150: vibration that feels like a game (owner: "add more vibration which can be turned off but should feel like game").
## Call it by EVENT NAME from anywhere:
##     Haptics.play(&"slam")                       one pattern
##     Haptics.play(&"land", 0.4)                  weaker (0..1.5 multiplies the strength)
##     Haptics.blast(pos, radius)                  an explosion, by its size and its distance to the hero
##     Haptics.hum(&"car_engine", 0.6)             call every frame while something runs: a texture of separate pulses, never one long buzz
## The cause of "no vibration" until wave 149: shots and hits were 5 to 6 ms, lifted to an 18 ms pulse at 15 % strength, which a phone's motor does not turn into anything a hand feels.
## A PATTERN is a row of pulses: [ms, strength 0..1, gap ms, ms, strength, gap ms, ...] with a PRIORITY. Rules:
##   * a stronger event always wins: it cuts off a weaker one that is running, and a weaker one never interrupts a stronger one;
##   * no buzzing without pause: in any second the light events fill at most DUTY of the time, a hum is single pulses with gaps and thins out when it goes on;
##   * OPTIONS > SOUND (and CONTROLS) > HAPTICS: OFF, LIGHT, NORMAL, STRONG with a TEST button. OFF is silence. Reduce-motion keeps one short soft pulse per event.
## The phone is driven one pulse at a time (Input.vibrate_handheld with a strength) by this node, so a pattern needs nothing but the engine. A controller in use rumbles instead.

## event -> [priority, pattern]. Priorities: 0 texture (engines, rails), 1 tick (buttons, steps, light guns), 2 hit and heavy gun, 3 the hero's own big moment, 4 overrides everything.
const EVENTS := {
	# weapons, by class
	&"shot_pistol": [1, [26, 0.62]],
	&"shot_smg": [1, [22, 0.5]],
	&"shot_rifle": [1, [26, 0.6]],
	&"shot_shotgun": [2, [48, 0.95, 26, 24, 0.45]],
	&"shot_sniper": [2, [55, 1.0, 40, 26, 0.4]],
	&"shot_heavy": [2, [34, 0.8]],
	&"shot_quantum": [2, [22, 0.45, 14, 32, 0.8]],
	&"shot_energy": [1, [24, 0.45, 10, 22, 0.7]],
	&"shot_blast": [2, [60, 1.0, 30, 40, 0.5]],
	&"shot_light": [1, [24, 0.55]],
	&"shot_huge": [2, [70, 1.0, 34, 40, 0.55]],
	&"reload": [1, [24, 0.45, 90, 30, 0.7]],
	&"equip": [1, [24, 0.5]],
	&"dry": [1, [22, 0.35]],
	&"shot_melee": [1, [24, 0.45]],
	# what the shots do
	&"hit": [2, [24, 0.72]],
	&"hit_crit": [2, [34, 0.95]],
	&"heavy_hit": [2, [40, 0.95]],
	&"snake_hit": [3, [30, 0.7, 30, 50, 1.0]],
	&"kill": [3, [32, 0.8, 42, 46, 1.0]],
	&"heavy_kill": [3, [42, 0.9, 40, 75, 1.0]],
	&"melee": [2, [24, 0.45]],
	&"melee_hit": [3, [55, 1.0]],
	# the hero is hurt
	&"hurt": [3, [60, 0.85]],
	&"heavy_hurt": [3, [90, 1.0, 40, 50, 0.7]],
	&"low_health": [2, [30, 0.6, 110, 40, 0.8]],
	&"die": [4, [180, 1.0, 70, 120, 0.7, 80, 90, 0.4]],
	# explosions (Haptics.blast picks by size)
	&"blast_small": [3, [55, 0.85]],
	&"blast_medium": [4, [90, 1.0, 40, 50, 0.6]],
	&"blast_large": [4, [140, 1.0, 45, 80, 0.7, 50, 50, 0.4]],
	&"blast_huge": [4, [220, 1.0, 50, 120, 0.8, 60, 80, 0.5, 70, 50, 0.3]],
	&"explosion": [4, [100, 1.0, 40, 60, 0.6]],
	# the hero moves
	&"teleport": [3, [24, 0.4, 16, 26, 0.65, 14, 46, 1.0]],
	&"teleport_aim": [1, [22, 0.4]],
	&"jump": [1, [22, 0.4]],
	&"double_jump": [1, [24, 0.45, 24, 24, 0.6]],
	&"super_jump": [3, [36, 0.6, 20, 60, 1.0]],
	&"land": [2, [45, 0.8]],
	&"land_hard": [3, [85, 1.0, 40, 45, 0.55]],
	&"swing_catch": [2, [40, 0.9]],
	&"swing_release": [1, [26, 0.45, 20, 24, 0.3]],
	&"zip": [2, [24, 0.5, 20, 30, 0.75]],
	&"wall_run": [1, [22, 0.45]],
	&"climb": [1, [22, 0.4]],
	&"fly_start": [3, [30, 0.45, 24, 36, 0.7, 24, 50, 0.95]],
	&"fly_boost": [3, [60, 0.95, 30, 40, 0.6, 30, 30, 0.4]],
	&"slam_dive": [2, [26, 0.5, 30, 26, 0.6, 30, 26, 0.7]],
	&"slam": [4, [130, 1.0, 50, 70, 0.7]],
	&"ability": [2, [24, 0.45, 20, 40, 0.8]],
	&"wheel_open": [1, [24, 0.5]],
	&"wheel_tick": [1, [22, 0.45]],
	&"denied": [1, [24, 0.45, 60, 24, 0.45]],
	# vehicles
	&"gear": [1, [26, 0.6]],
	&"vehicle_hurt": [2, [34, 0.7]],
	&"vehicle_heavy_hurt": [3, [75, 1.0]],
	&"crash": [3, [60, 0.9]],
	&"heavy_crash": [4, [140, 1.0, 45, 70, 0.7]],
	&"tank_gun": [4, [120, 1.0, 50, 70, 0.5]],
	&"engine_start": [2, [30, 0.5, 30, 30, 0.6, 30, 60, 0.85]],
	&"door": [1, [24, 0.45, 70, 32, 0.75]],
	# textures: single pulses repeated by hum()
	&"car_engine": [0, [22, 0.4]],
	&"bike_engine": [0, [22, 0.45]],
	&"boat_engine": [0, [24, 0.38]],
	&"heli_rotor": [0, [24, 0.45]],
	&"plane_engine": [0, [22, 0.42]],
	&"tank_tracks": [0, [28, 0.55]],
	&"train_rails": [0, [24, 0.5, 70, 24, 0.38]],
	&"skid": [1, [24, 0.6]],
	&"nitro": [1, [26, 0.65]],
	&"wind": [0, [22, 0.32]],
	&"fire": [0, [22, 0.34, 46, 22, 0.28]],
	&"train_pass": [0, [26, 0.55]],
	&"train_horn": [3, [90, 0.7, 60, 160, 0.9]],
	# the interface and rewards
	&"ui": [1, [22, 0.42]],
	&"ui_confirm": [1, [24, 0.5, 40, 28, 0.7]],
	&"reward": [3, [30, 0.5, 60, 30, 0.7, 60, 60, 1.0]],
	&"level_up": [3, [40, 0.6, 60, 40, 0.8, 60, 100, 1.0]],
	&"reveal": [3, [60, 0.8, 50, 60, 1.0]],
}
## seconds between two pulses of a hum at strength 1 and at strength 0
const HUM := {&"car_engine": [0.15, 0.4], &"bike_engine": [0.13, 0.36], &"boat_engine": [0.2, 0.5], &"heli_rotor": [0.17, 0.26], &"plane_engine": [0.16, 0.34], &"tank_tracks": [0.15, 0.32],
	&"train_rails": [0.55, 1.1], &"skid": [0.09, 0.16], &"nitro": [0.1, 0.16], &"wind": [0.24, 0.6], &"fire": [0.34, 0.9], &"train_pass": [0.16, 0.5]}
const HUM_THIN := 3.0               ## seconds after which an unbroken engine hum thins out to HUM_REST of its pulses: a long drive is not a long buzz
const HUM_REST := 2.4
const NEVER_THIN: Array[StringName] = [&"skid", &"nitro"]
const DUTY := 0.5                   ## the share of any second the events of priority 0 to 2 may fill
const MIN_MS := 22                  ## shorter pulses do not start a phone's motor
const MIN_AMP := 0.25
const LEVEL_AMP: Array[float] = [0.6, 1.0, 1.45]        ## LIGHT, NORMAL, STRONG
const LEVEL_MS: Array[float] = [0.85, 1.0, 1.3]
const REDUCED_AMP := 0.4
const CHOICES: Array[String] = ["OFF", "LIGHT", "NORMAL", "STRONG"]
const TEST_RUN: Array[StringName] = [&"shot_rifle", &"kill", &"teleport", &"slam", &"blast_large"]      ## what the TEST button plays, one after the other

static var instance: Haptics
static var sink := Callable()       ## tests: takes (ms, amp) instead of the device
static var sent: Array = []         ## the last pulses that went to the motor: [event, msec, ms, amp] (tests, the TEST label)
static var asked := {}              ## event -> times asked for (tests)
static var played := 0
static var dropped := 0
static var last: StringName = &""
static var clock_ms := -1           ## tests: a clock of their own

var _queue: Array = []              ## pulses still to come: [at msec, ms, amp]
var _prio := -1
var _event: StringName = &""
var _ends := 0
var _hum_next := {}                 ## hum -> msec of its next pulse
var _hum_seen := {}                 ## hum -> msec it was last asked for
var _hum_from := {}                 ## hum -> msec this unbroken run began


static func now() -> int:
	return clock_ms if clock_ms >= 0 else Time.get_ticks_msec()


static func node() -> Haptics:
	if not is_instance_valid(instance):
		instance = Haptics.new()
		instance.name = "Haptics"
		instance.process_mode = Node.PROCESS_MODE_ALWAYS
		Game.add_child(instance)
	return instance


static func has(event: StringName) -> bool:
	return EVENTS.has(event)


static func priority(event: StringName) -> int:
	return int((EVENTS[event] as Array)[0]) if EVENTS.has(event) else -1


## The pulses of an event with the player's settings applied: [[gap before ms, ms, amp], ...]; empty when vibration is off or the event is unknown.
static func pulses(event: StringName, k := 1.0) -> Array:
	if not EVENTS.has(event):
		return []
	return shape((EVENTS[event] as Array)[1], k)


static func shape(pat: Array, k := 1.0) -> Array:
	if not UiSettings.s_vibration or k <= 0.0:
		return []
	var lv := clampi(UiSettings.s_haptic, 0, 2)
	var out: Array = []
	var i := 0
	while i < pat.size():
		var gap := 0 if i == 0 else int(pat[i - 1])
		var ms := maxi(MIN_MS, int(round(float(pat[i]) * LEVEL_MS[lv] * clampf(0.6 + 0.4 * k, 0.6, 1.3))))
		var amp := clampf(float(pat[i + 1]) * LEVEL_AMP[lv] * k, MIN_AMP * LEVEL_AMP[lv], 1.0)
		if UiSettings.s_reduce_motion:
			return [[0, mini(ms, UiSettings.REDUCED_MS), minf(amp, REDUCED_AMP)]]
		out.append([gap, ms, amp])
		i += 3
	return out


## Plays an event. False when vibration is off, or a stronger one is running, or the second is already full of light pulses.
static func play(event: StringName, k := 1.0) -> bool:
	var ps := pulses(event, k)
	if ps.is_empty():
		return false
	asked[event] = int(asked.get(event, 0)) + 1
	_note(ps)
	return node()._start(event, priority(event), ps)


## The summary other code and the older tests read: one buzz asked for, its motor time and its strongest pulse.
static func _note(ps: Array) -> void:
	var ms := 0
	var top := 0.0
	for p: Array in ps:
		ms += int(p[1])
		top = maxf(top, float(p[2]))
	UiSettings.buzzed += 1
	UiSettings.last_plan = {"ms": ms, "amp": top, "weak": top * 0.6, "strong": top}


## A single pulse that has no name (UiSettings.buzz): its length says how important it is.
static func raw(ms: int, amp: float) -> bool:
	return node()._start(&"raw", 1 if ms < 25 else (2 if ms < 50 else 3), [[0, ms, amp]])


## An explosion at `pos` with the world's blast `radius`: full size inside it, weaker with distance, nothing beyond four radii and 20 m. Returns the event played, &"" for none.
static func blast(pos: Vector3, radius: float) -> StringName:
	if not is_instance_valid(Game.player):
		return &""
	return blast_at((Game.player as Node3D).global_position.distance_to(pos), radius)


static func blast_at(dist: float, radius: float) -> StringName:
	var ev: StringName = &"blast_small" if radius <= 4.0 else (&"blast_medium" if radius <= 9.0 else (&"blast_large" if radius <= 18.0 else &"blast_huge"))
	var far := radius * 4.0 + 20.0
	if dist >= far:
		return &""
	var k := 1.0 - 0.75 * clampf((dist - radius) / maxf(far - radius, 1.0), 0.0, 1.0)
	return ev if play(ev, k) else &""


## A landing by the height fallen (m): a hop is nothing, a storey is a knock, a roof is a thump.
static func landing(height: float) -> void:
	if height >= 9.0:
		play(&"land_hard", clampf(0.7 + height / 60.0, 0.7, 1.3))
	elif height >= 1.6:
		play(&"land", clampf(0.45 + height / 14.0, 0.45, 1.0))


## A running texture (an engine, rails, a skid). Call it every frame while it lasts; the pulses come HUM seconds apart and thin out after HUM_THIN seconds.
static func hum(event: StringName, k: float) -> void:
	if k <= 0.02 or not UiSettings.s_vibration or UiSettings.s_reduce_motion or not HUM.has(event):
		return
	if ControllerInput.device >= 0 and event in [&"car_engine", &"bike_engine", &"boat_engine"]:
		return                                               # the controller has its own engine rumble (ControllerInput)
	var n := node()
	var t := now()
	if t - int(n._hum_seen.get(event, -100000)) > 400:
		n._hum_from[event] = t
		n._hum_next[event] = t
	n._hum_seen[event] = t
	if t < int(n._hum_next[event]):
		return
	var per := lerpf(float(HUM[event][1]), float(HUM[event][0]), clampf(k, 0.0, 1.0))
	if float(t - int(n._hum_from[event])) > HUM_THIN * 1000.0 and not NEVER_THIN.has(event):
		per *= HUM_REST
	n._hum_next[event] = t + int(per * 1000.0)
	asked[event] = int(asked.get(event, 0)) + 1
	n._start(event, priority(event), shape((EVENTS[event] as Array)[1], lerpf(0.55, 1.0, clampf(k, 0.0, 1.0))))


## A hum that runs again after a change (a new gear, the throttle opened) is fresh: full pulses for HUM_THIN seconds.
static func hum_fresh(event: StringName) -> void:
	if is_instance_valid(instance):
		instance._hum_from[event] = now()


static func stop() -> void:
	if is_instance_valid(instance):
		instance._queue.clear()
		instance._prio = -1
		instance._ends = 0
	if sink.is_null() and DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(0)


static func busy() -> bool:
	return is_instance_valid(instance) and (not instance._queue.is_empty() or now() < instance._ends)


## The TEST button's row is playing.
static func testing() -> bool:
	return busy() and instance._event == &"demo"


## The TEST button: a shot, a kill, a teleport, a slam and a big blast, half a second apart.
static func demo() -> void:
	if not UiSettings.s_vibration:
		return
	var n := node()
	n._queue.clear()
	var at := now()
	for ev: StringName in TEST_RUN:
		var t := at
		for p: Array in pulses(ev):
			t += int(p[0])
			n._queue.append([t, int(p[1]), float(p[2]), ev])
			t += int(p[1])
		at += 620
	n._prio = 4
	n._event = &"demo"
	n._ends = at
	n._pump()


## OFF 0, LIGHT 1, NORMAL 2, STRONG 3.
static func choice() -> int:
	return 1 + clampi(UiSettings.s_haptic, 0, 2) if UiSettings.s_vibration else 0


static func set_choice(st: UiSettings, c: int) -> void:
	c = posmod(c, 4)
	st.vibration = c > 0
	if c > 0:
		st.haptic_level = c - 1
	UiSettings.s_vibration = st.vibration
	UiSettings.s_haptic = st.haptic_level
	if c == 0:
		stop()


## Motor time (ms) in the last second.
func _filled(t: int) -> int:
	var sum := 0
	for e: Array in sent:
		sum += maxi(0, mini(int(e[1]) + int(e[2]), t) - maxi(int(e[1]), t - 1000))
	return sum


func _start(event: StringName, prio: int, ps: Array) -> bool:
	var t := now()
	var running := not _queue.is_empty() or t < _ends
	if running and prio < _prio:
		dropped += 1
		return false
	if running and prio == _prio and prio <= 1 and event != _event and not _queue.is_empty():
		dropped += 1                                     # two light patterns at once are mush: the first one finishes
		return false
	var on := 0
	for p: Array in ps:
		on += int(p[1])
	if prio <= 2 and _filled(t) + on > int(DUTY * 1000.0):
		dropped += 1
		return false
	_queue.clear()
	var at := t
	for p: Array in ps:
		at += int(p[0])
		_queue.append([at, int(p[1]), float(p[2]), event])
		at += int(p[1])
	_prio = prio
	_event = event
	_ends = at
	played += 1
	last = event
	_pump()
	return true


func _process(_dt: float) -> void:
	if not _queue.is_empty():
		_pump()


## Sends the pulse whose time has come. A late frame pushes the rest back by the same delay, so the pauses of a pattern stay pauses.
func _pump() -> void:
	var t := now()
	if _queue.is_empty() or t < int(_queue[0][0]):
		return
	var q: Array = _queue.pop_front()
	var late := t - int(q[0])
	if late > 0:
		for r: Array in _queue:
			r[0] = int(r[0]) + late
		_ends += late
	if not sent.is_empty():                                  # the motor runs one pulse: a new one cuts what is left of the last
		var l: Array = sent.back()
		if int(l[1]) + int(l[2]) > t:
			l[2] = maxi(t - int(l[1]), 0)
	sent.append([q[3], t, int(q[1]), float(q[2])])
	while sent.size() > 64:
		sent.pop_front()
	_emit(int(q[1]), float(q[2]))


static func _emit(ms: int, amp: float) -> void:
	if sink.is_valid():
		sink.call(ms, amp)
	elif ControllerInput.device >= 0:
		Input.start_joy_vibration(ControllerInput.device, amp * 0.6, amp, float(ms) / 1000.0)
	elif DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms, amp)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_queue.clear()
		_ends = 0
