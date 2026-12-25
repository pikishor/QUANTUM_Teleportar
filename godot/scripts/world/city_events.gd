extends Node
## City events (F7): dynamic world events near the player, spawned by a scheduler with cooldowns. Data-driven and draw-free: an event is a record
## (kind, position, time left, state) that the minimap reads through markers(); gameplay hooks call resolve() / the proximity rules below.
## Kinds: ambush (patrol convoy ambush), race (street race), rescue (civilian rescue), drop (black-market drop), rift (dimensional rift zone, low gravity).
## Simulation only while Game.is_playing(). Wiring (orchestrator): add as a child of the world, minimap iterates markers(), player gravity uses gravity_scale_at().

const Actors := preload("res://scripts/world/city_event_actors.gd")
signal spawned(e: Dictionary)
signal ended(e: Dictionary, success: bool)
static var current: Node          ## the live instance (player gravity and the minimap read it)
var spawn_actors := true          ## false: records only (headless unit test)

const KINDS: Array[StringName] = [&"ambush", &"race", &"rescue", &"drop", &"rift"]
const DEF := {
	&"ambush": {"ttl": 60.0, "credits": Economy.EVENT_REWARD[&"ambush"], "heat": 1.0, "radius": 18.0, "label": "CONVOY AMBUSH"},
	&"race": {"ttl": 75.0, "credits": Economy.EVENT_REWARD[&"race"], "heat": 0.5, "radius": 14.0, "label": "STREET RACE"},
	&"rescue": {"ttl": 50.0, "credits": Economy.EVENT_REWARD[&"rescue"], "heat": -0.5, "radius": 4.0, "label": "RESCUE"},
	&"drop": {"ttl": 45.0, "credits": Economy.EVENT_REWARD[&"drop"], "heat": 0.8, "radius": 4.0, "label": "BLACK MARKET DROP"},
	&"rift": {"ttl": 40.0, "credits": Economy.EVENT_REWARD[&"rift"], "heat": 0.0, "radius": 22.0, "label": "DIMENSIONAL RIFT"},
}
const MIN_DIST := 45.0
const MAX_DIST := 140.0
const RACE_LEAVE := 2.0 * MAX_DIST    ## w137 integration: m from a race that has not started at which it is called off (twice the farthest spot an event is put at)
const MAX_ACTIVE := 2
const SPAWN_INTERVAL := 25.0        ## seconds between scheduler attempts
const KIND_COOLDOWN := 90.0         ## the same kind does not repeat inside this window
const RIFT_GRAVITY := 0.35
## w137-world (audit world.md 5, 6, 7, 12). W137W_OLD=1 = the wave 136 events.
const RIFT_NEED := 6.0              ## seconds the hero must float inside a rift for its pay (it paid on time-out with the hero nowhere near)
const REACH_DY := 2.5               ## a rescue / drop / rift counts only this close to the street in height (a roof or a tower floor 20 m above completed them)
const HOW := {&"ambush": "TAKE THEM DOWN", &"race": "DRIVE TO THE START RING", &"rescue": "REACH THE HOSTAGE", &"drop": "GRAB THE CRATE", &"rift": "FLOAT INSIDE 6 S"}
const WON := {&"ambush": "AMBUSH BEATEN", &"race": "RACE WON", &"rescue": "HOSTAGE FREED", &"drop": "DROP TAKEN", &"rift": "RIFT CHARTED"}
const LOST := {&"ambush": "AMBUSH OVER · THEY GOT AWAY", &"race": "RACE LOST", &"rescue": "RESCUE FAILED · TOO LATE", &"drop": "DROP GONE · TOO LATE", &"rift": "RIFT CLOSED"}
var closed := 0                     ## events that ended neither won nor lost (a rift nobody entered, a race nobody joined)

var events: Array[Dictionary] = []
var clock := 0.0
var next_spawn := 8.0
var completed := 0
var failed := 0
var _cool := {}                     ## kind -> clock when it may spawn again
var _next_id := 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	current = self
	add_to_group(&"city_events")
	for sig: Signal in [Game.new_game, Game.respawn, Game.next_sector]:
		sig.connect(reset)


func reset() -> void:
	for e in events:
		Actors.finish(e, false)
	events.clear()
	_cool.clear()
	clock = 0.0
	next_spawn = 8.0


func _process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_process_body(delta)
	PerfTimers.stop(PerfTimers.MISSIONS, t0)


