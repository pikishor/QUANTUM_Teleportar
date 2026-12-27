class_name Hunters
extends Node
## ENEMIES THAT FIND YOU (wave 130, w130-hunters; plan line 130). One node under the Wanted node (`Hunters.current`, made by Wanted._ready). While the hero is wanted (Game.heat > 0):
##   KNOWLEDGE  the hunters share one LAST KNOWN POSITION (`lkp`). It is the hero's position while any aware enemy (or the hunting helicopter) has him in sight, is within SENSE_R of him, or hears
##              his gun within HEAR_R. Lost for 3 s, it drifts towards him at TRACK[level] m/s (tracks, radio reports, the city's cameras): the search closes in, believably and in bounded time.
##   SEARCH     an aware enemy without sight of the hero goes to the lkp, then sweeps a ring round it that widens with the time lost (search_target); it fires only at what it sees (los). Seeing
##              him again puts everybody back on him. Drone._physics_process_body asks search_target() after its line-of-sight test.
##   SPAWNS     every hunter (foot reinforcements, the wanted responses, patrol cars, tanks, the helicopter) comes from spawn_point(): a road point in the city or a dry, gentle terrain point in the
##              open world (the old road grid search found nothing outside the city: a hero in the hills was never found), never in view (in_view: inside the camera frustum with a clear line
##              from the camera, within VIEW_R).
##   AIR        from level 3 a police helicopter (h_police, a puppet Vehicle outside the car cap like the air missions' bandits) comes from out of view, circles the search spot at HELI_ALT,
##              spots the hero (a clear ray within HELI_SEE) and fires short bursts; it leaves when the heat falls below level 3 and is handed back out of view.
##   NIGHT      at night (DayNight.night_now > NIGHT_K) a share of the foot hunters are alien and machine kinds (NIGHT_TYPES, by tier limit).
##   CALM DOWN  at heat 0 the reinforcements stop hunting at once (unaware, friendly: they do not pick the fight up again), walk away from the hero and go back to the pool out of view.
## Distance-throttled: the knowledge pass runs every THINK s; nothing here draws except the pooled helicopter. W130H_OLD=1 (or Hunters.on = false): the old behaviour (omniscient chase, road
## grid only, spawns anywhere, no helicopter, hunters that never calm down).

const THINK := 0.25
const SENSE_R := 9.0                    ## m: this close a hunter knows where the hero is (hears and sees him round a corner)
const HEAR_R := 70.0                    ## m: a shot of the hero gives his position to hunters this close
const TRACK := [0.0, 1.2, 1.6, 2.0, 2.6, 3.2]     ## m/s the search spot drifts towards the hidden hero, by level
const RING_MAX := 26.0
const VIEW_R := 160.0
const HELI_KIND := &"h_police"
const HELI_LEVEL := 3
const HELI_ALT := 34.0
const HELI_R := 26.0
const HELI_SPEED := 32.0
const HELI_SEE := 95.0
const HELI_FIRE_EVERY := 3.2
const HELI_SPAWN := [200.0, 260.0]
const NIGHT_K := 0.6
const NIGHT_SHARE := 0.4
const NIGHT_TYPES: Array[StringName] = [&"stalker", &"hound", &"pouncer", &"walker"]
const CALM_GONE := 12.0                 ## s: a calmed hunter out of view is gone after this, wherever it stands
const LEAVE_DIST := 48.0                ## m: a calmed hunter out of view this far from the hero goes back to the pool

static var on := OS.get_environment("W130H_OLD") != "1"
static var current: Hunters = null
static var spawned_in_view := 0         ## spawns that had to go in view (no hidden point found): tests read it, should stay 0
static var _night_n := 0
## w148-play: found by playing RESCUE at night: at one star the night's "machine hunters" included the HOUND, the chapter boss, which drained the hostage in every try. It joins
## the night hunt from BOSS_NIGHT_LEVEL stars now. W148H_OLD=1: the old list at any level.
const BOSS_NIGHT_LEVEL := 4
static var W148H := OS.get_environment("W148H_OLD") != "1"
static var spawn_rejects := 0           ## candidate points refused because the camera saw them

