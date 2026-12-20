class_name AimAssist
extends Node
## Soft aim assist for touch (and optional on mouse): near an enemy the look slows down (look_scale) and the view is nudged toward it (magnetism) while the trigger or
## ADS is held. Off for the Pulse Lance (the sniper rewards precision). `auto_fire` (a setting, off by default) holds the trigger while the crosshair is on a target.
## The pure maths are static so tests need no scene. Settings come from UiSettings (assist, auto_fire) through load_settings().

const CONE := 0.09                  ## radians off the crosshair where assist begins (about 5 degrees)
const SLOW_MIN := 0.45              ## look speed multiplier right on a target
const PULL := 1.6                   ## magnetism, fraction of the angular error closed per second
const PULL_MAX := 0.9               ## rad/s cap
const RANGE := 60.0
const LOS_CHECKS := 4                ## rays a frame spent on candidates (nearest to the crosshair first)
## Right-stick aiming (a controller) gets a stronger assist than touch: a wider cone, a deeper slowdown and a harder pull.
const PAD_CONE := 1.6
const PAD_SLOW_MIN := 0.3
const PAD_PULL := 2.2
const PAD_PULL_MAX := 1.3

## Hit reaction strength per weapon (flinch / stagger on the enemy): the scatter and lance rock a target, the carbine only flinches it.
const STAGGER0 := {&"carbine": 0.4, &"scatter": 0.9, &"lance": 1.5, &"grenade": 1.2, &"minigun": 0.15, &"akimbo": 0.3, &"arc": 0.7, &"revolver": 1.1, &"whip": 0.9, &"blade": 1.0, &"pistol": 0.35, &"marksman": 0.8, &"breacher": 0.8, &"rocket": 1.3, &"swarm": 0.15, &"vector": 0.3, &"battle": 0.6, &"sawn": 1.0, &"auto": 0.6, &"bolt": 1.4, &"dmr": 0.9, &"knife": 0.5, &"magnum": 1.0, &"mpistol": 0.15, &"stun": 0.6, &"ranger": 0.4, &"bullpup": 0.4, &"lmg": 0.25, &"amr": 1.6, &"xbow": 0.8, &"flame": 0.1, &"katana": 0.8, &"bat": 2.0,
	&"qsuper": 0.4, &"qlink": 0.4, &"qcollapse": 1.5, &"qblink": 0.5, &"qphase": 0.4, &"qstasis": 0.2,
	&"eplasma": 0.5, &"erepeat": 0.15, &"espike": 0.3, &"ebeam": 1.4, &"eblade": 1.0, &"emaul": 2.0, &"epod": 1.2, &"railgun": 1.8, &"chaingun": 0.15, &"cmissile": 1.3, &"napalm": 0.3, &"sing": 1.0, &"orbital": 1.0, &"seeker": 1.4, &"tknife": 0.6}
static var STAGGER: Dictionary = STAGGER0.merged(WeaponDefs.pack_dict("stagger"))   ## the roster packs add theirs (WeaponDefs.PACKS)

static var enabled := true
static var auto_fire := false

var on_target := false              ## a shot fired now would hit this enemy (its real shape, nothing in the way): the HUD tints the crosshair and brackets it
var aim_zone: StringName = &""      ## head / body / legs of that hit
var target: Node3D
var _p: Player


static func load_settings() -> void:
	var s := UiSettings.new()
	enabled = s.aim_assist
	auto_fire = s.auto_fire


## True for weapons the assist applies to (every weapon but the Pulse Lance).
## A taller hero looks down on enemies from higher up: the assist cone grows with the eye height (1.0 .. 1.3).
static func cone_scale() -> float:
	return clampf(float(HeroPresentation.camera_scale()["eye"]), 1.0, 1.3)


static func applies_to(weapon_id: StringName) -> bool:
	return weapon_id != &"lance"


## Look speed multiplier for a target `ang` radians off the crosshair whose body spans `rad_ang` radians: 1 outside the cone, SLOW_MIN on it.
static func slow_factor(ang: float, rad_ang: float, pad := false) -> float:
	var edge := CONE * (PAD_CONE if pad else 1.0) + rad_ang
	if ang >= edge:
		return 1.0
	return lerpf(PAD_SLOW_MIN if pad else SLOW_MIN, 1.0, smoothstep(rad_ang * 0.5, edge, ang))


