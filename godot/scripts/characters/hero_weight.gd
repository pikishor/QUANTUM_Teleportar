class_name HeroWeight
extends RefCounted
## w148-look: the hero has mass. HeroAnimPolish leans his chest by 2 to 3 degrees and drops the pelvis by 1 cm for a start, a stop or a landing: at 390 lines nobody saw it. This layer moves the
## PELVIS over feet that stay where they are (CharacterRig.weight_hips: the knees bend for it) and lets the chest follow, on springs that overshoot a little, so every change of speed reads:
##   start    the pelvis drops and pushes ahead, the chest dives into the run
##   stop     the chest is thrown back over a deep braking crouch, rocks forward once and settles
##   turn     he banks into the curve, the hips swing out
##   landing  the knees take the fall: a dip by the fall speed (up to 26 cm), chest over the knees, then up again
##   hit      the pelvis is knocked the way the blow goes, one knee gives, the chest whips after it
## W148_OLD=1: off.
static var on := OS.get_environment("W148_OLD") != "1"

const WALK_TALL := 0.085            ## w149: rad the chest comes up at a walk (he strolled bent over his gun like a stalker)
const BANK_MORE := 0.15             ## w149: rad more tilt of the shoulders in a full-speed turn
static var look_on := OS.get_environment("W149_OLD") != "1"

const SWAY_W := 8.5                 ## rad/s and damping ratio of the start / stop spring
const SWAY_Z := 0.42
const DV := 6.0                     ## m/s of speed change that gives a full sway
const LAND_W := 10.5
const LAND_Z := 0.62
const LAND_MIN := 2.2               ## m/s of fall below which a landing is a step
const LAND_REF := 13.0
const STEP_RATE := 0.9              ## m/s the pelvis moves under a start, a stop or a turn
const DROP_RATE := 0.36             ## m/s up or down
const HIT_W := 11.0
const HIT_Z := 0.5

var sway := Vector2.ZERO            ## x right, y forward: how far the body is behind its own change of speed (1 = a full sway)
var bank := 0.0                     ## + = leans left
var dip := 0.0                      ## landing compression 0..1
var knock := Vector2.ZERO           ## x right, y back: the pelvis knocked by a hit
var landings := 0
var hits := 0
var hips := Vector3.ZERO            ## what was added this frame (tests)
var torso := Vector3.ZERO

var carriage := Vector3.ZERO        ## w149: the part of `torso` that reads from behind (x chest up at a walk, y shoulders turned by a stop / start, z shoulders tilted into a turn)

var _walk := 0.0
var _brake_side := 1.0
var _sway_v := Vector2.ZERO
var _dip_v := 0.0
var _knock_v := Vector2.ZERO
var _knock_k := 0.0
var _vel := Vector2.ZERO
var _have := false
var _air := false
var _fall := 0.0
var _since_land := 0.0
var _side := 1.0
var _last := Vector3.ZERO


func reset() -> void:
	sway = Vector2.ZERO
	bank = 0.0
	dip = 0.0
	knock = Vector2.ZERO
	_sway_v = Vector2.ZERO
	_dip_v = 0.0
	_knock_v = Vector2.ZERO
	_knock_k = 0.0
	_have = false
	_last = Vector3.ZERO
	_air = false
	_fall = 0.0
	hips = Vector3.ZERO
	torso = Vector3.ZERO


## A blow from `from` (body space: x right, y front, the side it came from), 0..1.5.
func hit(from: Vector2, strength: float) -> void:
	if not on:
		return
	hits += 1
	var f := from if from.length() > 0.1 else Vector2(0.0, 1.0)
	f = f.normalized() * clampf(strength, 0.35, 1.3)
	_knock_v += Vector2(-f.x, f.y) * 17.0
	_knock_k = maxf(_knock_k, clampf(strength, 0.35, 1.0))
	_side = -_side