var lkp := Vector3.INF
var lost_t := 0.0                       ## seconds since the hero was last known exactly
var seen := false
var finds := 0                          ## times the hunters regained the hero after losing him (tests)
var heli: Vehicle = null
var heli_sent := 0
var heli_sees := false
var calmed := 0
var _think_t := 0.0
var _heli_a := 0.0
var _heli_fire := 2.0
var _heli_leave := false
var _was_hot := false
var _player_hooked: Node = null


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	_drop_heli()


func reset() -> void:
	lkp = Vector3.INF
	lost_t = 0.0
	seen = false
	_was_hot = false
	_drop_heli()


static func level() -> int:
	return Wanted.level_of(Game.heat)


# --- views and spawn points ------------------------------------------------------------------------------------------------------------

## True when the camera would see a body standing at the ground point `pt`: inside the frustum, within VIEW_R and with a clear line from the camera to its chest.
static func in_view(pt: Vector3, height := 1.3) -> bool:
	var cam := Game.camera
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		var vp := Engine.get_main_loop() as SceneTree
		cam = vp.root.get_camera_3d() if vp != null and vp.root != null else null
	if cam == null:
		return false
	var top := pt + Vector3(0.0, height, 0.0)
	var feet := pt + Vector3(0.0, 0.2, 0.0)
	var co := cam.global_position
	if co.distance_to(top) > VIEW_R:
		return false
	if not cam.is_position_in_frustum(top) and not cam.is_position_in_frustum(feet):
		return false
	var space := cam.get_world_3d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(co, top, Game.L_WORLD)
	return space.intersect_ray(q).is_empty()


## A group standing within `r` m of `pt` (an ambush, a crate drop): any of the centre and four points round it in view.
static func area_in_view(pt: Vector3, r: float) -> bool:
	for o: Vector3 in [Vector3.ZERO, Vector3(r, 0.0, 0.0), Vector3(-r, 0.0, 0.0), Vector3(0.0, 0.0, r), Vector3(0.0, 0.0, -r)]:
		if in_view(pt + o):
			return true
	return false


static func ground_at(x: float, z: float) -> float:
	var w := Game.world
	if w != null and is_instance_valid(w) and w.has_method(&"ground_height"):
		return float(w.call(&"ground_height", x, z))
	if absf(x) > TerrainHeight.CITY_HALF or absf(z) > TerrainHeight.CITY_HALF:
		return TerrainHeight.height_at(x, z)
	return 0.0


## A dry, gentle open-world point in the ring rmin..rmax round `c` (the side away from the camera's view first), or INF.
static func terrain_point(c: Vector3, rmin: float, rmax: float) -> Vector3:
	var cam := Game.camera
	var back := 0.0
	if cam != null and is_instance_valid(cam):
		var f := -cam.global_transform.basis.z
		back = atan2(-f.z, -f.x)                       # the angle that points behind the camera
	for i in 10:
		var a := back + (randf() - 0.5) * (PI * 0.9 if i < 5 else TAU)
		var r := randf_range(rmin, rmax)
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		if absf(x) > CityLayout.PLAY_HALF - 20.0 or absf(z) > CityLayout.PLAY_HALF - 20.0:
			continue
		if TerrainHeight.is_water(x, z) or TerrainHeight.slope_at(x, z) > 0.55:
			continue
		var y := ground_at(x, z)
		var w := Game.world as City
		if w != null and w.is_inside_building(Vector3(x, y + 1.0, z)):
			continue
		return Vector3(x, y, z)
	return Vector3.INF


## Where a hunter may appear round `c`: a road point (city) or a terrain point (open world), never where the camera sees it. INF when every candidate was in view or nothing fits.
static func spawn_point(c: Vector3, rmin: float, rmax: float, road_only := false) -> Vector3:
	var w := Game.world
	for i in 8:
		var pt := Vector3.INF
		if w != null and is_instance_valid(w) and w.has_method(&"road_point_near") and i < 5:
			pt = w.call(&"road_point_near", c, rmin, rmax)
		if not pt.is_finite() and not road_only:
			pt = terrain_point(c, rmin, rmax)
		if not pt.is_finite():
			continue
		if in_view(pt):
			spawn_rejects += 1
			continue
		return pt
	return Vector3.INF


