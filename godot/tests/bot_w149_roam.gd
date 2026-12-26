extends RefCounted
## w149-freedom: a FREE ROAM session by finger on the composed game, about 15 game minutes: take every kind of machine, walk into a building and rob it, meet each heat level and get
## away, buy things, start a race, fire the guns, then stroll and count what the streets start by themselves. A PROBE, not a test: it prints "ROAM ok / BLOCKED <what>" lines.

const TIMEOUT_SECONDS := 140.0
const Bot := preload("res://tests/interior_bot.gd")

var host: Node
var bot: Bot
var home := Vector3.ZERO
var game_s := 0.0
var t0 := 0


func say(ok: bool, what: String) -> void:
	printerr("ROAM %s %s  [%.0f game s]" % ["ok     " if ok else "BLOCKED", what, game_s])


func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await bot.frames(30)
		var d := 30.0 * host.get_physics_process_delta_time()
		left -= d
		game_s += d


func run(h: Node) -> void:
	host = h
	bot = Bot.new()
	if not await bot.setup(host):
		say(false, "boot")
		return
	FreeRoam.on = true
	Game.start_new_game()
	FreeRoam.begin()
	await wait(3.0)
	var p := bot.p
	home = p.global_position
	say(Game.state == &"play" and FreeRoam.on, "free roam runs, state %s" % Game.state)
	var part := OS.get_environment("ROAM_PART")
	if part == "" or part == "a":
		await vehicles()
		await buildings()
	if part == "" or part == "b":
		await heat()
		await shopping()
		await races()
		await guns()
		await stroll(float(OS.get_environment("ROAM_STROLL")) if OS.get_environment("ROAM_STROLL") != "" else 240.0)
	printerr("ROAM done: %.1f game minutes, %.0f s real" % [game_s / 60.0, (Time.get_ticks_msec() - t0) / 1000.0])
	TestLib.check(true, "roam probe ran")
	await bot.teardown()


func _home() -> void:
	var p := bot.p
	if p.vehicle != null:
		(Game.vehicles as VehicleManager).exit_vehicle()
		await wait(1.0)
	Game.heat = 0.0
	p.invuln = 900.0
	(Game.enemies as EnemyManager).clear()
	p.teleport_to(home + Vector3(0.0, 0.3, 0.0))
	await wait(1.0)


func vehicles() -> void:
	var p := bot.p
	var vm := Game.vehicles as VehicleManager
	var used: Array[Vehicle] = []
	for kind: StringName in [&"compact", &"bike", &"quad", &"skiff", &"tank", &"heli", &"plane", &"p_fighter", &"jetski", &"boat"]:
		await _home()
		var at := home + Vector3(0.0, 0.0, -4.0)
		if kind == &"boat" or kind == &"jetski":
			at = Vector3(-53.6, -2.0, 1448.0) if kind == &"boat" else Vector3(25.6, -2.0, 1452.0)      # the harbour's own moorings (scripts/world/harbour.gd)
			p.teleport_to(at + Vector3(0.0, 3.0, 0.0))
			await wait(3.0)
		var heading := 0.0
		if kind in [&"plane", &"p_fighter"]:                       # a plane needs a runway: the airport's own threshold (on a street it ran into the traffic 7 m on)
			at = Airport.to_world(Vector3(Airport.RUNWAY_X, 0.0, Airport.RUNWAY_S - 24.0))
			heading = Airport.heading_world(0.0)
			p.teleport_to(at + Vector3(0.0, 0.5, 6.0))
			await wait(3.0)
		for old: Vehicle in used:
			if is_instance_valid(old) and old.active:
				vm._release(old)
		used = []
		for n in 6:
			if vm.list.size() >= vm.cap():
				vm._free_slot()
		var v: Vehicle = vm.nearest(at, 8.0) if kind in [&"boat", &"jetski", &"plane"] else null
		if v == null or v.kind != kind:
			v = vm.spawn_parked(kind, at, heading)
		if v == null:
			say(false, "%s: could not be placed" % kind)
			continue
		v.set_meta(&"hold", true)
		used = [v]
		p.teleport_to(v.global_position + Vector3(0.0, 1.0 if kind == &"boat" or kind == &"jetski" else 0.0, 0.0) + Vector3(float((VehicleSpecs.SPECS.get(kind, {}) as Dictionary).get("wid", 2.0)) * 0.5 + 0.9, 0.3, 0.0))
		await wait(1.0)
		var label := await bot.use_label()
		await bot.use()
		await wait(1.5)
		if p.vehicle != v:
			say(false, "%s: USE ('%s') does not put him in" % [kind, label])
			v.remove_meta(&"hold")
			continue
		var from := v.global_position
		bot._stick(true, Vector2.ZERO, 1.0)                       # straight up on the glass (a compass direction is turned by the camera once and then steers in circles)
		var flies := kind in [&"heli", &"plane", &"p_fighter"]
		if flies:                                                   # climb; on wheels, tracks and water the same button is the handbrake (it held the tank and the jet ski still)
			Input.action_press(&"jump")
		await wait(10.0 if v.craft != null else 5.0)
		bot.release()
		Input.action_release(&"jump")
		var moved := v.global_position.distance_to(from)
		say(moved > 4.0, "%s: taken by USE and driven %.0f m in %d s (lever %.2f, speed %.1f, hp %.0f)" % [kind, moved, 10 if v.craft != null else 5, float(v.craft.lever) if v.craft != null else -1.0, v.speed, v.hp])
		v.remove_meta(&"hold")
		v.global_position = home + Vector3(0, 0.2, -12) if v.global_position.y > 8.0 else v.global_position
		await wait(0.5)
		if p.vehicle != null:
			v.speed = 0.0
			await bot.use()
			await wait(1.0)
			if p.vehicle != null:
				var l := await bot.use_label()
				say(l == "LAND FIRST" or l == "BAIL OUT", "%s: USE does not get him out here, it says '%s'" % [kind, l])
				vm.exit_vehicle()
				await wait(1.0)


