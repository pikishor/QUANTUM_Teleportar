extends RefCounted
## WAVE 137 (w137-combat, docs/sprint/audit_w137/combat.md): the combat audit, part B (the phone). The real main scene as a phone (touch forced, 844x390), REAL FINGERS only for the
## buttons (InputEventScreenTouch through Input.parse_input_event, tests/touch_audit_lib.gd). Each block is one audit row and FAILS on the wave 136 code:
##   row 3   on the street a SCOPED weapon (ZENITH LONGBEAM) has a visible touch button that aims: a finger on it aims and brings the scope up; nothing overlaps; the carbine shows none
##   row 9   a quick tap on FIRE with the ZENITH LONGBEAM fizzles and says HOLD (it did nothing, no cue)
##   row 10  a THROW with no grenade left and a GADGET still cooling say why; the THROW button shows the count
##   row 12  auto-fire with a charge weapon: a target that slides off the crosshair mid-charge gets no shot (it fired off target); held on target the full charge leaves on him
##   row 17  in snake flight the RELOAD chip is on screen and a finger on it reloads
## Run: tools/test.sh tests/test_combat_w137_b.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")

var a: Audit
var p: Player
var em: EnemyManager
var start := Vector3.ZERO
var heading := Vector3.ZERO
var said: Array[String] = []


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test is about the wave 149 set of buttons (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	Sfx.muted = true
	a = Audit.new()
	TestLib.check(await a.boot(h, "w137cb"), "the main scene boots as a phone")
	p = Game.player as Player
	em = Game.enemies as EnemyManager
	if p == null or em == null:
		await a.shutdown()
		return
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	var hunt0 := Hunters.on
	Hunters.on = false
	var heat0 := TestMode.no_heat
	TestMode.no_heat = true
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	WeaponDefs.hero_mode = true
	start = p.global_position
	Game.message.connect(func(t: String, _s: float) -> void: said.append(t))
	await _scope()
	await _tap_charge()
	await _throw_gadget()
	await _auto_fire()
	await _flight_reload()
	Hunters.on = hunt0
	TestMode.no_heat = heat0
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = true
	await a.shutdown()


func _reset_hero() -> void:
	a.release_all_fingers()
	em.clear()
	Game.heat = 0.0
	if p.snake != null:
		p.snake.cancel()
	p.global_position = start
	p.velocity = Vector3.ZERO
	p.weapon.fire_t = 0.0
	p.weapon.swap_t = 0.0
	await a.pframes(4)
	var space := p.get_world_3d().direct_space_state
	heading = Vector3.ZERO
	for k in 24:
		var yaw := TAU * float(k) / 24.0
		var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var clear := true
		for hgt in [0.5, 1.1, 2.2]:
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0.0, hgt, 0.0) - f * 4.0, p.global_position + Vector3(0.0, hgt, 0.0) + f * 26.0, PlayerWeapon.MASK_SHOT)
			q.exclude = [p.get_rid()]
			if not space.intersect_ray(q).is_empty():
				clear = false
				break
		if clear:
			heading = f
			break
	if heading == Vector3.ZERO:
		heading = Vector3.FORWARD
	p.yaw = atan2(-heading.x, -heading.z)
	p.camera_rig.reset_view(p.yaw, -0.05)
	await a.pframes(6)


func _said(word: String, from: int) -> bool:
	for i in range(from, said.size()):
		if said[i].contains(word):
			return true
	return false


## The touch row (TouchControls.BUTTONS) on screen for `action` whose label begins with `label`, {} when none.
func _button(action: String, label := "") -> Dictionary:
	for c: Dictionary in a.touch_controls():
		if String(c["id"]) == action and (label == "" or str(c["label"]).begins_with(label)):
			return c
	return {}


# --- row 3 ----------------------------------------------------------------------------------------------------------------

func _scope() -> void:
	await _reset_hero()
	p.weapon.switch_to(&"carbine", true)
	await a.frames(4)
	TestLib.check(_button("aim").is_empty(), "row 3: on the street with the carbine there is no AIM / SCOPE button (auto-aim, the wave 119 set holds)")
	p.weapon.switch_to(&"w_zenith", true)
	await a.frames(4)
	var c := _button("aim")
	TestLib.check(not c.is_empty(), "row 3: on the street with the ZENITH LONGBEAM a touch button aims (%s)" % str(c.get("label", "-")))
	if c.is_empty():
		return
	var bad := a.geometry("foot scoped", a.touch_controls())
	TestLib.check(bad.is_empty(), "row 3: the SCOPE chip overlaps nothing, stays on screen, is at least 44 px (%s)" % str(bad))
	a.finger_down(a.centre_of(c))
	var aimed := false
	var scoped := 0.0
	for i in 60:
		await a.pframes(1)
		aimed = aimed or p.aiming
		scoped = maxf(scoped, ScopeView.amount(p))
	a.finger_up()
	await a.frames(3)
	TestLib.check(aimed and scoped > 0.5, "row 3: a finger on it aims down the scope (aiming %s, scope %.2f)" % [aimed, scoped])
	p.weapon.switch_to(&"carbine", true)


# --- row 9 ----------------------------------------------------------------------------------------------------------------

func _tap_charge() -> void:
	await _reset_hero()
	p.weapon.switch_to(&"w_zenith", true)
	p.weapon.ammo = p.weapon.mag
	await a.frames(3)
	var fire := a.hud_button("fire")
	var n0 := said.size()
	var s0 := p.weapon.shots_fired
	a.finger_down(a.centre_of(fire))
	await a.pframes(int(0.2 * Engine.physics_ticks_per_second))
	a.finger_up()
	await a.pframes(6)
	TestLib.check(p.weapon.shots_fired == s0 and _said("HOLD", n0), "row 9: a 0.2 s tap on FIRE with the ZENITH LONGBEAM fizzles and says HOLD (said %s)" % str(said.slice(n0)))
	p.weapon.switch_to(&"carbine", true)


