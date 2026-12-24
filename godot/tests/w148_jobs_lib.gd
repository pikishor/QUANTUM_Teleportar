extends RefCounted
## w148-play: the five foot jobs that had not been played (rescue, escort, heist, stealth, demolition), each from its card to its result by REAL fingers, its own lock worked by the
## PULSE disc. The walking and fighting are the wave 145 / 147 finger player (tests/w147_jobs_lib.gd); a second thumb watches for the lock: within REACH m of it the hero is turned to it
## with a look (set-up of the aim) and the PULSE disc is tapped.
const Jobs := preload("res://tests/w147_jobs_lib.gd")
const REACH := 11.0
const FINGER := 7


const Thumb := preload("res://tests/w148_escort_thumb.gd")


## The finger player of `w` swapped for the escort-wise one (tests/w148_escort_thumb.gd).
static func wise(w) -> void:
	var sub = Thumb.new(w.pr)
	sub.frames_on = w.frames_on
	w.m.shutdown()
	if await sub.boot():
		w.m = sub
		w.j.m = sub


static func play_one(h: Node, w, t: StringName, limit: float) -> Dictionary:
	var out := {"done": false, "lock_seen": false, "pulse_taps": 0, "disc": false, "opened": 0, "by_pulse": 0, "res": {}, "paid": 0, "card": false}
	var prog := Game.progress as Progress
	var c0 := prog.credits
	if not await w.start(t, start_spot(), String(t)):
		return out
	var tw = (Game.missions as Missions).board.twists
	var p0: int = tw.lock_pulses
	var n0: int = tw.cages + tw.checkpoints + tw.blackouts + tw.alarms + tw.stacks
	var running := [true]
	_thumb(h, w, tw, out, running)
	var res: Dictionary = await w.play(String(t), limit)
	running[0] = false
	var card: Dictionary = await w.payoff(String(t))
	out["res"] = res
	out["done"] = bool(res["done"])
	out["card"] = bool(card.get("open", false)) and bool(card.get("next", false))
	out["paid"] = prog.credits - c0
	out["opened"] = tw.cages + tw.checkpoints + tw.blackouts + tw.alarms + tw.stacks - n0
	out["by_pulse"] = tw.lock_pulses - p0
	return out


## Where the job is started: DOOR=lobby|apartment|club|checkpoint|bar... puts it 40 m from the first ENTER door of that kind (the heist takes the nearest one), else the usual street.
static func start_spot() -> Vector3:
	var want := OS.get_environment("DOOR")
	var ig := InteriorGameplay.instance
	if want == "" or ig == null:
		return Vector3(14.0, 0.5, 120.0)
	for d: Dictionary in ig.doors():
		if str(d["type"]) == want and not CampaignRunner._no_use_door(d):
			var at: Vector3 = (d["pos"] as Vector3) + (d["normal"] as Vector3) * 8.0
			return Vector3(at.x, 0.5, at.z)
	return Vector3(14.0, 0.5, 120.0)


static func _thumb(h: Node, w, tw, out: Dictionary, running: Array) -> void:
	var L = w.pr.L
	var p := L.p as Player
	var shot_lock := false
	while running[0]:
		await h.get_tree().physics_frame
		if OS.get_environment("W148_DBG") == "1" and Engine.get_physics_frames() % 240 == 0:
			var k: CampaignRunner = w._camp()
			var line := "DBG %s %s" % [k.kind, k.state]
			if k.kind == &"escort" and is_instance_valid(k.escortee):
				line += " es_d %.0f prog %.2f hp %.0f hold %s goal_d %.0f" % [k.escortee.global_position.distance_to(p.global_position), k.progress, k.escort_hp, k.escort_hold, k.escortee.global_position.distance_to(k.pos)]
				for e in (Game.enemies as EnemyManager).list:
					if e.active and not e.dead and e.aware and e.global_position.distance_to(k.escortee.global_position) < 20.0:
						line += " | %s %.0f/%.0f m reinf %s hp %.0f" % [e.type, e.global_position.distance_to(k.escortee.global_position), e.global_position.distance_to(p.global_position), e.reinforce, e.hp]
			if k.kind == &"heist":
				line += " loot %s phase %s inside %s busy %s state %s hp %.0f at %s" % [k.loot, k.get(&"_phase"), InteriorGameplay.active, InteriorGameplay.instance.busy, Game.state, p.hp, p.global_position]
				line += " fwd %.1f back %.1f side %.1f run_to %s vel %s held %s stick_id %s veh %s" % [Input.get_action_strength(&"move_forward"), Input.get_action_strength(&"move_back"), Input.get_action_strength(&"move_left") + Input.get_action_strength(&"move_right"), w.m._run_to, p.velocity, L.fg.held, L.fg.tc._stick_id, p.vehicle]
				for e in (Game.enemies as EnemyManager).list:
					if e.active and not e.dead and e.aware and e.global_position.distance_to(p.global_position) < 60.0:
						line += " | %s %s %.0f m hp %.0f ward %.0f sees %s" % [e.type, e.global_position, e.global_position.distance_to(p.global_position), e.hp, e.ward_hp, w.m._sees(e.global_position + Vector3(0.0, 1.1, 0.0))]
			if Game.state == &"paused":
				var hud: Hud = h.get_tree().root.find_children("*", "Hud", true, false)[0]
				for pd: Dictionary in hud.get_property_list():
					if pd["type"] == TYPE_BOOL and int(pd["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and bool(hud.get(pd["name"])):
						line += " hud.%s" % pd["name"]
			print(line, " heat %.1f foes %d" % [Game.heat, k.foes_alive()])
		if Game.state != &"play" or p.vehicle != null:
			continue
		var lock := {}
		for g: Dictionary in tw.gates:
			if tw.LOCKS.has(g["kind"]):
				lock = g
		var warded: Drone = null                              # a person pulses a warded guard too
		for e in (Game.enemies as EnemyManager).list:
			if e.active and not e.dead and e.ward_hp > 0.0 and e.global_position.distance_to(p.global_position) < 9.0:
				warded = e
		if lock.is_empty() and warded == null:
			continue
		if not lock.is_empty():
			out["lock_seen"] = true
		var at: Vector3 = lock["pos"] if not lock.is_empty() else warded.global_position
		var d := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if d > REACH and warded != null:
			at = warded.global_position
			d = Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if not lock.is_empty() and not shot_lock and d < 20.0 and w.frames_on:
			shot_lock = true
			w.m._face(at, 0.12)
			await w.shot("%s_lock" % str(out.get("tag", lock["kind"])))
		if d > REACH or p.pulse.cool > 0.0:
			continue
		var disc: Vector2 = L.fg.button(&"pulse")
		if disc == Vector2.INF:
			continue
		out["disc"] = true
		w.m._face(at, 0.12)
		await h.get_tree().physics_frame
		disc = L.fg.button(&"pulse")
		if disc == Vector2.INF:
			continue
		L.fg.down(FINGER, disc)
		out["pulse_taps"] += 1
		for i in 3:
			await h.get_tree().physics_frame
		if w.frames_on:
			await w.shot("%s_pulse" % (str(lock["kind"]) if not lock.is_empty() else "ward"))
		L.fg.up(FINGER)
		for i in 20:
			await h.get_tree().physics_frame