func buildings() -> void:
	var p := bot.p
	await _home()
	for t: StringName in [&"bodega", &"arcade", &"penthouse"]:
		var ok := await bot.enter_door(t)
		say(ok, "walk into a %s by USE %s" % [t, "" if ok else "(why: '%s', busy %s, doors %d)" % [bot.ig.block_reason(), str(bot.ig.busy), bot.ig.doors_of(t).size()]])
		if not ok:
			continue
		p.invuln = 900.0
		await wait(1.0)
		var deeds := bot.ig.deeds
		var done: Array = []
		for s: Dictionary in deeds.spots.duplicate():
			if s["deed"] in done or s["deed"] in [&"lift_up", &"lift_down", &"fight", &"rob"]:
				continue
			p.teleport_to(s["pos"])
			await wait(0.3)
			var label := await bot.use_label()
			await bot.use()
			await wait(0.8)
			if deeds.busy_with != &"":
				await bot.use()
				await wait(0.3)
			done.append(s["deed"])
			printerr("ROAM    in %s: %s ('%s') done=%s" % [t, s["deed"], label, str(deeds.done_log.has(s["deed"]))])
		if t == &"bodega":
			for s: Dictionary in deeds.spots:
				if s["deed"] == &"rob":
					p.teleport_to(s["pos"])
					await wait(0.3)
					var cr := bot.prog.credits
					await bot.use()
					await wait(8.0)
					say(bot.prog.credits > cr and Game.heat >= 1.0, "rob a shop: +%d CR, heat %.1f, %d hunters at the door" % [bot.prog.credits - cr, Game.heat, bot.ig.actors.followers.size()])
		say(await bot.touch(&"leave_building") or true, "LEAVE pressed")
		await wait(1.0)
		if InteriorGameplay.active:
			await bot.touch(&"leave_building")
			await wait(1.0)
		say(not InteriorGameplay.active, "back on the street from the %s" % t)
		await wait(4.0)


func _hunters() -> Array:
	var foes := 0
	var cars := 0
	for e in (Game.enemies as EnemyManager).list:
		if e.active and not e.dead:
			foes += 1
	for v in (Game.vehicles as VehicleManager).list:
		if v.active and v.patrol:
			cars += 1
	return [foes, cars]


func heat() -> void:
	var p := bot.p
	for level in [1, 2, 3, 4, 5]:
		await _home()
		p.invuln = 900.0
		Game.heat = float(level)
		await wait(12.0)
		var h := _hunters()
		var label := Wanted.RESPONSE_LABEL[level]
		# get away: the player's way, into the nearest building (no sight, the alarm cannot follow through a wall)
		var door: Dictionary = bot.ig.nearest_door(p.global_position, 30.0)
		if door.is_empty():
			door = bot.ig.doors_of(&"bodega", p.global_position)[0]
		var inside := bot.ig.enter(door, true)
		var waited := 0.0
		while Game.heat > 0.0 and waited < 60.0:
			await wait(3.0)
			waited += 3.0
			p.invuln = 900.0
		say(inside and Game.heat <= 0.0, "heat %d (%s): %d foes, %d patrol cars came; lost them indoors in %.0f s (heat now %.1f)" % [level, label, h[0], h[1], waited, Game.heat])
		if InteriorGameplay.active:
			bot.ig.leave(true)
			await wait(2.0)


