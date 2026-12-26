class_name VehicleWeapons
extends RefCounted
## Mounted weapon of a vehicle (E2): sport = rotary gun, suv = cannon (small blast), hover = bolt gun. Fire button (`fire`) while driving, finite ammo,
## heat builds per shot and locks the weapon at 1.0 until it cools below LOCK_RESUME (overheating). Hitscan from the nose along the heading; no node, no draw call
## besides FX.tracer / FX.burst (pooled). Numbers live in VehicleSpecs.WEAPONS.
## API: tick(dt, fire) -> bool (a shot was fired) · ammo · heat · locked · shots · can_fire() · reload_full() · muzzle() · has_weapon(kind)

var car: Vehicle
var def: Dictionary = {}
var ammo := 0
var heat := 0.0
var locked := false
var shots := 0
var hits := 0
var indirect_shells := 0             ## HOWITZER shells that landed (tests)
var flak_bursts := 0                  ## FLAK CANNON bursts (tests)
var alt_hits := 0
var _cd := 0.0
var alt_def: Dictionary = {}          ## the secondary weapon (VehicleSpecs.ALT_WEAPONS: rockets, missiles): fired by tick_alt on the AIM button
var alt_ammo := 0
var alt_shots := 0
var _alt_cd := 0.0
var _alt_rl := 0.0
var _alt_side := 1.0
var arms: AirArms = null              ## w126-air: an aircraft's rockets / missiles / bombs / cargo / flares by class (scripts/vehicles/air_arms.gd); the AIM button fires its selected arm
var tarms: TankArms = null            ## w127-arms: a military vehicle's coax / roof MG / ATGM / rocket salvo / SAM and smoke by class (scripts/vehicles/tank_arms.gd); the AIM button fires its selected arm


static func has_weapon(kind: StringName) -> bool:
	return VehicleSpecs.WEAPONS.has(kind)


func setup(c: Vehicle) -> void:
	car = c
	def = VehicleSpecs.WEAPONS.get(c.kind, {})
	alt_def = VehicleSpecs.ALT_WEAPONS.get(c.kind, {})
	arms = AirArms.make(c)
	if arms != null:
		alt_def = arms.def()
	tarms = TankArms.make(c)
	if tarms != null:
		alt_def = tarms.def()
	reload_full()


func mounted() -> bool:
	return not def.is_empty()


func reload_full() -> void:
	ammo = int(def.get("ammo", 0))
	heat = 0.0
	locked = false
	_cd = 0.0
	shots = 0
	hits = 0
	alt_ammo = int(alt_def.get("ammo", 0))
	alt_shots = 0
	_alt_cd = 0.0
	_alt_rl = 0.0
	if arms != null:
		arms.reload_full()
	if tarms != null:
		tarms.reload_full()


func can_fire() -> bool:
	return mounted() and ammo > 0 and not locked and _cd <= 0.0


func muzzle() -> Vector3:
	return car.muzzle_pos()


## 0..1: how far the main gun is through its cooldown (1 = ready to fire); the tank HUD's reload ring.
func ready_fraction() -> float:
	if not mounted() or ammo <= 0:
		return 0.0
	return 1.0 - clampf(_cd * float(def.get("rate", 1.0)), 0.0, 1.0)


## One physics tick: cool down, then fire when asked and allowed. Returns true when a shot left the muzzle.
func tick(dt: float, fire: bool) -> bool:
	if not mounted():
		return false
	if car.driver_is_player and BlastOps.is_shell_gun(car.kind) and InputMap.has_action(&"ammo_type") and Input.is_action_just_pressed(&"ammo_type"):
		BlastOps.shared(car.get_tree()).cycle_shell()                                                    # HE -> AP -> CLUSTER
	_cd -= dt
	var shot := false
	if fire and can_fire():
		_shoot()
		shot = true
	else:
		heat = maxf(0.0, heat - float(def["cool"]) * dt)
	if locked and heat <= VehicleSpecs.WEAPON_LOCK_RESUME:
		locked = false
	return shot


