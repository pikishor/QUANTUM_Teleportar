class_name CameraRig
extends Node3D
## Third-person over-the-shoulder camera: shoulder offset, ADS zoom (critically damped spring), sprint FOV kick, weighty recoil with a recovery
## curve, shake from FX.shake_amount, landing dip, SpringArm3D (sphere shape) pull-in against walls, and a chase mode for driven vehicles.
## Sets Game.camera.
##
## Smoothness. On foot the target (the player) moves in physics ticks and draws itself from the interpolated tick position, so the rig samples that
## position every tick and renders the camera from the same interpolation (Engine.get_physics_interpolation_fraction()): no judder at any refresh rate.
## In vehicle mode the rig instead reads the vehicle node's global_position every rendered frame, with no interpolation of its own. A vehicle that is
## moved once per physics tick then stays exactly where it is on screen (camera and car step together), whatever the tree order is; interpolating the
## camera between two ticks while the car is drawn at its newest tick makes the car saw back and forth by one tick step (0.5 m at 30 m/s).
## The rig runs late (process_priority, process_physics_priority) so a vehicle that moves in _process or _physics_process is read after it has moved,
## and in vehicle mode the camera is also shifted by the vehicle's displacement inside the physics tick that moved it: anything that reads the camera
## between that tick and the next rendered frame (a raycast, get_aim()) sees camera and vehicle in lockstep too.
## Look angles change per rendered frame. The rig is top_level and drives itself in _process.
## The SpringArm3D solves in the physics tick by itself; to avoid a tick of lag it is solved once more per rendered frame here by sending
## it the internal physics notification (its solver is a pure function of its current global transform).
## The arm never gets shorter than MIN_ARM: with a wall right behind the player the camera stops short of the head instead of sinking into the helmet.
## Squeezed that close, the camera also slides sideways (to the shoulder that has room, found with two short rays) and a little up, so the
## character leaves the crosshair's line instead of filling the middle of the screen. Vehicle mode has no such slide.
##
## Look convention of add_look(yaw, pitch): screen-space deltas in radians, like takeLook() in the prototype. A positive yaw turns the view
## RIGHT, a positive pitch tilts it DOWN (the finger or mouse moved right / down). `yaw` and `pitch` themselves follow the Node3D convention:
## yaw grows counter-clockwise seen from above (turning left) and a positive pitch looks UP.

signal mode_changed(new_mode: StringName)

const PITCH_MIN := -1.0
const PITCH_MAX := 0.85
const MOUSE_SENS := 0.0022                   ## radians per pixel
const MOUSE_SPIKE_PX := 120.0
const ADS_MOUSE_SCALE := 0.72
const FREE_LOOK_TIME := 1.5

# presets (src/player.js updateCamera)
const EYE_HEIGHT := 1.55
const HIP_DIST := 3.2
const HIP_SHOULDER := 1.05
const ADS_DIST := 2.2
const ADS_LIFT := 0.3                       ## metres the camera rises while aiming: the rifle shows over the shoulder instead of hiding behind it (director review: the weapon was not visible)
const ADS_SHOULDER := 0.92
const FOV_HIP := 92.0          # horizontal degrees (keep_aspect = KEEP_WIDTH): the same view on 16:9 tablets and 20:9 phones
const FOV_SPRINT := 100.0
const FOV_ADS := 62.0
const VEH_DIST := 7.5          # legacy defaults (a bike or a car whose spec is unknown); cars use the proportions below
const VEH_HEIGHT := 1.6
const VEH_FOV := 92.0
# --- driving camera (owner round 3): the view is sized by the car, widens and pulls back with speed, follows the drift, looks behind and has a hood view
const VEH_FOV_REST := 80.0     # horizontal degrees at a standstill, VEH_FOV_FAST at top speed (+ NITRO_FOV while boosting)
const VEH_FOV_FAST := 92.0
const VEH_NITRO_FOV := 7.0
const VEH_DIST_K := 0.8       # chase distance = car length x this + VEH_DIST_ADD, plus up to VEH_DIST_SPEED at top speed
const VEH_DIST_ADD := 1.5
const VEH_DIST_SPEED := 1.9
const VEH_PITCH := -0.22
const HOOD_FOV := 82.0
const VEH_DRIFT_FOLLOW := 0.55 # how far the view turns toward the direction of travel of a sliding car (1 = fully)
const VEH_VIEWS := 3           # 0 chase, 1 far, 2 hood
const ARM_RADIUS := 0.22
const FADE_START := 1.0                      ## the hero fades out smoothly when the camera is closer than this (metres from the head) ...
const FADE_END := 0.55                       ## ... and is fully hidden at this distance
const TOWER_FADE_MORE := 0.45                ## w121-critic: both fade distances are this much longer on the floors of a walk-in tower (tight stairwell)
const MIN_ARM := 0.85                        ## shortest camera arm in metres, however close the wall is (the prototype's floor was 0.5 m)
const RIG_PRIORITY := 100                    ## process priority: after the nodes it follows (lower numbers run first)
const INTERIOR_ARM_SCALE := 0.78             ## inside a generated interior (scripts/interiors/) the on-foot arm is this fraction of its length ...
const INTERIOR_MIN_ARM := 0.25               ## ... and may shrink to this: the hero capsule (0.35 m) keeps the camera in front of the wall behind him, the hero fades out when the camera is that close
const INTERIOR_FOV_BOOST := 24.0             ## degrees added (horizontal FOV) inside an interior while the arm is pulled in by a wall: a hero 1 m from the lens would be cropped at the hips and the left edge
const INTERIOR_LIFT := 0.08                  ## metres the camera is raised in every interior ...
const INTERIOR_LIFT_SQUEEZE := 0.1           ## ... and up to this much more while a wall pulls the arm in: the lens looks over the hero's head and shoulder instead of sitting in his back (director review 4, defect 8)
static var tank_sight_on := OS.get_environment("W129TM_OLD") != "1"   ## w129-tankmis: in a TANK the view is the gun sight: it stays where the thumb aimed it (the turret follows it) and only swings back behind the hull while the tank drives faster than TANK_RECENTRE m/s; W129TM_OLD=1: it swung back to the hull nose and the chase pitch FREE_LOOK_TIME after every swipe, turning the turret off the target (the crosshair dropped onto the street 25 m ahead)
const TANK_RECENTRE := 4.0
var _sight_for: Node3D = null                ## the tank whose gun sight the player laid with a swipe (until then the view settles behind the hull as before)
static var snake_pull_in := 40.0            ## per second: how fast a wall draws the arm in while a snake state (swing, zip, climb, flight) runs: about 0.05 s (three frames), not a cut (a test sets 1e6 to show the old cut)
const SQUEEZE_START := 2.0                   ## an arm shorter than this (metres) starts to slide the camera toward a free shoulder ...
const SQUEEZE_SIDE := 0.42                   ## ... by this much sideways at full squeeze (arm at the MIN_ARM floor) ...
const SQUEEZE_UP := 0.1                      ## ... and this much up
const THROUGH_ARM := 1.9                    ## THROUGH THE FACADE: a wall right behind the hero (a shop front at his back, a door he just left) does not push the lens into his shoulder: the street side of a facade is
##                                          ## seen from behind through the culled back faces, so the lens keeps this distance (metres) from the head, even when that puts it inside the building volume
const DOOR_ARM := 2.7                        ## DOOR FRAMING (a door, a doorway, a wall at the hero's back, indoors or out): a camera arm shorter than this (metres) widens the picture ...
const DOOR_LIFT := 0.62                      ## ... lifts the lens up to this much over the hero's head (never more than DOOR_LIFT_K x the arm: a lens 0.85 m from the head that rose 0.6 m would lose his head under the bottom edge) ...
const DOOR_LIFT_K := 0.45
const DOOR_FOV := 14.0                       ## ... and adds this many degrees of horizontal field of view, so the hero stays a figure in the room, not a wall of back
const DOOR_PITCH := 0.0                      ## (kept at 0: the view direction is the player's aim; a tilt would move the crosshair off what he aimed at)
const SIDE_PROBE := 0.95                     ## a wall closer than this beside the head means that side is not free
const ADS_OMEGA := 17.0                      ## spring frequency of the aim transition: settles in about a quarter second

# cinematic poses
const ORBIT_DIST := 4.4
const ORBIT_HEIGHT := 1.35
const ORBIT_FOV := 78.0
const ORBIT_PITCH := -0.05
const ORBIT_RATE := 0.07                     ## radians per second
const DEAD_DIST := 5.4                       ## the death camera: behind and above the fallen body, looking past it at what killed it
const DEAD_HEIGHT := 1.1
const DEAD_FOV := 86.0
const DEAD_PITCH := -0.16                    ## shallow: the horizon and the attacker stay in the picture
const DEAD_RATE := 0.03                      ## free orbit (no known killer), radians per second
const DEAD_ARC := 0.5                        ## the kill camera sweeps from -ARC to +ARC around the line to the killer ...
const DEAD_ARC_TIME := 3.2                   ## ... over this many seconds of game time (slow motion makes it a slow, short orbit)
const DEAD_KILLER_AGE := 4.0                 ## a hit older than this (seconds) is not "the killer"

# shake caps: the camera never moves more than this, however many hits and blasts pile up
const VEHICLE_CLEAR := 0.35                   ## metres the lens keeps in front of a vehicle body (see _vehicle_avoid)
const VEHICLE_LIFT := 0.9                     ## metres of lift at a full squeeze against a vehicle (scaled by how much of the arm was cut)
const PROP_CLEAR := 0.55                      ## metres: a prop closer than this to the camera pushes the camera aside
const CINE_TTL := 0.25                       ## a scripted camera pose lapses by itself this many real seconds after the last cine_set(): nothing can leave the view stuck

const SHAKE_MAX_OFF := 0.2                   ## metres
const SHAKE_MAX_ROT := 0.03                  ## radians (about 1.7 degrees)

# recoil
const STOP_SCALE := 0.05                    ## Engine.time_scale during a hit-stop
const RECOIL_DELAY := 0.1                    ## seconds after the last kick before the view starts to settle
const RECOIL_RATE := 5.0
const RECOIL_MAX := 0.3
const RECOIL_SOFT_CAP := 0.06               ## radians (3.4 degrees): sustained fire settles about half of this above the aim point, it never walks the crosshair into the sky
const RECOIL_FIRE_RECOVER := 0.4            ## share of the recovery rate that works while shots keep coming (a hand pulls the rifle back down between rounds)
const RECOIL_YAW_MAX := 0.1

