extends RefCounted
## w133-critic RELOAD REVIEW PROBE (not a suite test). The real main scene as a phone (touch forced, reward cards on, 844x390, tests/touch_audit_lib.gd), REAL fingers only.
## Part A, normal play on the city street at time_scale 1: 40 random weapons (seed RC_SEED), each played like a thumb plays it for up to RC_SECS game seconds: FIRE held for a random
## 0.05-1.3 s (charge guns until charged), random RELOAD taps, idle gaps. Watched every frame: STUCK (empty, spare rounds, no reload, no finger on FIRE for 1.5 s), DEAD (RELOAD tapped with
## a round short and spare rounds: no reload within 15 frames), GHOST (rounds go with no finger on FIRE for 0.7 s).
## Part B, the real DEMO (DemoMode.enter from the title: god + infinite ammo): every weapon the demo gives, equipped as the DEMO panel does (DemoMode.equip_weapon, set-up), FIRE held
## 0.5 s, RELOAD tapped (the reload must show), FIRE again (rounds must go).
##   RC_PART=ab RC_SEED=7 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/dev_w133_reload_critic.gd --timeout=2400

const TIMEOUT_SECONDS := 2400
const Audit := preload("res://tests/touch_audit_lib.gd")
var A: Audit
var p: Player
var pw: PlayerWeapon
var rng := RandomNumberGenerator.new()
var fire_down := false
var fire_up_t := 0.0
var issues: Array[String] = []


func _btn(id: String) -> Vector2:
	var c := A.hud_button(id)
	return Vector2(-1, -1) if c.is_empty() else A.centre_of(c)


func run(h: Node) -> void:
	A = Audit.new()
	Sfx.muted = true
	var ok := await A.boot(h, "w133rc")
	TestLib.check(ok, "boots")
	if not ok:
		return
	p = Game.player as Player
	pw = p.weapon
	rng.seed = int(OS.get_environment("RC_SEED")) if OS.get_environment("RC_SEED") != "" else 7
	var part := OS.get_environment("RC_PART") if OS.get_environment("RC_PART") != "" else "ab"
	if part.contains("a"):
		await _part_a()
	if part.contains("b"):
		await _part_b()
	print("W133RC ISSUES %d" % issues.size())
	for s in issues:
		print("W133RC   ", s)
	await A.shutdown()
	TestLib.check(true, "probe ran")


func _fire(on: bool) -> void:
	var fb := _btn("fire")
	if on and not fire_down and fb.x >= 0.0:
		A.finger_down(fb, 1)
		fire_down = true
	elif not on and fire_down:
		A.finger_up(1)
		fire_down = false
		fire_up_t = 0.0