func _shoot() -> void:
	_cd = 1.0 / float(def["rate"])
	ammo -= 1
	shots += 1
	heat = minf(1.0, heat + float(def["heat"]))
	if heat >= 1.0:
		locked = true
		Game.say("WEAPON OVERHEATED", 1.0)
	if bool(def.get("indirect", false)):                         # the howitzer: the shell lands on the crosshair point after a flight (a shriek, then the blast), range permitting
		_shell()
		return
	var origin := muzzle()
	var dir := car.aim_dir()
	var spread := float(def.get("spread", 0.0))
	if spread > 0.0:
		dir = dir.rotated(Vector3.UP, randf_range(-spread, spread)).rotated(dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.99 else Vector3.RIGHT, randf_range(-spread, spread) * 0.5)
	var reach := float(def["range"])
	if bool(def.get("flak", false)):                           # flak is fused: it bursts at the aim point, not at the end of its range
		reach = clampf(origin.distance_to(VehicleCraft.aim_point(car)), 20.0, reach)
	var to := origin + dir * reach
	var space := car.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, to, Game.L_WORLD | Game.L_ENEMY | Game.L_VEHICLE)
	q.exclude = [car.get_rid()]
	var r := space.intersect_ray(q)
	var end := to
	if not r.is_empty():
		end = r["position"]
		var col: Object = r["collider"]
		if col != null and col.has_method(&"damage"):
			if TankArmour.hit(col, end, dir, float(def["dmg"]), TankArms.round_kind(car, def)) == &"":     # w127-arms: a tank is hit on a zone (front / side / rear / turret / tracks)
				col.call(&"damage", float(def["dmg"]) * DemoCaps.veh_k(car))
			if car.driver_is_player and col is Node and (col as Node).is_in_group(&"enemy"):
				BlastCredit.dealt(col, float(def["dmg"]))                         # the hero's vehicle gun hits count like his own bullets (marker, kills for the side jobs)
			hits += 1
		var blast := float(def.get("blast", 0.0))
		if blast > 0.0 and car.driver_is_player and BlastOps.is_shell_gun(car.kind):                    # the player's tank fires the selected shell of the blast table: HE, AP or CLUSTER (ammo type key)
			BlastOps.shared(car.get_tree()).shell_blast(car, end)
		elif blast > 0.0:
			Game.explode(end, blast, {"enemy_dmg": float(def["dmg"]) * 0.5, "car_dmg": float(def["dmg"]) * 0.5, "player_dmg": TankCrews.hero_dmg(car, float(def["dmg"])), "color": def["color"], "quiet": bool(def.get("flak", false))})
		else:
			FX.burst(end, def["color"], 4, 4.0, 0.25, 6.0, 0.4)
	elif bool(def.get("flak", false)):                           # flak bursts in the air at the end of its range, so a plane that is up there still feels it
		flak_bursts += 1
		Game.explode(end, float(def["blast"]), {"enemy_dmg": float(def["dmg"]) * 0.5, "car_dmg": float(def["dmg"]) * 0.8, "player_dmg": 0.0, "color": def["color"], "quiet": true})
	FX.tracer(origin, end, def["color"])
	WeaponAudio.vehicle_fire(WeaponAudio.vehicle_gun_kind(def), origin, car.driver_is_player)
	MachAnim.gun_fired(car, origin, dir)                         # w129-machanim: recoil, muzzle flash, blast smoke and ground dust (tanks)
	_big_gun(origin, dir)


## w149: THE TANK'S WEAPON MOMENT. The main gun kicks a shock ring off the street, punches the view and shakes it.
func _big_gun(origin: Vector3, dir: Vector3) -> void:
	if not Spectacle.on or car.cls != &"tank" or not car.driver_is_player or float(def.get("blast", 0.0)) <= 0.0:
		return
	Spectacle.ring(Vector3(origin.x, AircraftFlight.ground_y(car) + 0.15, origin.z), 10.0, Color(1.0, 0.75, 0.4), 0.5)
	Spectacle.ring(Vector3(car.global_position.x, AircraftFlight.ground_y(car) + 0.2, car.global_position.z), 7.0, Color(1.0, 0.9, 0.7), 0.35)
	GameFeel.fire(&"explosion")
	Vehicle.RideCharacter.recoil(car, dir)


