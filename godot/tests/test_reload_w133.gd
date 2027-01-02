extends RefCounted
## WAVE 133 RELOAD (agent w133-fixes, owner round 8 item 3: "reload sometimes not working for some guns", demo mode and normal play).
## The real main scene as a phone (touch forced, reward cards on, 844x390, tests/touch_audit_lib.gd) and a REAL finger (InputEventScreenTouch / InputEventScreenDrag through
## Input.parse_input_event in window coordinates). Never a mouse, never a press function: FIRE, RELOAD, WEAPON, USE and the stick are pressed by the finger.
## Set-up only (not under test) is done directly: which weapon is in hand, how many rounds are left, the car parked beside the hero.
## Split (one file did not fit the 140 s limit): this file = part 1 for the first half of the roster, tests/test_reload_w133_b.gd = part 1 for the second half, tests/test_reload_w133_c.gd = parts 2 and 3.
##   1. EVERY weapon of the roster (229; melee has no magazine), normal play: the last round goes out with a quick tap on FIRE (a held finger for the spin-up and charge guns)
##      and the finger is off: the magazine reloads BY ITSELF and ends full; with a round short the RELOAD chip starts a reload; with a full magazine RELOAD changes nothing;
##      with nothing in reserve RELOAD takes a weapon that shoots.
##   2. Situations, one gun of each class: RELOAD while sprinting (stick pushed to the rim), WEAPON tapped in the middle of a reload and the gun taken back (it reloads by itself),
##      boarding a car by USE in the middle of a reload and getting out (the empty gun reloads by itself), RELOAD with FIRE held (auto-aim on the street), after a save and CONTINUE.
##   3. EVERY weapon in the DEMO (god mode, infinite ammo): RELOAD reloads visibly (it did nothing for every gun: the magazine is pinned full) and FIRE shoots after it.
## Fail-first: W133R_OLD=1 tools/test.sh tests/test_reload_w133.gd (and _b, _c) (PlayerWeapon.RELOAD_W133_OLD: no auto reload without FIRE held, RELOAD dead with infinite ammo).
## Run: tools/test.sh tests/test_reload_w133.gd ; tools/test.sh tests/test_reload_w133_b.gd ; tools/test.sh tests/test_reload_w133_c.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const SPEED := 6.0                         ## Engine.time_scale while the roster runs (reload times are game seconds; the finger waits in frames)
var A: Audit
var p: Player
var pw: PlayerWeapon
var t0 := 0


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	t0 = Time.get_ticks_msec()
	A = Audit.new()
	Sfx.muted = true
	var ok := await A.boot(h, "w133r")
	TestLib.check(ok, "the phone scene boots (touch HUD, player, progress)")
	if not ok:
		await A.shutdown()
		return
	p = Game.player as Player
	pw = p.weapon
	DemoMode._grant_all(Game.progress as Progress)               # every weapon owned (the demo's unlock without the demo)
	await A.to_root(&"play")
	TestMode.reset_toggles()
	TestMode.god = true                                          # health only (no shot of a launcher at the hero's feet ends the run); ammo is normal play
	if OS.get_environment("RL_CITY") == "":
		var at := TestAreaData.CENTRE + TestAreaData.RANGE_LINE + Vector2(6.0, 4.0)       # the TEST GROUNDS' weapons range (wave 131), on the firing line out of the kiosk's ring: the cheapest frames
		p.teleport_to(Vector3(at.x, TestAreaData.DECK_Y + 0.3, at.y))
		p.yaw = PI
		await A.frames(20)
	p.camera_rig.reset_view(p.yaw, 0.5)                          # the view up the sky: rockets and grenades land far away
	Game.set_tier_index(0)                                       # the phone's LOW tier (the cheapest frames: 229 weapons must fit the time limit)
	await A.frames(4)
	Engine.time_scale = SPEED
	var only := OS.get_environment("RL_PART") if OS.get_environment("RL_PART") != "" else parts()
	if only.contains("1"):
		await _roster(0 if only.contains("1a") else (1 if only.contains("1b") else -1))
	if only.contains("2"):
		await _situations()
	if only.contains("3"):
		await _demo()
	Engine.time_scale = 1.0
	TestMode.reset_toggles()
	TestMode.god = false
	print("w133 reload test: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await A.shutdown()


## The parts this file runs: "1a" = the first half of the roster (tests/test_reload_w133_b.gd: "1b" the second half, tests/test_reload_w133_c.gd: "23"; one file does not fit the limit).
var part_override := ""


func parts() -> String:
	return part_override if part_override != "" else "1a"


# --- helpers ------------------------------------------------------------------------------------------------------------------------

func _btn(id: String) -> Vector2:
	var c := A.hud_button(id)
	return Vector2(-1, -1) if c.is_empty() else A.centre_of(c)


## Weapon `id` in hand (set-up), the swap over, `rounds` in the magazine, `spare` in reserve (-2 = the weapon's own reserve, at least one magazine).
func _hold(id: StringName, rounds: int, spare := -2) -> void:
	A.release_all_fingers()
	await A.frames(1)
	await A.pframes(2)                                          # the last tap's lift reaches a tick (on a fast frame two taps a frame apart were one press for the edge)
	if pw.current != id:
		pw.switch_to(id, true)
	pw.swap_t = 0.0
	pw.reload_t = 0.0
	pw.fire_t = 0.0
	pw.charge = 0.0
	pw.ammo = clampi(rounds, 0, pw.mag)
	if spare == -2:
		if pw.reserve >= 0:
			pw.reserve = maxi(int(pw.def["reserve"]), pw.mag)
	else:
		pw.reserve = spare
	await A.pframes(1)


## The last round out by the finger: a quick tap (down and up in one input flush, a thumb on a slow frame), a held finger for a gun that must spin up or charge.
## True when the round went (the magazine is empty).
func _last_round() -> bool:
	var fire := _btn("fire")
	if fire.x < 0.0:
		return false
	var d := pw.def
	if String(d["kind"]) == "charge":
		A.finger_down(fire, 1)
		await A.until(func() -> bool: return pw.charge >= maxf(float(d["min_charge"]), 0.99) or pw.ammo <= 0, 120)
		A.finger_up(1)
	elif d.has("spin_up"):
		A.finger_down(fire, 1)
		await A.until(func() -> bool: return pw.ammo <= 0, 240)
		A.finger_up(1)
	else:
		A.fast_tap(fire, 1)
	return await A.until(func() -> bool: return pw.ammo <= 0, 40)


## A quick finger on a chip: down and up in one input flush (the events reach the game at the next frame's flush), then the ticks that see it.
func _tap(pos: Vector2) -> void:
	A.fast_tap(pos, 2)
	await A.frames(1)
	await A.pframes(1)


## A finger on RELOAD, then up to `frames` frames for the reload to show (a loaded machine delivers the press a frame or two later).
func _tap_reload(pos: Vector2, frames := 12) -> bool:
	await _tap(pos)
	return await A.until(func() -> bool: return pw.reload_t > 0.0 or pw.ammo >= pw.mag, frames)


func _wait_reload(limit_s: float) -> void:
	var end := Time.get_ticks_msec() + int(limit_s * 1000.0 / SPEED) + 4000
	while pw.reload_t > 0.0 and Time.get_ticks_msec() < end:
		await A.frames(1)
	await A.pframes(1)


func _ammo(id: StringName) -> bool:
	var k := String(WeaponDefs.def(id)["kind"])
	return k != "melee"


func _melee() -> int:
	var k := 0
	for id: StringName in WeaponDefs.IDS:
		if not _ammo(id):
			k += 1
	return k


func _str(a: Array) -> String:
	return ", ".join(a.slice(0, 12)) + (" ... (%d)" % a.size() if a.size() > 12 else "")


# --- 1. every weapon, normal play -------------------------------------------------------------------------------------------------

## `half` 0 = the first half of WeaponDefs.IDS, 1 = the second half, -1 = all.
func _roster(half: int) -> void:
	var no_shot: Array[String] = []
	var no_auto: Array[String] = []
	var not_full: Array[String] = []
	var no_chip: Array[String] = []
	var full_bad: Array[String] = []
	var dry_bad: Array[String] = []
	var n := 0
	var rb := _btn("reload")
	TestLib.check(rb.x >= 0.0, "the RELOAD chip is on screen on foot (%s)" % str(A.hud_ids()))
	var only := OS.get_environment("RL_ONLY")
	var mid := WeaponDefs.IDS.size() / 2
	for wi in WeaponDefs.IDS.size():
		var id: StringName = WeaponDefs.IDS[wi]
		if not _ammo(id) or (only != "" and not only.split(",").has(String(id))) or (half == 0 and wi >= mid) or (half == 1 and wi < mid):
			continue
		n += 1
		# the last round, the finger off: the gun reloads by itself and ends full
		await _hold(id, 1)
		if not await _last_round():
			if OS.get_environment("RL_DEBUG") != "":
				print("NOSHOT %s kind %s cur %s ammo %d/%d fire_t %.2f swap %.2f rl %.2f state %s veh %s fire_btn %s ids %s" % [id, pw.def["kind"], pw.current, pw.ammo, pw.mag, pw.fire_t, pw.swap_t, pw.reload_t, Game.state, p.vehicle, _btn("fire"), A.hud_ids()])
			no_shot.append(String(id))
			continue
		var started := await A.until(func() -> bool: return pw.reload_t > 0.0 or pw.ammo > 0, 30)
		if not started or pw.current != id:
			no_auto.append("%s %d/%d r%d" % [id, pw.ammo, pw.mag, pw.reserve])
			continue
		await _wait_reload(pw.reload_total)
		if pw.ammo != pw.mag:
			not_full.append("%s %d/%d" % [id, pw.ammo, pw.mag])
		# a full magazine: RELOAD changes nothing (same gun, nothing lost, no reload)
		pw.ammo = pw.mag
		await _tap(rb)
		await A.frames(2)
		if pw.current != id or pw.ammo != pw.mag or pw.reload_t > 0.0:
			full_bad.append("%s %s %d/%d" % [id, pw.current, pw.ammo, pw.mag])
		# a round short: the RELOAD chip starts a reload (or has already ended it)
		await _hold(id, maxi(pw.mag - 1, 0))
		if not await _tap_reload(rb):
			no_chip.append("%s %d/%d" % [id, pw.ammo, pw.mag])
		# nothing in reserve and an empty gun: RELOAD takes a gun that shoots
		if int(WeaponDefs.def(id)["reserve"]) >= 0:
			await _hold(id, 0, 0)
			var pf0 := Engine.get_physics_frames()
			var fr0 := Engine.get_process_frames()
			await _tap(rb)
			var seen := [false]
			await A.until(func() -> bool:
				seen[0] = seen[0] or Input.is_action_pressed(&"reload")
				return pw.current != id, 30)
			if (pw.current == id or (pw.ammo <= 0 and pw.reserve == 0)) and OS.get_environment("RL_DEBUG") != "":
				print("DRYDBG seen %s pf %d->%d fr %d->%d tc held %s late %s press_at %s | %s cur %s %d/%d r%d rl %.2f swap %.2f fire_t %.2f was %s" % [seen[0], pf0, Engine.get_physics_frames(), fr0, Engine.get_process_frames(), A.tc._held, A.tc._late, A.tc._press_at, id, pw.current, pw.ammo, pw.mag, pw.reserve, pw.reload_t, pw.swap_t, pw.fire_t, p._reload_was_down])
			if pw.current == id or (pw.ammo <= 0 and pw.reserve == 0):
				dry_bad.append("%s -> %s" % [id, pw.current])
	print("w133 roster: %d weapons in %.1f s" % [n, (Time.get_ticks_msec() - t0) / 1000.0])
	var want := 0
	for wi in WeaponDefs.IDS.size():
		if _ammo(WeaponDefs.IDS[wi]) and (half == -1 or (half == 0) == (wi < mid)):
			want += 1
	TestLib.check(only != "" or (n == want and n >= 90 and WeaponDefs.IDS.size() >= 220), "this half of the roster is every weapon of it (%d of %d with a magazine; %d weapons in all, %d melee)" % [n, want, WeaponDefs.IDS.size(), _melee()])
	TestLib.check(no_shot.is_empty(), "every weapon fires its last round by a finger on FIRE (did not: %s)" % _str(no_shot))
	TestLib.check(no_auto.is_empty(), "[old fails] every weapon reloads BY ITSELF after its last round with the finger off FIRE (did not: %s)" % _str(no_auto))
	TestLib.check(not_full.is_empty(), "[old fails] every weapon's own reload ends with a full magazine and no round leaves without a finger on FIRE (%s)" % _str(not_full))
	TestLib.check(no_chip.is_empty(), "a finger on RELOAD with a round short starts a reload for every weapon (did not: %s)" % _str(no_chip))
	TestLib.check(full_bad.is_empty(), "RELOAD with a full magazine changes nothing for every weapon (%s)" % _str(full_bad))
	TestLib.check(dry_bad.is_empty(), "RELOAD with an empty gun and no spare rounds takes a weapon that shoots, for every weapon (%s)" % _str(dry_bad))


# --- 2. situations ---------------------------------------------------------------------------------------------------------------

func _sample() -> Array[StringName]:
	var out: Array[StringName] = []
	for cls: StringName in WeaponDefs.CLASS_ORDER:
		for id in WeaponDefs.in_class(cls):
			var d: Dictionary = WeaponDefs.def(id)
			if String(d["kind"]) in ["melee", "throw"] or d.has("spin_up") or int(d["mag"]) < 2:
				continue
			out.append(id)
			break
	return out


## Two carried guns (WEAPON walks the carried slots).
func _carried_guns() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in LoadoutSlots.carried():
		var d: Dictionary = WeaponDefs.def(id)
		if String(d["kind"]) in ["melee", "throw"] or d.has("spin_up") or int(d["mag"]) < 2 or out.size() >= 2:
			continue
		out.append(id)
	return out


func _situations() -> void:
	var guns := _sample()
	TestLib.check(guns.size() >= 5, "set-up: one gun of each class (%s)" % str(guns))
	var rb := _btn("reload")
	var sprint_bad: Array[String] = []
	var held_bad: Array[String] = []
	var swap_bad: Array[String] = []
	for id in guns:
		# sprinting: the stick at the rim, RELOAD by another finger
		await _hold(id, maxi(pw.mag / 2, 0))
		var stick_at := Vector2(A.vp().x * 0.14, A.vp().y * 0.72)
		A.finger_down(stick_at, 3)
		await A.frames(1)
		for k in 6:
			A.finger_move(stick_at + Vector2(0.0, -16.0 * float(k + 1)), 3)
			await A.frames(1)
		await A.until(func() -> bool: return p.sprinting, 60)
		var was_sprint := p.sprinting
		if not await _tap_reload(rb) or not was_sprint:
			sprint_bad.append("%s (sprint %s)" % [id, was_sprint])
		A.finger_up(3)
		await A.pframes(2)
		# FIRE held (the street's auto-aim) and RELOAD
		await _hold(id, maxi(pw.mag / 2, 0))
		A.finger_down(_btn("fire"), 1)
		await A.pframes(2)
		if not await _tap_reload(rb):
			held_bad.append(String(id))
		A.finger_up(1)
		await A.pframes(2)
	for id in _carried_guns():
		# WEAPON in the middle of a reload, then back to the gun: it reloads by itself
		await _hold(id, 0)
		await A.until(func() -> bool: return pw.reload_t > 0.0, 20)
		var sw := _btn("swap")
		await _tap(sw)
		await A.until(func() -> bool: return pw.current != id, 30)
		var left := pw.current != id
		var tries := 0
		while pw.current != id and tries < LoadoutSlots.COUNT + 2:
			await A.until(func() -> bool: return pw.swap_t <= 0.0, 40)
			await _tap(sw)
			await A.pframes(2)
			tries += 1
		await A.until(func() -> bool: return pw.swap_t <= 0.0, 40)
		await A.until(func() -> bool: return pw.reload_t > 0.0 or pw.ammo > 0, 40)
		await _wait_reload(pw.reload_total)
		if not left or pw.current != id or pw.ammo != pw.mag:
			swap_bad.append("%s left %s back %s %d/%d" % [id, left, pw.current == id, pw.ammo, pw.mag])
	TestLib.check(sprint_bad.is_empty(), "RELOAD by a finger while sprinting starts a reload (%s)" % _str(sprint_bad))
	TestLib.check(held_bad.is_empty(), "RELOAD by a finger while FIRE is held (auto-aim) starts a reload (%s)" % _str(held_bad))
	TestLib.check(swap_bad.is_empty(), "[old fails] WEAPON tapped mid-reload, the gun taken back by WEAPON: it reloads by itself to full (%s)" % _str(swap_bad))
	await _drive(guns[0])
	await _save_load(guns[1])


## Boarding a car in the middle of a reload and getting out again: the empty gun reloads by itself.
func _drive(id: StringName) -> void:
	await _hold(id, 0)
	await A.until(func() -> bool: return pw.reload_t > 0.0, 20)
	var vm := Game.vehicles as VehicleManager
	var at := p.global_position - p.global_basis.z * 0.0 + Vector3(3.2, 0.0, 0.0)
	if vm != null and vm.list.size() >= vm.cap():                     # the pool is full: a parked car makes room (as the TEST MENU's spawn does)
		for old: Vehicle in vm.list:
			if is_instance_valid(old) and not old.has_meta(&"hold"):
				vm._release(old)
				break
	var v := vm.spawn_parked(&"sedan", Vector3(at.x, p.global_position.y + 0.3, at.z), 0.0) if vm != null else null
	TestLib.check(v != null, "set-up: a car parked beside the hero")
	if v == null:
		return
	var side := v.global_position + v.right() * (float(v.spec["wid"]) * 0.5 + 1.0)
	p.teleport_to(Vector3(side.x, v.global_position.y + 0.4, side.z))
	p.velocity = Vector3.ZERO
	await A.until(func() -> bool: return _use_label() == "ENTER", 90)
	await _tap(_use_btn())
	await A.until(func() -> bool: return p.vehicle != null, 90)
	var boarded := p.vehicle != null
	await A.pframes(20)
	await A.until(func() -> bool: return _use_btn().x >= 0.0, 60)
	await _tap(_use_btn())
	await A.until(func() -> bool: return p.vehicle == null, 120)
	await A.pframes(10)
	await A.until(func() -> bool: return pw.reload_t > 0.0 or pw.ammo > 0, 40)
	await _wait_reload(pw.reload_total)
	TestLib.check(boarded and p.vehicle == null and pw.current == id and pw.ammo == pw.mag, "[old fails] USE into a car mid-reload and USE out: the empty %s reloads by itself (boarded %s, label %s, %d/%d)" % [id, boarded, _use_label(), pw.ammo, pw.mag])
	if is_instance_valid(v) and v in vm.list:
		vm._release(v)


## The USE door slot as drawn (ENTER beside a car, EXIT in one).
func _use_label() -> String:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == &"interact" and A.tc.button_visible(b):
			return A.tc._label_of(b)
	return ""


func _use_btn() -> Vector2:
	for b: Dictionary in TouchControls.BUTTONS:
		if b["action"] == &"interact" and A.tc.button_visible(b):
			return A.tc._button_center(b)
	return Vector2(-1, -1)


## After a save and CONTINUE (set-up: the save and the title's CONTINUE), the finger's RELOAD and the gun's own reload still work.
func _save_load(id: StringName) -> void:
	var prog := Game.progress as Progress
	await _hold(id, 3)
	prog.save_file()
	Game.state = &"menu"
	await A.frames(3)
	var cont := prog.continue_game()
	await A.frames(12)
	await A.to_root(&"play")
	await A.frames(4)
	p = Game.player as Player
	pw = p.weapon
	TestLib.check(cont and is_instance_valid(p), "set-up: the game saved and CONTINUE ran")
	var cur := pw.current
	await _hold(pw.current, maxi(pw.mag - 1, 0))
	var rb := _btn("reload")
	var chip_ok := await _tap_reload(rb)
	if not chip_ok:
		print("after CONTINUE: chip at %s, ids %s, state %s, hold %s, %d/%d r%d" % [rb, A.hud_ids(), Game.state, p.control_hold, pw.ammo, pw.mag, pw.reserve])
	await _wait_reload(pw.reload_total)
	await _hold(pw.current, 1)
	var shot := await _last_round()
	await A.until(func() -> bool: return pw.reload_t > 0.0 or pw.ammo > 0, 30)
	await _wait_reload(pw.reload_total)
	TestLib.check(chip_ok and shot and pw.ammo == pw.mag, "[old fails] after a save and CONTINUE the RELOAD chip and the gun's own reload work (%s: chip %s, shot %s, %d/%d)" % [cur, chip_ok, shot, pw.ammo, pw.mag])


# --- 3. the demo -----------------------------------------------------------------------------------------------------------------

func _demo() -> void:
	TestMode.god = true                                          # what the DEMO switches on (DemoMode: GOD MODE and INFINITE AMMO, kept on)
	TestMode.infinite_ammo = true
	var rb := _btn("reload")
	var dead: Array[String] = []
	var after: Array[String] = []
	var n := 0
	for id: StringName in WeaponDefs.IDS:
		if not _ammo(id):
			continue
		n += 1
		await _hold(id, pw.mag)
		await _tap(rb)
		if not await A.until(func() -> bool: return pw.reload_t > 0.0, 12):
			dead.append(String(id))
			continue
		if n % 8 == 0:                                         # every 8th weapon: the reload runs to its end (the rest are cut by the next weapon, as a swap does)
			await _wait_reload(pw.reload_total)
			if pw.ammo != pw.mag or pw.reload_t > 0.0:
				after.append("%s %d/%d" % [id, pw.ammo, pw.mag])
	TestLib.check(dead.is_empty(), "[old fails] DEMO (infinite ammo): a finger on RELOAD reloads every weapon visibly (dead for %d of %d: %s)" % [dead.size(), n, _str(dead)])
	TestLib.check(after.is_empty(), "DEMO: after the reload the magazine is full and the gun ready (%s)" % _str(after))
	# a demo gun still shoots after its reload
	var g: StringName = _sample()[0]
	await _hold(g, pw.mag)
	await _tap(rb)
	await _wait_reload(pw.reload_total)
	var shots0 := int(pw.shots_fired)
	A.finger_down(_btn("fire"), 1)
	var fired := await A.until(func() -> bool: return int(pw.shots_fired) > shots0, 30)
	A.finger_up(1)
	TestLib.check(fired, "DEMO: FIRE shoots after a reload (%s, %s)" % [g, str(shots0)])
	TestMode.infinite_ammo = false
