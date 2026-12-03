class_name AircraftFlight
extends RefCounted
## The flight models of the roster aircraft (wave 106): an ARCADE PLANE with a throttle lever, a pitch angle, a bank angle and a stall that recovers by itself, and an ARCADE HELICOPTER with a
## collective, a cyclic (nose-down in forward flight), a tail rotor, hover assist and a rotor wash. VehicleCraft hands `_plane` / `_heli` to `plane()` / `heli()` here; the body (collision, landing,
## damage, exit rules) stays in VehicleCraft._move_air. Every number that makes one aircraft differ from the next is a key of its VehicleSpecs entry ("max", "acc", "stall", "ceil", "climb", "agile").
##
## Controls (touch and keyboard share the actions, see touch_controls.gd): stick forward / back = throttle lever (plane) or forward speed (helicopter), stick left / right = bank and turn (plane) or yaw
## (helicopter), UP (`jump`) / DOWN (`crouch`) = nose up / down (plane) or collective up / down (helicopter), `fire` = guns, `aim` = rockets or missiles on the kinds that carry them.
##
## PLANE: V (the speed along the flight path, v.speed) is driven by the thrust of the lever, drag, and the climb (a climb costs speed, a dive gains it). Lift needs V above 0.75 x `stall`; below it the nose
## falls and the plane sinks, and the dive brings the speed back (stall-safe: no spin, no dead end). The pitch angle follows the stick with a limit that keeps the climb at or under `climb` m/s; the bank angle
## follows the stick and the turn comes from the bank (coordinated turn, a speed-sensitive rate). The last metres of a descent are a flare (the sink is capped by the height), so a landing never hurts unless
## the nose is down, the wings are banked or the speed of the descent is far over LAND_SAFE. On the ground the wheels steer, the brake is the stick back with the lever at zero.
## HELICOPTER: the rotor spools up in SPOOL_TIME; the collective sets the climb rate with a soft landing flare, no input holds the height (hover assist) and stops the drift; the cyclic tilts the nose down
## with the speed; the rotor throws dust and spray under the machine within 14 m of the ground.
## `info(v)` is what the flight HUD draws (speed, altitude, vertical speed, attitude, throttle, stall, landing guide).

const G := 9.8
## w120-sky: "fly anywhere". The highest peak is 559 m (x -200, z -2950); the old ceilings (heli 280 m, plane 420 m absolute) stopped a plane under it, and the
## vehicle rescue put a helicopter more than ceil + 30 m above the ground back on it (a forced landing). false = the old behaviour (W120_OLD=1, for the test's fail-first run).
static var sky_fix := OS.get_environment("W120_OLD") != "1"
const OLD_CEIL := {&"heli": 280.0, &"plane": 420.0, &"gunship": 420.0, &"hauler": 380.0}
const EDGE_SOFT := 260.0                    ## metres inside PLAY_HALF where an aircraft starts to turn back toward the middle (soft, no wall)


## The flight ceiling of a craft (absolute y): its spec, or the old table under W120_OLD=1.
static func ceil_of(v: Vehicle) -> float:
	var c := float(v.spec.get("ceil", 60.0))
	if not sky_fix and OLD_CEIL.has(v.kind):
		return OLD_CEIL[v.kind]
	return c


## w120-sky: the soft turn-back at the visible world edge. Past PLAY_HALF - EDGE_SOFT the heading eases toward the middle and the outward drift fades;
## nothing ever stops the craft dead (the old hard clamp in VehicleManager._sanity stays only as a last resort past PLAY_HALF).
static var edge_dt_fix := OS.get_environment("W121_EDGE_OLD") != "1"   ## w121-lifts switch: the edge damping by the second