## HOWITZER: the shell lands where the crosshair is (inside the range), `delay` seconds later; the blast is big (blast radius, dmg at the centre) and breaks cover, cars and props like any other.
func _shell() -> void:
	var origin := muzzle()
	var aim: Vector3 = TankArms.indirect_aim(car)                        # w129-tankmis: out to the gun's range, not the hero's 220 m aim ray
	var off := aim - car.global_position
	var rng := float(def["range"])
	if Vector2(off.x, off.z).length() > rng:
		off = off.normalized() * rng
		aim = car.global_position + off
	aim = TankArms.artillery_aim(car, aim)                                  # w127-arms: the marker snaps to a target close to the crosshair's ground point
	var q := PhysicsRayQueryParameters3D.create(aim + Vector3(0.0, 60.0, 0.0), aim - Vector3(0.0, 80.0, 0.0), Game.L_WORLD | Game.L_VEHICLE)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	var land: Vector3 = hit["position"] if not hit.is_empty() else Vector3(aim.x, car.global_position.y, aim.z)
	FX.burst(origin, def["color"], 10, 5.0, 0.5, 0.0, 1.6)
	FX.tracer(origin, origin + car.aim_dir() * 40.0, def["color"])
	MachAnim.gun_fired(car, origin, car.aim_dir())               # w129-machanim: the howitzer recoils and smokes like the tank guns
	WeaponAudio.vehicle_fire(&"cannon", origin, car.driver_is_player)
	var blast := float(def["blast"])
	var dmg := float(def["dmg"])
	var col: Color = def["color"]
	var c := car
	var tree := car.get_tree()
	var land_fn := func() -> void:
		indirect_shells += 1
		Game.explode(land, blast, {"enemy_dmg": dmg, "car_dmg": dmg, "player_dmg": 0.0, "color": col})
		if is_instance_valid(c):
			hits += 1
	if PlayTimer.on:
		PlayTimer.after(tree, float(def.get("delay", 1.2)), land_fn)       # w137-stability: game time (the old SceneTree timer landed the shell under the pause menu)
	else:
		tree.create_timer(float(def.get("delay", 1.2))).timeout.connect(land_fn)


# --- the secondary weapon: rockets (gunship) and homing missiles (jet) ---------------------------------------------------------------------

func has_alt() -> bool:
	return not alt_def.is_empty()


## w126-air: tick_alt must run (a secondary on AIM, or flares only).
func ticks_alt() -> bool:
	return arms != null or tarms != null or not alt_def.is_empty()


func can_fire_alt() -> bool:
	return has_alt() and alt_ammo > 0 and _alt_cd <= 0.0


## One physics tick of the secondary weapon: the cooldown, one round back every `reload` seconds, and a salvo when `fire` is held and the weapon is ready. True when a salvo left the rails.
func tick_alt(dt: float, fire: bool) -> bool:
	if arms != null:
		return _arms_sync(arms.tick(dt, fire))
	if tarms != null:
		return _tarms_sync(tarms.tick(dt, fire))
	if not has_alt():
		return false
	_alt_cd -= dt
	if alt_ammo < int(alt_def["ammo"]):
		_alt_rl += dt
		if _alt_rl >= float(alt_def["reload"]):
			_alt_rl = 0.0
			alt_ammo += 1
	else:
		_alt_rl = 0.0
	if fire and can_fire_alt():
		return fire_alt()
	return false


