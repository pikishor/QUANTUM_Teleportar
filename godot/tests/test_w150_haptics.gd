extends RefCounted
## Wave 150, vibration that feels like a game (scripts/common/haptics.gd). On wave 149 an ordinary shot or hit was an 18 ms pulse at 15 % strength: H1 and H2 fail there.
## The pulses are caught on their way to the motor (Haptics.sink) with the test's own clock. Run: tools/test.sh tests/test_w150_haptics.gd
const TIMEOUT_SECONDS := 60

var out: Array = []


func _tick(ms: int) -> void:
	for i in ms / 10:
		Haptics.clock_ms += 10
		Haptics.node()._process(0.01)


func _fresh() -> void:
	Haptics.stop()
	Haptics.sent.clear()
	Haptics.clock_ms += 5000
	out.clear()


func _on(list: Array) -> float:
	var s := 0.0
	for p: Array in list:
		s += float(p[0]) * float(p[1])
	return s


func run(host: Node) -> void:
	var saved := [UiSettings.s_vibration, UiSettings.s_haptic, UiSettings.s_reduce_motion, Sfx.muted]
	UiSettings.s_vibration = true
	UiSettings.s_haptic = 1
	UiSettings.s_reduce_motion = false
	Haptics.sink = func(ms: int, amp: float) -> void: out.append([ms, amp, Haptics.clock_ms])
	Haptics.clock_ms = 100000
	# H1: a shot of every hitscan class through the real path is felt
	for w: StringName in [&"carbine", &"p_spark", &"smg"]:
		if not WeaponDefs.IDS.has(w):
			continue
		_fresh()
		for i in 2:
			WeaponAudio.fire(w, WeaponDefs.def(w))
			_tick(120)
		TestLib.check(out.size() >= 1 and int(out[0][0]) >= 20 and float(out[0][1]) >= 0.4, "H1 a %s shot is a pulse a hand feels: %s (wave 149: 18 ms at 15 %%)" % [w, str(out)])
	# H2: the hit and the kill
	_fresh()
	WeaponAudio.hit_marker(&"carbine", false, false)
	_tick(200)
	TestLib.check(out.size() == 1 and int(out[0][0]) >= 20 and float(out[0][1]) >= 0.5, "H2 a hit is felt: %s" % str(out))
	var hit := _on(out)
	_fresh()
	WeaponAudio.hit_marker(&"carbine", true, false)
	_tick(300)
	TestLib.check(out.size() == 2 and _on(out) > hit * 2.0 and int(out[1][2]) - int(out[0][2]) >= int(out[0][0]) + 20, "H2 a kill is two pulses with a pause, far stronger than a hit: %s" % str(out))
	# H3: a strong event wins over a weak one, both ways round
	_fresh()
	Haptics.play(&"shot_rifle")
	TestLib.check(Haptics.play(&"slam") and not Haptics.play(&"hit") and not Haptics.play(&"ui"), "H3 a slam cuts a shot off; a hit or a button during the slam does nothing")
	_tick(400)
	TestLib.check(out.size() == 3 and int(out[1][0]) >= 100 and int(out[2][0]) >= 50, "H3 the slam runs to its end: %s" % str(out))
	# H4: no buzzing without pause: three seconds of a fast gun, its hits, and a car engine
	_fresh()
	var t0 := Haptics.clock_ms
	for i in 60:
		Haptics.play(&"shot_smg")
		Haptics.play(&"hit")
		Haptics.hum(&"car_engine", 1.0)
		_tick(50)
	var on := 0
	var n := 0
	for e: Array in Haptics.sent:
		if int(e[1]) > Haptics.clock_ms - 1000:
			on += int(e[2])
			n += 1
	TestLib.check(on <= 560 and n >= 6, "H4 a fast gun is %d separate pulses in a second, %d ms of it on (never a long buzz)" % [n, on])
	# ... and a long drive thins out
	_fresh()
	for i in 200:
		Haptics.hum(&"car_engine", 0.8)
		_tick(50)
	var early := 0
	var late := 0
	for e: Array in out:
		early += 1 if int(e[2]) - t0 < 0 or int(e[2]) < Haptics.clock_ms - 7000 else 0
		late += 1 if int(e[2]) >= Haptics.clock_ms - 3000 else 0
	TestLib.check(early >= 10 and late <= early * 0.6 and late >= 3, "H4 an engine is felt when it pulls and thins out on a long drive (%d pulses in the first 3 s, %d in the last 3 s)" % [early, late])
	# H5: explosions by distance and size
	var near := 0.0
	var prev := INF
	for d: float in [2.0, 20.0, 45.0]:
		_fresh()
		var ev := Haptics.blast_at(d, 10.0)
		_tick(900)
		TestLib.check(ev == &"blast_large" and _on(out) < prev, "H5 a 10 m blast at %.0f m: %s" % [d, str(out)])
		prev = _on(out)
		near = maxf(near, prev)
	_fresh()
	TestLib.check(Haptics.blast_at(90.0, 10.0) == &"" and out.is_empty(), "H5 nothing 90 m away")
	_fresh()
	Haptics.blast_at(1.0, 3.0)
	_tick(900)
	TestLib.check(_on(out) < near * 0.5, "H5 a small blast is much smaller than a large one")
	# H6: landings by height
	_fresh()
	Haptics.landing(0.8)
	_tick(200)
	TestLib.check(out.is_empty(), "H6 a hop off a kerb is not felt")
	Haptics.landing(3.0)
	_tick(200)
	var low := _on(out)
	_fresh()
	Haptics.landing(14.0)
	_tick(300)
	TestLib.check(low > 0.0 and _on(out) > low * 2.0, "H6 a landing is felt by its height (3 m %.0f, 14 m %.0f)" % [low, _on(out)])
	# H7: every event of the table has a legal pattern, and no two of the hero's big moments feel the same
	var bad: Array = []
	var seen := {}
	for id: StringName in Haptics.EVENTS:
		var pat: Array = Haptics.EVENTS[id][1]
		if pat.size() % 3 != 2:
			bad.append(id)
		for i in range(0, pat.size(), 3):
			if int(pat[i]) < Haptics.MIN_MS or float(pat[i + 1]) <= 0.0 or float(pat[i + 1]) > 1.0:
				bad.append(id)
	for id: StringName in [&"teleport", &"swing_catch", &"swing_release", &"fly_start", &"fly_boost", &"slam", &"kill", &"hurt", &"heavy_crash", &"tank_gun", &"blast_huge", &"reward", &"low_health", &"door"]:
		var k := str(Haptics.EVENTS[id][1])
		if seen.has(k):
			bad.append("%s = %s" % [id, seen[k]])
		seen[k] = id
	TestLib.check(bad.is_empty(), "H7 %d events with patterns of their own %s" % [Haptics.EVENTS.size(), str(bad)])
	# H8: OFF, LIGHT, NORMAL, STRONG by the OPTIONS row, and the TEST row
	var st := UiSettings.new("user://w150_haptics_test.cfg")
	st.vibration = true
	st.haptic_level = 0
	Haptics.set_choice(st, 1)
	var strength: Array = []
	for i in 3:
		_fresh()
		Haptics.play(&"shot_rifle")
		_tick(100)
		strength.append(_on(out))
		TestLib.check(OptionsScreen.label(st, &"opt_haptic").contains(Tr.t(Haptics.CHOICES[i + 1])), "H8 the row says %s" % Haptics.CHOICES[i + 1])
		OptionsScreen.press(st, &"opt_haptic")
	TestLib.check(strength[0] < strength[1] and strength[1] < strength[2], "H8 LIGHT < NORMAL < STRONG %s" % str(strength))
	_fresh()
	Haptics.play(&"slam")
	_tick(300)
	TestLib.check(not st.vibration and out.is_empty() and OptionsScreen.label(st, &"opt_haptic").contains(Tr.t("OFF")), "H8 after STRONG comes OFF: silence")
	_fresh()
	OptionsScreen.press(st, &"opt_haptic_test")
	_tick(3600)
	TestLib.check(st.vibration and out.size() >= 8, "H8 TEST plays a shot, a kill, a teleport, a slam and a blast (%d pulses)" % out.size())
	TestLib.check((OptionsScreen.TABS[OptionsScreen.tab_of(&"opt_haptic_test")][2] as Array).has(&"opt_haptic"), "H8 TEST stands in the same tab as HAPTICS")
	Haptics.sink = Callable()
	Haptics.clock_ms = -1
	Haptics.stop()
	UiSettings.s_vibration = saved[0]
	UiSettings.s_haptic = saved[1]
	UiSettings.s_reduce_motion = saved[2]
	await TestLib.frames(host, 1)