static func edge_turn(v: Vehicle, dt: float) -> void:
	if not sky_fix or v.craft == null or not (v.craft.airborne or v.cls == &"boat"):     # w120-critic: boats too (a boat ran full speed into the invisible wall at sea)
		return
	var gp := v.global_position
	var lim := CityLayout.PLAY_HALF - EDGE_SOFT
	var out := maxf(absf(gp.x), absf(gp.z)) - lim
	if out <= 0.0:
		return
	var k := clampf(out / (EDGE_SOFT - 40.0), 0.0, 1.0)
	var fwd := v.forward()
	var home := Vector3(-gp.x, 0.0, -gp.z).normalized()
	var side := fwd.cross(home).y
	if fwd.dot(home) < 0.95:
		v.heading += (1.0 if side >= 0.0 else -1.0) * (0.35 + 1.1 * k) * dt
	var flat0 := Vector2(v.vel.x, v.vel.z).length()
	for ax in [0, 2]:
		var pv: float = gp[ax]
		if absf(pv) > lim and signf(v.vel[ax]) == signf(pv):
			v.vel[ax] *= pow(maxf(1.0 - k, 0.0), dt * 60.0) if edge_dt_fix else 1.0 - k      # w121-lifts: per second, not per frame (the same as before at 60 fps; at 30 fps a boat kept 27 m/s, at 120 fps 4.5 m/s)
	if v.cls == &"plane" and flat0 > 0.1:                         # w120-critic: a plane keeps its airspeed (PlaneFlight reads it back after the move: the edge stalled it to 3 m/s and it fell); the outward part turns along the edge
		var f2 := Vector2(v.vel.x, v.vel.z)
		if f2.length() < 0.2 * flat0:
			f2 += Vector2(home.z, -home.x) * (1.0 if side >= 0.0 else -1.0) * flat0 * 0.2
		f2 = f2.normalized() * flat0
		v.vel.x = f2.x
		v.vel.z = f2.y
# --- plane ---
const LEVER_UP := 0.7                       ## throttle lever per second with the stick forward
const LEVER_DOWN := 1.2
const ROTATE_AT := 1.0                      ## share of the stall speed from which UP lifts the nose off the runway
const ROLL_MAX := 0.85                      ## rad of bank at full stick
const TURN_MAX := 1.05                      ## rad/s of heading change at full bank (agile 1)
const PITCH_DOWN := 0.55                    ## rad of nose-down at full DOWN
const SINK_STALL := 13.0                    ## m/s a plane with no lift at all sinks on top of the pitch
const WING_STRIKE_ROLL := 0.45              ## a touchdown with more bank than this scrapes a wing
const NOSE_DIVE := -0.32                    ## a touchdown with the nose lower than this (rad) is a crash landing
# --- helicopter ---
const HOVER_DAMP := 1.5                     ## 1/s drift damping with the sticks released (hover assist)
const WASH_RANGE := 15.0                    ## metres above the ground within which the rotor throws dust
# --- shared ---
const CRASH_SINK := 21.0                    ## a touchdown faster than this (m/s of sink) wrecks the craft
const CRASH_DAMAGE := 40.0                  ## hp per m/s of sink above LAND_SAFE in a crash landing (bad attitude)


## The per-craft flight state (VehicleCraft.State.air).
class Air extends RefCounted:
	var pitch := 0.0                        ## body / flight path pitch in rad (+ = nose up)
	var roll := 0.0                         ## model roll in rad (negative = right wing down, as Node3D.rotation.z)
	var thrust := 0.0                       ## 0..1 how hard the engines push (HUD, afterburner)
	var stalled := false
	var stall_time := 0.0                   ## seconds spent stalled (the HUD warns, a test reads it)
	var wash_t := 0.0
	var crashes := 0                        ## crash landings (tests)
	var wing_strikes := 0
	var vspeed := 0.0                       ## m/s, as measured last tick
	var rocket_cd := 0.0
	var guide_t := 0.0
	var guide: Dictionary = {}              ## the landing guide, refreshed a few times a second


static func air(c: VehicleCraft.State) -> Air:
	if c.air == null:
		c.air = Air.new()
	return c.air as Air


## The ground level under (x, z) for an aircraft: the city plateau is the node's rest height, outside it the finished terrain (with the airport apron, the pads and the runways carved in).
## w137 #10: over the sea, a river or a lake the floor is the WATER SURFACE (it was max(base_y, the bed): an invisible floor at y 0 over a sea at -2 m on which a helicopter
## settled and the pilot stepped out, and the bed of a lake under the water). Touching it is a ditching (VehicleCraft._ditch). W137V_OLD=1: the old floor.
static func ground_y_at(x: float, z: float, base_y: float) -> float:
	if absf(x) <= TerrainHeight.CITY_HALF and absf(z) <= TerrainHeight.CITY_HALF:
		return base_y
	if VehicleManager.W137:
		var w := water_under(x, z)
		if w != TerrainHeight.NO_WATER:
			return w
	return maxf(base_y, TerrainHeight.height_at(x, z))