# --- row 10 ---------------------------------------------------------------------------------------------------------------

func _throw_gadget() -> void:
	await _reset_hero()
	var thr := p.throwables
	thr.clear()
	Gear.throwable = &"singularity"
	thr.stock[Gear.throwable] = 2
	await a.tap_hud("more")
	await a.frames(3)
	var tb := _button("throw_item")
	TestLib.check(not tb.is_empty() and str(tb["label"]).contains("2"), "row 10: the THROW button shows what is left (%s)" % str(tb.get("label", "-")))
	thr.stock[Gear.throwable] = 0
	thr._cool = 0.0
	var n0 := said.size()
	var t0 := thr.thrown_n
	if not tb.is_empty():
		await a.tap(a.centre_of(tb))
	await a.pframes(3)
	TestLib.check(thr.thrown_n == t0 and said.size() > n0 and _said("NO", n0), "row 10: a THROW with none left says why (said %s)" % str(said.slice(n0)))
	if a.tc.more_open:
		await a.tap_hud("more")
	await a.frames(2)
	var gid: StringName = &"scanner"
	Gear.gadget = gid
	p.gadgets._cd[gid] = 9.0
	n0 = said.size()
	p.gadgets.use()
	TestLib.check(_said("9", n0), "row 10: a GADGET still cooling says how long (said %s)" % str(said.slice(n0)))
	p.gadgets._cd[gid] = 0.0
	p.energy = 0.0
	n0 = said.size()
	p.gadgets.use()
	TestLib.check(_said("ENERGY", n0), "row 10: a GADGET short of energy says so (said %s)" % str(said.slice(n0)))
	p.energy = p.max_energy


# --- row 12 ---------------------------------------------------------------------------------------------------------------

func _auto_fire() -> void:
	await _reset_hero()
	var auto0 := AimAssist.auto_fire
	AimAssist.auto_fire = true
	var w := p.weapon
	w.switch_to(&"w_zenith", true)
	w.ammo = w.mag
	w.spread_override = 0.0
	var d := em.spawn(&"operative", p.global_position + heading * 16.0, false)
	TestLib.check(d != null, "row 12: a trooper stands 16 m ahead")
	if d == null:
		AimAssist.auto_fire = auto0
		return
	d.disable(60.0)
	d.max_hp = 1.0e6
	d.hp = 1.0e6
	await a.pframes(2)
	p.camera_rig.aim_at(d.center())
	var s0 := w.shots_fired
	var t := 0
	while t < 120 and w.charge < 0.75:
		p.camera_rig.aim_at(d.center())
		await a.pframes(1)
		t += 1
	TestLib.check(w.charge >= 0.75, "row 12: auto-fire charges the beam while he is on the crosshair (charge %.2f)" % w.charge)
	var side := Vector3(heading.z, 0.0, -heading.x)
	d.global_position += side * 9.0                                  # he slides off the crosshair (about 30 degrees)
	await a.pframes(20)
	TestLib.check(w.shots_fired == s0, "row 12: he slid off the crosshair mid-charge: no shot leaves off target (%d shots)" % (w.shots_fired - s0))
	d.global_position -= side * 9.0
	var hp0 := d.hp
	t = 0
	while t < 200 and w.shots_fired == s0:
		p.camera_rig.aim_at(d.center())
		await a.pframes(1)
		t += 1
	await a.pframes(2)
	TestLib.check(w.shots_fired == s0 + 1 and d.hp < hp0, "row 12: held on target the full charge leaves on him (shots %d, hp %.0f -> %.0f)" % [w.shots_fired - s0, hp0, d.hp])
	AimAssist.auto_fire = auto0
	w.spread_override = -1.0
	em.clear()
	w.switch_to(&"carbine", true)


# --- row 17 ---------------------------------------------------------------------------------------------------------------

func _flight_reload() -> void:
	await _reset_hero()
	var sn := p.snake
	var fly := a.hud_button("fly")
	TestLib.check(not fly.is_empty(), "row 17: the FLY chip is on screen")
	if fly.is_empty():
		return
	a.finger_down(a.centre_of(fly))
	var t := 0
	while t < 120 and sn.mode != SnakeTraversal.Mode.FLY:
		await a.pframes(1)
		t += 1
	a.finger_up()
	await a.frames(4)
	TestLib.check(sn.mode == SnakeTraversal.Mode.FLY, "row 17: a finger on FLY takes off")
	p.weapon.ammo = maxi(1, p.weapon.mag / 2)
	var rc := a.hud_button("reload")
	TestLib.check(not rc.is_empty(), "row 17: in snake flight the RELOAD chip is on screen")
	if not rc.is_empty():
		var bad := a.geometry("flight", a.touch_controls())
		TestLib.check(bad.is_empty(), "row 17: in flight the RELOAD chip overlaps nothing (%s)" % str(bad))
		a.finger_down(a.centre_of(rc))
		var ok := false
		for i in 30:
			await a.pframes(1)
			if p.weapon.reload_t > 0.0 or p.weapon.ammo == p.weapon.mag:
				ok = true
				break
		a.finger_up()
		await a.frames(2)
		TestLib.check(ok, "row 17: a finger on RELOAD in flight tops the magazine up (reload_t %.2f, ammo %d of %d)" % [p.weapon.reload_t, p.weapon.ammo, p.weapon.mag])
	sn.cancel()
	await a.pframes(4)