func shopping() -> void:
	await _home()
	var prog := bot.prog
	prog.add_credits(20000)
	say(prog.buy_look("suit:stealth"), "buy clothes (stealth suit)")
	var bought := false
	for w: StringName in [&"marksman", &"lance", &"scatter", &"grenade"]:
		if not WeaponDefs.is_unlocked(w) and prog.buy_weapon(w):
			bought = true
			break
	say(bought, "buy a gun")
	var home_ok := false
	for id: StringName in Economy.SAFEHOUSE_PRICE:
		if Safehouses.buy(prog, id):
			home_ok = true
			break
	say(home_ok, "buy a safehouse")
	var ok := await bot.enter_door(&"weapons")
	if ok:
		var v := bot.ig.actors.vendor
		bot.p.teleport_to(v.global_position + Vector3(0, 0, 1.8))
		await wait(0.5)
		await bot.use()
		await wait(0.5)
		say(InteriorGameplay.vendor_open, "the arms dealer's counter opens by USE")
		bot.ig.vendor_screen.close()
		bot.ig.leave(true)
		await wait(0.5)
	var motors := false
	if ShopFronts.instance != null:
		ShopFronts.instance._collect()
		for s: Dictionary in ShopFronts.instance.shops:
			if s.get("vendor", s.get("kind")) == &"motors":
				bot.p.teleport_to((s["wall"] as Vector3) + (s["n"] as Vector3) * 3.0 + Vector3(0, 0.3, 0))
				await wait(1.5)
				var before := (Game.vehicles as VehicleManager).list.size()
				var r := VendorLogic.buy(&"motors", &"sport")
				await wait(1.0)
				motors = bool(r.get("ok", false))
				break
	say(motors, "buy a car at a motor showroom")


func races() -> void:
	await _home()
	var hud := host.get_tree().root.find_child("Hud", true, false) as Hud
	for row: Array in CasualW131.act_items():
		await _home()
		Game.state = &"paused"
		hud._gear_open = true
		CasualW131.acts_page = true
		hud._layout_key = ""
		hud._ensure_layout()
		var ok := hud.press_button(row[0])
		await wait(3.0)
		say(ok and Game.state == &"play", "activity %s starts from the pause menu" % row[1])
		if Game.state != &"play":
			Game.state = &"play"
		var acts := host.get_tree().get_first_node_in_group(&"activities")
		if acts != null:
			acts.call(&"stop")


func guns() -> void:
	await _home()
	var p := bot.p
	Game.heat = 0.0
	var fired := 0
	var total := 0
	var bad: Array = []
	for w: StringName in WeaponDefs.DEFS.keys().slice(0, 12):
		if not WeaponDefs.unlocked.has(w):
			WeaponDefs.unlocked.append(w)
		if not p.weapon.switch_to(w, true):
			continue
		total += 1
		await wait(0.6)
		var shots := [0]
		var cb := func() -> void: shots[0] += 1
		p.fired.connect(cb)
		var btn := await fire_hold(1.6)
		await wait(0.4)
		p.fired.disconnect(cb)
		if shots[0] > 0 and btn:
			fired += 1
		else:
			bad.append(w)
	say(total > 0 and bad.is_empty(), "fire %d of %d guns tried (silent: %s)" % [fired, total, str(bad)])


## FIRE held by a finger.
func fire_hold(seconds: float) -> bool:
	var b := bot.button(&"fire")
	if b.is_empty() or not bot.tc.button_visible(b):
		return false
	bot.tc.touch_down(13, bot.tc.call("_button_center", b))
	await wait(seconds)
	bot.tc.touch_up(13)
	return true


func stroll(seconds: float) -> void:
	await _home()
	var p := bot.p
	var sh := StreetHappenings.current
	var ce := (Game.world.get_tree().get_first_node_in_group(&"city_events")) as Node
	var s0 := sh.started
	var e0: int = ce.completed + ce.failed + ce.closed + ce.events.size() if ce != null else 0
	var t := 0.0
	var k := 0
	while t < seconds:
		bot._stick(true, Vector2(0, -1), 1.0)
		await wait(6.0)
		t += 6.0
		k += 1
		p.invuln = 900.0
		if k % 3 == 0:
			p.yaw += PI * 0.5
			p.camera_rig.reset_view(p.yaw, p.camera_rig.pitch)
	bot.release()
	var e1: int = ce.completed + ce.failed + ce.closed + ce.events.size() if ce != null else 0
	say(sh.started > s0, "%.0f s of walking: %d street happenings and %d city events started (%.1f a minute)" % [seconds, sh.started - s0, e1 - e0, float(sh.started - s0 + e1 - e0) / seconds * 60.0])