## Magnetism: the angular correction (radians) toward the target for one frame. Zero on the target's centre line and outside the cone.
static func pull(err: float, ang: float, rad_ang: float, dt: float, pad := false) -> float:
	var edge := CONE * (PAD_CONE if pad else 1.0) + rad_ang
	if ang >= edge:
		return 0.0
	var k := 1.0 - smoothstep(0.0, edge, ang)
	var cap := PAD_PULL_MAX if pad else PULL_MAX
	return clampf(err * (PAD_PULL if pad else PULL) * k * dt, -cap * dt, cap * dt)


func _ready() -> void:
	_p = get_parent() as Player
	load_settings()


## Nearest live enemy in the cone: {node, ang, rad_ang, yaw_err, pitch_err}, empty when none. With `los_from` (the muzzle line's start) a candidate the world or a car hides
## is passed over (the look must not be pulled toward a trooper behind a parked car: the round would hit the car): the nearest one with a clear line wins, at most LOS_CHECKS rays a frame.
func find(origin: Vector3, dir: Vector3, los_from := Vector3.INF) -> Dictionary:
	var cands: Array[Dictionary] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node3D
		if n == null or not n.has_method(&"center") or n.get(&"dead") == true:
			continue
		var c: Vector3 = n.call(&"center")
		var to := c - origin
		var d := to.length()
		if d < 1.0 or d > RANGE or to.dot(dir) <= 0.0:
			continue
		var r := maxf(float(n.get(&"radius")) if n.get(&"radius") != null else 0.5, 0.3)
		var rad_ang := atan(r / d)
		var ang := dir.angle_to(to / d)
		if ang < CONE * cone_scale() * (PAD_CONE if ControllerInput.stick_aim else 1.0) + rad_ang:
			var flat_dir := Vector2(dir.x, dir.z)
			var flat_to := Vector2(to.x, to.z)
			var yaw_err := flat_dir.angle_to(flat_to) if flat_dir.length() > 0.001 and flat_to.length() > 0.001 else 0.0
			var pitch_err := asin(clampf(to.y / d, -1.0, 1.0)) - asin(clampf(dir.y, -1.0, 1.0))
			cands.append({"node": n, "ang": ang, "rad_ang": rad_ang, "yaw_err": yaw_err, "pitch_err": pitch_err, "center": c})
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["ang"]) < float(b["ang"]))
	var checks := 0
	for cd in cands:
		if los_from.is_finite() and _p != null and _p.is_inside_tree():
			if checks >= LOS_CHECKS:
				break
			checks += 1
			if not clear_line(los_from, cd["center"], cd["node"]):
				continue
		cd.erase("center")
		return cd
	return {}


## Nothing of the world or of a vehicle (the hero's own car excepted) between `from` and `to`: the way a round flies. `who` (the target) is ignored.
func clear_line(from: Vector3, to: Vector3, _who: Node3D = null) -> bool:
	var mask := Game.L_WORLD
	if _p == null or _p.get(&"vehicle") == null:
		mask |= Game.L_VEHICLE
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	return _p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _process(dt: float) -> void:
	on_target = false
	aim_zone = &""
	target = null
	var rig: CameraRig = _p.camera_rig if _p != null else null
	if rig == null:
		return
	rig.look_scale = 1.0
	if not Game.is_playing() or _p.weapon == null or not applies_to(_p.weapon.current):
		return
	var aim := _p.get_aim()
	var f := find(aim["origin"], aim["dir"], aim["start"])
	if f.is_empty():
		_trk = null
		return
	target = f["node"]
	var zh := HitZones.of(target, aim["start"], aim["dir"])               # exactly the test a shot makes (zero spread): the real body shape, the world in the way
	on_target = not zh.is_empty() and float(zh["t"]) <= (aim["start"] as Vector3).distance_to(aim["hit"]) + 0.05
	if on_target:
		aim_zone = zh["zone"]
	if not enabled:
		_trk = null
		return
	var rad_ang: float = f["rad_ang"]
	var pad := ControllerInput.stick_aim
	rig.look_scale = slow_factor(f["ang"], rad_ang, pad)
	if Input.is_action_pressed(&"fire") or Input.is_action_pressed(&"aim"):
		# yaw_err is the 2D (x,z) angle, which runs opposite to the Node3D yaw
		rig.yaw -= pull(f["yaw_err"], f["ang"], rad_ang, dt, pad)
		rig.pitch = clampf(rig.pitch + pull(f["pitch_err"], f["ang"], rad_ang, dt, pad), CameraRig.PITCH_MIN, CameraRig.PITCH_MAX)
		_track_air(rig, aim["origin"], dt)
	else:
		_trk = null


