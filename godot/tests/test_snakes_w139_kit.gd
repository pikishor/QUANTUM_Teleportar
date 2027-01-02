extends RefCounted
## w139-snakes (docs/sprint/snakes_spec.md rows 5, 6 and 8): THE SNAKE KIT IN THE HAND, by REAL FINGERS on the real main scene as an 844x390 phone (tests/touch_audit_lib.gd:
## InputEventScreenTouch / Drag through Input.parse_input_event), touch HUD on.
##   swipe   ONE swipe up on the BLAST button changes the species to the next one, a swipe down goes back; the swipe throws nothing, and the new name pops above the thumb
##           (before: ABILITY, SNAKE TYPE, then a disc: three taps)
##   cast    a throw by finger plays the SNAKE SLING on the hero: HeroCast is active with the left hand over 0.5 within 0.2 s (before: the body did not move)
##   voice   for each of the six species (picked by swipes) the throw plays its own sn_<species>_throw and the burst its own sn_<species>_burst (before: shared snw_burst, and FROST
##           played the shield sound); the snakes the bursts let out hiss (sn_hiss); never more than four snake voices at once
## Fail first: on the game code before w139 (git checkout 94450ffd -- scripts autoload assets/shaders) swipe, cast and voice all fail (16 checks); W139_OLD=1 on the new code
## only switches the gestures and the hiss off (7 checks fail): the swipe and the voices have no switch. Run: tools/test.sh tests/test_snakes_w139_kit.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const STREET := Vector3(-30.0, 0.0, 4.0)
const YAW := -PI * 0.5
var a: Audit
var p: Player
var sb: SnakeBlasts
var _voices := {}                     ## SnakeBlasts.VOICE, read by name (empty on the code before w139: the voice checks fail there, the test still runs)


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


func _started(id: String) -> int:
	return int(Sfx._started.get(StringName(id), 0))


func _blast() -> Dictionary:
	await a.until(func() -> bool: return not a.hud_button("snake_blast").is_empty(), 60)
	return a.hud_button("snake_blast")


## One swipe on BLAST: down, a vertical drag of 80 px in four moves, up.
func _swipe(dir: int) -> void:
	var b := await _blast()
	if b.is_empty():
		return
	var c := a.centre_of(b)
	a.finger_down(c)
	await a.pframes(2)
	for k in 4:
		a.finger_move(c + Vector2(0.0, -20.0 * float(dir) * float(k + 1)))
		await a.frames(1)
	a.finger_up()
	await a.pframes(4)


func _next(id: StringName, dir: int) -> StringName:
	var i := SnakeBlasts.SPECIES.find(id)
	return SnakeBlasts.SPECIES[(i + dir + SnakeBlasts.SPECIES.size()) % SnakeBlasts.SPECIES.size()]


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	a = Audit.new()
	a.quiet = true
	if not _ck(await a.boot(h, "w139k"), "main.tscn boots as a phone with the touch controls"):
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(30)
	p = Game.player as Player
	p.max_hp = 1.0e6
	p.hp = p.max_hp
	if Encounters.current != null:
		Encounters.current.enabled = false
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
	(Game.enemies as EnemyManager).clear()
	(Game.vehicles as VehicleManager)._reset_all()
	p.teleport_to(STREET)
	p.yaw = YAW
	p.camera_rig.reset_view(YAW, 0.05)
	await a.pframes(20)
	Sfx.muted = false
	sb = SnakeBlasts.instance
	if not _ck(sb != null, "the hero has the SNAKE BLAST species"):
		await a.shutdown()
		return
	_voices = ((sb.get_script() as Script).get_script_constant_map() as Dictionary).get("VOICE", {})
	await _swipes()
	await _throws()
	Sfx.muted = true
	await a.shutdown()


func _swipes() -> void:
	var s0 := sb.species
	var t0 := sb.thrown
	await _swipe(1)
	_ck(sb.species == _next(s0, 1) and sb.thrown == t0, "ONE swipe up on BLAST picks the next species (%s -> %s) and throws nothing (%d throws) [old fails]" % [s0, sb.species, sb.thrown - t0])
	var pop := float(sb.get(&"pop_t")) if sb.get(&"pop_t") != null else 0.0      # read by name: the test also runs (and fails) on the code before w139
	_ck(pop > 0.0, "the new species' name pops above the thumb (%.2f s left) [old fails]" % pop)
	var lbl := str((await _blast()).get("label", ""))
	_ck(lbl.begins_with(String(SnakeBlasts.row(sb.species)["short"])), "the button names the new species (%s)" % lbl)
	await _swipe(-1)
	_ck(sb.species == s0 and sb.thrown == t0, "one swipe down goes back (%s) [old fails]" % sb.species)


func _throws() -> void:
	var hiss0 := _started("sn_hiss")
	var cast := p.body.cast
	var worst_voices := 0
	for n in SnakeBlasts.SPECIES.size():
		var id := sb.species
		var v: String = _voices.get(id, "?")
		var nm := String(id).substr(3).to_upper()
		sb.charges = SnakeBlasts.CHARGES
		var th0 := _started("sn_%s_throw" % v)
		var bu0 := _started("sn_%s_burst" % v)
		var b0 := sb.bursts
		var t0 := sb.thrown
		var blast := await _blast()
		a.finger_down(a.centre_of(blast))
		await a.pframes(3)
		a.finger_up()
		await a.until(func() -> bool: return sb.thrown > t0, 30)
		var peak := 0.0
		var kind: StringName = &""
		var tt := Time.get_ticks_msec()
		for k in 12:                                                  # 0.2 s of physics ticks
			await a.pframes(1)
			if cast.weight > peak:
				peak = cast.weight
				kind = cast.kind
		_ck(sb.thrown == t0 + 1 and peak > 0.5 and kind == &"snake_throw", "%s: the throw plays the SNAKE SLING: the left hand at %.2f within 0.2 s (%s, %d ms) [old fails]" % [nm, peak, kind, Time.get_ticks_msec() - tt])
		await a.until(func() -> bool: return sb.bursts > b0, 120)
		for k in 20:
			await a.pframes(1)
			worst_voices = maxi(worst_voices, _sn_voices())
		_ck(_started("sn_%s_throw" % v) > th0 and _started("sn_%s_burst" % v) > bu0, "%s: its own voice: sn_%s_throw and sn_%s_burst played (%d / %d) [old fails]" % [nm, v, v, _started("sn_%s_throw" % v) - th0, _started("sn_%s_burst" % v) - bu0])
		await _swipe(1)
	_ck(_started("sn_hiss") > hiss0, "the snakes the bursts let out hiss (%d hisses) [old fails]" % (_started("sn_hiss") - hiss0))
	_ck(worst_voices <= 4, "never more than four snake voices at once (%d)" % worst_voices)


func _sn_voices() -> int:
	var n := 0
	for i in Sfx._players3d.size():
		if String(Sfx._fam_3d[i]) == "sn_" and (Sfx._players3d[i] as AudioStreamPlayer3D).playing:
			n += 1
	for i in Sfx._players.size():
		if String(Sfx._fam_flat[i]) == "sn_" and (Sfx._players[i] as AudioStreamPlayer).playing:
			n += 1
	return n
