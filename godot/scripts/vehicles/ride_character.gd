extends RefCounted
## w149-play: EACH CLASS OF VEHICLE HANDLES LIKE ITSELF, and it is seen from the chase camera (preloaded by Vehicle, VehicleCraft, VehicleWeapons as RideCharacter).
##   tank        rolls OVER the cars, street trees and news boxes in its way: the cars are pressed flat, it keeps its speed, and they blow up behind it. The main gun shoves the hull back (RECOIL m/s) and rocks it.
##   helicopter  throttle tips the nose hard down, stick back is a flare with the nose up, and it lies over into a turn
##   plane       banks steeply once it is clear of the ground
##   cars        the body leans by its height: a bus or a van sways, a sports car stays flat; the nitro lifts the nose
## Only the tank's two are physics; the rest is the attitude of the model (the flight and the tyres are the same, so nothing got harder to steer). W149P_OLD=1: none of it.

static var on := OS.get_environment("W149P_OLD") != "1"

const CRUSH_SPEED := 2.2                 ## m/s from which the tank climbs a car instead of shoving it
const CRUSH_MASS := 3000.0               ## kg: heavier (a bus, a truck) is shoved aside as before
const CRUSH_FLAT := 0.34                 ## share of its height a crushed car keeps
const CRUSH_FUSE := 1.1                  ## s until it blows up (the tank is past it)
const RECOIL := 2.4                      ## m/s
const DIP := 0.34                        ## rad the helicopter's nose goes further down under full throttle, FLARE up with the stick back
const FLARE := 0.46
const HELI_LEAN := 0.65
const PLANE_BANK := 0.6                  ## share of the bank added to the model (49 degrees become 78); the view banks as before (a steeper view showed 12k more triangles of city on LOW)
const NITRO_LIFT := 0.045

static var crushed := 0                  ## cars pressed flat (tests)
static var recoils := 0


# --- tank -----------------------------------------------------------------------------------------------------------------------------------

## Before the tank moves: every light car its hull reaches this tick is pressed flat and stops being an obstacle.
static func tank_step(v: Vehicle) -> void:
	if not on or not v.driver_is_player or v.vel.length() < CRUSH_SPEED or bool(v.spec.get("wheeled", false)):
		return
	var mgr := v.manager as VehicleManager
	if mgr == null:
		return
	if Engine.get_physics_frames() % 4 == 0 and ParkedCars.instance != null:
		ParkedCars.instance.crush_touching(v, 0.15)                     # the kerb cars just ahead become real ones before the hull is stopped by their static bodies
	var way := v.vel.normalized()
	var pos := v.global_position + v.vel * 0.05
	var f := v.forward()
	if StreetDetail.instance != null:                                   # and the street trees, news boxes and bins: a sapling is no wall for a tank
		for at: Vector3 in StreetDetail.instance.fell(v.global_position + v.vel * 0.12, f, float(v.spec["len"]) * 0.5, float(v.spec["wid"]) * 0.5):
			FX.burst(at + Vector3(0.0, 1.2, 0.0), Color(0.3, 0.5, 0.2), 12, 5.0, 0.3, 8.0, 0.4)
			Sfx.crash_at(at, 0.5, &"car", true)
			v._heave_v += 0.4
			v.vel *= 0.98
	for c: Vehicle in mgr.list.duplicate():
		if c == v or not is_instance_valid(c) or not can_crush(mgr, c):
			continue
		var d := c.global_position - v.global_position
		if absf(d.y) > 1.6 or Vector2(d.x, d.z).length_squared() > 100.0 or d.dot(way) < 0.0:
			continue
		var cf := c.forward()
		if TrafficField.obb_depth(pos.x, pos.z, f.x, f.z, float(v.spec["len"]) * 0.5 + 0.1, float(v.spec["wid"]) * 0.5, c.global_position.x, c.global_position.z, cf.x, cf.z,
				float(c.spec["len"]) * 0.5, float(c.spec["wid"]) * 0.5) > 0.0:
			crush(v, c)


## A light street vehicle that belongs to nobody: never the hero's own cars, a mission's car or an armoured one.
static func can_crush(mgr: VehicleManager, c: Vehicle) -> bool:
	return c.active and not c.dead and c.craft == null and not c.has_meta(&"flat") and VehicleSpecs.mass_of(c.kind) <= CRUSH_MASS and not c.garage_car and not c.is_starter \
			and not c.driver_is_player and not c.scripted and not c.has_meta(&"tank_puppet") and not c.has_meta(&"tank_target") and not c.has_meta(&"called") and not c.has_meta(&"hold") and not mgr.keeps(c)