## The water surface standing over (x, z) outside the city (NO_WATER over dry land and in the city).
static func water_under(x: float, z: float) -> float:
	if absf(x) <= TerrainHeight.CITY_HALF and absf(z) <= TerrainHeight.CITY_HALF:
		return TerrainHeight.NO_WATER
	var w := TerrainHeight.water_level_at(x, z)
	if w != TerrainHeight.NO_WATER and w > TerrainHeight.height_at(x, z) + 0.3:
		return w
	return TerrainHeight.NO_WATER


static func ground_y(v: Vehicle) -> float:
	return ground_y_at(v.global_position.x, v.global_position.z, v.base_y)


# --- plane --------------------------------------------------------------------------------------------------------------------------------

static func plane(v: Vehicle, dt: float, thr: float, steer: float, lift: float) -> void:
	var c := v.craft
	var A := air(c)
	var T := v.spec
	var vmax := float(T["max"])
	var stall := float(T["stall"])
	var agile := float(T.get("agile", 1.0))
	var climb := float(T.get("climb", 15.0))
	var acc := float(T["acc"])
	var jet := bool(T.get("jet", false))
	if thr > 0.05:
		c.lever = minf(1.0, c.lever + LEVER_UP * thr * dt)
	elif thr < -0.05:
		c.lever = maxf(0.0, c.lever + LEVER_DOWN * thr * dt)
	c.spool = lerpf(c.spool, 0.25 + 0.75 * c.lever, 1.0 - exp(-2.0 * dt))
	A.thrust = lerpf(A.thrust, c.lever, 1.0 - exp(-3.0 * dt))
	var V := maxf(v.speed, 0.0)
	var drag := 0.35 + V * V * (0.00028 if jet else 0.0004) * 11.0 / maxf(acc, 6.0)
	var thrust := acc * c.lever * (1.0 - clampf(V / vmax, 0.0, 1.3))
	var brake := not c.airborne and thr < -0.05 and c.lever < 0.05
	V += (thrust - drag - G * sin(A.pitch) * 0.5) * dt
	if not c.airborne:
		if c.lever < 0.05:                                          # idling on the wheels: rolling resistance, and the brake with the stick back
			V -= (1.2 + (float(T["brake"]) * 0.7 if brake else 0.0)) * dt
	V = maxf(V, 0.0)
	var L := clampf((V - stall * 0.75) / (stall * 0.25), 0.0, 1.0)
	var yaw_rate := 0.0
	if not c.airborne:
		c.vy = 0.0
		A.pitch = lerpf(A.pitch, 0.0, 1.0 - exp(-8.0 * dt))
		A.roll = lerpf(A.roll, 0.0, 1.0 - exp(-8.0 * dt))
		A.stalled = false
		yaw_rate = -steer * 0.85 * clampf(V / 6.0, 0.0, 1.0) / (1.0 + V / 60.0)
		if V > stall * ROTATE_AT and lift > 0.3:
			c.airborne = true
			c.vy = 2.5
			c.takeoffs += 1
			A.pitch = 0.06
	else:
		var lim_up := asin(clampf(climb / maxf(V, stall * 0.8), 0.05, 0.72))
		var pt := 0.0
		if lift > 0.0:
			pt = lift * lim_up
		elif lift < 0.0:
			pt = lift * PITCH_DOWN
		A.stalled = L < 0.85
		if A.stalled:
			A.stall_time += dt
			pt = minf(pt, -0.34 * (1.0 - L))                  # the nose falls and the dive brings the speed back
		else:
			A.stall_time = maxf(A.stall_time - dt * 2.0, 0.0)
		var agl := VehicleCraft.altitude(v)
		if pt < 0.0 and agl < 40.0:                                # the flare: the descent rate allowed shrinks with the height
			pt = maxf(pt, -asin(clampf(VehicleCraft._flare(agl, 5.0) / maxf(V, 1.0), 0.0, 0.9)))
		A.pitch = move_toward(A.pitch, pt, float(T.get("pitch", 1.0 + 1.5 * agile)) * dt)          # w126-planes: a kind may carry its own pitch rate (rad/s) and bank response ("roll", 1/s)
		c.vy = V * sin(A.pitch) - (1.0 - L) * SINK_STALL * 0.6
		var sink_cap := VehicleCraft._flare(agl, 5.0) if lift <= 0.0 and agl < 40.0 else 99.0
		if -c.vy > sink_cap and A.pitch < 0.0:                    # a steady stick near the ground never dives into it
			c.vy = -sink_cap
		if v.global_position.y > ceil_of(v) and c.vy > 0.0:
			c.vy = 0.0
		if settle_fix and lift <= 0.0 and c.lever < 0.2 and agl < 2.0:
			c.vy = minf(c.vy, -1.2)                                # w119-hud5: throttle back a metre over the street, DOWN let go: it settles on its wheels (it floated at 0.8 m, LAND FIRST, no brake)
		var rt := -steer * ROLL_MAX * (0.45 + 0.55 * L)
		A.roll = lerpf(A.roll, rt, 1.0 - exp(-float(T.get("roll", 3.2 * agile)) * dt))
		yaw_rate = sin(A.roll) / sin(ROLL_MAX) * TURN_MAX * sqrt(agile) * L / (1.0 + V / 260.0)
	v.heading += yaw_rate * dt
	var fwd := v.forward()
	var ch := cos(A.pitch)
	v.vel = fwd * V * ch
	v.speed = V
	v.slip = 0.0
	v.steer_in = steer
	v.braking = brake
	v.yaw_rate = yaw_rate
	var landings0 := c.landings
	VehicleCraft._move_air(v, dt)
	A.vspeed = c.vy
	if c.landings > landings0:
		_touchdown(v, A)
	if c.airborne:
		V = maxf(Vector2(v.vel.x, v.vel.z).length() / maxf(ch, 0.3), 0.0)         # a wall took some of the speed
		v.speed = V


