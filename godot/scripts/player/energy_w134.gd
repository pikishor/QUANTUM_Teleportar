class_name EnergyW134
extends RefCounted
## The mechanics of the four energy weapons of wave 134 (scripts/player/weapon_defs_w134.gd), called from PlayerWeapon by the hook lines marked w134-weapons. All static: the state that has to
## live between frames sits on the PlayerWeapon (`w134_tap`, `w134_full`), the counters here are for the tests and the HUD.
##   tap_shot (HEXCHARGE PISTOL)  a release below min_charge fires a LIGHT bolt for tap_shot of the damage (the old charge rule cancelled it: a tap did nothing)
##   charge_break                 a FULL charge breaks a frontal shield and hits armour x armour_k (heavies, shield troopers, brutes, walkers, bosses, drones, vehicles)
##   pierce_n (ZENITH, HEX)       the charged beam stops after that many enemies (the PULSE LANCE and the others still go through every one)
##   lunge_tap (EMBERFANG)        a tap with a foe inside lunge_tap m and the lunge cone: the hero dashes to him and the swing lands as the finisher
##   vent (SOLAR BOLTCASTER)      the overheat vents: steam at the flanks, the vent hiss, the bar under the crosshair turns red and says VENTING

const ARMOURED: Array[StringName] = [&"heavy", &"shield", &"brute", &"walker", &"warden", &"hivemother", &"overseer", &"smelter", &"bulwark", &"hound", &"skimmer", &"phasewright"]
const LUNGE_STOP := 1.3          ## m short of the target's centre where the dash ends
const VENT_PUFF := 0.12          ## s between two steam puffs while venting
## FX.qvfx trail modes (scripts/fx/quantum_vfx.gd TRAIL_TRAIL 0, TRAIL_RAIL 3; that script has no class_name)

static var taps := 0             ## light bolts fired by a tap
static var full_shots := 0       ## full-charge shots of a charge_break weapon
static var breaks := 0           ## shields broken by them
static var armour_hits := 0      ## armour hits multiplied by armour_k
static var lunges := 0           ## tap lunges that reached a target
static var last_lunge := 0.0     ## metres of the last lunge
static var last_pierce := 0      ## enemies the last charged beam hit
static var last_block := ""      ## what stopped the last charged beam (a node path, "" for nothing)
static var last_reach := 0.0     ## metres the last charged beam reached (the wall, the car or its full range)
static var vents := 0            ## overheats vented
static var _puff_t := 0.0


static func off() -> bool:
	return WeaponPowerW134.off()


## Release of a charge weapon below its minimum charge: the light bolt of a tap_shot weapon. True when it fired.
static func tap(w: PlayerWeapon, aiming: bool) -> bool:
	if not w.def.has("tap_shot") or w.ammo <= 0 or w.fire_t > 0.0 or w.reload_t > 0.0 or w.swap_t > 0.0:
		return false
	taps += 1
	w.w134_tap = true
	w._fire_lance(float(w.def["min_charge"]), aiming)
	w.w134_tap = false
	return true


## The damage scale of the beam / bolt of a charge weapon: a tap bolt is tap_shot of the damage, otherwise the charge curve of PlayerWeapon.
static func scale_of(w: PlayerWeapon, c: float, normal: float) -> float:
	if w.w134_tap:
		return float(w.def["tap_shot"])
	return normal


## The enemies a charged beam hits (sorted by distance, [t, enemy, zone] rows): at most pierce_n of them.
static func cap_victims(w: PlayerWeapon, victims: Array) -> Array:
	if not w.def.has("pierce_n") or victims.size() <= int(w.def["pierce_n"]):
		return victims
	return victims.slice(0, int(w.def["pierce_n"]))


## Called once the beam of a charge weapon is resolved: the counters, the full-charge sound, the impact light on every pierced enemy and the end burst.
static func beam_done(w: PlayerWeapon, c: float, mz: Vector3, end: Vector3, victims: Array, origin: Vector3, dir: Vector3, blocker: Node = null) -> void:
	if not WeaponDefsW134.DEFS.has(w.current):
		return
	last_pierce = victims.size()
	last_reach = origin.distance_to(end)
	last_block = String(blocker.get_path()) if blocker != null and blocker.is_inside_tree() else ""
	var col: Color = w.def["tracer"]
	if w.w134_tap:
		FX.muzzle_flash(mz, dir, col, 1.2)
		return
	if w.def.has("full_snd") and c >= 0.95:
		Sfx.play(StringName(w.def["full_snd"]), -1.0, randf_range(0.97, 1.03))
		FX.burst(mz, col, 8, 3.0, 0.35, 0.0, 1.2)
	if bool(w.def.get("beam", false)):
		FX.qvfx.trail(mz, end, col, Color(0.9, 1.0, 1.0), 3, 0.9, 2.6)
		for v: Array in victims:
			FX.burst(origin + dir * float(v[0]), col, 5, 2.2, 0.3, 0.0, 1.0)
		FX.burst(end, col, 6, 2.6, 0.4, 2.0, 1.1)


## A full charge of a charge_break weapon is in flight (PlayerWeapon.w134_full): true for that shot only.
static func full_charge(w: PlayerWeapon, c: float) -> bool:
	if not w.def.has("charge_break") or w.w134_tap or c < 0.95:
		return false
	full_shots += 1
	return true


