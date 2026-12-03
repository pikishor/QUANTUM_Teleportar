class_name UseRouter
extends RefCounted
## w137-vehicles #4 / #11 / #12 (docs/sprint/audit_w137/vehicles.md): ONE decision per USE press. Six systems used to read the same `interact` press on their own, each with its own
## reach rule (the car manager, a street door, a train, a ship, a shop counter, a lift): beside a kerb car at a shop door the door took the press while the button said ENTER, and beside
## a bus at a station one press both climbed the train and boarded the bus. Now every one of them asks `owns(&"<me>")` first, and the touch button's word and the HUD hint come from the
## same `target()`, so the word drawn is the thing a finger gets.
## Targets: &"" nothing, &"car" (ENTER a vehicle, or EXIT the one he drives), &"door" (a USE door of the street), &"rail" (SIT / CLIMB / STAND UP), &"ship" (HELM / GUN), &"lift",
## &"shop" (BUY at a walk-in counter), &"interior" (inside a room: the room's own spots). Among the things in reach the nearest wins (the car by its hull edge, with the car manager's own
## preferences: his own car first, a standing car over a passing one), and the one in front of the hero wins a tie (FACING_BONUS).
## A finger that goes down on the button while it shows a word keeps that word's target for the press (lock_to), as long as that target is still in reach.
## VehicleManager.W137 false (W137V_OLD=1): every system decides alone, as in wave 136.

const FACING_BONUS := 0.4               ## m taken off the distance of the thing straight in front of the hero
const LOCK_TICKS := 12                  ## physics ticks a finger's press keeps the target its button showed

static var picks := 0                   ## decisions made so far (tests)
static var _stamp := -1
static var _target: StringName = &""
static var _cands := {}                 ## target -> distance (m) of the things in reach at the last decision
static var _lock: StringName = &""
static var _lock_until := -1


## What a USE press does right now (decided once per frame: every system asks the same question and gets the same answer).
static func target() -> StringName:
	var st := (Engine.get_physics_frames() * 1000003 + Engine.get_process_frames()) ^ hash(InteriorGameplay.prompt)      # the frame, and the door prompt of this moment (a prompt that changes within a frame is a new question)
	if st == _stamp:
		return _target
	_stamp = st
	_target = _decide()
	if _lock != &"":
		if Engine.get_physics_frames() <= _lock_until and _cands.has(_lock):
			_target = _lock
		elif Engine.get_physics_frames() > _lock_until:
			_lock = &""
	return _target


## True when the USE press belongs to `who` (always true with the wave 136 rules).
static func owns(who: StringName) -> bool:
	if not VehicleManager.W137:
		return true
	return target() == who


## The touch button went down while it showed `t`'s word: this press goes to `t` if it is still in reach.
static func lock_to(t: StringName) -> void:
	_lock = t
	_lock_until = Engine.get_physics_frames() + LOCK_TICKS
	_stamp = -1


static func _decide() -> StringName:
	_cands.clear()
	picks += 1
	if not Game.is_playing():
		return &""
	var p := Game.player as Node3D
	if not is_instance_valid(p):
		return &""
	if p.get(&"vehicle") != null:
		_cands[&"car"] = 0.0
		return &"car"
	if InteriorGameplay.active:
		_cands[&"interior"] = 0.0
		return &"interior"
	var tl := TowerLift.instance
	if tl != null and tl.use_prompt() != "":
		_cands[&"lift"] = 0.0
		return &"lift"                                                   # wave 121: at a lift call spot or in the cabin the slot is LIFT
	var rw := RailWorld.instance
	if rw != null and rw.seated:
		_cands[&"rail"] = 0.0
		return &"rail"                                                   # STAND UP
	var sw := ShipWorld.instance
	if sw != null and (sw.helm_ship != null or sw.gun_ship != null):
		_cands[&"ship"] = 0.0
		return &"ship"                                                   # LEAVE HELM / LEAVE GUN
	if ShopFronts.prompt() != "":
		_cands[&"shop"] = 0.0
		return &"shop"                                                   # BUY at the counter of a walk-in shop (no street car stands inside it)
	var pos := p.global_position
	var yaw := float(p.get(&"yaw")) if p.get(&"yaw") != null else 0.0
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var vm := Game.vehicles as VehicleManager
	if vm != null:
		var q := vm.reach_query(pos)
		if not q.is_empty():
			_cands[&"car"] = float(q["score"])                            # the manager's score: the hull edge, his own car first, a standing car over a passing one, the one he faces
	var ig := InteriorGameplay.instance
	if ig != null and not ig.near_door().is_empty() and InteriorGameplay.prompt.begins_with("ENTER"):
		var dp: Vector3 = ig.near_door()["pos"]
		_cands[&"door"] = _flat(pos, dp) - _facing(pos, dp, fwd)
	elif InteriorGameplay.prompt.begins_with("ENTER"):
		_cands[&"door"] = -INF                                            # a door's ENTER prompt whose door cannot be measured (no InteriorGameplay door behind it): the wave 111 rule holds, the press is the door's (tests/test_vehicles.gd)
	if rw != null and rw.use_prompt() != "":
		var rp := rw.prompt_at()
		_cands[&"rail"] = rw.prompt_dist - (_facing(pos, rp, fwd) if rp.is_finite() else 0.0)
	if sw != null and sw.use_prompt() != "":
		_cands[&"ship"] = sw.prompt_dist
	var best: StringName = &""
	var best_d := INF
	for k: StringName in _cands:
		if float(_cands[k]) < best_d:
			best_d = float(_cands[k])
			best = k
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _facing(pos: Vector3, at: Vector3, fwd: Vector2) -> float:
	var d := Vector2(at.x - pos.x, at.z - pos.z)
	if d.length_squared() < 1e-4:
		return 0.0
	return FACING_BONUS * clampf(d.normalized().dot(fwd), 0.0, 1.0)


## The word of the touch USE button outside a room for `t` ("" = let the caller decide).
static func label_for(t: StringName) -> String:
	match t:
		&"door":
			return "GO IN"
		&"car":
			return "ENTER"
	return ""