func _process_body(delta: float) -> void:
	if not Game.is_playing() or InteriorGameplay.active:         # a street event (strikers, patrols) must never spawn at the clamp of the city wall next to an open room
		return
	tick(delta, Game.player.global_position if is_instance_valid(Game.player) else Vector3.INF)


## Advance by dt. player_pos == Vector3.INF means no player (nothing spawns, nothing completes).
func tick(dt: float, player_pos: Vector3) -> void:
	clock += dt
	for i in range(events.size() - 1, -1, -1):
		var e := events[i]
		e["ttl"] = float(e["ttl"]) - dt
		var inside := player_pos != Vector3.INF and _flat(player_pos, e["pos"]) <= float(DEF[e["kind"]]["radius"])
		var k: StringName = e["kind"]
		var w137 := WorldW137.fix("events")
		if w137 and inside and absf(player_pos.y - float(e["pos"].y)) > REACH_DY:
			inside = false                             # on a roof or a tower floor over the spot is not AT the spot
		if w137 and k == &"rift" and inside:
			e["in_t"] = float(e.get("in_t", 0.0)) + dt
			if float(e["in_t"]) >= RIFT_NEED:
				resolve(int(e["id"]), true)
				continue
		var st := Actors.step(e, dt, player_pos) if spawn_actors and player_pos != Vector3.INF else -1
		if st >= 0:
			resolve(int(e["id"]), st == 1 and (k != &"ambush" or CriticW130.event_hero_took_part(e["pos"], player_pos)))      # w130-critic: an ambush the hero was nowhere near (its foes went back to the pool) is no success: no heat, no pay
		elif inside and (k == &"rescue" or k == &"drop"):
			resolve(int(e["id"]), true)
		elif w137 and k == &"race" and player_pos != Vector3.INF and not Actors.race_started(e) and _flat(player_pos, e["pos"]) > RACE_LEAVE:
			resolve(int(e["id"]), false, true)         # w137 integration: a race still waiting on its grid when the hero has gone far away is called off (its 3 held rivals took 3 of the
			                                           # 5 traffic slots for the whole 75 s while he was elsewhere: the streets round him emptied, tests/test_flight_cost_w116.gd)
		elif float(e["ttl"]) <= 0.0:
			if w137 and (k == &"rift" or (k == &"race" and not Actors.race_started(e))):
				resolve(int(e["id"]), false, true)     # w137-world: a rift the hero never floated in pays nothing; a race nobody joined is called off (neither won nor lost)
			else:
				resolve(int(e["id"]), k == &"rift")     # a rift simply closes; the rest expire as failures
	if player_pos != Vector3.INF and clock >= next_spawn and CriticW130.city_event_may_spawn(player_pos) and may_schedule(player_pos):     # w130-critic: not while the hero is out of the city (they were clamped to the city's edge, 300 m off)
		next_spawn = clock + SPAWN_INTERVAL
		spawn_near(player_pos)


## w137-world: the scheduler waits while the hero has a running objective (a story step, a contract, a board mission, a heist: an ambush of 3 aware men and 2 patrol
## cars landed next to a mission fight, and its banner replaced the mission line) and while he is up on a floor of a walk-in tower (a street event 60 m below).
func may_schedule(player_pos: Vector3) -> bool:
	if not WorldW137.fix("events"):
		return true
	return not WorldW137.objective_active() and not TowerFloors.inside(player_pos)


