class_name QuickBlink
extends RefCounted
## Wave 150, the TELEPORT button under the right thumb (owner: "the total capabilities of hero moving and accessing it in blink of an eye like easiness").
##   TAP   he is there at once: where the stick runs him, or where he looks with the stick at rest. It works on the ground, in the air, on a rope, on a wall, on a zip and in flight, and the speed stays:
##         run, blink, swing, blink, fly. Running into a wall: up onto its roof when that is no higher than ROOF_UP, else up along the wall with the next rope or wall-run in reach.
##   HOLD  the old QUANTUM TELEPORT aim: slow motion, a marker at the crosshair (drag the same finger), let go = go, much further.
## The two-press marker teleport (Quantum.blink: set it, come back later) is a disc of the power wheel. Player owns one (`quick_blink`) and ticks it before every other movement.
## A press that cannot act yet (the last one still cools down) waits BUFFER seconds instead of being lost.

signal blinked(from: Vector3, to: Vector3)

const ACTION := &"teleport_now"
const TAP := 0.2                    ## real seconds: a press let go sooner is a tap
const BUFFER := 0.35
const CD := 0.14
const COST := 5.0
const RUN_DIST := 15.0
const LOOK_DIST := 18.0
const FLY_DIST := 30.0
const ROOM_DIST := 7.0
const WALL_NEAR := 4.0              ## less way than this to a wall: go up instead
const ROOF_UP := 13.0
const WALL_UP := 9.0
const KEEP_SPEED := 11.0            ## m/s he leaves the far end with after a moving blink
const LIFT := 0.5                   ## the sweep runs this far over the feet: kerbs, steps and bins do not stop it

var count := 0                      ## blinks done (tests, the lesson)
var denied := 0
var last_from := Vector3.ZERO
var last_to := Vector3.ZERO
var held := false                   ## the button is down and past TAP: aiming
var cd := 0.0
var _down := false
var _down_ms := 0
var _down_t := 0.0                  ## game seconds the button is down
var _want := 0.0
var _cap := CapsuleShape3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _rq := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	_cap.radius = Player.CAPSULE_RADIUS
	_cap.height = Player.CAPSULE_HEIGHT - 0.1
	_sq.shape = _cap


static func ensure_action() -> void:
	for a: StringName in [ACTION, HeroVerbs.SLAM_ACTION]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)


func reset() -> void:
	cd = 0.0
	_want = 0.0
	_down = Input.is_action_pressed(ACTION) if InputMap.has_action(ACTION) else false
	held = false


## One physics tick, before the snakes, the vaults and the walk. `wish` = the stick in world space.
func tick(p: Player, dt: float, wish: Vector3) -> void:
	cd = maxf(0.0, cd - dt)
	_want = maxf(0.0, _want - dt)
	var down := Input.is_action_pressed(ACTION)
	_down_t += dt
	var q := p.quantum as Quantum
	if down and not _down:
		_down_ms = Time.get_ticks_msec()
		_down_t = 0.0
		held = false
	elif down and not held and _down_t >= TAP * 0.8 and Time.get_ticks_msec() - _down_ms >= int(TAP * 1000.0):       # both clocks: a quick tap inside one slow frame stays a tap
		if q != null and q.can_aim():
			held = true
			q.hold_aim(true)
			Haptics.play(&"teleport_aim")
	elif not down and _down:
		if held:
			held = false
			if q != null:
				var fly := p.snake.mode == SnakeTraversal.Mode.FLY
				var v := p.velocity
				var from := p.global_position
				if q.hold_aim(false):
					count += 1
					_after(p, from, v, fly)
				else:
					_want = BUFFER                                   # nothing was aimed yet, or the energy is gone: a tap's blink instead of nothing
		else:
			_want = BUFFER
	_down = down
	if _want > 0.0 and cd <= 0.0 and not p.control_hold:
		if go(p, wish):
			_want = 0.0


