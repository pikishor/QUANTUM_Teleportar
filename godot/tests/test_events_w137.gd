extends RefCounted
## w137-world (audit docs/sprint/audit_w137/world.md, findings 5, 6, 12): city events as records (no actors, no scene).
##   5   every event ends with a line (RACE WON +N, RACE LOST, STREET RACE CALLED OFF, ...) and starts with what to do; it ended without a word before
##   6   a dimensional rift pays only after RIFT_NEED seconds inside it; it paid on time-out with the hero 150 m away
##   12  a rescue / drop is reached only near the street in height: 20 m above it (a roof, a tower floor) completed it
## W137W_OLD=1 = the wave 136 events (this check fails).   Run: tools/test.sh tests/test_events_w137.gd
const CE := preload("res://scripts/world/city_events.gd")

var said: Array[String] = []


func _on_say(text: String, _secs: float) -> void:
	said.append(text)


func _has(part: String) -> bool:
	for s in said:
		if s.contains(part):
			return true
	return false


func run(host: Node) -> void:
	print("events: ", "NEW (w137-world)" if WorldW137.on else "OLD (W137W_OLD=1)")
	var ev := CE.new()
	ev.spawn_actors = false
	host.add_child(ev)
	var prev := Game.state
	Game.state = &"play"
	Game.message.connect(_on_say)
	var p := Vector3(10.0, 0.0, 20.0)
	ev.next_spawn = 1.0e9                       # the scheduler stays out of this check (it has its own: tests/test_events_w137_b.gd)
	var credits := func() -> int: return int(Game.progress.credits) if is_instance_valid(Game.progress) else 0

	# --- 5: the banner says what to do, the end says how it went
	ev.spawn_near(p, &"race")
	TestLib.check(_has("STREET RACE") and _has("START"), "the race banner says where to go (%s)" % str(said))
	said.clear()
	var c0: int = credits.call()
	ev.tick(CE.DEF[&"race"]["ttl"] + 1.0, p)
	TestLib.check(ev.events.is_empty() and _has("RACE"), "a race that runs out ends with a RACE line (%s)" % str(said))
	TestLib.check(credits.call() == c0, "a race nobody drove pays nothing")
	for k: StringName in [&"ambush", &"rescue", &"drop"]:
		ev.events.clear()
		ev._cool.clear()
		said.clear()
		ev.spawn_near(p, k)
		TestLib.check(said.size() == 1 and said[0].contains(String(CE.DEF[k]["label"])) and said[0].length() > String(CE.DEF[k]["label"]).length() + 5, "%s: the banner has an instruction (%s)" % [k, str(said)])
		said.clear()
		ev.tick(CE.DEF[k]["ttl"] + 1.0, Vector3.INF)
		TestLib.check(ev.events.is_empty() and said.size() == 1 and said[0].length() > 4, "%s: an expiry is told (%s)" % [k, str(said)])
	ev.events.clear()
	ev._cool.clear()
	said.clear()
	var r: Dictionary = ev.spawn_near(p, &"rescue")
	c0 = credits.call()
	ev.tick(0.1, r["pos"])
	TestLib.check(ev.events.is_empty() and _has("+%d" % int(CE.DEF[&"rescue"]["credits"])), "a win is told with its pay (%s)" % str(said))

	# --- 6: the rift pays for time inside it, not for its time-out
	ev.events.clear()
	ev._cool.clear()
	var rf: Dictionary = ev.spawn_near(p, &"rift")
	var far: Vector3 = rf["pos"] + Vector3(150.0, 0.0, 0.0)
	c0 = credits.call()
	var done0: int = ev.completed
	var t := 0.0
	while t < CE.DEF[&"rift"]["ttl"] + 2.0:
		ev.tick(0.5, far)
		t += 0.5
	TestLib.check(not ev.events.has(rf), "the rift closes on its own")
	TestLib.check(credits.call() == c0 and ev.completed == done0, "a rift the hero never entered pays nothing (%d -> %d credits)" % [c0, credits.call()])
	ev.events.clear()
	ev._cool.clear()
	rf = ev.spawn_near(p, &"rift")
	c0 = credits.call()
	done0 = ev.completed
	ev.tick(2.0, rf["pos"])
	TestLib.check(ev.events.has(rf) and credits.call() == c0, "two seconds inside the rift are not enough")
	t = 0.0
	while t < 6.0 and ev.events.has(rf):
		ev.tick(0.5, rf["pos"] + Vector3(3.0, 0.4, 0.0))
		t += 0.5
	TestLib.check(not ev.events.has(rf) and ev.completed == done0 + 1 and (credits.call() > c0 or not is_instance_valid(Game.progress)), "floating inside the rift charts it and pays (after %.1f s more)" % t)

	# --- 12: a roof over the spot is not the spot
	for k: StringName in [&"rescue", &"drop"]:
		ev.events.clear()
		ev._cool.clear()
		var e: Dictionary = ev.spawn_near(p, k)
		done0 = ev.completed
		ev.tick(0.1, e["pos"] + Vector3(0.0, 20.0, 0.0))
		TestLib.check(ev.events.has(e) and ev.completed == done0, "%s: 20 m above it does not complete it" % k)
		ev.tick(0.1, e["pos"] + Vector3(1.0, 0.6, 0.0))
		TestLib.check(not ev.events.has(e) and ev.completed == done0 + 1, "%s: at the spot it completes" % k)
		var off := absf(CityLayout.road_offset(e["pos"].z if int(e["axis"]) == 0 else e["pos"].x))
		TestLib.check(off > CityLayout.ROAD * 0.5 and off < CityLayout.ROAD * 0.5 + 2.0, "%s: it stands on the sidewalk, not in a lane (%.1f m from the centre line)" % [k, off])
	var in_road := 0
	for i in 60:                                    # 60 rescues round the map: never in a lane, never in a junction
		ev.events.clear()
		ev._cool.clear()
		var e: Dictionary = ev.spawn_near(Vector3(-900.0 + 31.0 * i, 0.0, 700.0 - 23.0 * i), &"rescue")
		if e.is_empty() or CityLayout.on_road(e["pos"].x, e["pos"].z):
			in_road += 1
	TestLib.check(in_road == 0, "60 rescues round the map all stand off the road (%d on it)" % in_road)

	Game.message.disconnect(_on_say)
	ev.reset()
	Game.state = prev
	Game.heat = 0.0
	ev.queue_free()
