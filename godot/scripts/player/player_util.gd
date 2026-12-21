class_name PlayerUtil
extends RefCounted
## Small allocation-free math helpers shared by the player scripts (ported from src/util.js).


## Frame-rate independent exponential approach: a moves toward b with rate k (1/s).
static func damp(a: float, b: float, k: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-k * dt))


## Same for angles (radians), taking the shortest way round.
static func damp_angle(a: float, b: float, k: float, dt: float) -> float:
	return a + angle_difference(a, b) * (1.0 - exp(-k * dt))


## Critically damped spring, exact solution (stable for any dt). state = (value, velocity); returns the new state.
## omega is the natural frequency in rad/s: the spring settles in roughly 4 / omega seconds, without overshoot.
static func spring(state: Vector2, target: float, omega: float, dt: float) -> Vector2:
	var x := state.x - target
	var c := state.y + omega * x
	var e := exp(-omega * dt)
	return Vector2(target + (x + c * dt) * e, (state.y - omega * c * dt) * e)


## Ray (origin o, unit direction d) against a sphere: distance along the ray, or INF.
## Starting inside the sphere returns the exit point, like the prototype.
static func ray_sphere(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var oc := o - c
	var b := oc.dot(d)
	var k := oc.dot(oc) - r * r
	var disc := b * b - k
	if disc < 0.0:
		return INF
	var s := sqrt(disc)
	var t := -b - s
	if t > 0.0:
		return t
	var t2 := -b + s
	return t2 if t2 > 0.0 else INF


## Yaw (radians, forward = (-sin yaw, 0, -cos yaw), i.e. Node3D.rotation.y) of a world-space forward vector.
static func yaw_of(forward: Vector3) -> float:
	return atan2(-forward.x, -forward.z)


## Yaw and pitch (x = yaw, y = pitch; positive pitch looks up) of a world-space direction.
static func yaw_pitch_of(dir: Vector3) -> Vector2:
	var d := dir.normalized()
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.y, -1.0, 1.0)))


## Unit forward vector of a yaw / pitch pair (inverse of yaw_pitch_of).
static func forward_of(yaw: float, pitch: float) -> Vector3:
	var cp := cos(pitch)
	return Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp)


## Smooth, cheap pseudo noise in -1..1 (two sines), for camera shake and sway. No allocations.
static func wobble(t: float, f1: float, f2: float, seed_offset: float) -> float:
	return sin(t * f1 + seed_offset) * 0.6 + sin(t * f2 + seed_offset * 2.7 + 1.9) * 0.4


## Seconds since engine start, the time base of Player.last_hit_time and friends.
static func now() -> float:
	return Time.get_ticks_msec() * 0.001


## --- valid ground for teleports --------------------------------------------------------------------------------------------------------
## The playable world is |x|, |z| <= CityLayout.PLAY_HALF (the invisible walls at the edge of the 6 km terrain world; the city square inside it is |x|, |z| <= CityLayout.WALK). A blink or any other teleport must land on valid ground inside it:
## `safe_spot` clamps the XZ, drops the point onto the floor or roof below it (physics ray on the world layer, else the city's ground_height) and moves a point that is
## inside a building volume out to the nearest street. `outside_city` is the rescue test (outside the walls, below the floor, not a number).
const SAFE_MARGIN := 3.0
const MAX_AIR := 60.0


static func outside_city(p: Vector3) -> bool:
	if InteriorSpace.contains(p):            # inside a generated interior (scripts/interiors/), far from the street map by design
		return false
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) or absf(p.x) > CityLayout.PLAY_HALF + 1.0 or absf(p.z) > CityLayout.PLAY_HALF + 1.0:
		return true
	if absf(p.x) <= CityLayout.WALK and absf(p.z) <= CityLayout.WALK:
		return p.y < -6.0                          # under the city floor
	return p.y < TerrainHeight.height_at(p.x, p.z) - 60.0      # outside the city: far below the terrain (the sea floor is up to 50 m down)


## The street point nearest to p (y = 0): p's x or z snapped onto the nearest road centre line, whichever is closer.
static func nearest_street(p: Vector3) -> Vector3:
	var ox := CityLayout.road_offset(p.x)
	var oz := CityLayout.road_offset(p.z)
	var q := Vector3(p.x - ox, 0.0, p.z) if absf(ox) <= absf(oz) else Vector3(p.x, 0.0, p.z - oz)
	q.x = clampf(q.x, -CityLayout.HALF, CityLayout.HALF)
	q.z = clampf(q.z, -CityLayout.HALF, CityLayout.HALF)
	return q


