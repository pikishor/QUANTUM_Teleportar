class_name HapticSense
extends Node
## Wave 150: feels the hero's state and turns it into vibration (Haptics): the snakes' events (swing catch and release, zip, flight, boost, slam), wall-run, and what he drives or rides:
## engine by throttle and revs, every gear change, skids, nitro, rotor, tank tracks, rails. A child of the Player. It only reads; nothing in the game depends on it.

const SNAKE := {&"swing_attach": [&"swing_catch", 1.0], &"swing_release": [&"swing_release", 1.0], &"zip": [&"zip", 1.0], &"zip_land": [&"land", 0.8], &"climb": [&"climb", 1.0],
	&"mantle": [&"land", 0.5], &"leap": [&"jump", 1.2], &"flight": [&"fly_start", 1.0], &"boost": [&"fly_boost", 1.0], &"roll": [&"double_jump", 1.0], &"crash": [&"land_hard", 1.0],
	&"land": [&"land", 0.8], &"double_jump": [&"double_jump", 1.0], &"super_jump": [&"super_jump", 1.0], &"roll_land": [&"land_hard", 0.7], &"jam": [&"heavy_hurt", 0.9],
	&"whiff": [&"denied", 1.0], &"zip_haul": [&"zip", 1.0]}
const STEP := 0.05

var _t := 0.0
var _p: Player
var _snake: SnakeTraversal
var _veh: Object = null
var _gear := 1
var _wall_t := 0.0
var _slamming := false
var _bursts := 0
var _air := 0.0


func _ready() -> void:
	_p = get_parent() as Player


func _on_snake(id: StringName) -> void:
	var r: Variant = SNAKE.get(id)
	if r != null:
		Haptics.play(r[0], float(r[1]))


func _physics_process(dt: float) -> void:
	if _p == null or not Game.is_playing() or _p.is_dead():
		return
	if _p.snake != _snake and _p.snake != null:
		_snake = _p.snake
		if not _snake.event.is_connected(_on_snake):
			_snake.event.connect(_on_snake)
	_t += dt
	if _t < STEP:
		return
	var step := _t
	_t = 0.0
	var v: Variant = _p.get(&"vehicle")
	if v != null and is_instance_valid(v):
		_drive(v as Vehicle)
		return
	_veh = null
	_foot(step)


func _foot(step: float) -> void:
	var vb := _p.verbs
	if vb != null:
		if vb.slamming and not _slamming:
			Haptics.play(&"slam_dive")
		_slamming = vb.slamming
		if vb.bursts != _bursts:
			if vb.bursts > _bursts:
				Haptics.play(&"fly_boost", 0.8)
			_bursts = vb.bursts
		if vb.wall_running:
			_wall_t -= step
			if _wall_t <= 0.0:                               # a footfall on the wall, left and right
				_wall_t = 0.16
				Haptics.play(&"wall_run")
		else:
			_wall_t = 0.0
	if _snake != null and _snake.mode == SnakeTraversal.Mode.FLY:
		Haptics.hum(&"wind", clampf(_p.velocity.length() / 45.0, 0.0, 1.0))
	elif RailWorld.instance != null and _p.is_on_floor() and RailWorld.instance.riding(_p.global_position):
		Haptics.hum(&"train_rails", 0.8)
	else:
		var k := train_near(_p.global_position)
		if k > 0.02:                                         # a train goes by: the ground shakes
			Haptics.hum(&"train_pass", k)
		elif FireFx.heat_at(_p.global_position) > 0.05:      # standing at a fire
			Haptics.hum(&"fire", FireFx.heat_at(_p.global_position))


## How strongly a passing train shakes the ground at `p`: 0 beyond 16 m or when it stands.
static func train_near(p: Vector3) -> float:
	if RailWorld.instance == null:
		return 0.0
	var best := 0.0
	for t in RailWorld.instance.trains:
		if not t.active or t.speed() < 2.0:
			continue
		for c: Dictionary in t.cars:
			var d := (c["root"] as Node3D).global_position.distance_to(p) - float(c["len"]) * 0.4
			best = maxf(best, clampf(1.0 - d / 16.0, 0.0, 1.0) * clampf(t.speed() / 15.0, 0.3, 1.0))
	return best


func _drive(v: Vehicle) -> void:
	if v == null:
		return
	if v != _veh:
		_veh = v
		_gear = v.gear
		Haptics.play(&"engine_start")
		return
	var speed := absf(v.speed)
	var thr := maxf(Input.get_action_strength(&"move_forward"), Input.get_action_strength(&"jump") if v.cls in [&"heli", &"plane"] else 0.0)
	match v.cls:
		&"heli":
			Haptics.hum(&"heli_rotor", 0.45 + 0.55 * thr)
		&"plane":
			Haptics.hum(&"plane_engine", clampf(0.25 + speed / 120.0 + 0.3 * thr, 0.0, 1.0))
		&"tank":
			if speed > 0.6:
				Haptics.hum(&"tank_tracks", clampf(speed / 12.0, 0.3, 1.0))
		&"boat":
			if speed > 1.0 or thr > 0.1:
				Haptics.hum(&"boat_engine", clampf(0.2 + speed / 30.0, 0.0, 1.0))
		_:
			if v.gear != _gear:
				if v.gear > 1 and speed > 2.0:
					Haptics.play(&"gear", 0.8 if v.gear < _gear else 1.0)
				_gear = v.gear
				Haptics.hum_fresh(&"car_engine")
				Haptics.hum_fresh(&"bike_engine")
			if v.boosting:
				Haptics.hum(&"nitro", 1.0)
			elif v.skid > 0.35 and speed > 4.0:
				Haptics.hum(&"skid", clampf(v.skid, 0.0, 1.0))
			elif thr > 0.1 or speed > 6.0:
				Haptics.hum(&"bike_engine" if v.cls == &"bike" else &"car_engine", clampf(v.rpm * (0.45 + 0.55 * thr), 0.05, 1.0))