func _part_a() -> void:
	DemoMode._grant_all(Game.progress as Progress)          # set-up: every weapon owned
	await A.to_root(&"play")
	TestMode.reset_toggles()
	TestMode.god = true
	if Encounters.current != null:
		Encounters.current.enabled = false
	Game.set_tier_index(0)
	p.camera_rig.reset_view(p.yaw, 0.05)
	await A.frames(30)
	var pool: Array[StringName] = []
	for id: StringName in WeaponDefs.IDS:
		if String(WeaponDefs.def(id)["kind"]) != "melee":
			pool.append(id)
	var secs := float(OS.get_environment("RC_SECS")) if OS.get_environment("RC_SECS") != "" else 16.0
	var reloads_total := 0
	for n in 40:
		var id: StringName = pool[rng.randi() % pool.size()]
		A.release_all_fingers()
		fire_down = false
		await A.frames(2)
		pw.switch_to(id, true)                               # set-up: the gun in hand, as the wheel gives it
		pw.ammo = pw.mag
		if pw.reserve >= 0:
			pw.reserve = maxi(int(pw.def["reserve"]), pw.mag * 2)
		await A.until(func() -> bool: return pw.swap_t <= 0.0, 60)
		var t := 0.0
		var reloads := 0
		var stuck_t := 0.0
		var ghost_t := 0.0
		var was_rl := false
		var act_end := 0.0
		var act := ""
		var pend_reload := -1
		var last_shots := pw.shots_fired
		var flagged := {}
		var last_ms := Time.get_ticks_msec()
		while t < secs:
			await A.frames(1)
			var now := Time.get_ticks_msec()
			var dt := minf(float(now - last_ms) / 1000.0, 0.1) * Engine.time_scale
			last_ms = now
			t += dt
			if pw.current != id:
				if not flagged.has("swap"):
					flagged["swap"] = true
					issues.append("%s: the gun in hand changed to %s by itself (ammo %d/%d r%d)" % [id, pw.current, pw.ammo, pw.mag, pw.reserve])
				break
			var rl := pw.reload_t > 0.0
			if was_rl and not rl:
				reloads += 1
			was_rl = rl
			# STUCK
			if pw.ammo <= 0 and pw.reserve != 0 and not rl and pw.swap_t <= 0.0 and not fire_down:
				stuck_t += dt
				if stuck_t > 1.5 and not flagged.has("stuck"):
					flagged["stuck"] = true
					issues.append("%s: STUCK empty with %d spare and no reload for 1.5 s (kind %s)" % [id, pw.reserve, pw.def["kind"]])
			else:
				stuck_t = 0.0
			# GHOST
			if not fire_down:
				fire_up_t += dt
				if pw.shots_fired > last_shots and fire_up_t > 0.7 and not flagged.has("ghost"):
					flagged["ghost"] = true
					issues.append("%s: GHOST %d rounds with no finger on FIRE for %.1f s" % [id, pw.shots_fired - last_shots, fire_up_t])
			last_shots = pw.shots_fired
			# DEAD reload
			if pend_reload >= 0:
				pend_reload += 1
				if rl or pw.ammo >= pw.mag:
					pend_reload = -1
				elif pend_reload > 15 and not flagged.has("dead"):
					flagged["dead"] = true
					pend_reload = -1
					issues.append("%s: DEAD RELOAD (ammo %d/%d r%d swap %.2f)" % [id, pw.ammo, pw.mag, pw.reserve, pw.swap_t])
			if t < act_end:
				if act == "fire" and String(pw.def["kind"]) == "charge" and pw.charge >= 0.99:
					act_end = t
				continue
			# next thumb action
			var r := rng.randf()
			if r < 0.68:
				act = "fire"
				_fire(true)
				act_end = t + (rng.randf_range(0.05, 1.3) if String(pw.def["kind"]) != "charge" else 3.0)
			elif r < 0.84:
				act = "reload"
				_fire(false)
				var rb := _btn("reload")
				if rb.x >= 0.0:
					var want := pw.ammo < pw.mag and pw.reserve != 0 and not rl and pw.swap_t <= 0.0
					A.fast_tap(rb, 2)
					if want:
						pend_reload = 0
				act_end = t + rng.randf_range(0.1, 0.4)
			else:
				act = "idle"
				_fire(false)
				act_end = t + rng.randf_range(0.2, 0.9)
		_fire(false)
		reloads_total += reloads
		print("W133RC A %2d %-14s kind %-8s mag %3d reloads %d ammo %d r%d" % [n, id, pw.def["kind"], pw.mag, reloads, pw.ammo, pw.reserve])
	print("W133RC A done: 40 weapons, %d reloads seen" % reloads_total)


func _part_b() -> void:
	A.release_all_fingers()
	fire_down = false
	await A.to_root(&"menu")
	await A.frames(10)
	var entered := DemoMode.enter()                           # set-up: the DEMO card does this
	await A.frames(10)
	Game.state = &"play"
	await A.frames(30)
	print("W133RC B demo entered %s god %s inf %s" % [entered, TestMode.god, TestMode.infinite_ammo])
	Engine.time_scale = 2.0
	var dead: Array[String] = []
	var noshoot: Array[String] = []
	var n := 0
	for cat: Dictionary in DemoMode.catalog():
		if cat["kind"] != &"weapon":
			continue
		for it: Dictionary in cat["items"]:
			var id: StringName = it["id"]
			if String(WeaponDefs.def(id)["kind"]) == "melee":
				continue
			n += 1
			A.release_all_fingers()
			fire_down = false
			await A.frames(1)
			DemoMode.equip_weapon(id)
			await A.until(func() -> bool: return pw.swap_t <= 0.0, 60)
			_fire(true)
			await A.frames(int(rng.randf_range(4, 30)) if String(pw.def["kind"]) != "charge" else 60)
			_fire(false)
			await A.frames(3)
			A.fast_tap(_btn("reload"), 2)
			if not await A.until(func() -> bool: return pw.reload_t > 0.0, 15):
				dead.append(String(id))
				continue
			await A.until(func() -> bool: return pw.reload_t <= 0.0, 400)
			var s0 := pw.shots_fired
			_fire(true)
			var shot := await A.until(func() -> bool: return pw.shots_fired > s0, 90 if String(pw.def["kind"]) != "charge" else 150)
			_fire(false)
			if String(pw.def["kind"]) == "charge" and not shot:
				shot = await A.until(func() -> bool: return pw.shots_fired > s0, 20)
			if not shot:
				noshoot.append(String(id))
	Engine.time_scale = 1.0
	print("W133RC B demo weapons %d, RELOAD dead %d %s, no shot after reload %d %s" % [n, dead.size(), str(dead.slice(0, 20)), noshoot.size(), str(noshoot.slice(0, 20))])
	for d in dead:
		issues.append("DEMO %s: RELOAD shows no reload" % d)
	for d in noshoot:
		issues.append("DEMO %s: FIRE shoots nothing after the reload" % d)