## A night hunter instead of `type` (alien and machine kinds), or `type` by day / at their tier limit.
static func night_type(type: StringName, em: EnemyManager) -> StringName:
	if not on or DayNight.night_now < NIGHT_K or em == null:
		return type
	_night_n += 1
	if float(_night_n % 5) >= NIGHT_SHARE * 5.0:                   # two hunters in five (a steady share, not a dice roll that can miss a whole night)
		return type
	for k in NIGHT_TYPES.size():
		var t: StringName = NIGHT_TYPES[(_night_n + k) % NIGHT_TYPES.size()]
		if W148H and bool(EnemyTypes.get_cfg(t).get("boss", false)) and level() < BOSS_NIGHT_LEVEL:    # w148: a BOSS (the HOUND, 4400 hp) is no street hunter at one star
			continue
		if EnemyTypes.TYPES.has(t) and em.count_type(t) < EnemyTypes.tier_limit(t, Game.quality):
			return t
	return type


# --- the search ------------------------------------------------------------------------------------------------------------------------

## Where the aware enemy `e` should go while it does not know where the hero is: INF when it does know (it sees him, is within SENSE_R, or the hero is not wanted). The point is at chest height.
func search_target(e: Drone, d: float, has_los: bool) -> Vector3:
	if not on or Game.heat <= 0.0 or has_los or d < SENSE_R or not lkp.is_finite() or lost_t < 0.6 or InteriorGameplay.active:
		return Vector3.INF
	var c := lkp
	if lost_t < 3.0:
		return c + Vector3(0.0, 1.2, 0.0)
	var r := minf(3.0 + (lost_t - 3.0) * 1.1, RING_MAX)
	var a := float(e.get_instance_id() % 13) / 13.0 * TAU + lost_t * 0.18
	var x := c.x + cos(a) * r
	var z := c.z + sin(a) * r
	return Vector3(x, ground_at(x, z) + 1.2, z)


func _physics_process(delta: float) -> void:
	var t0 := PerfTimers.start()
	if Game.is_playing():
		_tick(delta)
	PerfTimers.stop(PerfTimers.MISSIONS, t0)


func _tick(delta: float) -> void:
	if not on:
		return
	var p := Game.player as Node3D
	if p == null or not is_instance_valid(p):
		return
	_hook_player(p)
	var hp := p.global_position
	var hot := Game.heat > 0.0
	lost_t += delta
	if hot and lkp.is_finite() and not seen and lost_t > 3.0:            # first they go to the spot, then they follow his tracks
		var lv := level()
		var to := Vector3(hp.x - lkp.x, 0.0, hp.z - lkp.z)
		var dl := to.length()
		if dl > 0.01:
			lkp += to / dl * minf(dl, float(TRACK[lv]) * delta)
	_tick_heli(delta, hp)
	_think_t -= delta
	if _think_t > 0.0:
		return
	_think_t = THINK
	if not hot:
		if _was_hot:
			_was_hot = false
			lkp = Vector3.INF
		_calm(hp)
		return
	_was_hot = true
	var em := Game.enemies as EnemyManager
	var now_seen := heli_sees
	if em != null:
		for e in em.list:
			if not e.active or e.dead or not e.aware:
				continue
			var d := Vector2(e.global_position.x - hp.x, e.global_position.z - hp.z).length()
			if (e.los and d < Drone.LOS_RANGE) or d < SENSE_R:
				now_seen = true
				break
	if not lkp.is_finite():
		lkp = Vector3(hp.x, ground_at(hp.x, hp.z), hp.z)        # the crime: where the hero was when the heat rose
		lost_t = 0.0
	if now_seen:
		if not seen and lost_t > 3.0:
			finds += 1
		lkp = Vector3(hp.x, ground_at(hp.x, hp.z), hp.z)
		lost_t = 0.0
	seen = now_seen


