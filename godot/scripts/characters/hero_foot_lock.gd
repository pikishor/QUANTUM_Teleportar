class_name HeroFootLock
extends RefCounted
## w147-models-anim: the hero's feet stand still. The captured gaits (HeroClips) play by distance, but a foot still skated: every clip was played at speeds its stride does not quite fit, two
## clips blend while the speed changes, a stop pulled both feet into the idle stance in a tenth of a second, and a turn on the spot swung them round with the body. This is the last stage of the
## leg pose: after CharacterRig.apply() and the body's placement it looks at the sole (heel, ball and toe tip) in the WORLD, and while a point carries the foot it takes away whatever that
## point moved over the ground since the last frame, with a two-bone solve of the leg (the foot keeps its own roll from heel to toe). In the air the correction eases out into the swing. A
## standing foot that ended up off its spot (a stop, a turn on the spot) takes a small step back to it, one foot at a time.
## No node, no allocation per frame beyond the pose writes. W147_OLD=1: off (the wave 146 legs).

const HOLD_Y := 0.03                   ## m: a point this close to the floor carries the foot fully ...
const FREE_Y := 0.06                   ## ... and not at all from here
const FAST_Y := 0.010                  ## m: ... at a sprint this much higher (the clip's contacts lie 1 to 3.5 cm over the street; the lock sets them down on it)
const LEASH := 0.2                     ## m: the most a planted foot is held away from where the clip wants it
const REACH := 0.42                    ## m: ... and while the other foot is in a step already
const EASE := 13.0                     ## 1/s: how fast the correction leaves a foot in the air
const STAND_V := 0.35                  ## m/s: slower than this is standing (the settle steps)
const WALK_V := 5.0                     ## m/s: up to here a foot that is left behind takes a quick step (faster, it is on the floor for two or three frames only)
const SETTLE := 0.045                  ## m off its spot: a standing foot takes a step
const STEP_S := 0.24                   ## s of a settle step ...
const FAST_S := 0.12                   ## s of a step while he walks (the start of a walk: the foot is picked up and put down, it does not skate)
const STEP_H := 0.055                  ## ... and its height (m)
const CLEAR := 0.032                   ## m: a stepping foot is at least this far off the street, also with the leg at full stretch
const DRAG := 0.035                    ## m: a leg this much too short for its planted foot picks it up (it would drag it over the street)
const SOLE_RISE := 0.0                 ## how much lower the ball bone lies than the heel point on a flat foot (part of the sole's length)

## rad: the smallest angle between shin and foot the lock may make (the boot's shaft comes out behind the shin below it). W147_FLEX=degrees, 0 = no limit (tests).
static var flex := deg_to_rad(float(OS.get_environment("W147_FLEX")) if OS.get_environment("W147_FLEX") != "" else 90.0)
## m: how far a planted foot is held at a run and a sprint (he covers 0.16 m per frame). W147_REACH (tests).
static var reach_fast := float(OS.get_environment("W147_REACH")) if OS.get_environment("W147_REACH") != "" else 0.56
static var on := OS.get_environment("W147_OLD") != "1"

