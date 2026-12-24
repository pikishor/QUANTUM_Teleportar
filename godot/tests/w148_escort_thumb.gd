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
		elif not k.loot:
			t = Vector3.INF
		_interact(ig, k.loot)
		if k.loot and not ig.busy and clock - _leave_at > 1.5 and pr.L.fg.button(&"leave_building") != Vector2.INF:      # the LEAVE disc: out from anywhere in the room
			_leave_at = clock
			_leave()
		if OS.get_environment("W148_DBG") == "1" and clock - _dbg_at > 2.0:
			_dbg_at = clock
			print("DBGL leave_disc %s phase %s step %s" % [pr.L.fg.button(&"leave_building"), k.get(&"_phase"), k.step_index])
			print("DBGI loot %s prompt '%s' target %s p %s active %s foes %d" % [k.loot, ig.prompt, t, p, ig.missions.is_active() if ig.missions != null else false, k.foes_alive()])
		return t if t.is_finite() and Vector2(t.x - p.x, t.z - p.z).length() > 1.5 else Vector3.INF
	if int(k.get(&"_phase")) == 3:
		var away := Vector3(p.x - k.pos.x, 0.0, p.z - k.pos.z)
		return p + (away.normalized() if away.length() > 0.5 else Vector3.RIGHT) * 24.0
	if ig != null:
		_interact(ig, false)
	if OS.get_environment("W148_DBG") == "1" and clock - _dbg_at > 4.0:
		_dbg_at = clock
		var door: Variant = k.get(&"_door")
		print("DBGH phase %s d_pos %.1f prompt '%s' busy %s door %s veh %s p %s pos %s" % [k.get(&"_phase"), Vector2(p.x - k.pos.x, p.z - k.pos.z).length(), ig.prompt if ig != null else "-", ig.busy if ig != null else false, door, pr.L.p.vehicle != null, p, k.pos])
	return k.pos if Vector2(k.pos.x - p.x, k.pos.z - p.z).length() > 1.6 else Vector3.INF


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