static var settle_fix := true          ## w119-hud5: false = the wave 118 plane (it could float 0.8 m over the ground for ever with the throttle closed)


## A plane that touches down: the attitude decides what it costs (the sink speed itself was handled by VehicleCraft._move_air).
static func _touchdown(v: Vehicle, A: Air) -> void:
	var c := v.craft
	var sink := c.hard
	var bad := A.pitch < NOSE_DIVE or absf(A.roll) > WING_STRIKE_ROLL
	if A.pitch < NOSE_DIVE:
		A.crashes += 1
		v.damage(maxf(0.0, sink - VehicleCraft.LAND_SAFE * 0.5) * CRASH_DAMAGE * 0.6 + 40.0)
		_crash_fx(v)
	elif absf(A.roll) > WING_STRIKE_ROLL:
		A.wing_strikes += 1
		v.damage((absf(A.roll) - WING_STRIKE_ROLL) * 160.0 + sink * 3.0)
		_crash_fx(v)
	if sink > CRASH_SINK:
		A.crashes += 1
		v.damage(v.max_hp)
		_crash_fx(v)
	if not bad and sink <= VehicleCraft.LAND_SAFE:
		FX.burst(v.global_position + Vector3(0.0, 0.1, 0.0), Color(0.82, 0.82, 0.78, 0.6), 6, 3.0, 0.6, 1.0, 1.4)     # the tyres' puff of dust
	A.pitch = 0.0
	A.roll = 0.0


static func _crash_fx(v: Vehicle) -> void:
	FX.burst(v.global_position + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.7, 0.3), 14, 7.0, 0.5, 8.0, 0.5)
	Sfx.crash_at(v.global_position, 1.0, &"air", v.driver_is_player)     # the airframe folding, metal and glass (and the phone buzzes when it is the hero's)
	if v.driver_is_player:
		FX.shake(0.7)


# --- helicopter ---------------------------------------------------------------------------------------------------------------------------