static func armoured(target: Node) -> bool:
	if target.is_in_group(&"vehicle") and not target.is_in_group(&"enemy"):
		return true
	if target.get(&"drone") == true:
		return true
	var t: Variant = target.get(&"type")
	return t != null and ARMOURED.has(StringName(str(t)))


## The full-charge shot meets a target: a frontal shield breaks, armour takes armour_k. Returns the damage factor.
static func full_hit(w: PlayerWeapon, target: Node) -> float:
	if target.has_method(&"shield_blocks"):
		var had := true
		if target.has_method(&"shield_up"):
			had = bool(target.call(&"shield_up"))
		target.call(&"break_shield")
		if had:
			breaks += 1
		FX.burst((target as Node3D).global_position + Vector3(0.0, 1.2, 0.0), w.def["tracer"], 10, 3.5, 0.45, 1.0, 1.3)
	if armoured(target):
		armour_hits += 1
		return float(w.def.get("armour_k", 1.0))
	return 1.0


## FIRE on a lunge_tap blade: the nearest foe in the lunge cone, further than arm's reach and within lunge_tap m, is dashed to and struck (a finisher). False when there is none (a plain swing).
static func tap_lunge(w: PlayerWeapon, aiming: bool) -> bool:
	if not w.def.has("lunge_tap"):
		return false
	var p := w._player
	if p == null:
		return false
	var fwd := -p.camera_rig.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var origin := p.global_position
	var best: Node3D = null
	var best_d := float(w.def["lunge_tap"])
	var reach := float(w.def["reach"])
	for e: Node in w.get_tree().get_nodes_in_group(&"enemy"):
		if not (e is Node3D) or not e.has_method(&"center") or PlayerWeapon._is_dead(e):
			continue
		var c: Vector3 = e.call(&"center")
		var off := Vector3(c.x - origin.x, 0.0, c.z - origin.z)
		var dist := off.length() - PlayerWeapon._radius_of(e)
		if dist <= reach * 0.85 or dist > best_d or absf(c.y - origin.y) > 3.0:
			continue
		if off.normalized().dot(fwd) < float(w.def.get("lunge_cone", 0.8)):
			continue
		if TowerFloors.critic134 and (absf(c.y - (origin.y + 1.0)) > 1.8 or not PlayerWeapon.melee_reach_clear(p, e as Node3D, c)):
			continue                     # w134-critic: never at a man on the floor below / above or behind a wall (the hero dashed across his floor at a man under it)
		best = e as Node3D
		best_d = dist
	if best == null:
		return false
	var c2: Vector3 = best.call(&"center")
	var to := Vector3(c2.x, origin.y, c2.z)
	var dir := (to - origin)
	var go := maxf(0.0, dir.length() - LUNGE_STOP)
	dir = dir.normalized()
	var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0.0, 1.0, 0.0), origin + Vector3(0.0, 1.0, 0.0) + dir * go, 1)      # the world stops the dash (layer 1), the foe does not
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		go = maxf(0.0, (hit["position"] as Vector3).distance_to(origin + Vector3(0.0, 1.0, 0.0)) - 0.5)
	var from := origin
	p.global_position = origin + dir * go
	p.velocity = dir * 4.0
	p.camera_rig.aim_at(c2)
	lunges += 1
	last_lunge = go
	var col: Color = w.def["tracer"]
	FX.qvfx.trail(from + Vector3(0.0, 1.1, 0.0), p.global_position + Vector3(0.0, 1.1, 0.0), col, Color(1.0, 0.85, 0.7), 0, 0.35, 0.9)
	FX.burst(p.global_position + Vector3(0.0, 1.0, 0.0), col, 6, 3.0, 0.3, 0.0, 0.9)
	Sfx.play(StringName(w.def.get("lunge_snd", &"melee_eblade")), -2.0, randf_range(0.95, 1.05))
	FX.shake(0.1)
	w.combo = int((w.def["combo"] as Array).size()) - 1                     # the lunge lands as the finisher of the combo
	w._melee_swing(aiming, 1.0, 0.6)
	return true


## The overheat of a vent weapon: the hiss and the first steam.
static func vent_start(w: PlayerWeapon) -> void:
	if not w.def.has("vent"):
		return
	vents += 1
	_puff_t = 0.0
	Sfx.play(&"w134_vent", -3.0, 1.0)


## While a vent weapon is locked: steam out of the flanks of the gun every VENT_PUFF seconds.
static func vent_tick(w: PlayerWeapon, dt: float) -> void:
	if not w.def.has("vent") or w._player == null or w._player.body == null or w._player.body.muzzle == null:
		return
	_puff_t -= dt
	if _puff_t > 0.0:
		return
	_puff_t = VENT_PUFF
	var mz := w._player.body.muzzle.global_position
	var side := w._player.camera_rig.camera.global_basis.x
	var back := w._player.camera_rig.camera.global_basis.z * 0.25
	for s in [-1.0, 1.0]:
		FX.burst(mz + back + side * 0.06 * s, Color(1.0, 0.75, 0.45), 3, 1.4, 0.5, -1.5, 0.9)


## The text of the gauge under the crosshair (touch HUD): VENTING while locked, HEAT while it builds, "" for the others.
static func gauge_label(w: PlayerWeapon) -> String:
	if not w.def.has("vent"):
		return ""
	return "VENTING" if w.overheated else "HEAT"
