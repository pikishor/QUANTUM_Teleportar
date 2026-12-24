extends "res://tests/w145_mission_lib.gd"
## w148-play: the wave 145 finger player with the sense a person has on an escort: stay beside the one being walked (a few metres ahead of her), and fight whoever is hunting her,
## not only the step's own guards.
const STAY := 5.0
const LURE_WAIT := 6.0               ## game seconds a person gives the guards to walk off after the alarm
var _lure_at := -1.0


## A street prop as something the finger can aim at.
class Prop:
	extends Node3D

	func center() -> Vector3:
		return global_position + Vector3(0.0, 0.5, 0.0)


var _prop: Prop


func _escorting() -> bool:
	var k := _camp()
	return k.state == &"active" and k.kind == &"escort" and is_instance_valid(k.escortee)


func _goal() -> Vector3:
	var kc := _camp()
	if kc.state == &"active" and kc.kind == &"sneak":
		var tw = (Game.missions as Missions).board.twists
		if tw.alarms > 0 and _lure_at < 0.0:
			_lure_at = clock
		if _lure_at >= 0.0 and clock - _lure_at < LURE_WAIT:
			return Vector3.INF
	if kc.state == &"active" and kc.kind == &"heist":
		return _heist_goal(kc)
	if kc.state == &"active" and kc.kind == &"escape":
		return _run_goal(kc, pr.L.p.global_position)
	if not _escorting():
		return super._goal()
	var k := _camp()
	var at: Vector3 = k.escortee.global_position
	var to := Vector3(k.pos.x - at.x, 0.0, k.pos.z - at.z)
	var p: Vector3 = pr.L.p.global_position
	var g := at + to.normalized() * (STAY if not k.escort_hold else 3.0)         # held at the checkpoint: step up to it
	return g if Vector2(g.x - p.x, g.z - p.z).length() > 2.5 else Vector3.INF


## A heist as a person plays it: ENTER at the door, the terminal inside, out again, and away from the building until the hunt is lost.
func _heist_goal(k: CampaignRunner) -> Vector3:
	var p: Vector3 = pr.L.p.global_position
	var ig := InteriorGameplay.instance
	if InteriorGameplay.active:
		var t: Vector3 = InteriorGameplay.exit_point(ig.interior)
		if not k.loot and ig.missions != null and ig.missions.is_active() and ig.missions.target_pos.is_finite():
			t = ig.missions.target_pos
		elif not k.loot:                                            # a room without a job of its own: the data lies at the game's own loot marker
			t = ig.tasks.loot_pos if ig.tasks.loot_pos.is_finite() else Vector3.INF
		_interact(ig, k.loot)
		if k.loot and not ig.busy and clock - _leave_at > 1.5 and pr.L.fg.button(&"leave_building") != Vector2.INF:      # the LEAVE disc: out from anywhere in the room
			_leave_at = clock
			_leave()
		if OS.get_environment("W148_DBG") == "1" and clock - _dbg_at > 2.0:
			_dbg_at = clock
			print("DBGL leave_disc %s phase %s step %s" % [pr.L.fg.button(&"leave_building"), k.get(&"_phase"), k.step_index])
			print("DBGI loot %s prompt '%s' target %s p %s active %s foes %d" % [k.loot, ig.prompt, t, p, ig.missions.is_active() if ig.missions != null else false, k.foes_alive()])
		if ig.missions != null and (ig.missions.state == &"cracking" or ig.missions.hacking):       # stand by it while it is worked on
			return Vector3.INF
		return t if t.is_finite() and Vector2(t.x - p.x, t.z - p.z).length() > 1.5 else Vector3.INF
	if int(k.get(&"_phase")) == 3:
		return _run_goal(k, p)
	if ig != null:
		_interact(ig, false)
	if OS.get_environment("W148_DBG") == "1" and clock - _dbg_at > 4.0:
		_dbg_at = clock
		var door: Variant = k.get(&"_door")
		print("DBGH phase %s d_pos %.1f prompt '%s' busy %s door %s veh %s p %s pos %s" % [k.get(&"_phase"), Vector2(p.x - k.pos.x, p.z - k.pos.z).length(), ig.prompt if ig != null else "-", ig.busy if ig != null else false, door, pr.L.p.vehicle != null, p, k.pos])
	return k.pos if Vector2(k.pos.x - p.x, k.pos.z - p.z).length() > 1.6 else Vector3.INF


## Down the streets, not at the nearest wall: a road point well away from where the hunt began.
func _run_goal(k: CampaignRunner, p: Vector3) -> Vector3:
	if not _run_to.is_finite() or Vector2(_run_to.x - p.x, _run_to.z - p.z).length() < 8.0:
		var best := -INF
		for i in 12:
			var a := TAU * float(i) / 12.0
			var q := (Game.world as City).road_point_near(p + Vector3(cos(a), 0.0, sin(a)) * 90.0, 0.0, 25.0)
			if not q.is_finite():
				continue
			var gain := Vector2(q.x - k.pos.x, q.z - k.pos.z).length() + (20.0 if Vector2(q.x - p.x, q.z - p.z).length() > 40.0 else 0.0)
			if gain > best and Vector2(q.x - p.x, q.z - p.z).length() > 12.0:
				best = gain
				_run_to = q
	return _run_to


