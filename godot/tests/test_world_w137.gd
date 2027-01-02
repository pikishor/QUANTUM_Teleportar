extends RefCounted
## w137-world (audit docs/sprint/audit_w137/world.md, findings 2, 3, 11): the teleport marker at a door, the weather in a USE room, the teleport's silent failures.
## The real main scene at the phone's 844x390, the phone HUD, REAL FINGERS (tests/w137_world_lib.gd): QUANTUM TELEPORT is the ABILITY button and its wheel disc, the door
## is the context button (ENTER), the way out the LEAVE button; start points by teleport.
##   11  a tap during the cooldown says TELEPORT RECHARGING (it did nothing); a marker that runs out gives its coherence back, ends the cooldown and says MARKER LOST
##   2   a marker set on the street, then a door: the next tap inside does NOT pull the hero out of the room (it set a marker in the room instead); a marker set in
##       the room, then LEAVE: the next tap on the street does NOT throw him 1.3 km into the room strip
##   3   a storm that starts while he is in the room: no rain in the room (rain_now stays 0); out again, the storm's rain is back at once (the entry pair came back: dry)
## W137W_OLD=1 = the wave 136 code (this check fails).   Run: tools/test.sh tests/test_world_w137.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w137_world_lib.gd")
const SPOT := Vector3(12.0, 0.5, 40.0)

var L: Lib
var q: Node