func _hook_player(p: Node) -> void:
	if _player_hooked == p:
		return
	if p.has_signal(&"fired") and not p.is_connected(&"fired", _on_fired):
		p.connect(&"fired", _on_fired)
	_player_hooked = p


func _on_fired() -> void:
	if Game.heat <= 0.0:
		return
	var p := Game.player as Node3D
	var em := Game.enemies as EnemyManager
	if p == null or em == null:
		return
	var hp := p.global_position
	for e in em.list:
		if e.active and not e.dead and e.aware and Vector2(e.global_position.x - hp.x, e.global_position.z - hp.z).length() < HEAR_R:
			lkp = Vector3(hp.x, ground_at(hp.x, hp.z), hp.z)
			lost_t = 0.0
			return


## Heat 0: the reinforcements stop hunting, walk away and go back to the pool once out of view.
func _calm(hp: Vector3) -> void:
	var em := Game.enemies as EnemyManager
	if em == null:
		return
	for e in em.list.duplicate():
		if not e.active or e.dead or not e.reinforce or not EnemyManager.calms(e):     # w130-integrator: only the wanted level's own hunters calm (not the encounter squads, swarmers, mission foes)
			continue
		if e.aware or not e.friendly:
			e.aware = false
			e.friendly = true
			e.search_t = 0.0
			e.suspicion = 0.0
			e.los = false
			var away := Vector3(e.global_position.x - hp.x, 0.0, e.global_position.z - hp.z)
			away = away.normalized() if away.length() > 0.5 else Vector3(1.0, 0.0, 0.0)
			e.home = e.global_position + away * 90.0
			e.set_meta(&"calm_t", 0.0)
			calmed += 1
		var ct := float(e.get_meta(&"calm_t", 0.0)) + THINK
		e.set_meta(&"calm_t", ct)
		var d := Vector2(e.global_position.x - hp.x, e.global_position.z - hp.z).length()
		if (d > LEAVE_DIST or ct > CALM_GONE) and not in_view(e.global_position):        # out of view: far enough, or a while after (one that walked into a wall must not hang about)
			e.remove_meta(&"calm_t")
			em.release(e)


# --- the helicopter --------------------------------------------------------------------------------------------------------------------