## w145 AIR TRACKING (score_w144: "air_gunship 5440 -> 5062 (-7 %)"; measured: the hero's rounds hurt it in 8 of 61 aim passes). A flying target crosses the view at about
## 0.45 rad/s (the gunship orbits 34 m out at 17 m/s) and the magnetism above closes only a share of the ERROR each second: it never leads, so a thumb that was on the gunship
## was 3 m behind it 0.2 s later. While the trigger (or ADS) is held on a flying enemy inside the cone, the view now also FOLLOWS the target's own motion across the sky:
## TRACK_K of the change of its bearing since the last frame, at most TRACK_MAX rad/s. The thumb still has to find it and to correct; ground enemies are as before.
const TRACK_K := 0.9
const TRACK_MAX := 1.4
var _trk: Node3D
var _trk_yaw := 0.0
var _trk_pitch := 0.0
var tracked := 0.0                  ## radians the view was carried so far (tests)


func _track_air(rig: CameraRig, origin: Vector3, dt: float) -> void:
	if not RosterBoss.air_amp or target == null or target.get(&"cls") != AlienSpecies.AIR:
		_trk = null
		return
	var to: Vector3 = (target.call(&"center") as Vector3) - origin
	var d := to.length()
	if d < 1.0:
		_trk = null
		return
	var yaw := Vector2(to.x, to.z).angle()
	var pitch := asin(clampf(to.y / d, -1.0, 1.0))
	if _trk == target and dt > 0.0:
		var cap := TRACK_MAX * dt
		var dy := clampf(wrapf(yaw - _trk_yaw, -PI, PI) * TRACK_K, -cap, cap)
		var dp := clampf((pitch - _trk_pitch) * TRACK_K, -cap, cap)
		rig.yaw -= dy                                           # the 2D (x,z) angle runs opposite to the Node3D yaw, as above
		rig.pitch = clampf(rig.pitch + dp, CameraRig.PITCH_MIN, CameraRig.PITCH_MAX)
		tracked += absf(dy) + absf(dp)
	_trk = target
	_trk_yaw = yaw
	_trk_pitch = pitch


## True when auto-fire should hold the trigger this frame. w137-combat, by the kind of the weapon in hand (it held the trigger only while on target, whatever the weapon):
##   charge  held while on target until the charge is FULL, then let go (the shot leaves on target); a target that slides off mid-charge drops the charge (no shot off target)
##   melee   only with the target inside the blade's reach (a lunge blade: its dash), never a swing at a man 30 m away
##   others  while on target, as before
var _auto_charging := false

func wants_auto_fire() -> bool:
	if not (auto_fire and _p != null and _p.weapon != null and applies_to(_p.weapon.current)):
		_auto_charging = false
		return false
	var w := _p.weapon
	match w.current_kind():
		"charge":
			if on_target and w.charge < 1.0 and w.ammo > 0:
				_auto_charging = true
				return true
			if _auto_charging:
				_auto_charging = false
				if not on_target and not Input.is_action_pressed(&"fire"):
					w.charge = 0.0                          # off target mid-charge: the charge is dropped, nothing leaves the barrel
			return false
		"melee":
			return on_target and in_melee_reach(w, target)
	return on_target


## The target is inside the reach of the blade in hand (its lunge dash too).
func in_melee_reach(w: PlayerWeapon, t: Node3D) -> bool:
	if t == null or not is_instance_valid(t) or _p == null:
		return false
	var c: Vector3 = t.call(&"center") if t.has_method(&"center") else t.global_position
	var flat := Vector2(c.x - _p.global_position.x, c.z - _p.global_position.z).length() - PlayerWeapon._radius_of(t)
	return flat <= maxf(float(w.def.get("reach", 2.5)), float(w.def.get("lunge_tap", 0.0)))


static func stagger_for(weapon_id: StringName) -> float:
	return float(STAGGER.get(weapon_id, 0.4))