## Scheduler step: pick a kind that is off cooldown and place it MIN_DIST..MAX_DIST from the player. Returns the event or {}.
func spawn_near(player_pos: Vector3, kind: StringName = &"") -> Dictionary:
	if events.size() >= MAX_ACTIVE:
		return {}
	var pool: Array[StringName] = []
	for k in KINDS:
		if (kind == &"" or k == kind) and clock >= float(_cool.get(k, -1.0)) and not _active(k):
			pool.append(k)
	if pool.is_empty():
		return {}
	var k: StringName = pool[_rng.randi() % pool.size()]
	var pos := Vector3.ZERO
	var axis := 0
	var road := 0
	var lim := float(Game.HALF) - 10.0
	for attempt in 6:                                # w130-hunters: an ambush or a crate drop (enemies spawn at once) is never put where the camera sees it
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(MIN_DIST, MAX_DIST)
		pos = player_pos + Vector3(cos(ang), 0.0, sin(ang)) * dist
		pos.x = clampf(pos.x, -lim, lim)
		pos.z = clampf(pos.z, -lim, lim)
		pos.y = 0.0
		axis = _rng.randi() % 2                      ## snap onto a street so the actors stand on asphalt (axis 0 = a road along X)
		road = clampi(roundi(((pos.z if axis == 0 else pos.x) + Game.HALF) / CityLayout.PITCH), 0, CityLayout.N)
		var rc := clampf(CityLayout.road_center(road), -lim, lim)
		if axis == 0:
			pos.z = rc
		else:
			pos.x = rc
		if not Hunters.on or not spawn_actors or not (k == &"ambush" or k == &"drop") or not Hunters.area_in_view(pos, 8.0):
			break
		Hunters.spawn_rejects += 1
		if attempt == 5:
			return {}
	if WorldW137.fix("events") and (k == &"rescue" or k == &"drop"):
		pos = sidewalk_spot(pos, axis, road, player_pos)      # w137-world: the hostage and the crate stood on the centre line of a road, in the traffic
	var e := {"axis": axis, "road": road, "id": _next_id, "kind": k, "pos": pos, "ttl": float(DEF[k]["ttl"])}
	_next_id += 1
	_cool[k] = clock + KIND_COOLDOWN
	events.append(e)
	Game.say(("%s · %s" % [DEF[k]["label"], HOW[k]]) if WorldW137.fix("events") else String(DEF[k]["label"]), 3.0 if WorldW137.fix("events") else 2.0)
	if spawn_actors:
		Actors.build(self, e)
	spawned.emit(e)
	return e


## End an event: success pays credits and applies heat, failure only counts. Returns false for an unknown id.
func resolve(id: int, success: bool, neutral := false) -> bool:
	for i in events.size():
		if int(events[i]["id"]) == id:
			var d: Dictionary = DEF[events[i]["kind"]]
			var ev := events[i]
			events.remove_at(i)
			Actors.finish(ev, success)
			ended.emit(ev, success)
			if WorldW137.fix("events"):                 # w137-world: every event ended without a word (the only sign of a win was the credits counter)
				var kk: StringName = ev["kind"]
				Game.say(("%s  +%d CR" % [WON[kk], int(d["credits"])]) if success else ("STREET RACE CALLED OFF" if neutral and kk == &"race" else String(LOST[kk])), 2.4)
			if neutral and not success:
				closed += 1
			elif success:
				completed += 1
				if is_instance_valid(Game.progress):
					Game.progress.add_credits(int(d["credits"]))
				if float(d["heat"]) != 0.0:
					Game.add_heat(float(d["heat"]))
			else:
				failed += 1
			return true
	return false


## Minimap markers: [{kind, pos, radius, ttl}] (no allocation beyond the small result array; at most MAX_ACTIVE entries).
func markers() -> Array:
	var out: Array = []
	for e in events:
		out.append({"kind": e["kind"], "pos": e["pos"], "radius": DEF[e["kind"]]["radius"], "ttl": e["ttl"]})
	if StreetHappenings.current != null:                 # w149-freedom: the street's own happenings are on the same radar
		out.append_array(StreetHappenings.current.markers())
	return out


## Gravity multiplier at a world position: RIFT_GRAVITY inside an active rift, else 1.
func gravity_scale_at(p: Vector3) -> float:
	for e in events:
		if e["kind"] == &"rift" and _flat(p, e["pos"]) <= float(DEF[&"rift"]["radius"]):
			return RIFT_GRAVITY
	return 1.0


func _active(k: StringName) -> bool:
	for e in events:
		if e["kind"] == k:
			return true
	return false


## The kerb-side spot next to a road point: off the centre line by half the road and a metre of sidewalk, on the hero's side of the road.
static func sidewalk_spot(pos: Vector3, axis: int, road: int, hero: Vector3) -> Vector3:
	var rc := CityLayout.road_center(road)
	var off := CityLayout.ROAD * 0.5 + 1.0
	var q := pos
	var along := q.x if axis == 0 else q.z
	var o := CityLayout.road_offset(along)
	if absf(o) < CityLayout.ROAD * 0.5 + 2.0:                  # in a junction the "sidewalk" is the crossing street: on to the corner's far side
		along += (CityLayout.ROAD * 0.5 + 3.0) * (1.0 if o >= 0.0 else -1.0) - o
	if axis == 0:
		q.x = along
		q.z = rc + off * (1.0 if hero.z >= rc else -1.0)
	else:
		q.z = along
		q.x = rc + off * (1.0 if hero.x >= rc else -1.0)
	return q


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