## One rendered frame, after the other layers wrote the rig's inputs and before CharacterRig.apply(). `vel` body space (x right, y forward) m/s, `calm` 0..1 (1 = both hands on an aimed gun:
## the chest stays quiet, the knees still work), `free` false in poses that own the whole body (cover, vault, wall, slam, rope).
func update(dt: float, rig: CharacterRig, vel: Vector2, yaw_rate: float, grounded: bool, vy: float, calm: float, free: bool) -> void:
	hips = Vector3.ZERO
	torso = Vector3.ZERO
	rig.weight_hips = Vector3.ZERO
	carriage = Vector3.ZERO
	if not on or dt <= 0.0:
		return
	var dv := vel - _vel if _have else Vector2.ZERO
	_vel = vel
	_have = true
	if dv.length() > 9.0:                                    # a teleport, not a push
		dv = Vector2.ZERO
	if not grounded:
		_air = true
		_since_land = 0.0
		_fall = maxf(_fall, -vy)
	elif _air:
		_since_land += dt
		if not free and _since_land < 0.35:                  # the fall pose still owns the body for a few frames after the soles touch: the knees take the fall as soon as it lets go
			pass
		else:
			_air = false
		if not _air and _fall > LAND_MIN and free:
			landings += 1
			_dip_v += clampf((_fall - LAND_MIN * 0.5) / LAND_REF, 0.12, 1.0) * LAND_W * 2.1
		if not _air:
			_fall = 0.0
	if grounded and free:
		_sway_v += dv / DV * SWAY_W * 1.75
	bank = lerpf(bank, clampf(yaw_rate * vel.length() / 22.0, -1.0, 1.0) if grounded else 0.0, 1.0 - exp(-7.0 * dt))
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 0.008)
		_sway_v += (-SWAY_W * SWAY_W * sway - 2.0 * SWAY_Z * SWAY_W * _sway_v) * h
		sway += _sway_v * h
		_dip_v += (-LAND_W * LAND_W * dip - 2.0 * LAND_Z * LAND_W * _dip_v) * h
		dip += _dip_v * h
		_knock_v += (-HIT_W * HIT_W * knock - 2.0 * HIT_Z * HIT_W * _knock_v) * h
		knock += _knock_v * h
		left -= h
	sway = sway.limit_length(1.25)
	_knock_k = move_toward(_knock_k, 0.0, dt * 1.8)
	if not free or not grounded:
		_last = Vector3.ZERO
		return
	var s := sway
	var stop := maxf(-s.y, 0.0)
	var go := maxf(s.y, 0.0)
	var hk := minf(knock.length(), 1.2)
	hips = Vector3(s.x * 0.05 - bank * 0.05 + knock.x * 0.075,
			-(go * 0.055 + stop * 0.10 + absf(s.x) * 0.05 + absf(bank) * 0.03 + clampf(dip, -0.12, 1.0) * 0.26 + hk * 0.07),
			-go * 0.05 + stop * 0.085 + knock.y * 0.08)
	hips.y = clampf(hips.y, -0.30, 0.025)
	var pace := STEP_RATE if maxf(absf(dip), hk) < 0.04 else 5.0      # a start or a stop never snaps the pelvis (at most 6 mm of height a frame at 60 fps, on top of the gait's own 4 cm); a landing and a blow may
	var want_y := hips.y
	hips = _last.move_toward(hips, pace * minf(dt, 0.034))
	hips.y = move_toward(_last.y, want_y, minf(pace, DROP_RATE if pace == STEP_RATE else 5.0) * minf(dt, 0.034))
	_last = hips
	rig.weight_step = (DROP_RATE if pace == STEP_RATE else 5.0) * minf(dt, 0.034)
	var q := 1.0 - 0.6 * calm
	if look_on:                                               # w149: the follow camera stands BEHIND him: a lean along its axis is invisible, a twist and a tilt of the shoulders are not
		if go < 0.12 and stop < 0.12:
			_brake_side = 1.0 if vel.x >= 0.0 else -1.0       # which shoulder leads is decided before the move, never during it
		var walk := clampf((vel.length() - 0.4) / 0.8, 0.0, 1.0) * (1.0 - clampf((vel.length() - 3.6) / 1.6, 0.0, 1.0))
		_walk = lerpf(_walk, walk, 1.0 - exp(-6.0 * dt))
		var twist := (stop * 0.52 - go * 0.22) * _brake_side
		carriage = Vector3(WALK_TALL * _walk, twist, bank * BANK_MORE + stop * 0.13 * _brake_side - s.x * 0.08) * q
		hips.x -= bank * 0.045 * (1.0 if pace == STEP_RATE else 0.0)
	torso = Vector3(-go * 0.17 + stop * 0.16 - clampf(dip, -0.2, 1.0) * 0.38 + knock.y * 0.2,
			knock.x * 0.22 + _side * _knock_k * 0.0,
			-s.x * 0.12 + bank * 0.17 - knock.x * 0.18) * q
	torso += carriage
	rig.weight_hips = hips
	rig.extra_torso += torso
	rig.head_look.x -= carriage.y * 0.8                       # the face stays with the road while the shoulders turn
	rig.head_look.y += -torso.x * 0.55                        # the eyes stay on the street