## Fire a salvo now (a test can call it directly): `salvo` rockets from the pylons, left and right in turn. A "gun" alt (the coaxial machine gun of the tanks) is one hitscan round instead.
func fire_alt() -> bool:
	if arms != null:
		return _arms_sync(arms.fire_now())
	if tarms != null:
		return _tarms_sync(tarms.fire_now())
	if not can_fire_alt():
		return false
	_alt_cd = 1.0 / float(alt_def["rate"])
	if String(alt_def.get("kind", "")) == "gun":
		alt_ammo -= 1
		alt_shots += 1
		_coax()
		return true
	var fired := false
	var origin := car.muzzle_pos()
	var dir := car.aim_dir()
	var right := dir.cross(Vector3.UP)
	right = right.normalized() if right.length() > 0.01 else car.right()
	var tgt := _lock(dir) if float(alt_def.get("homing", 0.0)) > 0.0 else null
	for i in int(alt_def.get("salvo", 1)):
		if alt_ammo <= 0:
			break
		_alt_side = -_alt_side
		var o := origin + right * _alt_side * (float(car.spec["wid"]) * 0.3) + Vector3(0.0, -0.5, 0.0)
		if AirRockets.launch(car, alt_def, o, dir.rotated(Vector3.UP, _alt_side * 0.012), tgt):
			alt_ammo -= 1
			alt_shots += 1
			fired = true
	return fired


## w126-air: the old fields follow the selected arm (the AIM button's label, the tests of the gunship's rockets and the jet's missiles read them).
func _arms_sync(fired: bool) -> bool:
	alt_def = arms.def()
	var k := arms.current()
	alt_ammo = int(arms.ammo.get(k, 0))
	var n := 0
	for a: StringName in arms.shots:
		if a != &"flare":
			n += int(arms.shots[a])
	alt_shots = n
	return fired


## w127-arms: the old fields follow the selected arm of a military vehicle (the AIM button's label, old tests of the coax read them).
func _tarms_sync(fired: bool) -> bool:
	alt_def = tarms.def()
	alt_ammo = int(tarms.ammo.get(tarms.current(), 0))
	var n := 0
	for a: StringName in tarms.shots:
		if a != &"smoke":
			n += int(tarms.shots[a])
	alt_shots = n
	return fired


## One round of the coaxial machine gun: a tracer along the turret, the hit target takes `dmg` (a person, a car), a spark where it lands.
func _coax() -> void:
	var origin := car.muzzle_pos()
	var dir := car.aim_dir()
	var spread := float(alt_def.get("spread", 0.0))
	if spread > 0.0:
		dir = dir.rotated(Vector3.UP, randf_range(-spread, spread)).rotated(dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.99 else Vector3.RIGHT, randf_range(-spread, spread) * 0.5)
	var to := origin + dir * float(alt_def["range"])
	var q := PhysicsRayQueryParameters3D.create(origin, to, Game.L_WORLD | Game.L_ENEMY | Game.L_VEHICLE)
	q.exclude = [car.get_rid()]
	var r := car.get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	if not r.is_empty():
		end = r["position"]
		var col: Object = r["collider"]
		if col != null and col.has_method(&"damage"):
			col.call(&"damage", float(alt_def["dmg"]) * DemoCaps.veh_k(car))
			if car.driver_is_player and col is Node and (col as Node).is_in_group(&"enemy"):
				BlastCredit.dealt(col, float(alt_def["dmg"]))
			alt_hits += 1
		FX.burst(end, alt_def["color"], 3, 3.0, 0.2, 5.0, 0.35)
	FX.tracer(origin, end, alt_def["color"])
	WeaponAudio.vehicle_fire(&"mg", origin, car.driver_is_player, 1.1)


## The nearest enemy or vehicle in a narrow cone in front of the nose (within the weapon's range): the missile steers to it.
func _lock(dir: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := float(alt_def.get("range", 600.0))
	var o := car.global_position
	for grp in [&"enemy", &"vehicle"]:
		for n: Node in car.get_tree().get_nodes_in_group(grp):
			var t := n as Node3D
			if t == null or t == car or not t.is_inside_tree():
				continue
			var d := t.global_position - o
			var dist := d.length()
			if dist < 12.0 or dist > bd:
				continue
			if d.normalized().angle_to(dir) > 0.4:
				continue
			bd = dist
			best = t
	return best