static func crush(v: Vehicle, c: Vehicle) -> void:
	crushed += 1
	c.set_meta(&"flat", c.visual.model.scale.y)
	c.collision_layer = 0
	c.ai = false
	c.chasing = false
	c.path_road = -1
	c.resume_t = -1.0
	c.vel = Vector3.ZERO
	c.speed = 0.0
	c.yaw_rate = 0.0
	c.fuse = CRUSH_FUSE
	c.visual.crack_glass(1.0, Vector3(0.0, 1.0, 0.0))
	c.create_tween().tween_property(c.visual.model, "scale:y", c.visual.model.scale.y * CRUSH_FLAT, 0.14)
	var at := c.global_position + Vector3(0.0, 0.7, 0.0)
	Spectacle.shatter(at, v.forward(), Color(0.75, 0.95, 1.0), true, c.global_position.y)
	Spectacle.ring(c.global_position + Vector3(0.0, 0.2, 0.0), 6.0, Color(1.0, 0.75, 0.4), 0.45)
	v.vel *= 0.94
	v._heave_v += 1.0                                             # the hull climbs it and drops off
	v._pitch_v += 1.1
	Sfx.crash_at(at, 1.0, &"car", true)
	FX.shake(0.5)
	GameFeel.fire(&"heavy_crash")
	Game.say("CRUSHED", 0.9)


## A recycled car is whole again (Vehicle.activate).
static func restore(c: Vehicle) -> void:
	if c.has_meta(&"flat"):
		c.visual.model.scale.y = float(c.get_meta(&"flat"))
		c.remove_meta(&"flat")


const WALL_SHALLOW := 0.45               ## how much of the nose may point into a wall (0.45: 27 degrees) for the hull to be turned along it
const WALL_TURN := 1.2                   ## rad/s
const WALL_OFF := 0.14                   ## ... to a heading this much off the wall (8 degrees): back towards the road, past the next corner that juts out
const BIKE_STEEP := 0.93                 ## a bike is turned along the wall up to 68 degrees into it: held into one at 60 degrees it ground along at walking pace for seconds


## The stick is straight and the hull has just scraped a wall at a shallow angle: it is turned along the wall and a little off it. Held into it, the tank lost a fortieth of its speed every tick and
## crawled along the wall at 10 km/h (seen when the sapling that used to stop it and start a back-out was rolled over instead: test_w140_drive #4).
static func along_wall(v: Vehicle, dt: float, steep := WALL_SHALLOW) -> void:
	if not on or not v.driver_is_player or v._world_touch > 0.0:
		return
	var n := Vector3(v._wall_n.x, 0.0, v._wall_n.z)
	if n.length_squared() < 0.25:
		return                                                  # the ground or a kerb's top, no wall
	n = n.normalized()
	var f := v.forward()
	var into := -f.dot(n)
	if into <= 0.0 or into > steep:
		return
	var t := (f + n * (into + WALL_OFF)).normalized()
	v.heading = rotate_toward(v.heading, atan2(-t.x, -t.z), WALL_TURN * dt)


## The main gun goes off along `dir`: the hull is thrown back along its tracks and rocks away from the shot.
static func recoil(v: Vehicle, dir: Vector3) -> void:
	if not on:
		return
	recoils += 1
	var f := v.forward()
	var along := dir.dot(f)
	v.vel -= f * RECOIL * along
	v.speed = v.vel.dot(f)
	v._pitch_v += 1.0 * along
	v._roll_v -= 0.9 * dir.dot(v.right())


# --- the attitude of the model ------------------------------------------------------------------------------------------------------------------

## The model's extra pitch and roll of an aircraft (added to the flight's own), eased.
static func air_attitude(v: Vehicle, dt: float) -> Vector2:
	var c := v.craft
	if not on:
		return Vector2.ZERO
	var clear := clampf((c.agl - 2.0) / 8.0, 0.0, 1.0) if c.airborne else 0.0       # near the ground it stands as before: no blade or wing tip in the street
	var want := Vector2.ZERO
	if v.cls == &"heli":
		var share := clampf(absf(v.speed) / maxf(float(v.spec["max"]), 1.0), 0.0, 1.0)
		if c.thr_in > 0.05:
			want.x = -DIP * c.thr_in * (1.0 - 0.5 * share)
		elif c.thr_in < -0.05:
			want.x = FLARE * -c.thr_in * (0.45 + 0.55 * share)
		want.y = c.roll * HELI_LEAN
	else:
		clear = clampf((c.agl - 8.0) / 14.0, 0.0, 1.0) if c.airborne else 0.0
		want.y = c.roll * PLANE_BANK
	var att: Vector2 = c.show
	att = att.lerp(want * clear, 1.0 - exp(-4.5 * dt))
	c.show = att
	return att


## How much a car's body sways: by its height against a saloon's (1.45 m). The saloon itself is unchanged.
static func sway(v: Vehicle) -> float:
	if not on:
		return 1.0
	var h := float(v.spec["hgt"])
	return clampf(1.0 + (h - 1.45) * 0.55, 0.75, 1.45) if absf(h - 1.45) > 0.08 else 1.0


static func nose_lift(v: Vehicle) -> float:
	return NITRO_LIFT if on and v.boosting else 0.0