static func heli(v: Vehicle, dt: float, thr: float, steer: float, lift: float) -> void:
	var c := v.craft
	var A := air(c)
	var T := v.spec
	var climb := float(T.get("climb", VehicleCraft.HELI_CLIMB))
	var agile := float(T.get("agile", 1.0))
	c.spool = move_toward(c.spool, 1.0, dt / VehicleCraft.SPOOL_TIME)
	var ready := c.spool >= VehicleCraft.SPOOL_READY
	var vmax := float(T["max"])
	var agl := VehicleCraft.altitude(v)
	var want := 0.0
	if ready:
		if lift > 0.0:
			want = lift * climb
			if sky_fix and v.global_position.y > ceil_of(v):
				want = 0.0                                             # w120-sky: the heli holds at its ceiling (900 m, well above the 559 m peak)
		elif lift < 0.0:
			want = -minf(VehicleCraft.HELI_DESCENT, VehicleCraft._flare(agl, 3.0)) * (-lift)     # the last metres are a soft flare: a landing never hurts
	elif c.airborne:
		want = -VehicleCraft.HELI_DESCENT * 1.6
	c.vy = move_toward(c.vy, want, (VehicleCraft.HELI_VERT_ACC if ready else 4.0) * dt)
	if not c.airborne:
		c.vy = maxf(c.vy, 0.0)
		if lift > 0.1 and ready:
			c.airborne = true
			c.takeoffs += 1
	var fwd := v.forward()
	var rgt := v.right()
	var vf := v.vel.dot(fwd)
	var vl := v.vel.dot(rgt)
	var cap := vmax if c.airborne else VehicleCraft.HELI_GROUND_SPEED
	var sticks := absf(thr) > 0.05 or absf(steer) > 0.05
	if ready and thr > 0.05:
		vf += float(T["acc"]) * thr * (1.0 - maxf(vf, 0.0) / cap) * dt
	elif ready and thr < -0.05:
		vf += float(T["acc"]) * 0.8 * thr * dt
	else:
		vf *= exp(-((HOVER_DAMP if sticks == false else 0.7) if c.airborne else 3.0) * dt)      # hover assist: sticks released = the drift is stopped
	vf = clampf(vf, -cap * 0.3, cap)
	vl *= exp(-float(T["grip"]) * 1.4 * dt)
	var yaw := 0.0
	if ready:
		var torque := clampf(c.spool, 0.0, 1.0)
		yaw = steer * VehicleCraft.HELI_YAW * agile * (1.0 if c.airborne else 0.5) / (1.0 + absf(vf) / 70.0) * torque
		v.heading -= yaw * dt
	fwd = v.forward()
	rgt = v.right()
	v.vel = fwd * vf + rgt * vl
	v.speed = vf
	v.slip = vl
	v.steer_in = steer
	v.braking = false
	v.yaw_rate = -yaw
	A.thrust = clampf(0.4 + 0.6 * absf(thr), 0.0, 1.0) if c.airborne else 0.0
	# the attitude: the nose goes down with the speed (the cyclic), the machine leans into a turn
	var tp := -clampf(vf / vmax, -0.3, 1.0) * 0.24 + clampf(c.vy * 0.004, -0.04, 0.04)
	A.pitch = lerpf(A.pitch, tp, 1.0 - exp(-4.0 * dt))
	var tr := clampf(-yaw * 0.22 - vl * 0.012, -0.4, 0.4) * (1.0 if c.airborne else 0.0)
	A.roll = lerpf(A.roll, tr, 1.0 - exp(-4.0 * dt))
	var landings0 := c.landings
	VehicleCraft._move_air(v, dt)
	A.vspeed = c.vy
	if c.landings > landings0:
		A.pitch = 0.0
		A.roll = 0.0
	_wash(v, A, dt, agl)