## `p` made valid (see above). `world` is the City (Game.world) or null (then only the clamp and the floor of y = 0 apply). `space` (optional) is a physics space for the floor ray.
static func safe_spot(p: Vector3, world: Node = null, space: PhysicsDirectSpaceState3D = null) -> Vector3:
	var q := p
	if not (is_finite(q.x) and is_finite(q.y) and is_finite(q.z)):
		return Game.SPAWN
	if InteriorSpace.contains(q):            # a point inside the interior is valid as it is (the city clamp would throw it to the street map)
		return q
	var lim := CityLayout.PLAY_HALF - SAFE_MARGIN
	var clamped := absf(q.x) > lim or absf(q.z) > lim
	q.x = clampf(q.x, -lim, lim)
	q.z = clampf(q.z, -lim, lim)
	if world != null and world.has_method(&"is_inside_building") and q.y >= 0.0 and world.call(&"is_inside_building", Vector3(q.x, maxf(q.y + 0.4, 0.05), q.z)):
		q = nearest_street(q)
		clamped = true
	var floor_y := 0.0
	var outside := absf(q.x) > CityLayout.WALK or absf(q.z) > CityLayout.WALK
	var terrain_y := TerrainHeight.height_at(q.x, q.z) if outside else 0.0
	if space != null:
		var rq := PhysicsRayQueryParameters3D.create(Vector3(q.x, maxf(q.y, terrain_y) + 2.0, q.z), Vector3(q.x, minf(-20.0, terrain_y - 20.0), q.z), Game.L_WORLD)
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			floor_y = (hit["position"] as Vector3).y
	if outside:
		floor_y = terrain_y                                      # the terrain is the floor there (its colliders may not be built yet)
	elif world != null and world.has_method(&"ground_height") and (space == null or floor_y == 0.0):
		floor_y = maxf(floor_y, float(world.call(&"ground_height", q.x, q.z, maxf(q.y, 0.0) + 0.5)))
	if clamped or q.y < floor_y - 0.5 or q.y < (-1.0 if not outside else terrain_y - 0.5):
		q.y = floor_y
	q.y = minf(q.y, floor_y + MAX_AIR)                        # a blink into the sky ends a few metres up at most, never 900 m in the air
	return q


# ---- wave 146: never pinched (found by the 60-minute first hour: the hero stepped out of a car into a 0.7 m slot between a tower wall and a kerb prop and could not move again) ----
const PINCH_DIRS := 8
const PINCH_PROBE := 0.3             ## metres a free hero can be moved in at least one direction
const PINCH_RINGS: Array[float] = [0.9, 1.5, 2.2, 3.0, 4.0]


## How many of the 8 compass directions the body could move PINCH_PROBE metres in from `at` (its own shape, its own mask).
static func free_dirs(body: CharacterBody3D, at: Vector3) -> int:
	var n := 0
	var tf := Transform3D(body.global_transform.basis, at)
	for k in PINCH_DIRS:
		var a := TAU * float(k) / float(PINCH_DIRS)
		if not body.test_move(tf, Vector3(sin(a), 0.0, cos(a)) * PINCH_PROBE):
			n += 1
	return n


## True when the body is held from every side: no direction it could move in.
static func pinched(body: CharacterBody3D) -> bool:
	return body.is_inside_tree() and free_dirs(body, body.global_position) == 0


## The nearest spot a pinched body can be put: in a direction a ray from its chest finds open (never through a wall), on a floor, where it can move in three directions or
## more. Vector3.INF when there is none within 4 m.
static func pinch_exit(body: CharacterBody3D) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var pos := body.global_position
	var chest := pos + Vector3(0.0, 0.9, 0.0)
	for r: float in PINCH_RINGS:
		for k in PINCH_DIRS:
			var a := TAU * float(k) / float(PINCH_DIRS)
			var dir := Vector3(sin(a), 0.0, cos(a))
			var rq := PhysicsRayQueryParameters3D.create(chest, chest + dir * (r + 0.45), Game.L_WORLD)
			if not space.intersect_ray(rq).is_empty():
				continue
			var c := pos + dir * r
			var fq := PhysicsRayQueryParameters3D.create(c + Vector3(0.0, 1.0, 0.0), c + Vector3(0.0, -3.0, 0.0), Game.L_WORLD)
			var fl := space.intersect_ray(fq)
			if fl.is_empty():
				continue
			c.y = (fl["position"] as Vector3).y + 0.05
			if free_dirs(body, c) >= 3:
				return c
	return Vector3.INF