var rig: CharacterRig
var steps := 0                         ## settle steps taken (tests)
var off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      ## the world correction of each foot now
var held: Array[float] = [0.0, 0.0]    ## how much each foot was carried by the floor in the last frame
var _prev: Array = [[], []]            ## the uncorrected points of the last frame
var _step: Array[float] = [-1.0, -1.0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _land: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     ## what the clip has moved since the stepping foot touched down
var _still := 0.0
var _have := false
var _b: Array = []                     ## per leg: [thigh, calf, foot, ball] bone indices
var _pts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _init(r: CharacterRig = null) -> void:
	rig = r
	if r == null:
		return
	var sk := r.skeleton
	for k in 2:
		_b.append([r._idx[CharacterRig.THIGH_L if k == 0 else CharacterRig.THIGH_R], r._idx[CharacterRig.SHIN_L if k == 0 else CharacterRig.SHIN_R],
				r._idx[CharacterRig.FOOT_L if k == 0 else CharacterRig.FOOT_R], sk.find_bone("ball_l" if k == 0 else "ball_r")])
		_prev[k] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


## The skeleton has the bones this needs (the hero's; a trooper or a proxy body has no ball bone).
func usable() -> bool:
	return rig != null and _b.size() == 2 and _b[0].min() >= 0 and _b[1].min() >= 0


func reset() -> void:
	_have = false
	_still = 0.0
	for k in 2:
		off[k] = Vector3.ZERO
		held[k] = 0.0
		_step[k] = -1.0


## One frame, after the pose and the placement. `active` false (air, swimming, seat, climbing, death): the legs are left alone. `floor_l` / `floor_r` = world height of the floor under each foot.
## `grip_l` / `grip_r`: how much of this foot's contact the gait allows (0: the IK gait has it in the air, so however low it swings it is not held).
func update(dt: float, active: bool, speed: float, floor_l: float, floor_r: float, grip_l := 1.0, grip_r := 1.0) -> void:
	if not on or not usable():
		return
	if not active or dt <= 0.0:
		if not active:
			reset()
		return
	var sk := rig.skeleton
	var xf := sk.global_transform
	_still = _still + dt if speed < STAND_V else 0.0
	for k in 2:
		var fb := sk.get_bone_global_pose(_b[k][2])
		var bb := sk.get_bone_global_pose(_b[k][3])
		_pts[0] = xf * (fb * Vector3(0.0, -0.071, 0.03))       # heel, ball, toe tip (LocoQA.foot_points)
		_pts[1] = xf * bb.origin
		_pts[2] = xf * (bb * Vector3(0.0, 0.0, -0.079))
		var low := 0
		for j in range(1, 3):
			if _pts[j].y < _pts[low].y:
				low = j
		var fy := floor_l if k == 0 else floor_r
		var fast := smoothstep(WALK_V, WALK_V + 2.0, speed)
		var pull := false
		var c := 1.0 - clampf((_pts[low].y - fy - HOLD_Y - FAST_Y * fast) / (FREE_Y - HOLD_Y), 0.0, 1.0)
		c *= grip_l if k == 0 else grip_r
		var pv: Array = _prev[k]
		if _have:
			var mv: Vector3 = _pts[low] - (pv[low] as Vector3)
			mv.y = 0.0
			if mv.length() > 0.5:                              # a blink, a respawn: nothing to hold
				off[k] = Vector3.ZERO
				_step[k] = -1.0
			elif _step[k] >= 0.0:
				_step[k] += dt / (STEP_S if speed < STAND_V else FAST_S)
				var u := clampf(_step[k], 0.0, 1.0)
				if u < 0.2:                                    # not off the street yet: he still stands on it
					_from[k] = (_from[k] - mv).limit_length(REACH)
				elif u > 0.85:                                 # down again: from here on it stands
					_land[k] = (_land[k] - mv).limit_length(REACH)
				off[k] = _from[k] * (1.0 - smoothstep(0.18, 0.85, u)) + _land[k]                  # up first, then over, then down: it never brushes the street
				off[k].y = STEP_H * sin(PI * u) + clampf(fy - _pts[low].y, 0.0, 0.05)
				c = 0.0
				if _step[k] >= 1.0:
					_step[k] = -1.0
					off[k] = _land[k]
			else:
				var o := off[k] * lerpf(exp(-EASE * dt), 1.0, c) - mv * c
				o.y = 0.0
				off[k] = o.limit_length(REACH if speed < WALK_V else reach_fast)
				off[k].y = clampf(fy - _pts[low].y, -FREE_Y, 0.05) * smoothstep(0.85, 1.0, c) * fast      # the sprint clip lands 1 to 3.5 cm over the street: the sole comes down on it
				if (grip_l if k == 0 else grip_r) <= 0.0:          # the IK gait's swing dips through the street: the sole is carried over it
					off[k].y = maxf(fy + CLEAR - _pts[low].y, 0.0)
				pull = speed < WALK_V and c > 0.5 and o.length() > REACH + DRAG          # the clip jumped (a hard stop): this foot is picked up in this very frame
				if speed < WALK_V and c > 0.5 and o.length() > LEASH and (_step[1 - k] < 0.0 or (_step[1 - k] > 0.25 and o.length() > REACH * 0.7)):         # the clip has left this foot too far behind: a quick step instead of a slide
					_step[k] = 0.0
					_from[k] = off[k]
					_from[k].y = 0.0
					_land[k] = Vector3.ZERO
					steps += 1
				elif _still > 0.06 and o.length() > SETTLE and _step[1 - k] < 0.0:
					_step[k] = 0.0
					_from[k] = off[k]
					_from[k].y = 0.0
					_land[k] = Vector3.ZERO
					steps += 1
		held[k] = c
		for j in 3:
			pv[j] = _pts[j]
		if off[k].length_squared() > 1e-7:
			_reach(sk, k, xf.basis.inverse() * off[k], xf, low, fy, speed < WALK_V and c > 0.5 and _step[k] <= 0.0, pull)
	_have = true


## Moves the ankle of leg `k` by `d` (skeleton space): thigh and shin turn, the knee keeps its plane, the foot keeps its attitude, unless the shin would lean over it further than the boot bends
## (FLEX): then the foot rolls down flat over its heel first, and after that the heel comes up over the ball. The point that stands on the street stays where it is.
func _reach(sk: Skeleton3D, k: int, d: Vector3, xf: Transform3D, low: int, fy: float, may_step: bool, pull: bool) -> void:
	var it: int = _b[k][0]
	var ic: int = _b[k][1]
	var iq: int = _b[k][2]
	var gt := sk.get_bone_global_pose(it)
	var gc := sk.get_bone_global_pose(ic)
	var gf := sk.get_bone_global_pose(iq)
	var h := gt.origin
	var v1 := gc.origin - h
	var v2 := gf.origin - gc.origin
	var l1 := v1.length()
	var l2 := v2.length()
	if l1 < 0.01 or l2 < 0.01 or (gf.origin + d - h).length() < 0.01:
		return
	var inv := xf.affine_inverse()
	var up := (inv.basis * Vector3.UP).normalized()
	var heel := inv * _pts[0] - gf.origin                      # from the ankle, as the foot is turned now
	var ball := inv * _pts[1] - gf.origin
	var toe := inv * _pts[2] - gf.origin
	var lim := minf(flex, ball.angle_to(-v2))                  # the clip's own bend is always allowed
	var fb := gf.basis
	var foot := gf.origin + d
	var far := maxf((l1 + l2) * 0.997, (gf.origin - h).length())
	var knee := _knee(h, foot, v1, l1, l2, far, gt)
	for pass_i in 3:
		var at := h + (foot - h).limit_length(far)
		var th := lim - ball.angle_to(knee - at)
		var ax := (knee - at).cross(ball)
		if th < 0.005 or ax.length_squared() < 1e-9:
			break
		ax = ax.normalized()
		var flat := clampf(asin(clampf((ball - heel).normalized().dot(up) + SOLE_RISE, -1.0, 1.0)), 0.0, th)
		for part in 2:
			var a := flat if part == 0 else th - flat
			if a <= 0.0:
				continue
			var q := Quaternion(ax, a)
			var piv := heel if part == 0 else (toe if low == 2 else ball)
			foot += piv - q * piv
			heel = q * heel
			ball = q * ball
			toe = q * toe
			fb = Basis(q) * fb
		knee = _knee(h, foot, v1, l1, l2, far, gt)
	var want := foot
	foot = h + (foot - h).limit_length(far)
	if may_step and (pull or (want - foot).slide(up).length() > DRAG):   # out of reach: he picks it up now instead of dragging it
		if _step[k] < 0.0:
			steps += 1
		_step[k] = 0.0
		_from[k] = xf.basis * d
		_from[k].y = 0.0
		_land[k] = Vector3.ZERO
		want = Vector3.INF
	var least := minf(fy, _pts[low].y)                         # never deeper in the street than the clip puts it ...
	if (_step[k] > 0.0 and _step[k] < 0.86) or want == Vector3.INF:
		least = fy + CLEAR                                     # ... and a step is clear of it
	var sole := minf((xf * (foot + heel)).y, minf((xf * (foot + ball)).y, (xf * (foot + toe)).y))
	if sole < least:
		foot += up * (least - sole)
	if foot != want:
		knee = _knee(h, foot, v1, l1, l2, far, gt)
	foot = h + (foot - h).normalized() * clampf((foot - h).length(), absf(l1 - l2) + 0.01, far)
	var nt := Transform3D(Basis(Quaternion(v1.normalized(), (knee - h).normalized())) * gt.basis, h)
	var nc := Transform3D(Basis(Quaternion(v2.normalized(), (foot - knee).normalized())) * gc.basis, knee)
	var pp := sk.get_bone_parent(it)
	var gp := sk.get_bone_global_pose(pp) if pp >= 0 else Transform3D.IDENTITY
	_rot(sk, it, gp.basis.inverse() * nt.basis)
	_rot(sk, ic, nt.basis.inverse() * nc.basis)
	_rot(sk, iq, nc.basis.inverse() * fb)


## Where the knee goes for an ankle at `foot`.
func _knee(h: Vector3, foot: Vector3, v1: Vector3, l1: float, l2: float, far: float, gt: Transform3D) -> Vector3:
	var to := foot - h
	var dist := clampf(to.length(), absf(l1 - l2) + 0.01, far)
	var u := to.normalized()
	var aa := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var hh := sqrt(maxf(l1 * l1 - aa * aa, 0.0))
	var pole := v1 - u * v1.dot(u)
	if pole.length() < 0.004:
		pole = gt.basis * Vector3(0.0, 0.0, -1.0)
		pole -= u * pole.dot(u)
	return h + u * aa + pole.normalized() * hh


func _rot(sk: Skeleton3D, i: int, b: Basis) -> void:
	sk.set_bone_pose_rotation(i, b.get_rotation_quaternion())
