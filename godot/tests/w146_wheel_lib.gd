extends RefCounted
## WAVE 146 the finger driver of the first hour (tests/test_w146_first_hour.gd) and of tests/test_w146_finger_drive.gd: GAS held by one finger, the left thumb steers along the
## street route to a goal, the GAS is lifted for a corner taken too fast, and a car that stands against something is backed off on the stick. Touch events only.

const GAS_FINGER := 5
const CORNER_SPEED := 9.0              ## m/s: above this the GAS is lifted while the corner is more than CORNER_ERR to the side
const CORNER_ERR := 0.45


## + = `at` is to the left of the car's nose (the heading grows to the left).
static func err_to(car: Vehicle, at: Vector3) -> float:
	return wrapf(atan2(-(at.x - car.global_position.x), -(at.z - car.global_position.z)) - car.heading, -PI, PI)


## The next point of the street route from the car to `goal` that is more than `skip` m ahead.
static func corner(car: Vehicle, goal: Vector3, skip := 14.0) -> Vector3:
	var p := car.global_position
	if Vector2(goal.x - p.x, goal.z - p.z).length() < 30.0:
		return goal
	var pts := CampaignSteps.street_route(p, goal)
	for i in range(1, pts.size()):
		if Vector2(pts[i].x - p.x, pts[i].z - p.z).length() > skip:
			return pts[i]
	return goal


## Drives while `go_on.call()` holds and the hero sits in a car, at most `limit` seconds of `clock.call()`. `goal_fn.call()` = where to (asked every step);
## `wait.call(s)` waits s game seconds. Returns {dist (m), why (what ended it), backs (times it backed off), hp (hull left, 0..1), seated}.
static func drive(fg, player: Player, goal_fn: Callable, go_on: Callable, clock: Callable, wait: Callable, limit: float) -> Dictionary:
	var t0: float = clock.call()
	var dist := 0.0
	var backs := 0
	var stuck := 0.0
	var why := "time"
	var car := player.vehicle as Vehicle
	if car == null:
		return {"dist": 0.0, "why": "not seated", "backs": 0, "hp": 0.0, "seated": false}
	var last := car.global_position
	var hp_f := 1.0
	fg.press(GAS_FINGER, &"move_forward")
	while clock.call() - t0 < limit:
		if not go_on.call():
			why = "done"
			break
		if Game.state != &"play":
			why = "state %s" % Game.state
			break
		if player.vehicle == null or not is_instance_valid(car) or player.vehicle != car:
			why = "out of the car (hull %.0f %% at the last look, car %s)" % [hp_f * 100.0, "wrecked" if (not is_instance_valid(car) or car.dead or car.wreck) else "whole"]
			break
		hp_f = car.hp / maxf(car.max_hp, 1.0)
		var at := corner(car, goal_fn.call())
		var err := err_to(car, at)
		fg.stick(Vector2(clampf(-err * 1.6, -1.0, 1.0), 0.0) if absf(err) > 0.06 else Vector2.ZERO)
		var hot: bool = car.vel.length() > CORNER_SPEED and absf(err) > CORNER_ERR
		if hot and fg.held.has(GAS_FINGER):
			fg.up(GAS_FINGER)
		elif not hot and not fg.held.has(GAS_FINGER):
			fg.press(GAS_FINGER, &"move_forward")
		await wait.call(0.2)
		if not is_instance_valid(car):
			continue
		var d := Vector2(car.global_position.x - last.x, car.global_position.z - last.z).length()
		dist += d if d < 30.0 else 0.0
		last = car.global_position
		if car.vel.length() < 1.0 and clock.call() - t0 > 3.0:
			stuck += 0.2
			if stuck > 1.6:
				backs += 1
				fg.up(GAS_FINGER)
				fg.stick(Vector2(0.8 * (1.0 if err < 0.0 else -1.0), 0.9))
				await wait.call(1.4)
				fg.stick(Vector2.ZERO)
				fg.press(GAS_FINGER, &"move_forward")
				stuck = 0.0
		else:
			stuck = 0.0
	fg.up_all()
	return {"dist": dist, "why": why, "backs": backs, "hp": hp_f, "seated": player.vehicle != null}