## Where a tap takes him: {pos, ground (bool), dir}. Pure query, moves nothing.
func target(p: Player, wish: Vector3) -> Dictionary:
	var space := p.get_world_3d().direct_space_state
	var rig := p.camera_rig
	var look := PlayerUtil.forward_of(rig.yaw, rig.pitch)
	var flat := Vector3(-sin(rig.yaw), 0.0, -cos(rig.yaw))
	var fly := p.snake.mode == SnakeTraversal.Mode.FLY
	var room := InteriorSpace.active or InteriorGameplay.active
	var dir := flat
	var dist := LOOK_DIST
	if fly:
		dir = look
		dist = FLY_DIST
	elif wish.length() > 0.3:
		dir = Vector3(wish.x, 0.0, wish.z).normalized()
		dist = RUN_DIST
		if look.y > 0.25 and dir.dot(flat) > 0.5:                 # running and looking up: up and ahead
			dir = (dir + Vector3.UP * look.y * 1.3).normalized()
	elif look.y > 0.16 or not p.is_on_floor():
		dir = look
	if room:
		dist = ROOM_DIST
	_sq.collision_mask = Game.L_WORLD
	_sq.exclude = [p.get_rid()]
	var foot := p.global_position
	var mid := Vector3(0.0, Player.CAPSULE_HEIGHT * 0.5, 0.0)
	var start := foot + Vector3(0.0, LIFT, 0.0)
	for up0: float in [LIFT, 0.05, 1.0]:                         # a banner or a cable just over him: the sweep must not begin inside it
		start = foot + Vector3(0.0, up0, 0.0)
		if _fits(space, start + mid):
			break
	var way := _sweep(space, start + mid, dir * dist) * dist
	var out := start + dir * maxf(way - 0.15, 0.0)
	if way < WALL_NEAR and fly:
		var rise := _sweep(space, start + mid, Vector3.UP * WALL_UP) * WALL_UP
		if rise > way:
			return {"pos": start + Vector3.UP * maxf(rise - 0.2, 0.0), "ground": false, "dir": dir, "up": true}
	elif way < WALL_NEAR and not room and dir.y > -0.3:
		var h := Vector3(dir.x, 0.0, dir.z).normalized()
		var over := foot + h * (way + 1.3) + Vector3(0.0, ROOF_UP + 1.0, 0.0)
		_rq.collision_mask = Game.L_WORLD
		_rq.from = over
		_rq.to = Vector3(over.x, foot.y + 0.8, over.z)
		_rq.hit_from_inside = true
		var top := space.intersect_ray(_rq)
		if not top.is_empty() and (top["normal"] as Vector3).y > 0.7:
			var roof: Vector3 = (top["position"] as Vector3) + Vector3(0.0, 0.06, 0.0)
			if _fits(space, roof + mid):
				return {"pos": roof, "ground": true, "dir": h}
		var up := _sweep(space, start + mid, Vector3.UP * WALL_UP) * WALL_UP
		if up > way:
			return {"pos": start + Vector3.UP * maxf(up - 0.2, 0.0), "ground": false, "dir": h, "up": true}
	if fly or dir.y > 0.16:
		return {"pos": out, "ground": false, "dir": dir}
	# down to the street, the roof or the car under the far end
	_sq.collision_mask = Game.L_WORLD | Game.L_VEHICLE
	var high := out
	if not _fits(space, out + mid):
		high = out + Vector3(0.0, 2.2, 0.0)
	var drop := LIFT + 1.2 + (high.y - out.y) if p.is_on_floor() else 1.5
	var fall := _sweep(space, high + mid, Vector3.DOWN * drop)
	if fall < 0.999:
		return {"pos": high + Vector3.DOWN * maxf(drop * fall - 0.02, 0.0), "ground": true, "dir": dir}
	return {"pos": out if p.is_on_floor() else out - Vector3(0.0, LIFT, 0.0), "ground": false, "dir": dir}


func _sweep(space: PhysicsDirectSpaceState3D, from: Vector3, motion: Vector3) -> float:
	_sq.transform = Transform3D(Basis.IDENTITY, from)
	_sq.motion = motion
	var r := space.cast_motion(_sq)
	return r[0] if r.size() > 0 else 1.0


func _fits(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	_sq.transform = Transform3D(Basis.IDENTITY, at)
	_sq.motion = Vector3.ZERO
	return space.intersect_shape(_sq, 1).is_empty()


## Goes now. False when he cannot (cooling down, dead, in a vehicle, out of energy).
func go(p: Player, wish := Vector3.ZERO) -> bool:
	if cd > 0.0 or p.is_dead() or p.get(&"vehicle") != null or not Game.is_playing():
		return false
	var cost := HeroPower.cost(COST) * SkillTree.cost_mult(&"teleport")
	if p.energy < cost:
		denied += 1
		_want = 0.0
		Game.say("NOT ENOUGH COHERENCE", 0.8)
		Haptics.play(&"denied")
		return false
	var t := target(p, wish)
	var to: Vector3 = t["pos"]
	if PlayerUtil.outside_city(to):
		return false
	var from := p.global_position
	var fly := p.snake.mode == SnakeTraversal.Mode.FLY
	var v := p.velocity
	p.energy -= cost
	cd = HeroPower.cd(CD)
	count += 1
	p.blink_to(to, fly)
	var dir: Vector3 = t["dir"]
	if not fly:
		var flat := Vector3(dir.x, 0.0, dir.z)
		var keep := maxf(Vector2(v.x, v.z).length(), KEEP_SPEED if wish.length() > 0.3 or not bool(t["ground"]) else 0.0)
		p.velocity = flat * minf(keep, 30.0)
		if not bool(t["ground"]):
			p.velocity.y = 5.5 if t.has("up") else clampf(dir.y * 12.0, -2.0, 8.0)
	_show(p, from, p.global_position)
	return true


## After an aimed (held) teleport: the speed and the flight go on.
func _after(p: Player, from: Vector3, v: Vector3, fly: bool) -> void:
	last_from = from
	last_to = p.global_position
	if fly:
		p.snake.resume_flight()
	elif Vector2(v.x, v.z).length() > 4.0:
		p.velocity = Vector3(v.x, 0.0, v.z).limit_length(16.0)
	blinked.emit(from, last_to)


func _show(p: Player, from: Vector3, to: Vector3) -> void:
	last_from = from
	last_to = to
	var up := Vector3(0.0, 1.0, 0.0)
	FX.tracer(from + up, to + up, Quantum.CYAN)
	FX.burst(from + up, Quantum.CYAN, 14 if Game.quality > 0 else 8, 6.0, 0.4, 0.0)
	FX.burst(to + up, Quantum.MAGENTA, 14 if Game.quality > 0 else 8, 6.0, 0.4, 0.0)
	FX.qvfx.teleport(from + up, to + up)
	var q := p.quantum as Quantum
	if q != null:
		q.quick_shock(from + up, to + up)
	p.camera_rig.blink_ease(from, to)
	p.invuln = maxf(p.invuln, 0.15)
	Haptics.play(&"teleport")
	Sfx.play(&"blink", -3.0, randf_range(1.05, 1.2))
	blinked.emit(from, to)