var camera: Camera3D
var arm: SpringArm3D
var yaw := -PI * 0.5                         ## base look yaw (Node3D convention: positive turns left)
var pitch := -0.12                           ## base look pitch (positive looks up)
var recoil_pitch := 0.0                      ## extra aim offset from the rifle kick, recovers by itself
var recoil_yaw := 0.0
var pivot_y_offset := 0.0                    ## the player sets this while smoothing a step so the camera does not pop
var mouse_sensitivity := 1.0
var look_scale := 1.0                        ## multiplier on look deltas (AimAssist slows the look near enemies)
var free_look := 0.0                         ## seconds left of manual look (the vehicle chase camera waits)
var hero_fade := 0.0                         ## 0..1: how far the hero is faded out because the camera is closer than FADE_START
var _props_excluded := false

var follow_target: Node3D:
	get:
		return _follow
	set(v):
		_set_follow_target(v)
var mode: StringName = &"foot":
	get:
		return _mode
	set(v):
		_set_mode(v)

var _follow: Node3D
var _mode: StringName = &"foot"
var _player: Player
var _pos_prev := Vector3.ZERO
var _pos_cur := Vector3.ZERO
var _follow_speed := 0.0
var _ads := Vector2.ZERO                     ## spring state (value, velocity)
var _sprint := 0.0
var _mode_mix := 0.0
var _orbit_w := 0.0
var _dead_w := 0.0
var _dead_age := 0.0                         ## seconds of game time in the dead state
var ads_fov := FOV_ADS        ## degrees at full ADS for the weapon in hand (the Pulse Lance zooms like a sniper scope)
var _fov := FOV_HIP
var _fov_punch := 0.0
var veh_view := 0                            ## driving view: 0 chase, 1 far chase, 2 hood (the VIEW button / key B cycles it)
var _back_w := 0.0                           ## 0..1 how far the view has swung to look behind (the BACK button / key N held)
var _veh_dist_now := 0.0
var blur := 0.0                              ## motion-blur-lite strength 0..1 after a teleport (the HUD draws a soft edge streak), decays by itself
var heartbeats := 0                          ## low-health haptic beats so far (tests)
var _stop_left := 0.0                        ## real seconds of hit-stop left
var _beat := 0.0
var _punch := 0.0                            ## visual-only backwards camera punch, metres
var _bump := 0.0                             ## landing dip, metres
var _bump_v := 0.0
var _since_kick := 99.0
var _roll := 0.0
var _bob_t := 0.0
var _bob_gain := 0.0                              ## 0..1: the step-synced bob fades in and out with the gait, so a stop never snaps the camera
var _shake_t := 0.0
var _ratio := 1.0                            ## fraction of the arm that is free of walls (smoothed: instant in, eased out)
var _pivot_pos := Vector3.ZERO
var _last_base := Vector3.ZERO               ## the followed position the last view update was built on (vehicle mode: for the in-tick shift)
var _veh_ratio := 1.0
var _prop_push := Vector3.ZERO              ## eased slide of the camera out of a lamp post, kiosk or bin it would sit in or against (props never shorten the arm)
var _prop_rids: Dictionary = {}
var _prop_shape := SphereShape3D.new()
var _prop_query := PhysicsShapeQueryParameters3D.new()
var through_wall := false                    ## the lens is behind a wall that faces the hero (THROUGH_ARM): tests read it
var _arm_raw := 99.0                         ## the arm length the world allowed last frame, before THROUGH_ARM lifted it (drives the door framing)
var door_tight := 0.0                        ## 0..1: how far the DOOR FRAMING has widened the view (0 = free arm, 1 = the arm is at its floor); tests and the HUD read it
var _swing := 0.0                            ## sideways slide of the camera while squeezed against a wall (metres, + is to the right), eased
var _side := 1.0                             ## the shoulder the slide goes to: +1 right, -1 left, 0 none (kept while it stays free)
var _probe := PhysicsRayQueryParameters3D.new()
var _cine_ttl := 0.0                         ## > 0 while a cinematic drives the camera (scripts/cinematics/cinematics.gd calls cine_set() every frame)
var _cine_xf := Transform3D.IDENTITY
var _cine_fov := 70.0


func _ready() -> void:
	top_level = true
	process_priority = RIG_PRIORITY
	process_physics_priority = RIG_PRIORITY
	_player = get_parent() as Player
	_ensure_nodes()
	arm.collision_mask = Game.L_WORLD              # buildings and solid walls only: cars, pedestrians and the pooled prop colliders never shorten the arm (see _exclude_props)
	camera.make_current()
	Game.camera = camera
	if _follow == null:
		_follow = _player
	_snap_follow()
	_update_view(0.0)


func _exit_tree() -> void:
	_end_stop()
	if Game.camera == camera:
		Game.camera = null


func _ensure_nodes() -> void:
	arm = get_node_or_null("SpringArm") as SpringArm3D
	if arm == null:
		arm = SpringArm3D.new()
		arm.name = "SpringArm"
		add_child(arm)
	if arm.shape == null:
		var sph := SphereShape3D.new()
		sph.radius = ARM_RADIUS
		arm.shape = sph
	arm.margin = 0.05
	camera = arm.get_node_or_null("Camera") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera"
		camera.fov = FOV_HIP
		camera.near = 0.08
		camera.far = 12000.0                     # the 6 km terrain world, its mountains and the far ridge ring (8.2 km) reach the horizon
		arm.add_child(camera)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	# The rig solves the arm once per rendered frame (see _process); the arm's own per-physics-tick solve would move the camera to the raw arm end
	# and the weapon would aim from there whenever a frame holds two physics ticks (30 fps phones), so it is switched off.
	arm.set_physics_process_internal(false)


# ---------------------------------------------------------------------------------------------------------------------
# input and public API
# ---------------------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Game.is_playing():
		var rel := (event as InputEventMouseMotion).relative
		rel = rel.clamp(Vector2(-MOUSE_SPIKE_PX, -MOUSE_SPIKE_PX), Vector2(MOUSE_SPIKE_PX, MOUSE_SPIKE_PX))
		var k := MOUSE_SENS * mouse_sensitivity * lerpf(1.0, ADS_MOUSE_SCALE, clampf(_ads.x, 0.0, 1.0))
		var ak := lerpf(1.0, UiSettings.s_ads, clampf(_ads.x, 0.0, 1.0))
		add_look(rel.x * k * UiSettings.s_look_x * ak, rel.y * k * UiSettings.s_look_y * ak)


## Turn the view by screen-space deltas in radians: yaw > 0 turns right, pitch > 0 looks down. Used by mouse look and the touch look zone.
## Looking against the rifle kick first removes the kick, so compensating never overshoots when the view settles.
func add_look(d_yaw: float, d_pitch: float) -> void:
	d_yaw *= look_scale
	d_pitch *= look_scale
	var turn := -d_yaw                       # Node3D convention: positive = left
	if tank_sight_on and (d_yaw != 0.0 or d_pitch != 0.0) and _sight_for != _follow and is_instance_valid(_follow) and _follow.get(&"cls") == &"tank" and _mode == &"vehicle":
		yaw = _vehicle_heading() + PI * _back_w        # w129-tankmis: the first swipe in a tank lays the sight from the view behind the hull (not from wherever the boarding ease had got to)
		pitch = _chase_pitch()
	if recoil_yaw != 0.0 and turn * recoil_yaw < 0.0:
		var absorbed := minf(absf(recoil_yaw), absf(turn)) * signf(turn)
		recoil_yaw += absorbed
		turn -= absorbed
	yaw += turn
	var up := -d_pitch
	if up < 0.0 and recoil_pitch > 0.0:
		var absorbed := minf(recoil_pitch, -up)
		recoil_pitch -= absorbed
		up += absorbed
	pitch = clampf(pitch + up, PITCH_MIN, PITCH_MAX)
	if d_yaw != 0.0 or d_pitch != 0.0:
		free_look = FREE_LOOK_TIME
		_sight_for = _follow                 # w129-tankmis: a swipe from inside a tank lays its gun sight (kept, see tank_sight_on)


## Rifle kick: up (radians, positive tilts the view up) and left. Recovers after RECOIL_DELAY.
func kick(up: float, left := 0.0) -> void:
	recoil_pitch = minf(recoil_pitch + up * clampf(1.0 - recoil_pitch / RECOIL_SOFT_CAP, 0.0, 1.0), RECOIL_MAX)       # soft cap: the view climbs towards RECOIL_SOFT_CAP and no further (the first heavy kick still lands whole)
	recoil_yaw = clampf(recoil_yaw + left, -RECOIL_YAW_MAX, RECOIL_YAW_MAX)
	_since_kick = 0.0


## Visual-only thump: the camera is pushed back by `amount` metres and the FOV opens a hair. Does not move the aim.
func punch(amount: float) -> void:
	if UiSettings.s_reduce_motion:
		return
	_punch = minf(_punch + amount, 0.1)
	_fov_punch = minf(_fov_punch + amount * 16.0, 4.0)


## FOV kick in degrees (teleports, explosions), decays by itself.
func punch_fov(degrees: float) -> void:
	if UiSettings.s_reduce_motion:
		return
	_fov_punch = minf(_fov_punch + degrees, 16.0)


## Landing dip: strength 0..1.
func bump(strength: float) -> void:
	_bump_v -= clampf(strength, 0.0, 1.0) * 2.4