func _tick_heli(delta: float, hp: Vector3) -> void:
	var lv := level()
	if heli != null and (not is_instance_valid(heli) or heli.dead or not heli.active):
		_drop_heli()
	if heli == null:
		heli_sees = false
		if lv >= HELI_LEVEL and lkp.is_finite():
			_send_heli(hp)
		return
	_heli_leave = lv < HELI_LEVEL
	var hpos := heli.global_position
	var goal: Vector3
	if _heli_leave:
		var away := Vector3(hpos.x - hp.x, 0.0, hpos.z - hp.z)
		away = away.normalized() if away.length() > 1.0 else Vector3(1.0, 0.0, 0.0)
		goal = hpos + away * 60.0 + Vector3(0.0, 4.0 * delta, 0.0)
		if Vector2(hpos.x - hp.x, hpos.z - hp.z).length() > 220.0 and not in_view(hpos, 2.0):
			_drop_heli()
			return
	else:
		var c := lkp if lkp.is_finite() else hp
		_heli_a += HELI_SPEED / HELI_R * 0.35 * delta
		goal = Vector3(c.x + cos(_heli_a) * HELI_R, 0.0, c.z + sin(_heli_a) * HELI_R)
		goal.y = maxf(ground_at(goal.x, goal.z), ground_at(c.x, c.z)) + HELI_ALT
	var step := goal - hpos
	var dist := step.length()
	var mv := HELI_SPEED * delta
	var np := goal if dist <= mv else hpos + step / dist * mv
	if CriticW130.fix("heli"):                              # w130-critic: over the towers, never through them (it flew 34 m over the street into 44-88 m towers)
		var fl := Vector2(step.x, step.z)
		fl = fl.normalized() * 24.0 if fl.length() > 0.5 else Vector2.ZERO
		var need := maxf(CriticW130.roof_clear(np.x, np.z), CriticW130.roof_clear(np.x + fl.x, np.z + fl.y))
		if hpos.y < need:
			np = Vector3(hpos.x, minf(need, hpos.y + mv), hpos.z)      # climb first, then on
		else:
			np.y = maxf(np.y, need)
	heli.global_position = np
	var vel := (np - hpos) / maxf(delta, 0.0001)
	heli.vel = Vector3(vel.x, 0.0, vel.z)
	var face := Vector3(hp.x - np.x, 0.0, hp.z - np.z) if not _heli_leave else Vector3(vel.x, 0.0, vel.z)
	if face.length() > 0.5:
		heli.heading = lerp_angle(heli.heading, atan2(-face.x, -face.z), 1.0 - exp(-2.5 * delta))
		heli.rotation.y = heli.heading
	if heli.craft != null:
		heli.craft.airborne = true
		heli.craft.spool = 1.0
		heli.craft.vy = vel.y
		heli.craft.roll = 0.0
	# spotting: a clear line from the helicopter to the hero within HELI_SEE
	var chest := hp + Vector3(0.0, 1.2, 0.0)
	heli_sees = false
	if not _heli_leave and np.distance_to(chest) < HELI_SEE and not InteriorGameplay.active:
		var space := heli.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(np + (chest - np).normalized() * 6.0, chest, Game.L_WORLD)
		heli_sees = space == null or space.intersect_ray(q).is_empty()
	if heli_sees:
		_heli_fire -= delta
		if _heli_fire <= 0.0:
			_heli_fire = HELI_FIRE_EVERY
			var em := Game.enemies as EnemyManager
			if em != null:
				for i in 3:
					em.bolt(np + Vector3(0.0, -1.5, 0.0), chest + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)), &"sentinel", 0.15 * float(i))


func _send_heli(hp: Vector3) -> void:
	var vm := Game.vehicles as VehicleManager
	if vm == null or not VehicleSpecs.SPECS.has(HELI_KIND):
		return
	var at := Vector3.INF
	for i in 8:
		var a := randf() * TAU
		var r := randf_range(HELI_SPAWN[0], HELI_SPAWN[1])
		var c := hp + Vector3(cos(a), 0.0, sin(a)) * r
		c.y = ground_at(c.x, c.z) + HELI_ALT + 20.0
		if CriticW130.fix("heli"):
			c.y = maxf(c.y, CriticW130.roof_clear(c.x, c.z))           # w130-critic: never put inside a tower
		if in_view(c, 2.0):
			spawn_rejects += 1
			continue
		at = c
		break
	if not at.is_finite():
		return
	vm._fixed_n += 1                                    # room above the car cap (VehicleManager._count_fixed counts air_puppet)
	var v: Vehicle = vm.spawn_parked(HELI_KIND, at, 0.0)
	if v == null:
		vm._count_fixed()
		return
	v.set_meta(&"air_puppet", true)
	v.set_meta(&"hold", true)
	v.set_meta(&"hunter_heli", true)
	vm._count_fixed()
	v.global_position = at
	if v.craft != null:
		v.craft.airborne = true
		v.craft.spool = 1.0
	heli = v
	heli_sent += 1
	_heli_leave = false
	_heli_fire = 2.0
	_heli_a = atan2(at.z - hp.z, at.x - hp.x)
	Game.say("HELICOPTER INBOUND", 1.8)


func _drop_heli() -> void:
	var v := heli
	heli = null
	heli_sees = false
	if v == null or not is_instance_valid(v):
		return
	for m: StringName in [&"air_puppet", &"hold", &"hunter_heli"]:
		if v.has_meta(m):
			v.remove_meta(m)
	var vm := Game.vehicles as VehicleManager
	if vm != null and is_instance_valid(vm) and vm.is_inside_tree():
		if not v.dead and not v.driver_is_player and v.active:
			vm._release(v)
		vm._count_fixed()