## QUANTUM TELEPORT by fingers: a tap on ABILITY opens the wheel, a tap on its QUANTUM TELEPORT disc casts.
func _teleport_tap() -> bool:
	if not await L.tap(&"ability"):
		return false
	var w = L.fg.tc.wheel
	for i in 6:
		if w.is_open:
			break
		await L.f(1)
	for i in w.items.size():
		if w.item_id(i) == (&"marker" if TouchControls.simple() else &"blink"):          # w150: the marker of the POWERS wheel (BUTTONS: ALL keeps the QUANTUM TELEPORT disc)
			L.fg.down(6, w.item_centre(i))
			await L.f(3)
			L.fg.up(6)
			await L.f(5)
			return true
	w.close()
	return false


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)                                       # (also: at most 1/60 s of game time per frame, so a wheel tap is a TAP whatever the machine's frame rate: a slow frame made it a hold = aim and go)
	L.listen()
	print("world: ", "NEW (w137-world)" if WorldW137.on else "OLD (W137W_OLD=1)")
	q = L.p.quantum
	var atm := Game.atmosphere as Atmosphere
	Weather.cycle_enabled = false
	atm.weather.set_state(&"clear", true)

	# --- 11: the cooldown answers, a lost marker pays back
	await L.tp(SPOT, 0.0)
	L.p.energy = 60.0
	TestLib.check(await _teleport_tap() and q.has_beacon, "a tap on ABILITY and the QUANTUM TELEPORT disc sets the marker")
	TestLib.check(await _teleport_tap() and not q.has_beacon and Lib.flat(L.p.global_position, SPOT) > 1.0, "the second tap teleports to it (%.1f m)" % Lib.flat(L.p.global_position, SPOT))
	q.cd_blink = 3.0                                   # setup: a long cooldown (it is 0.4 s: shorter than a finger's way through the wheel)
	L.said.clear()
	await _teleport_tap()
	TestLib.check(not q.has_beacon and L.heard("RECHARGING"), "a tap during the cooldown says so (heard %s) [old: nothing at all]" % str(L.said))
	q.cd_blink = 0.0
	L.p.energy = 20.0                                  # (low: the 8 s of regeneration must not fill the bar before the marker runs out)
	await L.f(4)
	TestLib.check(await _teleport_tap() and q.has_beacon, "a marker is set again")
	L.said.clear()
	var prev: float = L.p.energy
	var jump := 0.0
	for i in 2400:
		await L.host.get_tree().physics_frame
		if not q.has_beacon:
			jump = L.p.energy - prev
			break
		prev = L.p.energy
	var cost: float = HeroPower.cost(q.BLINK_COST) * SkillTree.cost_mult(&"teleport")
	TestLib.check(not q.has_beacon and jump > cost * 0.8, "the unused marker runs out and its coherence comes back (+%.1f of %.1f) [old: lost]" % [jump, cost])
	TestLib.check(L.heard("MARKER LOST") and q.cd_blink <= 0.0, "and the player is told, the teleport is ready again (heard %s)" % str(L.said))

	# --- 2 + 3: a marker, a door, a storm
	var ig := InteriorGameplay.instance
	var door := {}
	var bd := INF
	for d: Dictionary in ig.doors():
		if d.get("walk_in", false) or InteriorData.mission_for(d["type"]) != &"" or InteriorData.has_vendor(d["type"]):
			continue
		var dd := (d["pos"] as Vector3).distance_to(SPOT)
		if dd < bd:
			bd = dd
			door = d
	TestLib.check(not door.is_empty(), "a plain USE door found (%s, %.0f m off)" % [str(door.get("type", "-")), bd])
	if door.is_empty():
		await L.finish()
		return
	var dpos: Vector3 = door["pos"]
	await L.tp(dpos, float(door["face_yaw"]) + PI)      # at the door, looking out at the street
	L.p.energy = 100.0
	TestLib.check(await _teleport_tap() and q.has_beacon, "a marker set on the street in front of the door")
	await L.face(dpos - (door["normal"] as Vector3) * 3.0)
	var door_word := UseRouter.label_for(&"door") if VehicleManager.W137 else "ENTER"     # w137 integration: the vehicles area's one USE decision names a street door GO IN (a car ENTER)
	for i in 40:
		if L.fg.button_label(&"interact") == door_word:
			break
		await L.f(1)
	TestLib.check(L.fg.button_label(&"interact") == door_word and await L.tap(&"interact"), "%s by finger at the door" % door_word)
	for i in 240:
		if InteriorGameplay.active and not ig.is_fading():
			break
		await L.f(1)
	TestLib.check(InteriorGameplay.active, "inside the room")
	TestLib.check(not q.has_beacon, "the street marker did not come through the door [old: it did]")
	atm.weather.set_state(&"storm")                    # the weather cycle moves on while he is inside
	await _teleport_tap()
	await L.f(10)
	var gp := L.p.global_position
	TestLib.check(InteriorGameplay.active and gp.distance_to(InteriorGameplay.ORIGIN) < 60.0, "QUANTUM TELEPORT in the room keeps him in the room (hero %s) [old: pulled out to the street marker, the room closed]" % gp)
	TestLib.check(q.has_beacon, "it set a marker in the room instead")
	await L.secs(3.0)
	TestLib.check(atm.rain_now < 0.05, "no rain in the room while the storm goes on outside (rain %.2f) [old: 0.9]" % atm.rain_now)
	if InteriorGameplay.active:
		q.beacon_left = 8.0                             # setup: the room marker is fresh when he leaves
		for k in 3:
			if not InteriorGameplay.active or ig.is_fading():
				break
			await L.tap(&"interact" if L.fg.button_label(&"interact") == "LEAVE" else &"leave_building")      # at the door the context button is LEAVE, elsewhere the LEAVE button
			await L.f(10)
		for i in 240:
			if not InteriorGameplay.active and not ig.is_fading():
				break
			await L.f(1)
	TestLib.check(not InteriorGameplay.active, "LEAVE by finger: out on the street")
	TestLib.check(is_equal_approx(atm.rain_target, float(Weather.PRESETS[&"storm"]["rain"])), "outside the storm's rain is back at once (rain target %.2f) [old: the pair stored at the door, dry]" % atm.rain_target)
	TestLib.check(not q.has_beacon, "the room marker did not come out through the door [old: it did]")
	await _teleport_tap()
	await L.f(10)
	gp = L.p.global_position
	TestLib.check(Lib.flat(gp, dpos) < 30.0, "QUANTUM TELEPORT on the street keeps him at the door (%.0f m from it) [old: thrown to the room strip 1.3 km away]" % Lib.flat(gp, dpos))
	Weather.cycle_enabled = true
	atm.weather.set_state(&"clear", true)
	await L.finish()