## Put the view in a given look direction at once (spawn, respawn).
func reset_view(new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = new_pitch
	recoil_pitch = 0.0
	recoil_yaw = 0.0
	free_look = 0.0
	_punch = 0.0
	_fov_punch = 0.0
	_bump = 0.0
	_bump_v = 0.0
	_roll = 0.0
	_ads = Vector2.ZERO
	_ratio = 1.0
	_dead_w = 0.0                            # a respawn or a new sector never starts inside the death or title camera
	_dead_age = 0.0
	_orbit_w = 0.0
	snap()


## Hand the camera back to the player on foot (the followed vehicle is gone, hidden or no longer the player's): foot mode, following the player, snapped.
func recover_to_player() -> void:
	if _player != null and _player.vehicle != null:
		_player.vehicle = null               # runs the player's own foot-state restore: body shown, collider back, camera foot mode
	if arm != null:
		arm.clear_excluded_objects()
		_props_excluded = false
	_mode = &"foot"
	_mode_mix = 0.0
	_follow = _player
	free_look = 0.0
	_snap_follow()
	_ratio = 1.0
	mode_changed.emit(&"foot")


## Cinematic camera: from now on the rendered camera sits at `xf` with horizontal FOV `fov` (everything else keeps running underneath: look angles, spring, shake).
## Must be called every frame; the pose lapses CINE_TTL real seconds after the last call, so a cinematic that ends, errors or is freed hands the view back by itself.
func cine_set(xf: Transform3D, fov: float) -> void:
	_cine_xf = xf
	_cine_fov = fov
	_cine_ttl = CINE_TTL


## Hand the camera back to gameplay now (the gameplay view is already current underneath, so nothing is smoothed or snapped).
func cine_clear() -> void:
	_cine_ttl = 0.0


func is_cinematic() -> bool:
	return _cine_ttl > 0.0


## Jump the camera to where it belongs, with no smoothing (teleport, entering a vehicle).
func snap() -> void:
	_snap_follow()
	_ratio = 1.0
	_update_view(0.0)


var _blink_off := Vector3.ZERO


## w150: after Player.blink_to: the view follows at once, minus a short pull from the old place (BLINK_LAG m at most, gone in a tenth of a second).
func blink_ease(from: Vector3, to: Vector3) -> void:
	snap()
	punch_fov(11.0)
	if not UiSettings.s_reduce_motion:
		blur = maxf(blur, 0.7)
		_blink_off = (from - to).limit_length(BLINK_LAG)


const BLINK_LAG := 5.0


## Turn the look angles toward a world point without touching anything else: the camera ray, from where the camera sits now, passes through it.
## Scripted cameras and the visual bot call this every frame; the smoothing of FOV and zoom keeps running.
func look_at_point(point: Vector3) -> void:
	for i in 4:
		var yp := PlayerUtil.yaw_pitch_of(point - _camera_rest_position())
		yaw = yp.x
		pitch = clampf(yp.y, PITCH_MIN, PITCH_MAX)
	recoil_pitch = 0.0
	recoil_yaw = 0.0


## look_at_point() and an immediate refresh of the camera (tests that fire right afterwards).
func aim_at(point: Vector3) -> void:
	look_at_point(point)
	_update_view(0.0)


func get_pivot_position() -> Vector3:
	return _pivot_pos


## The rendered camera's forward vector (what the crosshair points along).
func get_aim_forward() -> Vector3:
	return -camera.global_basis.z


## Yaw the body should face: the look yaw including the rifle kick.
func get_aim_yaw() -> float:
	return yaw + recoil_yaw


func get_aim_pitch() -> float:
	return pitch + recoil_pitch


func is_obstructed() -> bool:
	return _ratio < 0.97


## 0 on the hip, 1 fully aimed down sights (the smoothed zoom), for a HUD that wants to follow the aim transition.
func get_ads_amount() -> float:
	return clampf(_ads.x, 0.0, 1.0)


# ---------------------------------------------------------------------------------------------------------------------
# follow target / mode
# ---------------------------------------------------------------------------------------------------------------------

func _set_follow_target(v: Node3D) -> void:
	_follow = v
	_sight_for = null                        # a new ride starts with the view behind it
	if arm != null:
		arm.clear_excluded_objects()
		_props_excluded = false
		if _mode == &"vehicle" and v is CollisionObject3D:
			arm.add_excluded_object((v as CollisionObject3D).get_rid())
		_snap_follow()


func _set_mode(m: StringName) -> void:
	if m == _mode:
		return
	_mode = m
	free_look = 0.0
	if arm != null:
		arm.clear_excluded_objects()
		_props_excluded = false
		if m == &"vehicle" and _follow is CollisionObject3D:
			arm.add_excluded_object((_follow as CollisionObject3D).get_rid())
	mode_changed.emit(m)


func _snap_follow() -> void:
	if is_instance_valid(_follow) and _follow.is_inside_tree():
		_pos_cur = _follow.global_position
	_pos_prev = _pos_cur
	_follow_speed = 0.0


func _physics_process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_physics_process_body(delta)
	PerfTimers.stop(PerfTimers.PLAYER, t0)


func _physics_process_body(delta: float) -> void:
	if not is_instance_valid(_follow) or not _follow.is_inside_tree():
		return
	var p := _follow.global_position
	if p.distance_squared_to(_pos_cur) > 40000.0:        # more than 200 m in a tick: a teleport, do not smear the camera across the city
		_pos_prev = p
	else:
		_pos_prev = _pos_cur
	_follow_speed = _pos_prev.distance_to(p) / maxf(delta, 0.0001)
	_pos_cur = p
	if _mode == &"vehicle":
		var shift := p + Vector3(0.0, pivot_y_offset, 0.0) - _last_base
		if shift != Vector3.ZERO:
			global_position += shift                   # the arm and the camera are children of the rig: they travel with it
			_pivot_pos += shift
			_last_base += shift


# ---------------------------------------------------------------------------------------------------------------------
# per-frame view
# ---------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_process_body(delta)
	PerfTimers.stop(PerfTimers.PLAYER, t0)


func _process_body(delta: float) -> void:
	_tick_feel(delta)
	_update_view(minf(delta, 0.1))


var _stop_prev_scale := 1.0
var _feel_us := 0


## Hit-stop: a near-freeze for `sec` real seconds on a heavy kill or slam. Skipped under reduce-motion, outside play and during the teleport slow motion.
func hit_stop(sec: float) -> void:
	if UiSettings.s_reduce_motion or Game.state != &"play" or _stop_left > 0.0 or Engine.time_scale < 0.99:
		return
	_stop_left = clampf(sec, 0.0, GameFeel.STOP_MAX)
	if _stop_left > 0.0:
		_stop_prev_scale = Engine.time_scale
		Engine.time_scale = STOP_SCALE


## True while a hit-stop holds the time scale down (the stability audit must not take it for a stuck time scale).
func stopping() -> bool:
	return _stop_left > 0.0


func _end_stop() -> void:
	if is_equal_approx(Engine.time_scale, STOP_SCALE):
		Engine.time_scale = maxf(_stop_prev_scale, 1.0)      # a faster base scale (the bot's speed-up) survives the stop
	_stop_left = 0.0


## Per-frame feel: hit-stop timer (real seconds), motion-blur-lite decay, low-health heartbeat haptics.
func _tick_feel(delta: float) -> void:
	var now_us := Time.get_ticks_usec()
	var real := clampf(float(now_us - _feel_us) * 0.000001, 0.0, 0.1) if _feel_us > 0 else delta   # w141b: wall-clock, not delta / scale (a 1x or 4x step over 0.05 ended every stop in a frame)
	_feel_us = now_us
	if _stop_left > 0.0:
		_stop_left -= real
		if _stop_left <= 0.0 or Game.state != &"play":
			_end_stop()
	blur = maxf(0.0, blur - real * 3.0)
	if _player != null and Game.state == &"play" and not _player.is_dead():
		var per := GameFeel.heartbeat_period(_player.hp / maxf(_player.max_hp, 1.0))
		if per > 0.0:
			_beat -= real
			if _beat <= 0.0:
				_beat = per
				heartbeats += 1
				Haptics.play(&"low_health")                     # w150: two beats, like a heart
		else:
			_beat = 0.0


## Yaw that looks from the fallen player toward the last attacker, or NAN when the hit is too old or unknown (a fall, an unknown source).
func _killer_yaw() -> float:
	if _player == null or PlayerUtil.now() - _player.last_hurt_time > DEAD_KILLER_AGE:
		return NAN
	var from := _player.last_hurt_from
	if not from.is_finite() or from == Vector3.ZERO:
		return NAN
	var d := from - _player.global_position
	d.y = 0.0
	if d.length() < 1.0:
		return NAN
	return PlayerUtil.yaw_of(d)


## The driving camera numbers for the followed car at forward speed `v`: sized by the car (a bus gets more room than a sports car), pulled back and widened by speed and by
## acceleration, a hood view and a far view. Bikes and unknown vehicles use the old fixed numbers scaled the same way.
var _tank_drop := 0.0
static var TANK_LOW := OS.get_environment("W150C_OLD") != "1"


func _vehicle_params(v: float) -> Dictionary:
	var spec: Variant = _follow.get(&"spec") if is_instance_valid(_follow) else null
	var ln := 4.6
	var hg := 1.45
	var top := 30.0
	if spec is Dictionary:
		ln = float((spec as Dictionary).get("len", ln))
		hg = float((spec as Dictionary).get("hgt", hg))
		top = float((spec as Dictionary).get("max", top))
	var k := clampf(absf(v) / maxf(top, 1.0), 0.0, 1.2)
	var acc: float = 0.0
	var la: Variant = _follow.get(&"long_acc") if is_instance_valid(_follow) else null
	if la is float:
		acc = clampf(la, -12.0, 12.0)
	var boost: bool = is_instance_valid(_follow) and _follow.get(&"boosting") == true
	var fov := lerpf(VEH_FOV_REST, VEH_FOV_FAST, smoothstep(0.0, 1.0, k)) + (VEH_NITRO_FOV if boost else 0.0)
	var dist := ln * VEH_DIST_K + VEH_DIST_ADD + VEH_DIST_SPEED * smoothstep(0.0, 1.0, k) + clampf(acc * 0.045, -0.3, 0.6)
	var height := 0.2 + hg * 0.32 + 0.12 * k
	var fwd := 0.0
	match veh_view:
		1:
			dist = ln * 1.55 + 2.4 + VEH_DIST_SPEED * 1.4 * smoothstep(0.0, 1.0, k)
			height = hg + 1.5
		2:
			dist = 0.02
			height = hg * 0.93
			fov = HOOD_FOV + 8.0 * smoothstep(0.0, 1.0, k) + (VEH_NITRO_FOV if boost else 0.0)
			fwd = ln * 0.02
			if HeliCockpit.applies(spec):                                  # w125-pads: a helicopter's third view is the cockpit, at the pilot's eye
				var e := HeliCockpit.eye(spec)
				fwd = e.x
				height = e.y
				fov = e.z
	if spec is Dictionary and (spec as Dictionary).get("cls", &"car") == &"bike" and veh_view == 0:
		dist = maxf(dist, 4.8)
	if spec is Dictionary and (spec as Dictionary).has("cam_d") and veh_view == 0:         # the roster craft (helicopter, plane, boat, tank) carry their own chase numbers
		dist = float((spec as Dictionary)["cam_d"]) + 1.5 * smoothstep(0.0, 1.0, k)
		height = float((spec as Dictionary)["cam_h"])
	return {"dist": dist, "height": height, "fov": fov, "fwd": fwd}


## The pitch of the chase view: a car's fixed VEH_PITCH, and for a flying aircraft a flatter one that follows the climb and the dive (the view tips up with the nose, so a climb shows the sky ahead and a dive the
## ground it is heading for) and rolls a little with the bank (see `_air_roll`).
func _chase_pitch() -> float:
	if not is_instance_valid(_follow) or not (_follow.get(&"cls") == &"plane" or _follow.get(&"cls") == &"heli"):
		return VEH_PITCH
	var cr: Variant = _follow.get(&"craft")
	if cr == null:
		return VEH_PITCH
	var ap: Variant = (cr as Object).get(&"air")
	var tilt := float((ap as Object).get(&"pitch")) if ap != null else 0.0
	return clampf(-0.09 + 0.62 * tilt, -0.42, 0.3)


## The bank of the followed aircraft as a share of camera roll (radians; 0 for everything else).
func _air_roll() -> float:
	if not is_instance_valid(_follow) or _follow.get(&"cls") != &"plane":
		return 0.0
	var cr: Variant = _follow.get(&"craft")
	var ap: Variant = (cr as Object).get(&"air") if cr != null else null
	return float((ap as Object).get(&"roll")) * 0.32 if ap != null else 0.0


## The sliding car's travel direction pulls the view round (yaw offset, radians): in a drift you look where the car is going, not where its nose points.
func _drift_offset(v: float) -> float:
	if not is_instance_valid(_follow) or veh_view == 2:
		return 0.0
	var sl: Variant = _follow.get(&"slip")
	if not (sl is float):
		return 0.0
	var ang := atan2(float(sl), maxf(absf(v), 0.5))
	return -clampf(ang * VEH_DRIFT_FOLLOW, -0.7, 0.7) * smoothstep(3.0, 9.0, absf(v))


## VIEW (veh_view action) cycles the driving view, BACK (look_back action, held) swings the view round behind the car.
func _poll_vehicle_input(dt: float) -> void:
	if InputMap.has_action(&"veh_view") and Input.is_action_just_pressed(&"veh_view"):
		cycle_vehicle_view()
	var back := InputMap.has_action(&"look_back") and Input.is_action_pressed(&"look_back") and veh_view != 2
	_back_w = PlayerUtil.damp(_back_w, 1.0 if back else 0.0, 9.0, dt)


func cycle_vehicle_view() -> void:
	veh_view = (veh_view + 1) % VEH_VIEWS
	_snap_follow()


func _vehicle_heading() -> float:
	if not is_instance_valid(_follow):
		return yaw
	return PlayerUtil.yaw_of(-_follow.global_transform.basis.z)


func _vehicle_speed() -> float:
	if is_instance_valid(_follow):
		var s: Variant = _follow.get(&"speed")
		if s is float:
			return s
	return _follow_speed


## The shoulder the camera should slide to while squeezed: +1 right (preferred), -1 left when the right side is walled in, 0 when both are.
## Two short rays from the head; a side that was free stays free until the wall is clearly closer (no flicker at the boundary).
func _free_side(right: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	_probe.collision_mask = Game.L_WORLD
	var right_ok := not _blocked(space, right, SIDE_PROBE - (0.2 if _side > 0.0 else 0.0))
	if right_ok:
		_side = 1.0
	elif not _blocked(space, -right, SIDE_PROBE - (0.2 if _side < 0.0 else 0.0)):
		_side = -1.0
	else:
		_side = 0.0
	return _side


func _blocked(space: PhysicsDirectSpaceState3D, dir: Vector3, length: float) -> bool:
	_probe.from = _pivot_pos
	_probe.to = _pivot_pos + dir * length
	return not space.intersect_ray(_probe).is_empty()


## Inside an interior only: pulls a camera that ended up in or right at a wall back along the line from the head to just in front of whatever that line hits.
func _keep_out_of_walls(cam: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var dir := cam - _pivot_pos
	var len := dir.length()
	if len < 0.001:
		return cam
	_probe.collision_mask = Game.L_WORLD
	_probe.from = _pivot_pos
	_probe.to = cam + dir / len * 0.14
	var hit := space.intersect_ray(_probe)
	if hit.is_empty():
		return cam
	var at: Vector3 = hit["position"]
	var back := _pivot_pos - at
	var bl := back.length()
	return at + back / maxf(bl, 0.001) * minf(0.14, bl)


## The arm ignores the pooled props, so a camera can end up inside a lamp post with the pole filling a fifth of the phone screen (director review 3, defect 3). One sphere
## query at the camera: when it touches a prop the camera slides away from it (eased, so it never flickers) and a little up.
func _prop_avoid(cam: Vector3, pivot: Vector3, dt: float) -> Vector3:
	var want := Vector3.ZERO
	if not _prop_rids.is_empty():
		_prop_shape.radius = PROP_CLEAR
		_prop_query.shape = _prop_shape
		_prop_query.transform = Transform3D(Basis.IDENTITY, cam)
		_prop_query.collision_mask = Game.L_WORLD
		var hits := get_world_3d().direct_space_state.intersect_shape(_prop_query, 4)
		for h in hits:
			if not _prop_rids.has(h["rid"]):
				continue
			var bo := h["collider"] as Node3D
			if bo == null:
				continue
			var away := cam - bo.global_position
			away.y = 0.0
			if away.length() < 0.05:
				away = (cam - pivot)
				away.y = 0.0
				away = away.rotated(Vector3.UP, 1.5708)
			want += away.normalized() * (PROP_CLEAR + 0.25) + Vector3(0.0, 0.2, 0.0)
	_prop_push = want if dt <= 0.0 else _prop_push.lerp(want, 1.0 - exp(-8.0 * dt))
	if _prop_push.length() < 0.01:
		_prop_push = Vector3.ZERO
	return _prop_push


## A parked car, a helicopter or a bus behind the hero must never swallow the lens (director review 5, defect 6: half the frame was the inside of a red car, a dark glass dome filled the
## left of the picture at the ENTER prompt). Cars do not shorten the main arm (a hero walking behind a car keeps his view), so this is a second, vehicle-only ray from the head to the
## lens: when it hits a vehicle the lens moves in front of that vehicle (never nearer than 1.0 m of the head) and rises up to 0.5 m, and it eases back out after the vehicle is cleared.
func _vehicle_avoid(cam: Vector3, pivot: Vector3, dt: float) -> Vector3:
	var dir := cam - pivot
	var len := dir.length()
	var want := 1.0
	if len > 0.2:
		_probe.collision_mask = Game.L_VEHICLE
		_probe.from = pivot
		_probe.to = cam + dir / len * VEHICLE_CLEAR
		var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
		if not hit.is_empty():
			var at := (hit["position"] as Vector3).distance_to(pivot)
			want = clampf((at - VEHICLE_CLEAR) / len, minf(1.0, 1.0 / len), 1.0)
	if want < _veh_ratio or dt <= 0.0:
		_veh_ratio = want
	else:
		_veh_ratio = PlayerUtil.damp(_veh_ratio, want, 4.0, dt)
	if _veh_ratio > 0.995:
		_veh_ratio = 1.0
		return cam
	return pivot + dir * _veh_ratio + Vector3(0.0, VEHICLE_LIFT * (1.0 - _veh_ratio), 0.0)


## w150 (score_w149 bug 1: "a cafe parasol covers a quarter to half of the screen"): a parasol has no body, so the lens stood inside or under it. The lens goes under the rim (CANOPY_UNDER m), where
## the cloth is over the picture instead of in it, and the arm gives a quarter at most (a shorter one puts the hero's head in the picture instead). W150C_OLD=1: as it was.
static var canopy_on := OS.get_environment("W150C_OLD") != "1"
const CANOPY_EDGE := 0.35
const CANOPY_UNDER := 0.62
const CANOPY_ARM := 0.74
var _canopy_k := 1.0
var _canopy_y := 0.0
var canopy_hits := 0                 ## frames a parasol shortened the arm (tests)


func _canopy_clear(cam: Vector3, pivot: Vector3, dt: float) -> Vector3:
	var want := 1.0
	var down := 0.0
	var sd := StreetDetail.instance
	if canopy_on and sd != null and is_instance_valid(sd):
		var a := Vector2(pivot.x, pivot.z)
		var b := Vector2(cam.x, cam.z)
		var ab := b - a
		var len := ab.length()
		for cn: Vector4 in sd.canopies:                     # x, z, radius, height of the rim
			var c := Vector2(cn.x, cn.y)
			var r := cn.z + CANOPY_EDGE
			if c.distance_squared_to(b) > 36.0 or cam.y < cn.w - 1.1 or cam.y > cn.w + 1.2:
				continue
			if a.distance_to(c) < r:                            # the hero is under it: a short arm, the lens under the rim
				if b.distance_to(c) < r + 0.5:
					want = minf(want, CANOPY_ARM)
					down = maxf(down, cam.y - (cn.w - CANOPY_UNDER))
				continue
			if b.distance_to(c) >= r or len < 0.2:
				continue
			var d := ab / len                                     # the lens is in the cloth: back along the arm to where it goes in
			var f := a - c
			var h := f.dot(d)
			var disc := h * h - (f.length_squared() - r * r)
			if disc > 0.0:
				want = minf(want, clampf((-h - sqrt(disc)) / len, CANOPY_ARM, 1.0))
				down = maxf(down, cam.y - (cn.w - CANOPY_UNDER))
	if want < 1.0:
		canopy_hits += 1
	_canopy_k = want if (want < _canopy_k or dt <= 0.0) else PlayerUtil.damp(_canopy_k, want, 4.0, dt)
	_canopy_y = down if (down > _canopy_y or dt <= 0.0) else PlayerUtil.damp(_canopy_y, down, 4.0, dt)
	if _canopy_k > 0.995 and _canopy_y < 0.005:
		_canopy_k = 1.0
		return cam
	return pivot + (cam - pivot) * _canopy_k - Vector3(0.0, _canopy_y, 0.0)


## The pooled prop colliders (lamp poles, dumpsters, kiosks, roof clutter) are world bodies for walking, shooting and blinking but never shorten the camera arm.
func _exclude_props() -> void:
	if arm == null or not is_instance_valid(Game.world) or not Game.world.has_method(&"prop_colliders"):
		return
	var pool = Game.world.call(&"prop_colliders")
	if pool == null:
		return
	_props_excluded = true
	_prop_rids.clear()
	for b: StaticBody3D in pool.bodies:
		arm.add_excluded_object(b.get_rid())
		_prop_rids[b.get_rid()] = true


## w135-critic: a vehicle's chase lens hangs `height` m over the vehicle and looks almost level; when a wall behind cuts the arm (a helicopter or a car parked against a
## tower), the vehicle was left far below the bottom of the screen (the critic's helicopter climbed 50 m beside a tower without once being on screen). The lens tips down by
## the angle the shorter arm adds, so the vehicle stays where the full arm shows it. W135CR_OLD=1 = no tilt (tests/test_critic_w135_c.gd fails with it).
static var SHORT_TILT_W135 := OS.get_environment("W135CR_OLD") != "1"


## w138-vehicles (score_w137: "the tank and bike chase cameras are blocked in streets", the tank view looked at a building with the tank barely in frame): the spring arm
## only tests the line from the pivot (5.6 m over a tank) to the lens, so a block, an awning or a low building behind the vehicle that this high line clears could still stand
## between the lens and the vehicle. The line from the vehicle's body to the lens is tested too: a building facade on it brings the lens in front of the facade, and the lens tips
## down (`_los_tilt`) so the vehicle stays in the lower part of the picture, never under its bottom edge. W138CAM_OLD=1: the wave 137 chase lens.
## Wave 138 CI round 1: the tilt cancels the thumb's pitch (lens pitch = room + short tilt - below), so it acts only while a facade has pulled the lens in. On an open street
## it tipped every standing tank's lens ~0.06 rad down and ate the gun sight the thumb laid (test_tankmis_w129 GUN SIGHT drifted 0.033 rad as it settled).
static var LOS_W138 := OS.get_environment("W138CAM_OLD") != "1"
var _los_tilt := 0.0
var los_pulls := 0                      ## frames the sight line pulled the chase lens in (tests)


func _chase_sightline(cam: Vector3, drv: bool, dt: float, short_tilt: float, rest := Vector3.INF) -> Vector3:
	var want_tilt := 0.0
	over_rest = false
	if LOS_W138 and drv and veh_view != 2 and is_instance_valid(_follow) and _follow.is_inside_tree() and _follow.get(&"cls") != &"heli" and _follow.get(&"cls") != &"plane":
		var spec: Variant = _follow.get(&"spec")
		var hg := float((spec as Dictionary).get("hgt", 1.4)) if spec is Dictionary else 1.4
		var tgt := _follow.global_position + Vector3(0.0, hg * 0.6, 0.0)
		_probe.collision_mask = Game.L_WORLD
		if not ArtDirection.old and rest.is_finite() and rest.distance_to(cam) > 0.5:
			# w140-visuals: the spring arm cut by a LOW wall behind the vehicle (a barrier, a median slab, a planter row) left the lens pressed against the wall's grey
			# side, close over the boot (score_w139 LOW_drive_02). When the full arm, raised by at most LIFT_MAX, sees the vehicle over the wall, that lens is used.
			_probe.from = tgt
			_probe.to = rest
			var rh := get_world_3d().direct_space_state.intersect_ray(_probe)
			if not rh.is_empty():
				var up := _lift_over(tgt, rest, rh)
				if up.y > rest.y:
					cam = rest
					over_rest = true
		_probe.from = tgt
		_probe.to = cam
		var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
		var pulled := not hit.is_empty() and _is_facade(hit)
		var want_lift := 0.0
		if not hit.is_empty() and not ArtDirection.old:
			# w140-visuals: a LOW wall between the lens and the vehicle (a road barrier, a planter, a median slab, a low building's wall): the lens rises over it
			# instead of filming its untextured side (score_w139 LOW_drive_02: the sedan behind a long grey slab, the lens against it). A wall too tall to clear:
			# a facade still brings the lens in front of it (w138), anything else (a pole, a sign mast) is passed as before.
			var lift_cam := _lift_over(tgt, cam, hit)
			if lift_cam.y > cam.y:
				want_lift = lift_cam.y - cam.y
				pulled = false
		_lift = want_lift if dt <= 0.0 or want_lift > _lift else PlayerUtil.damp(_lift, want_lift, 2.5, dt)     # up at once (never a frame of wall), down eased
		if _lift > 0.01 and not pulled:
			cam.y += _lift
			lifts += 1
			pulled = want_lift > 0.0                                      # tip the lens down at the vehicle while it is over the wall
		elif pulled:
			var d := (hit["position"] as Vector3) - tgt
			var keep := maxf(d.length() - 0.5, 1.2)
			cam = tgt + d.normalized() * keep + Vector3(0.0, 0.6, 0.0)
			los_pulls += 1
		var to := tgt - cam
		var flat := Vector2(to.x, to.z).length()
		if pulled and flat > 0.1:              # CI round 1: only a lens the facade pulled in tips down; on an open street the full chase arm frames the vehicle and the thumb's sight is left alone
			var below := -atan2(to.y, flat)                           # how far under the horizon the vehicle lies, seen from the lens
			var half_v := deg_to_rad(camera.fov) * 0.5
			if camera.keep_aspect == Camera3D.KEEP_WIDTH:              # the phone lens keeps its width: the vertical half angle is the narrower one
				var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16.0, 9.0)
				half_v = atan(tan(half_v) * vs.y / maxf(vs.x, 1.0))
			var room := half_v * 0.55                                 # keep it inside the lower part of the frame (a little under the middle)
			want_tilt = clampf(below + pitch - short_tilt - room, 0.0, 0.9)
	_los_tilt = want_tilt if dt <= 0.0 else PlayerUtil.damp(_los_tilt, want_tilt, 6.0, dt)
	return cam


## w141b-impact (score_w140: 9 to 12 of 28 chase samples blocked under heat, the lens inside a neighbouring patrol car or van): the chase lens only tested world walls. A second
## ray from the followed vehicle to the lens, against the other vehicles, brings the lens in front of the one it meets and a little up over it.
var chase_veh_pulls := 0
func _chase_vehicle_clear(cam: Vector3) -> Vector3:
	if not is_instance_valid(_follow) or not _follow.is_inside_tree() or _follow.get(&"cls") == &"heli" or _follow.get(&"cls") == &"plane":
		return cam
	var spec: Variant = _follow.get(&"spec")
	var hg := float((spec as Dictionary).get("hgt", 1.4)) if spec is Dictionary else 1.4
	var tgt := _follow.global_position + Vector3(0.0, hg * 0.9, 0.0)
	var d := cam - tgt
	var len := d.length()
	if len < 0.5:
		return cam
	_probe.collision_mask = Game.L_VEHICLE
	_probe.from = tgt
	_probe.to = cam + d / len * 0.6
	var ex: Array[RID] = []
	if _follow is CollisionObject3D:
		ex.append((_follow as CollisionObject3D).get_rid())
	_probe.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
	_probe.exclude = []
	if hit.is_empty():
		return cam
	chase_veh_pulls += 1
	var at := (hit["position"] as Vector3).distance_to(tgt)
	return tgt + d / len * maxf(at - 0.7, 1.2) + Vector3(0.0, 0.5, 0.0)


const LIFT_MAX := 3.2                   ## w140-visuals: the most the chase lens rises over a low wall (metres); a taller obstacle pulls the lens in front of it instead
const LIFT_CLEAR := 0.45                ## ... and the sight line passes this far over the wall's top
var _lift := 0.0                        ## metres the chase lens is raised over a low wall (eased down)
var over_rest := false                  ## this frame the chase lens kept its full arm and rose over a low wall the spring arm hit (tests)
var lifts := 0                          ## frames the lens was raised over a low wall (tests)


## The lens position raised so that the line from the vehicle (`tgt`) to it clears the wall the ray hit (`hit`) by LIFT_CLEAR; `cam` unchanged when the wall is too
## tall (more than LIFT_MAX of lift) or the raised line is blocked as well (an awning, a bridge).
func _lift_over(tgt: Vector3, cam: Vector3, hit: Dictionary) -> Vector3:
	var hp: Vector3 = hit["position"]
	var space := get_world_3d().direct_space_state
	var into := (cam - tgt).normalized() * 0.15                      # a little inside the wall: a ray straight down its face could slip past it
	_probe.from = Vector3(hp.x + into.x, maxf(cam.y, hp.y) + LIFT_MAX + 2.0, hp.z + into.z)
	_probe.to = Vector3(hp.x + into.x, hp.y - 0.05, hp.z + into.z)
	_probe.hit_from_inside = true                                    # a wall taller than the probe's start: the hit is the start itself, so it reads as too tall
	var top_hit := space.intersect_ray(_probe)
	_probe.hit_from_inside = false
	var top := (top_hit["position"] as Vector3).y if not top_hit.is_empty() else hp.y
	var d_hit := Vector2(hp.x - tgt.x, hp.z - tgt.z).length()
	var d_cam := Vector2(cam.x - tgt.x, cam.z - tgt.z).length()
	if d_hit < 0.2 or d_cam < d_hit:
		return cam
	var need_y := tgt.y + (top + LIFT_CLEAR - tgt.y) * d_cam / d_hit
	if need_y - cam.y > LIFT_MAX:
		return cam
	var up := Vector3(cam.x, maxf(need_y, cam.y + 0.05), cam.z)
	_probe.from = tgt
	_probe.to = up
	if not space.intersect_ray(_probe).is_empty():
		return cam
	return up


func _short_arm_tilt(drv: bool, height: float) -> float:
	if not drv or not SHORT_TILT_W135 or _ratio >= 0.999 or veh_view == 2 or height <= 0.05 or over_rest:
		return 0.0
	var full := maxf(arm.spring_length, 0.5)
	return clampf(atan2(height, maxf(full * _ratio, 0.5)) - atan2(height, full), 0.0, 1.0)


## w135-polish: W135L_OLD=1 = the wave 134 lobby camera (tests/test_lobby_cam_w135.gd fails with it).
static func lobby_old() -> bool:
	return OS.get_environment("W135L_OLD") == "1"


## w136-leftovers: W136S_OLD=1 = the wave 135 stairwell camera and flat stair walls (tests/test_stairwell_w136.gd fails with it).
static func stair_old() -> bool:
	return OS.get_environment("W136S_OLD") == "1"


var _crane_k := 0.0                          ## w136-leftovers: 0..1 eased weight of the stairwell crane (see _stair_crane)
var _crane_tilt := 0.0                       ## radians the lens tips down to keep the head in the middle of the picture
const CRANE_ARM := 2.2                       ## the crane starts when the free arm is shorter than this (metres) ...
const CRANE_FULL := 1.4                      ## ... and is fully up at this arm
const CRANE_PITCH_MIN := 0.95                ## the lens never looks down more than this (radians) with the crane's tilt added: no top-down view
const CRANE_LIFT := 1.35                     ## the most the lens rises over the head (less under a low ceiling)
const CRANE_FADE_FLOOR := 0.3               ## w136-integrator: the tower fade keeps at least this much of TOWER_FADE_MORE under the crane: the fade midpoint stays beyond 1 m from the head
static var crane_fade_old := OS.get_environment("W136I_OLD") == "1"     ## w136-integrator: true = the crane fade as w136-leftovers left it


## w136-leftovers (critic w135 "found, not fixed"): on the landing of a walk-in tower's stairwell (a 2.6 m shaft) a look swipe toward a wall cut the arm to 0.6-1.0 m, the hero faded out
## and the phone screen was a flat grey wall (tests/test_stairwell_w136.gd, 5-8 of 10 views). The shaft is open upward, so with a short arm the lens rises over the head (a ray up says how
## far, never into the slab) and tips down at him: a high stairwell shot that shows the hero and the steps. Walking and aiming keep the same yaw; only the tilt and the height change.
func _stair_crane(cam_pos: Vector3, ad: Vector3, arm_len: float, drv: bool, dt: float) -> Vector3:
	var want := 0.0
	if not drv and not stair_old() and _player != null and TowerFloors.critic_on and TowerFloors.in_stairwell(_player.global_position):     # w136-ci: the shaft only, not the open floors
		want = smoothstep(CRANE_ARM, CRANE_FULL, arm_len * _ratio)
	_crane_k = want if (dt <= 0.0 or want > _crane_k + 0.5) else PlayerUtil.damp(_crane_k, want, 6.0, dt)
	if _crane_k < 0.01:
		_crane_tilt = 0.0
		return cam_pos
	var space := get_world_3d().direct_space_state
	_probe.collision_mask = Game.L_WORLD
	_probe.from = _pivot_pos
	_probe.to = _pivot_pos + Vector3.UP * (CRANE_LIFT + 0.35)
	var hit := space.intersect_ray(_probe)
	var up_free := (_pivot_pos.distance_to(hit["position"]) - 0.35) if not hit.is_empty() else CRANE_LIFT
	var lift := clampf(up_free, 0.0, CRANE_LIFT)
	var top := _pivot_pos + Vector3.UP * lift
	var flat := Vector3(ad.x, 0.0, ad.z).normalized() if Vector2(ad.x, ad.z).length() > 0.01 else ad
	_probe.from = top
	_probe.to = top + flat * (arm_len + ARM_RADIUS)
	var h2 := space.intersect_ray(_probe)
	var back := clampf(((top.distance_to(h2["position"]) - ARM_RADIUS) if not h2.is_empty() else arm_len), 0.15, arm_len)
	var crane_pos := top + flat * back
	_crane_tilt = minf(clampf(atan2(lift, maxf(back, 0.3)) * 0.85, 0.0, 1.0) * _crane_k, maxf(0.0, pitch + recoil_pitch + CRANE_PITCH_MIN))     # never steeper than CRANE_PITCH_MIN in all
	return cam_pos.lerp(crane_pos, _crane_k)


var _shoulder_k := 1.0                       ## w135-polish: 1 = the right shoulder, 0 = straight behind, -1 = the left shoulder (eased)
var _shoulder_to := 1.0
const SWAP_GAIN := 0.45                      ## another shoulder is taken when its free arm is this much longer (metres): no flicker between two near-equal ones
const SWAP_RATE := 5.0                       ## per second (about a fifth of a second to swing over)


## The shoulder factor for this frame: rays from the head along the arm with the shoulder on the right, in the middle and on the left; the free length of each (minus the arm's radius).
func _shoulder_swap(aim_basis: Basis, shoulder: float, dist: float, dt: float) -> float:
	var space := get_world_3d().direct_space_state
	_probe.collision_mask = Game.L_WORLD
	var full := sqrt(shoulder * shoulder + dist * dist)
	var best_k := _shoulder_to
	var free := {}
	for k: float in [1.0, 0.0, -1.0]:
		var ad := aim_basis * Vector3(shoulder * k, 0.0, dist).normalized()
		_probe.from = _pivot_pos
		_probe.to = _pivot_pos + ad * (full + ARM_RADIUS)
		var hit := space.intersect_ray(_probe)
		free[k] = minf(full, (_pivot_pos.distance_to(hit["position"]) - ARM_RADIUS) if not hit.is_empty() else full)
	for k: float in [1.0, 0.0, -1.0]:
		if float(free[k]) > float(free[best_k]) + SWAP_GAIN or (k == 1.0 and float(free[k]) >= float(free[best_k]) - 0.05):     # back to the right shoulder as soon as it is as good
			best_k = k
	_shoulder_to = best_k
	_shoulder_k = _shoulder_to if dt <= 0.0 else move_toward(_shoulder_k, _shoulder_to, SWAP_RATE * dt)
	return _shoulder_k


## A generated interior, or (w121-critic) the floors of an open walk-in tower: the tight-room camera (shorter arm, lifted lens, wider view, never in a wall).
func _indoor() -> bool:
	return InteriorSpace.active or (TowerFloors.critic_on and _player != null and TowerFloors.inside(_player.global_position)) or (_player != null and ShopFronts.inside(_player.global_position))      # w122-shops: a walk-in shop too


## Smooth hero fade for a camera that is close to the head (a wall at the back, a corner): 0 at FADE_START metres, 1 at FADE_END.
func _update_fade(cam_dist: float, driving: bool) -> void:
	var tower := TowerFloors.critic_on and _player != null and TowerFloors.inside(_player.global_position)     # w121-critic: in the 2.6 m stairwell of a walk-in tower a lens 1.0 to 1.4 m from the head filled the phone screen with the back of his head
	var more := TOWER_FADE_MORE * (1.0 - _crane_k)          # w136-leftovers: a crane lens looks down past the head (the back of the head no longer fills the screen)
	if not crane_fade_old:
		more = maxf(more, CRANE_FADE_FLOOR)                  # w136-integrator: ... but a lens under 1 m from the head still hides him (test_critic_w121 "cam": 1 opaque view on the stairs)
	var f0 := FADE_START + (more if tower else 0.0)
	var f1 := FADE_END + (more if tower else 0.0)
	var f := 0.0 if driving else clampf((f0 - cam_dist) / (f0 - f1), 0.0, 1.0)
	f = f * f * (3.0 - 2.0 * f)
	if absf(f - hero_fade) < 0.002 and f != 1.0 and f != 0.0:
		return
	hero_fade = f
	if _player != null and _player.body != null and _player.body.has_method(&"set_fade"):
		_player.body.call(&"set_fade", f)


## The camera position the current look angles give without any collision, used by aim_at().
func _camera_rest_position() -> Vector3:
	var ads_s := clampf(_ads.x, 0.0, 1.0)
	var hs := HeroPresentation.camera_scale()
	var dist := lerpf(HIP_DIST, ADS_DIST, ads_s) * float(hs["dist"])
	var shoulder := lerpf(HIP_SHOULDER, ADS_SHOULDER, ads_s) * float(hs["shoulder"])
	var base := _pos_cur
	if is_instance_valid(_follow) and _follow.is_inside_tree():
		base = _follow.global_position
	var b := Basis.from_euler(Vector3(pitch + recoil_pitch, yaw + recoil_yaw, 0.0), EULER_ORDER_YXZ)
	return base + Vector3(0.0, EYE_HEIGHT * float(hs["eye"]) + ADS_LIFT * ads_s, 0.0) + b * Vector3(shoulder, 0.0, dist)


## The camera must never keep chasing something that is gone: a vehicle that was freed, deactivated, hidden or exploded, or that the player no longer sits in.
func _check_follow() -> void:
	if _player == null:
		return
	if _mode == &"vehicle":
		var bad := not is_instance_valid(_follow) or not _follow.is_inside_tree() or _player.vehicle == null
		if not bad:
			bad = not _follow.visible or _follow.get(&"active") == false or _follow.get(&"dead") == true
		if bad:
			recover_to_player()
	elif not is_instance_valid(_follow) or _follow != _player:
		_follow = _player
		_snap_follow()


func _update_view(dt: float) -> void:
	_check_follow()
	var state := Game.state
	var playing := state == &"play"
	var drv := _mode == &"vehicle"

	# --- what the player is doing (a pause freezes the view as it is, it does not zoom out)
	var live := playing or state == &"paused"
	var aiming := live and not drv and _player != null and _player.aiming
	var sprinting := live and not drv and _player != null and _player.sprinting
	_ads = PlayerUtil.spring(_ads, 1.0 if aiming else 0.0, ADS_OMEGA, dt)
	var ads_s := clampf(_ads.x, 0.0, 1.0)
	_sprint = PlayerUtil.damp(_sprint, 1.0 if sprinting else 0.0, 7.0, dt)
	_mode_mix = PlayerUtil.damp(_mode_mix, 1.0 if drv else 0.0, 4.0, dt)
	var orbit_on := state == &"menu" or state == &"win"
	var dead_on := state == &"dead"
	_orbit_w = PlayerUtil.damp(_orbit_w, 1.0 if orbit_on else 0.0, 1.8 if orbit_on else 4.5, dt)    # drift in slowly, snap back to gameplay quickly
	_dead_w = PlayerUtil.damp(_dead_w, 1.0 if dead_on else 0.0, 2.0 if dead_on else 4.5, dt)
	_dead_age = _dead_age + dt if dead_on else 0.0
	free_look = maxf(0.0, free_look - dt)

	# --- vehicle chase: the view eases toward the heading unless the player is looking around
	var veh_speed := 0.0
	if drv:
		veh_speed = _vehicle_speed()
		if playing:
			_poll_vehicle_input(dt)
		var sight: bool = tank_sight_on and is_instance_valid(_follow) and _follow.get(&"cls") == &"tank" and _sight_for == _follow and absf(veh_speed) < TANK_RECENTRE and _back_w < 0.01
		if playing and free_look <= 0.0 and not sight:
			var hood := veh_view == 2
			var want_yaw := _vehicle_heading() + _drift_offset(veh_speed) + PI * _back_w
			yaw = PlayerUtil.damp_angle(yaw, want_yaw, 14.0 if hood else (3.4 if absf(veh_speed) > 2.0 else 0.8) + 5.0 * _back_w, dt)
			pitch = PlayerUtil.damp(pitch, -0.06 if hood else _chase_pitch(), 4.0, dt)

	# --- cinematic drift (title screen, victory, death)
	if _orbit_w > 0.001 or _dead_w > 0.001:
		var killer := _killer_yaw() if dead_on else NAN
		if is_nan(killer):
			yaw += (ORBIT_RATE * _orbit_w + DEAD_RATE * _dead_w) * dt
		else:                                # sweep slowly around the line to whatever killed the player, so it stays in the picture
			var arc := lerpf(-DEAD_ARC, DEAD_ARC, clampf(_dead_age / DEAD_ARC_TIME, 0.0, 1.0))
			yaw = PlayerUtil.damp_angle(yaw, killer + arc, 3.0, dt)
			yaw += ORBIT_RATE * _orbit_w * dt
		var pt := ORBIT_PITCH * _orbit_w + DEAD_PITCH * _dead_w
		pitch = lerpf(pitch, pt, 1.0 - exp(-2.5 * dt * maxf(_orbit_w, _dead_w)))

	# --- rifle kick recovery
	_since_kick += dt
	var settle := 1.0 if _since_kick > RECOIL_DELAY else RECOIL_FIRE_RECOVER
	recoil_pitch = PlayerUtil.damp(recoil_pitch, 0.0, RECOIL_RATE * settle, dt)
	recoil_yaw = PlayerUtil.damp(recoil_yaw, 0.0, RECOIL_RATE * 1.3 * settle, dt)
	if recoil_pitch < 0.00005:
		recoil_pitch = 0.0
	if absf(recoil_yaw) < 0.00005:
		recoil_yaw = 0.0

	# --- distance, shoulder, height and FOV for the current situation
	var hs := HeroPresentation.camera_scale()
	var foot_dist := lerpf(HIP_DIST, ADS_DIST, ads_s) * float(hs["dist"]) * (INTERIOR_ARM_SCALE if _indoor() else 1.0)      # a shorter arm in the tight rooms of a generated interior
	var foot_shoulder := lerpf(HIP_SHOULDER, ADS_SHOULDER, ads_s) * float(hs["shoulder"])
	var foot_fov := lerpf(lerpf(FOV_HIP, FOV_HIP + (FOV_SPRINT - FOV_HIP) * HeroPower.f("sprint") * (0.4 if UiSettings.s_reduce_motion else 1.0), _sprint), ads_fov, ads_s)
	var vp := _vehicle_params(veh_speed) if drv else {"dist": VEH_DIST, "height": VEH_HEIGHT, "fov": VEH_FOV, "fwd": 0.0}
	var veh_dist: float = vp["dist"]
	var veh_fov: float = vp["fov"]
	_veh_dist_now = veh_dist
	var dist := lerpf(foot_dist, veh_dist, _mode_mix)
	var shoulder := lerpf(foot_shoulder, 0.0, _mode_mix)
	var height := lerpf(EYE_HEIGHT * float(hs["eye"]) + ADS_LIFT * ads_s, float(vp["height"]), _mode_mix)
	var fov_target := lerpf(foot_fov, veh_fov, _mode_mix)
	if _indoor():
		height += (INTERIOR_LIFT + INTERIOR_LIFT_SQUEEZE * clampf((1.0 - _ratio) / 0.6, 0.0, 1.0)) * (1.0 - _mode_mix)
		fov_target += INTERIOR_FOV_BOOST * clampf((1.0 - _ratio) / 0.5, 0.0, 1.0) * (1.0 - _mode_mix)     # _ratio: last frame's arm fraction (the wall pull-in)
	var tight_t := 0.0
	if not drv and playing and not _indoor():    # DOOR FRAMING: the arm length of last frame (the wall pull-in) drives it, eased so a doorway never snaps the view
		var arm_now := minf(sqrt(shoulder * shoulder + dist * dist) * _ratio, _arm_raw)
		var nominal := sqrt(shoulder * shoulder + dist * dist)
		tight_t = clampf((DOOR_ARM - arm_now) / (DOOR_ARM - MIN_ARM), 0.0, 1.0) * clampf((nominal - arm_now) / 0.6, 0.0, 1.0)     # only a wall's shortfall counts: the short aimed arm is not a door
		tight_t = tight_t * tight_t * (3.0 - 2.0 * tight_t)
	door_tight = tight_t if dt <= 0.0 else PlayerUtil.damp(door_tight, tight_t, 4.0 if tight_t > door_tight else 2.2, dt)
	height += minf(DOOR_LIFT, DOOR_LIFT_K * sqrt(shoulder * shoulder + dist * dist) * _ratio) * door_tight
	fov_target += DOOR_FOV * door_tight
	var snk: SnakeTraversal = _player.snake if (_player != null and not drv) else null            # QUANTUM SNAKES: a longer arm, a wider lens, a bank and a lean after the direction of travel (scripts/quantum/snake_camera.gd)
	if snk != null:
		snk.cam.update(snk, dt, free_look > 0.0)
		if snk.cam.active:
			dist += snk.cam.dist_add
			height += snk.cam.height_add
			shoulder *= snk.cam.shoulder_k
			fov_target += snk.cam.fov_add
			if playing and dt > 0.0:
				if not is_nan(snk.cam.yaw_to):
					yaw = PlayerUtil.damp_angle(yaw, snk.cam.yaw_to, snk.cam.yaw_rate, dt)
				if not is_nan(snk.cam.pitch_to):
					pitch = PlayerUtil.damp(pitch, snk.cam.pitch_to, snk.cam.pitch_rate, dt)
	if _orbit_w > 0.001:
		dist = lerpf(dist, ORBIT_DIST, _orbit_w)
		shoulder = lerpf(shoulder, 0.0, _orbit_w)
		height = lerpf(height, ORBIT_HEIGHT, _orbit_w)
		fov_target = lerpf(fov_target, ORBIT_FOV, _orbit_w)
	if _dead_w > 0.001:
		dist = lerpf(dist, DEAD_DIST, _dead_w)
		shoulder = lerpf(shoulder, 0.3, _dead_w)
		height = lerpf(height, DEAD_HEIGHT, _dead_w)
		fov_target = lerpf(fov_target, DEAD_FOV, _dead_w)
	if dt <= 0.0:
		_fov = fov_target
	else:
		_fov = PlayerUtil.damp(_fov, fov_target, 10.0, dt)
	_fov_punch = PlayerUtil.damp(_fov_punch, 0.0, 9.0, dt)
	_punch = PlayerUtil.damp(_punch, 0.0, 16.0, dt)
	camera.fov = _fov + _fov_punch

	# --- landing dip (a damped spring)
	# Sub-stepped: one explicit step of this stiff spring blows up at 10 fps (dt 0.1) and flings the camera thousands of metres away ("the world is gone" on a
	# phone that drops frames in a firefight); at most 8 ms per step is stable for any frame time. Clamped as a last line of defence.
	var left := dt
	while left > 0.0:
		var h := minf(left, 0.008)
		_bump_v += (-_bump * 220.0 - _bump_v * 18.0) * h
		_bump += _bump_v * h
		left -= h
	_bump = clampf(_bump, -0.6, 0.6)
	_bump_v = clampf(_bump_v, -9.0, 9.0)

	# --- pivot: the target plus the eye height. A vehicle is followed at its real position of this very frame (lockstep, see the header),
	# the player at the interpolated physics position.
	var base := _pos_cur
	if drv and is_instance_valid(_follow) and _follow.is_inside_tree():
		base = _follow.global_position
	elif dt > 0.0:
		base = _pos_prev.lerp(_pos_cur, Engine.get_physics_interpolation_fraction())
	base.y += pivot_y_offset
	if drv and veh_view == 2 and is_instance_valid(_follow):
		base += -_follow.global_transform.basis.z * float(vp["fwd"])       # the hood camera sits ahead of the car's centre, at the driver's eye
	_last_base = base
	_pivot_pos = base + Vector3(0.0, height, 0.0)
	var yaw_t := yaw + recoil_yaw
	var pitch_t := clampf(pitch + recoil_pitch - DOOR_PITCH * door_tight, -1.3, 1.25)
	var aim_basis := Basis.from_euler(Vector3(pitch_t, yaw_t, 0.0), EULER_ORDER_YXZ)
	global_transform = Transform3D(aim_basis, _pivot_pos)

	# --- w135-polish SHOULDER SWAP: in a tight room / lobby / stairwell a wall right beside the hero on the shoulder side cut the arm to 0.4-0.9 m (the hero faded out and the wall filled the
	# phone screen: critic w134, the lobby of a walk-in building). The arm swings to the middle or the other shoulder, whichever leaves the longest free arm.
	if not drv and _indoor() and not lobby_old():
		shoulder *= _shoulder_swap(aim_basis, shoulder, dist, dt)
	elif _shoulder_k != 1.0:
		_shoulder_k = 1.0
	# --- spring arm: points from the head to the camera including the shoulder offset, so a wall beside the player pulls the camera in too
	var a := atan2(shoulder, dist)
	arm.rotation = Vector3(0.0, a, 0.0)
	arm.spring_length = sqrt(shoulder * shoulder + dist * dist)
	arm.notification(Node.NOTIFICATION_INTERNAL_PHYSICS_PROCESS)
	var arm_len := maxf(arm.spring_length, 0.001)
	var arm_free := arm.get_hit_length()
	_arm_raw = arm_free
	through_wall = false
	if not drv and arm_free < THROUGH_ARM - 0.02 and not _indoor() and not _cine_active_now():
		var ad := aim_basis * Vector3(sin(a), 0.0, cos(a))
		_probe.collision_mask = Game.L_WORLD
		_probe.from = _pivot_pos
		_probe.to = _pivot_pos + ad * (arm_len + 0.3)
		var wh := get_world_3d().direct_space_state.intersect_ray(_probe)
		if not wh.is_empty() and (wh["normal"] as Vector3).dot(ad) < -0.55 and _is_facade(wh):   # a building wall that faces the hero and the lens (not a pole, a kerb, a car or a test box)
			through_wall = true
			arm_free = minf(THROUGH_ARM, arm_len)
	var free_ratio := clampf(arm_free / arm_len, minf(1.0, (INTERIOR_MIN_ARM if _indoor() else MIN_ARM * clampf(float(hs["eye"]), 1.0, 1.3)) / arm_len), 1.0)     # never closer than MIN_ARM, even inside a wall
	if free_ratio < _ratio and dt > 0.0 and snk != null and snk.cam.active:
		_ratio = maxf(free_ratio, PlayerUtil.damp(_ratio, free_ratio, snake_pull_in, dt))      # a snake state passes facades at 20 to 45 m/s: a wall behind the hero draws the arm in over a few frames; the old cut moved the lens 2 to 5 m in ONE frame (critic 115 look)
	elif free_ratio < _ratio or dt <= 0.0:
		_ratio = free_ratio                  # walls pull the camera in at once
	else:
		_ratio = PlayerUtil.damp(_ratio, free_ratio, 5.0, dt)    # and let it out gently
	var cam_pos := _pivot_pos + (aim_basis * Vector3(sin(a), 0.0, cos(a))) * (arm.spring_length * _ratio)
	cam_pos = _stair_crane(cam_pos, aim_basis * Vector3(sin(a), 0.0, cos(a)), arm.spring_length, drv, dt)     # w136-leftovers: a short arm in a walk-in tower lifts the lens over the head
	cam_pos = FreedomData.ramp_clear(cam_pos)                    # w137-w136left: the lens never sits inside a stunt ramp (on foot or in the chase view): it rides over the deck
	cam_pos = _chase_sightline(cam_pos, drv, dt, _short_arm_tilt(drv, height), _pivot_pos + (aim_basis * Vector3(sin(a), 0.0, cos(a))) * arm.spring_length)       # w138: no building between the chase lens and the vehicle
	if drv and veh_view != 2:
		cam_pos = _chase_vehicle_clear(cam_pos)
		if TANK_LOW and veh_view == 0 and is_instance_valid(_follow) and _follow.get(&"cls") == &"tank":      # w150: behind a level gun sight the tank hung half under the picture: the lens comes down (the arm is
			var full := clampf((arm_free / arm_len - 0.6) / 0.3, 0.0, 1.0)                                  # still swung over the hull, so nothing new can block it), the whole hull is in view
			full *= lerpf(0.36, 0.6, clampf(-pitch / 0.22, 0.0, 1.0))                                          # the chase view looks down: the lens hangs higher there, and must stay under the lanterns over the street
			_tank_drop = full * height if dt <= 0.0 else PlayerUtil.damp(_tank_drop, full * height, 4.0, dt)
			cam_pos.y = maxf(cam_pos.y - _tank_drop * _mode_mix, base.y + 1.6)

	if not _props_excluded:
		_exclude_props()

	# --- squeezed against a wall: slide toward the free shoulder and a little up (see the header)
	var squeeze := 0.0 if drv else clampf((SQUEEZE_START - arm_free) / (SQUEEZE_START - MIN_ARM), 0.0, 1.0)
	var swing_target := 0.0
	if squeeze > 0.0 and dt > 0.0:
		swing_target = squeeze * SQUEEZE_SIDE * _free_side(aim_basis.x)
	_swing = swing_target if dt <= 0.0 else PlayerUtil.damp(_swing, swing_target, 9.0, dt)
	if absf(_swing) > 0.001:
		cam_pos += aim_basis.x * _swing + aim_basis.y * (absf(_swing) / SQUEEZE_SIDE * SQUEEZE_UP)

	if not drv and not _indoor() and playing:
		cam_pos += _prop_avoid(cam_pos, _pivot_pos, dt)
		cam_pos = _vehicle_avoid(cam_pos, _pivot_pos, dt)
		cam_pos = _canopy_clear(cam_pos, _pivot_pos, dt)
	elif _prop_push != Vector3.ZERO:
		_prop_push = Vector3.ZERO
		_veh_ratio = 1.0

	# --- roll, bob, shake
	var strafe := 0.0
	var speed_h := 0.0
	if _player != null and playing and not drv:
		strafe = _player.input_strafe
		speed_h = Vector2(_player.velocity.x, _player.velocity.z).length()
	_bob_t += dt * (3.0 + speed_h * 1.1)
	var body_loco: Locomotion = _player.body.loco if (_player != null and playing and not drv and _player.body != null) else null
	var gait_bob := body_loco != null and body_loco.rig != null and speed_h > 0.5 and _player.is_on_floor()
	if gait_bob:                                    # the bob follows the hero's own steps (two bumps per gait cycle, a continuous phase), so the camera never beats against the feet
		_bob_t = body_loco.rig.phase * 2.0
	var roll_target := -strafe * 0.014 * (1.0 - ads_s) + sin(_bob_t * 0.5) * 0.0035 * _sprint + (_air_roll() if drv else 0.0) + (snk.cam.roll if snk != null else 0.0)
	_roll = PlayerUtil.damp(_roll, roll_target, 8.0, dt)
	var shake := clampf(FX.shake_amount, 0.0, 1.0)
	var s_off := Vector3.ZERO
	var s_rot := Vector3.ZERO
	if shake > 0.001:
		_shake_t += dt
		var amp := minf(shake * 0.17, SHAKE_MAX_OFF)
		s_off = Vector3(PlayerUtil.wobble(_shake_t, 31.0, 47.0, 0.3), PlayerUtil.wobble(_shake_t, 37.0, 53.0, 1.7), PlayerUtil.wobble(_shake_t, 29.0, 43.0, 3.1)) * amp
		s_rot = Vector3(PlayerUtil.wobble(_shake_t, 33.0, 51.0, 2.2), PlayerUtil.wobble(_shake_t, 39.0, 49.0, 4.1), PlayerUtil.wobble(_shake_t, 27.0, 41.0, 5.3)) * minf(shake * 0.018, SHAKE_MAX_ROT)
	var bob_y := sin(_bob_t) * 0.012 * minf(1.0, speed_h / 6.0) * (1.0 - ads_s * 0.7)
	if not gait_bob:
		_bob_gain = PlayerUtil.damp(_bob_gain, 0.0, 10.0, dt)
	else:
		_bob_gain = PlayerUtil.damp(_bob_gain, 1.0, 10.0, dt)
	bob_y *= _bob_gain
	var cam_basis := Basis.from_euler(Vector3(pitch_t + s_rot.x - _short_arm_tilt(drv, height) - _crane_tilt - _los_tilt, yaw_t + s_rot.y, _roll + s_rot.z), EULER_ORDER_YXZ)
	cam_pos += cam_basis * Vector3(s_off.x, s_off.y + bob_y + _bump, s_off.z + _punch)
	if _indoor():
		cam_pos = _keep_out_of_walls(cam_pos)           # a squeeze slide or a shake must never put the camera in a wall or a door frame of a tight room
	cam_pos.y = maxf(cam_pos.y, base.y + 0.25)          # never below the feet, even with a pitched-up low camera
	if not cam_pos.is_finite():                         # a broken position must never freeze the picture: fall back to the pivot
		cam_pos = _pivot_pos + Vector3(0.0, 1.0, 3.0)
		if not cam_pos.is_finite():
			cam_pos = Vector3(0.0, 3.0, 5.0)
	_update_fade((cam_pos - (base + Vector3(0.0, EYE_HEIGHT, 0.0))).length() if not drv else arm.spring_length * _ratio, drv)     # the real lens-to-head distance: a lens that slid to the shoulder or rose over the head sees the whole hero
	if _blink_off != Vector3.ZERO:                       # w150: a quick blink pulls the lens after him in a tenth of a second instead of cutting
		cam_pos += _blink_off
		_blink_off = _blink_off * exp(-24.0 * dt / maxf(Engine.time_scale, 0.05)) if _blink_off.length() > 0.05 else Vector3.ZERO
	camera.global_transform = Transform3D(cam_basis, cam_pos)
	if _cine_ttl > 0.0:
		_cine_ttl = maxf(_cine_ttl - dt / maxf(Engine.time_scale, 0.05), 0.0) if dt > 0.0 else _cine_ttl
		if _cine_xf.origin.is_finite() and _cine_xf.basis.is_finite():
			camera.global_transform = _cine_xf
			camera.fov = clampf(_cine_fov, 20.0, 120.0)


func _cine_active_now() -> bool:
	return _cine_ttl > 0.0


## True when a ray hit is a part of a building: a core block's box (a shape named Building*) or a streamed chunk body (Chunk*). Only those are see-through from behind (THROUGH_ARM).
func _is_facade(hit: Dictionary) -> bool:
	var body := hit.get("collider") as Node
	if body == null:
		return false
	if String(body.name).begins_with("Chunk"):
		return true
	var sb := body as CollisionObject3D
	if sb == null or not hit.has("shape"):
		return false
	var owner_id := sb.shape_find_owner(int(hit["shape"]))
	if owner_id < 0:
		return false
	var cs := sb.shape_owner_get_owner(owner_id) as Node
	return cs != null and String(cs.name).begins_with("Building")