## Indoors the way is found on the room's own walk grid, round the furniture and into the open end of a gate corridor (the street routes of the wave 145 player know nothing of a room:
## he pushed against the corridor's side wall for good, which was the "stalls at the safe" of the heist). The corner given is the farthest cell of the way he can walk to in a straight line.
func _next_corner(goal: Vector3, skip := 5.0) -> Vector3:
	var ig := InteriorGameplay.instance
	if not InteriorGameplay.active or ig == null or ig.interior == null:
		return super._next_corner(goal, skip)
	var g := InteriorGrid.of(ig.interior)
	var pz := ig.missions.puzzles
	if is_instance_valid(pz):
		for w: Rect2 in QuantumPuzzles.layout(pz.room, pz.origin, pz.fwd)["walls"]:
			g.stamp(w)
	var p: Vector3 = pr.L.p.global_position
	var from := g._free_near(g.cell_of(Vector2(goal.x, goal.z)))
	var at := g._free_near(g.cell_of(Vector2(p.x, p.z)))
	if from < 0 or at < 0:
		return goal
	var prev := PackedInt32Array()
	prev.resize(g.cols * g.rows)
	prev.fill(-1)
	prev[from] = from
	var queue: Array[int] = [from]
	var head := 0
	while head < queue.size() and prev[at] < 0:
		var i := queue[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var x := i % g.cols + d.x
			var y := i / g.cols + d.y
			if x < 0 or y < 0 or x >= g.cols or y >= g.rows or g.solid[y * g.cols + x] != 0 or prev[y * g.cols + x] >= 0:
				continue
			prev[y * g.cols + x] = i
			queue.append(y * g.cols + x)
	if prev[at] < 0:
		return goal
	var c := at
	var best := prev[at]
	for i in 30:
		c = prev[c]
		if not _clear_line(g, at, c):
			break
		best = c
		if c == from:
			break
	var q := g.centre(best % g.cols, best / g.cols)
	return Vector3(q.x, p.y, q.y)


static func _clear_line(g: InteriorGrid, a: int, b: int) -> bool:
	var pa := g.centre(a % g.cols, a / g.cols)
	var pb := g.centre(b % g.cols, b / g.cols)
	var n := maxi(int(ceilf(pa.distance_to(pb) / 0.15)), 1)
	for i in n + 1:
		var c := g.cell_of(pa.lerp(pb, float(i) / float(n)))
		if g.solid[c.y * g.cols + c.x] != 0:
			return false
	return true


var _run_to := Vector3.INF
var _tap_at := -9.0
var _leave_at := -9.0
var _dbg_at := -9.0


func _leave() -> void:
	var L = pr.L
	if L.fg.press(9, &"leave_building"):
		await L.f(4)
		L.fg.up(9)


## INTERACT by finger, when the game offers something to do (LEAVE only with the loot in hand).
func _interact(ig: InteriorGameplay, leaving: bool) -> void:
	if ig.prompt == "" or ig.busy or clock - _tap_at < 1.2 or (ig.prompt.begins_with("LEAVE") and not leaving):
		return
	_tap_at = clock
	var L = pr.L
	var ok: bool = L.fg.press(8, &"interact")
	if OS.get_environment("W148_DBG") == "1":
		print("DBGP press %s prompt '%s' active %s" % [ok, ig.prompt, InteriorGameplay.active])
	if ok:
		await L.f(4)
		L.fg.up(8)


func _foe(rad: float) -> Node3D:
	if _camp().state == &"active" and _camp().kind == &"sneak":
		return null                                                    # a quiet job: no trigger finger
	if _camp().state == &"active" and _camp().kind == &"heist" and not InteriorGameplay.active:
		if int(_camp().get(&"_phase")) == 3:
			return null                                                # the getaway: run, do not stand and fight (every Vael dropped raises the hunt)
		rad = minf(rad, 14.0)                                          # on the way to the door only who stands in it
	if _camp().state == &"active" and _camp().kind == &"escape":
		return null                                                    # losing the hunt: run
	if _camp().state == &"active" and _camp().kind == &"smash":
		rad = minf(rad, 14.0)                                          # the props are the job: only who stands close is shot
	var best: Node3D = null
	var bd := INF
	var p: Vector3 = pr.L.p.global_position
	for e in (Game.enemies as EnemyManager).list:                    # whoever is hunting nearby is shot (they shoot him)
		if not _alive(e) or not e.aware or e.friendly:
			continue
		var d: float = e.global_position.distance_to(p)
		if d < bd and d <= rad and _sees(e.global_position + Vector3(0.0, 1.1, 0.0)):
			bd = d
			best = e
	if best == null:
		best = super._foe(rad)
	var k := _camp()
	if best == null and k.state == &"active" and k.kind == &"smash" and k._smash_pos.is_finite() and k._smash_pos.distance_to(p) < 16.0:
		if _sees(k._smash_pos + Vector3(0.0, 0.5, 0.0)):
			if _prop == null:
				_prop = Prop.new()
				pr.L.host.add_child(_prop)
			_prop.global_position = k._smash_pos
			best = _prop
	return best