## The rotor wash: dust (or spray over water) thrown out under a machine low over the ground, only close to the player.
static func _wash(v: Vehicle, A: Air, dt: float, agl: float) -> void:
	A.wash_t -= dt
	if A.wash_t > 0.0 or v.craft.spool < 0.55 or agl > WASH_RANGE:
		return
	if not (v.driver_is_player or v._dist < 80.0):
		return
	if not MachAnim.old:                                              # w129-machanim: the wash blows outwards from under the disc (pooled puffs, ground kind)
		MachAnim.wash(v, dt, agl, WASH_RANGE)
		return
	A.wash_t = 0.11
	var k := 1.0 - agl / WASH_RANGE
	var p := v.global_position
	var gy := ground_y(v)
	var water := TerrainHeight.water_level_at(p.x, p.z) != TerrainHeight.NO_WATER and (absf(p.x) > TerrainHeight.CITY_HALF or absf(p.z) > TerrainHeight.CITY_HALF)
	var col := Color(0.86, 0.94, 1.0, 0.5) if water else Color(0.74, 0.68, 0.56, 0.45)
	var r := float(v.spec.get("rotor_r", 3.6)) * 0.8
	for i in 2:
		var a := randf() * TAU
		var q := Vector3(p.x + cos(a) * r, (TerrainHeight.water_level_at(p.x, p.z) if water else gy) + 0.2, p.z + sin(a) * r)
		FX.burst(q, col, 2, 3.0 + 6.0 * k, 0.9, 0.5, 1.6 + k)
	if water and FX.marks != null:
		FX.marks.ripple(Vector3(p.x, TerrainHeight.water_level_at(p.x, p.z), p.z), 2.0 + r * 0.3)


# --- what the HUD shows ------------------------------------------------------------------------------------------------------------------

## The flight data of an aircraft for the HUD and the tests: speed (m/s), altitude above the ground and above the sea, vertical speed, heading (rad), pitch, roll, throttle, thrust, stall warning, the
## landing guide (Airport.guide, refreshed 4 times a second) and a plain next-step line.
static func info(v: Vehicle) -> Dictionary:
	var c := v.craft
	var A := air(c)
	var T := v.spec
	var d := {}
	d["speed"] = v.speed
	d["agl"] = VehicleCraft.altitude(v)
	d["alt"] = v.global_position.y
	d["vspeed"] = A.vspeed
	d["heading"] = v.heading
	d["pitch"] = A.pitch
	d["roll"] = A.roll
	d["throttle"] = c.lever if v.cls == &"plane" else clampf(absf(v.speed) / maxf(float(T["max"]), 1.0), 0.0, 1.0)
	d["spool"] = c.spool
	d["airborne"] = c.airborne
	d["stalled"] = A.stalled and c.airborne
	d["stall_speed"] = float(T.get("stall", 0.0))
	d["plane"] = v.cls == &"plane"
	d["guide"] = A.guide
	d["hint"] = hint(v, A)
	return d


## The next thing to do, in plain words.
static func hint(v: Vehicle, A: Air) -> String:
	var c := v.craft
	if v.cls == &"plane":
		var stall := float(v.spec["stall"])
		if A.stalled and c.airborne:
			return "TOO SLOW: NOSE DOWN AND THROTTLE UP"
		if not c.airborne:
			if c.lever < 0.3 and v.speed < 3.0:
				return "STICK UP FOR THROTTLE"
			if v.speed < stall * ROTATE_AT:
				return "SPEED UP"
			return "HOLD UP TO TAKE OFF"
		if VehicleCraft.altitude(v) < 60.0 and A.vspeed < -4.0:
			return "PULL UP"
		if A.guide.has("on") and bool(A.guide["on"]):
			return "LANDING: FOLLOW THE GUIDE, THROTTLE DOWN"
		return ""
	if c.spool < VehicleCraft.SPOOL_READY:
		return "ROTOR SPINNING UP"
	if not c.airborne:
		return "HOLD UP TO LIFT OFF"
	if VehicleCraft.altitude(v) < 4.0 and A.vspeed < -2.5:
		return "EASY: LET IT SETTLE"
	return ""


## Refresh the landing guide a few times a second (called from VehicleCraft.sync for the driven plane).
static func tick_guide(v: Vehicle, dt: float) -> void:
	var A := air(v.craft)
	A.guide_t -= dt
	if A.guide_t > 0.0:
		return
	A.guide_t = 0.25
	if v.cls != &"plane":
		A.guide = {}
		return
	A.guide = Airport.guide(v.global_position, v.heading, v.speed, VehicleCraft.altitude(v))
