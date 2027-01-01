class_name Player
extends CharacterBody3D
## The player: third-person over-the-shoulder shooter, strafe-style (the body faces the aim). Contract: ARCHITECTURE.md "player".
##
## Children (scenes/player.tscn): Collision (capsule), CameraRig (+ SpringArm + Camera), Body (PlayerBody), Weapon (PlayerWeapon),
## Decals (ImpactDecals), Sparks (ImpactSparks). Optional child `Quantum` when res://scripts/quantum/quantum.gd exists, exposed as `quantum`.
##
## Movement is ported from src/player.js (walk 6.2 m/s, sprint x1.6, aim 3.4, jump 7.6 m/s, gravity 22) with smooth exponential acceleration,
## coyote time, jump buffering, step-up over curbs and a void rescue. Physics runs in _physics_process; everything the player SEES (body, camera)
## is rendered from the interpolated physics position in _process, so nothing judders.
## Outside the play state nothing is driven (no input, no regeneration), but dead, victory and title still run gravity and friction (_settle_tick):
## a body killed in mid-air falls to the ground and one killed at a sprint slides to a stop. A pause freezes everything, the pose included.
##
## Time base of last_hit_time / last_hurt_time: PlayerUtil.now() = Time.get_ticks_msec() / 1000.
## HUD data: hp max_hp energy max_energy ammo mag reloading aiming sprinting spread (current total half angle in radians: aim / hip base +
## sustained-fire bloom + movement; the crosshair can map it directly) vehicle last_hit_time last_hit_kill last_hit_crit invuln; signals hurt, fired,
## hit_confirmed.

signal hurt(amount: float)
signal fired
signal hit_confirmed(kill: bool, crit: bool)

const WALK_SPEED := 6.2
const AIM_SPEED := 3.4
const SPRINT_MULT := 1.6
const JUMP_SPEED := 7.6
const GRAVITY := 22.0
const CityEventsScript := preload("res://scripts/world/city_events.gd")
const MAX_FALL_SPEED := 40.0
const GROUND_ACCEL := 14.0                   ## exponential approach rates (1/s), src/player.js
const AIR_ACCEL := 4.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const STEP_HEIGHT := 0.38
const REGEN_DELAY := 5.0
const REGEN_RATE := 14.0
const ENERGY_REGEN := 8.0
const ENERGY_REGEN_DRIVING := 3.0
const SPAWN_INVULNERABILITY := 1.5
const VEHICLE_DAMAGE_SHARE := 0.6            ## damage taken while driving goes to the vehicle at this factor
const SPAWN_YAW := -PI * 0.5                 ## face +X, down the main avenue
const SPAWN_PITCH := -0.12
const VOID_Y := -60.0
const SETTLE_FRICTION := 9.0                 ## 1/s: horizontal speed of a body that is not driven (dead, victory) dies away like a slide
const CAPSULE_RADIUS := 0.35
const CAPSULE_HEIGHT := 1.8

## Where the optional Quantum module lives (ARCHITECTURE.md). A variable only so tests can point it at a stand-in.
static var quantum_path := "res://scripts/quantum/quantum.gd"

var max_hp := 100.0
var max_energy := 100.0
var hp := 100.0:
	set(v):
		hp = clampf(v, 0.0, max_hp)
		if hp >= max_hp:
			_hurt_log.clear()                   # w139-damage: a hero back at full health (a rest, a refill, a checkpoint) has his whole damage limit again
var energy := 100.0:
	set(v):
		energy = clampf(v, 0.0, max_energy)

var ammo: int:
	get:
		return weapon.ammo if weapon != null else 0
	set(v):
		if weapon != null:
			weapon.ammo = clampi(v, 0, weapon.mag)
var mag: int:
	get:
		return weapon.mag if weapon != null else PlayerWeapon.MAG_SIZE
	set(v):
		if weapon != null:
			weapon.mag = maxi(1, v)
var reloading: bool:
	get:
		return weapon != null and weapon.reload_t > 0.0
var spread: float:
	get:
		return weapon.spread if weapon != null else PlayerWeapon.SPREAD_HIP

var aiming := false
var sprinting := false
var wall_running := false
var gliding := false
## Seconds since the feet last touched the ground (0 on the ground). The body pose waits a moment before it shows "airborne", so rolling
## off a curb does not flicker the legs.
var air_time := 0.0
## Speed multiplier from abilities (Quantum superposition sets 1.3). Values >= 1 are a multiplier; values below 1 are read as a bonus (0.3 = +30 %).
var speed_boost := 1.0
## -1..1, the sideways input this tick (camera lean).
var input_strafe := 0.0
## The move stick / keys this tick (x right, y back, 0..1 long): the body uses its length to start the step off.
var input_move := Vector2.ZERO
var control_hold := false                   ## the hero's own movement is held (seated in a train, at a ship's helm or gun): the stick does not walk him (scripts/rail, scripts/ships)
var invuln := 0.0
## Seconds since the last damage; health regenerates once it passes REGEN_DELAY.
var since_hurt := 99.0
var last_hurt_time := -100.0
var last_hurt_from := Vector3.ZERO
var last_hit_time := -100.0
var last_hit_kill := false
var last_hit_crit := false
var quantum: Node
var camera_rig: CameraRig
var body: PlayerBody
var weapon: PlayerWeapon
var cover: PlayerCover
var melee: Melee                          ## light / heavy / finisher melee (scripts/combat/melee.gd)
var pulse: Pulse                  ## w148-play: the second weapon verb (scripts/combat/pulse.gd)
var throwables: Throwables                ## singularity frag, flux mine, decoy, shroud, EMP
var qverbs: QuantumVerbs                ## PHASE SHIELD, TIME SLIP, ARC (scripts/quantum/quantum_verbs.gd)
var gadgets: Gadgets                      ## scanner pulse, drone buddy, grapple hook
var decals: ImpactDecals
var sparks: ImpactSparks
## Facing of the body (Node3D.rotation.y convention); eases toward the aim yaw.
var yaw := SPAWN_YAW

## The vehicle being driven, or null on foot. Set by the vehicles module; the player then hides, follows it and the camera chases it.
## A vehicle that gets freed while it is driven (destroyed, despawned) puts the player back on foot at once.
var vehicle: Node3D:
	get:
		return _vehicle if _in_vehicle and is_instance_valid(_vehicle) else null
	set(v):
		_set_vehicle(v)

var _vehicle: Node3D
## Vehicle mode is tracked by this flag and never by `_vehicle != null`: in Godot 4.6 a freed Object compares equal to null, so a comparison cannot
## tell "no vehicle" from "the vehicle was freed" (use is_instance_valid(), which is what _vehicle_alive() does).
var _in_vehicle := false
var _dead := false
var _coyote := 0.0
var _jump_buffer := 0.0
var _jump_was_down := false
var _reload_was_down := false
var _was_on_floor := false
## is_on_floor() only updates in move_and_slide(); after a teleport or an outside move it is stale, so the first tick must not trust it.
var _ground_known := false
var _fall_speed := 0.0
var _hit_wall := false
var scrambling := false                       ## w120-reach: on all fours up terrain too steep to walk (tests, animation)
var _scramble_dir := Vector3.ZERO             ## w120-reach: flat direction INTO the steep terrain face touched last step (zero: none)
var _scramble_t := 0.0
var _prev_feet_y := 0.0                       ## w120-reach: feet height of the last step (fall-through guard)
var _round_t := 0.0                             ## w147: walking or scrambling up a face, his head met a trunk from below: he edges round it ...
var _round_dir := Vector3.ZERO                  ## ... this way (flat, across where the stick points)
var _round_wish := Vector3.ZERO
static var round_trunks := OS.get_environment("W147T_OLD") != "1"     ## W147T_OLD=1: the trunk holds him under it (wave 146)
const SCRAMBLE_UP := 2.4                      ## w120-reach: m/s up a slope steeper than floor_max_angle (a slow scramble instead of a wall)
const SCRAMBLE_SPEED := 1.8
var _phys_prev := Vector3.ZERO
var _phys_cur := Vector3.ZERO
var _step_offset := 0.0                      ## visual drop smoothing after a step-up (metres, decays to 0)
var _kc := KinematicCollision3D.new()
var _kc2 := KinematicCollision3D.new()
var verbs := HeroVerbs.new()                 ## wall-run, slam, warp grab (hero_verbs.gd)
var combat_step := CombatStep.new()          ## the side-step while FIRE is held with no stick input (combat_step.gd)
var swim := PlayerSwim.new()                 ## wading and swimming (player_swim.gd; water from WaterWorld / TerrainHeight)
var traversal := Traversal.new()             ## vault / mantle / ledge grab / ladders (traversal.gd)
var snake := SnakeTraversal.new()            ## QUANTUM SNAKES: swing, zip, climb, flight and the jump kit (scripts/quantum/snake_traversal.gd)
var quick_blink := QuickBlink.new()          ## w150: the TELEPORT button: tap = there at once, hold = aim further
var _aim_frame := -1
var _aim_cache := {}


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = Game.L_PLAYER
	collision_mask = Game.L_WORLD | Game.L_VEHICLE | (FreedomData.RAMP_LAYER if FreedomData.solid_ramps else 0)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	floor_stop_on_slope = true
	max_slides = 6
	_ensure_children()
	Game.player = self
	Game.new_game.connect(reset)
	Game.respawn.connect(_on_respawn)
	Game.next_sector.connect(_on_next_sector)
	Game.quality_changed.connect(_on_quality_changed)
	body.set_quality(Game.quality)
	camera_rig.follow_target = self
	snake.bind(self)
	QuickBlink.ensure_action()
	add_child(HapticSense.new())                                       # w150: vibration from what he does, drives and rides
	SnakeWar.attach(self)                         # QUANTUM SNAKE COMBAT: verbs, bombs, shield (scripts/quantum/snake_war.gd)
	reset()
	decals.clear()
	_attach_quantum()


func _exit_tree() -> void:
	if Game.player == self:
		Game.player = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and snake != null:        # w145: breaks the snake kit's reference loop (SnakeTraversal.dispose) so it is freed with the hero
		snake.dispose()


func _ensure_children() -> void:
	if get_node_or_null("Collision") == null:
		var cs := CollisionShape3D.new()
		cs.name = "Collision"
		var cap := CapsuleShape3D.new()
		cap.radius = CAPSULE_RADIUS
		cap.height = CAPSULE_HEIGHT
		cs.shape = cap
		cs.position = Vector3(0.0, CAPSULE_HEIGHT * 0.5, 0.0)
		add_child(cs)
	camera_rig = get_node_or_null("CameraRig") as CameraRig
	if camera_rig == null:
		camera_rig = CameraRig.new()
		camera_rig.name = "CameraRig"
		add_child(camera_rig)
	body = get_node_or_null("Body") as PlayerBody
	if body == null:
		body = PlayerBody.new()
		body.name = "Body"
		add_child(body)
	weapon = get_node_or_null("Weapon") as PlayerWeapon
	if weapon == null:
		weapon = PlayerWeapon.new()
		weapon.name = "Weapon"
		add_child(weapon)
	decals = get_node_or_null("Decals") as ImpactDecals
	if decals == null:
		decals = ImpactDecals.new()
		decals.name = "Decals"
		add_child(decals)
	sparks = get_node_or_null("Sparks") as ImpactSparks
	if sparks == null:
		sparks = ImpactSparks.new()
		sparks.name = "Sparks"
		add_child(sparks)
	weapon.set_effects(decals, sparks)
	cover = get_node_or_null("Cover") as PlayerCover
	if cover == null:
		cover = PlayerCover.new()
		cover.name = "Cover"
		add_child(cover)
	melee = get_node_or_null("Melee") as Melee
	if melee == null:
		melee = Melee.new()
		melee.name = "Melee"
		add_child(melee)
	throwables = get_node_or_null("Throwables") as Throwables
	if throwables == null:
		throwables = Throwables.new()
		throwables.name = "Throwables"
		add_child(throwables)
	qverbs = get_node_or_null("QuantumVerbs") as QuantumVerbs
	if qverbs == null:
		qverbs = QuantumVerbs.new()
		qverbs.name = "QuantumVerbs"
		add_child(qverbs)
	pulse = get_node_or_null("Pulse") as Pulse
	if pulse == null:
		pulse = Pulse.new()
		pulse.name = "Pulse"
		add_child(pulse)
	gadgets = get_node_or_null("Gadgets") as Gadgets
	if gadgets == null:
		gadgets = Gadgets.new()
		gadgets.name = "Gadgets"
		add_child(gadgets)
	if get_node_or_null("AimAssist") == null:
		var aa := AimAssist.new()
		aa.name = "AimAssist"
		add_child(aa)


## Quantum is another module's script; a missing or broken file must never break the player.
func _attach_quantum() -> void:
	if quantum != null or not ResourceLoader.exists(quantum_path):
		return
	var script := load(quantum_path) as GDScript
	if script == null or not script.can_instantiate():
		return
	quantum = script.new() as Node
	if quantum != null:
		quantum.name = "Quantum"
		add_child(quantum)


# ---------------------------------------------------------------------------------------------------------------------
# lifecycle
# ---------------------------------------------------------------------------------------------------------------------

func _on_quality_changed(level: int) -> void:
	body.set_quality(level)


func _on_next_sector() -> void:
	reset()
	decals.clear()


## Fresh state at the spawn point: full hp / energy / ammo, 1.5 s of invulnerability, foot mode, camera behind the player.
func reset() -> void:
	swim.reset()
	quick_blink.reset()
	traversal.cancel()
	verbs.cancel()
	snake.reset()
	_set_vehicle(null)
	_dead = false
	_hurt_log.clear()                                           # a fresh life starts with the whole damage limit
	max_hp = Upgrades.max_hp()                                  # the HEALTH upgrade (scripts/progress/upgrades.gd)
	hp = max_hp
	energy = max_energy
	weapon.reset()
	invuln = SPAWN_INVULNERABILITY
	since_hurt = 99.0
	speed_boost = 1.0
	aiming = false
	sprinting = false
	input_strafe = 0.0
	velocity = Vector3.ZERO
	global_position = Game.SPAWN
	air_time = 0.0
	_ground_known = false
	_was_on_floor = false
	_coyote = 0.0
	_jump_buffer = 0.0
	_step_offset = 0.0
	_fall_speed = 0.0
	_hit_wall = false
	yaw = SPAWN_YAW
	body.set_dead(false)
	body.reset_pose()
	camera_rig.pivot_y_offset = 0.0
	camera_rig.reset_view(SPAWN_YAW, SPAWN_PITCH)
	_snap_interpolation()
	_apply_vehicle_state()


## w137-combat: dying far out in the world sent the hero back to the one city spawn (a death at the mountains was a 4 km walk). A death more than RESPAWN_NEAR from the spawn point
## now comes back near where it happened: on the nearest street in the city, on dry ground outside it (inside a building's interior, as before, the spawn and the interior's own exit).
## A held campaign step still moves him to its checkpoint afterwards (CampaignRunner._on_respawn). Only a real death counts: a respawn signal on a living hero is the plain reset.
const RESPAWN_NEAR := 200.0
var death_pos := Vector3.INF                  ## where the hero last died (INF: not since the run started)


func _on_respawn() -> void:
	var was_dead := _dead
	var at := death_pos
	reset()
	death_pos = Vector3.INF
	if W137M.old or not was_dead or not at.is_finite():
		return
	var spot := respawn_spot(at)
	if spot.distance_to(Game.SPAWN) < 0.5:
		return
	global_position = spot
	velocity = Vector3.ZERO
	_ground_known = false
	_snap_interpolation()
	camera_rig.reset_view(SPAWN_YAW, SPAWN_PITCH)
	camera_rig.snap()
	_refresh_world(spot)


## Where a hero who died at `at` comes back (see _on_respawn). w137-missions #9: in the city the nearest of the street beside the death and the owned safehouses' doors.
func respawn_spot(at: Vector3) -> Vector3:
	if not at.is_finite() or InteriorSpace.contains(at) or Vector2(at.x - Game.SPAWN.x, at.z - Game.SPAWN.z).length() <= RESPAWN_NEAR:
		return Game.SPAWN
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var world: Node = Game.world if is_instance_valid(Game.world) else null
	if absf(at.x) <= CityLayout.WALK and absf(at.z) <= CityLayout.WALK:
		return PlayerUtil.safe_spot(respawn_point(at, Game.progress as Progress) + Vector3(0.0, 0.1, 0.0), world, space)
	for ring in 11:                                                    # outside the city: the death spot, or the nearest dry ground in rings of 20 m (never the sea floor)
		var r := 20.0 * float(ring)
		for k in (1 if ring == 0 else 8):
			var a := TAU * float(k) / 8.0
			var q := Vector3(at.x + cos(a) * r, 0.0, at.z + sin(a) * r)
			var lim := CityLayout.PLAY_HALF - 60.0
			q.x = clampf(q.x, -lim, lim)
			q.z = clampf(q.z, -lim, lim)
			if TerrainHeight.height_at(q.x, q.z) > TerrainHeight.SEA_LEVEL + 0.5 and TerrainHeight.water_level_for(q.x, q.z, TerrainHeight.height_at(q.x, q.z)) == TerrainHeight.NO_WATER:
				return PlayerUtil.safe_spot(Vector3(q.x, TerrainHeight.height_at(q.x, q.z) + 0.1, q.z), world, space)
	return Game.SPAWN


## In the city: the nearest of the street beside a death at `d` (clamped to the city's streets), the owned safehouses' doors and the city start (w137-missions #9).
## A death inside a building's interior space restarts at the city start (its coordinates are not the street's).
static func respawn_point(d: Vector3, prog: Progress) -> Vector3:
	if not d.is_finite() or InteriorSpace.contains(d):
		return Game.SPAWN
	var best := Game.SPAWN
	var bd := Vector2(d.x - best.x, d.z - best.z).length()
	var cands: Array[Vector3] = [PlayerUtil.nearest_street(d)]
	if prog != null:
		for id: StringName in prog.safehouses_owned:
			if Safehouses.DEFS.has(id):
				cands.append(Safehouses.door_pos(id))
	for c: Vector3 in cands:
		var cd := Vector2(d.x - c.x, d.z - c.z).length()
		if cd < bd:
			bd = cd
			best = Vector3(c.x, 0.0, c.z)
	return best


## Instantly move to a world position (blink, scripted moves): velocity is cleared and neither the body nor the camera streaks there.
## w146: never pinched. The stick is pushed, the hero has not moved 12 cm in PINCH_TIME seconds and no direction is open to him (PlayerUtil.pinched: a slot between two
## colliders he was put into, e.g. stepping out of a car beside a wall): he is set on the nearest open spot (PlayerUtil.pinch_exit: never through a wall). Against a plain
## wall the directions away from it are open, so nothing happens. W146P_OLD=1 = no guard.
static var PINCH_W146 := OS.get_environment("W146P_OLD") != "1"
## w146: damage() reads the hull's place before the hit is passed on (the hit can wreck the car and throw the hero out). W146H_OLD=1 = read after it (the script error).
static var HULL_W146 := OS.get_environment("W146H_OLD") != "1"
const PINCH_TIME := 1.0
var pinch_releases := 0              ## times the guard freed the hero (tests, the first-hour timeline)
var _pinch_t := 0.0
var _pinch_from := Vector3.ZERO


func _pinch_step(dt: float, wish: Vector3) -> void:
	if wish.length_squared() < 0.09 or scrambling or vehicle != null or global_position.distance_squared_to(_pinch_from) > 0.0144:
		_pinch_t = 0.0
		_pinch_from = global_position
		return
	_pinch_t += dt
	if _pinch_t < PINCH_TIME:
		return
	_pinch_t = 0.0
	if not PlayerUtil.pinched(self):
		return
	var out := PlayerUtil.pinch_exit(self)
	if out.is_finite():
		global_position = out
		velocity = Vector3.ZERO
		_pinch_from = out
		pinch_releases += 1


func teleport_to(pos: Vector3) -> void:
	pos = PlayerUtil.safe_spot(pos, Game.world if is_instance_valid(Game.world) else null, get_world_3d().direct_space_state if is_inside_tree() else null)   # never outside the city walls, below the floor or inside a building
	traversal.cancel()
	verbs.cancel()
	snake.cancel()
	global_position = pos
	velocity = Vector3.ZERO
	_ground_known = false
	_was_on_floor = false
	_coyote = 0.0
	_step_offset = 0.0
	_snap_interpolation()
	camera_rig.pivot_y_offset = 0.0
	camera_rig.snap()
	camera_rig.punch_fov(9.0)
	_refresh_world(pos)


## w150, a tap on TELEPORT (QuickBlink): like teleport_to, but the move goes on: nothing is said, a flight keeps flying, the camera does not jump (CameraRig.blink_ease) and the
## landing at the far end counts as being where he is (no fall, no landing roll).
func blink_to(pos: Vector3, fly := false) -> void:
	traversal.cancel()
	verbs.cancel()
	if not fly:
		snake.cancel()
	global_position = pos
	if not fly:
		velocity = Vector3.ZERO
	_ground_known = false
	_was_on_floor = false
	_coyote = COYOTE_TIME                                    # a jump pressed at the far end is a jump
	_fall_speed = 0.0
	_step_offset = 0.0
	air_time = maxf(air_time, 0.25)                           # the swing, the slam and the glide are there at once
	_snap_interpolation()
	camera_rig.pivot_y_offset = 0.0
	_refresh_world(pos)


## The windowed city (props, skyline), the pooled prop colliders and the camera's view must follow a jump at once, not over the next frames.
func _refresh_world(pos: Vector3) -> void:
	if is_instance_valid(Game.world):
		if Game.world.has_method(&"update_streaming"):
			Game.world.call(&"update_streaming", Vector2(pos.x, pos.z), true)
		if Game.world.has_method(&"update_colliders"):
			Game.world.call(&"update_colliders", pos)


## Outside the walls, under the floor or not a number: back onto the nearest street (hp kept, a second of grace). Returns true when it moved the hero.
func rescue_if_lost() -> bool:
	if not PlayerUtil.outside_city(global_position):
		return false
	var p := global_position
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
		p = Game.SPAWN
	if WorldW137.fix("fall") and maxf(absf(p.x), absf(p.z)) > CityLayout.WALK:
		# w137-world: lost out in the land (under the terrain, past the world's edge): back onto the ground at his OWN spot, not onto a city street up to 3 km away
		var lim := CityLayout.PLAY_HALF - PlayerUtil.SAFE_MARGIN
		var q := Vector3(clampf(p.x, -lim, lim), 0.0, clampf(p.z, -lim, lim))
		q.y = TerrainHeight.height_at(q.x, q.z)
		var wy := WaterWorld.surface_y(q.x, q.z)
		if wy != WaterWorld.NO_WATER:
			q.y = maxf(q.y, wy - 1.2)                        # over water: at the surface (the swim takes him), not on the sea bed
		teleport_to(q + Vector3(0.0, 0.1, 0.0))
		if global_position.y < q.y:
			global_position.y = q.y + 0.1
		velocity = Vector3.ZERO
		invuln = maxf(invuln, 1.0)
		Game.say("LOST SIGNAL · BACK ON THE GROUND", 1.6)
		return true
	var street := PlayerUtil.nearest_street(Vector3(clampf(p.x, -CityLayout.WALK, CityLayout.WALK), 0.0, clampf(p.z, -CityLayout.WALK, CityLayout.WALK)))
	teleport_to(street + Vector3(0.0, 0.1, 0.0))
	invuln = maxf(invuln, 1.0)
	Game.say("LOST SIGNAL · RETURNED TO THE STREET", 1.6)
	return true


func _snap_interpolation() -> void:
	_phys_prev = global_position
	_phys_cur = global_position


# ---------------------------------------------------------------------------------------------------------------------
# queries other modules use
# ---------------------------------------------------------------------------------------------------------------------

## Where enemies aim: the chest of the player, or the cabin of the vehicle being driven.
func chest_position() -> Vector3:
	if _vehicle_alive():
		return _vehicle.global_position + Vector3(0.0, 1.1, 0.0)
	return global_position + Vector3(0.0, 1.2, 0.0)


## The camera ray through the crosshair: {origin: camera position, start: where the rifle's ray starts (the hero's depth), dir: unit forward, hit: first world point along it or the far point}.
## Geometry behind the character (between the camera and the player) is ignored, like the rifle does. One dictionary per rendered frame.
func get_aim() -> Dictionary:
	var frame := Engine.get_process_frames()
	if frame == _aim_frame and not _aim_cache.is_empty():
		return _aim_cache
	_aim_frame = frame
	var cam := camera_rig.camera
	var origin := cam.global_position
	var dir := -cam.global_basis.z
	var along := maxf(0.0, (camera_rig.get_pivot_position() - origin).dot(dir))
	var start := origin + dir * along
	var far := start + dir * PlayerWeapon.RANGE
	var q := PhysicsRayQueryParameters3D.create(start, far, Game.L_WORLD if vehicle != null else (Game.L_WORLD | Game.L_VEHICLE))      # a parked car stops a round: the crosshair's point is where the round lands
	var res := get_world_3d().direct_space_state.intersect_ray(q)
	_aim_cache = {"origin": origin, "start": start, "dir": dir, "hit": res["position"] if not res.is_empty() else far}
	return _aim_cache


## The crosshair radius in pixels for a viewport (height, and width when known; 16:9 otherwise): the current cone of the weapon (`PlayerWeapon.cone()`) seen through the live camera.
## The camera's FOV is HORIZONTAL (KEEP_WIDTH), so pixels per unit of tan are half the viewport WIDTH over tan(fov / 2): the old height-based number drew the cone 2.2 times too small on a phone.
func spread_in_pixels(viewport_height: float, viewport_width := -1.0) -> float:
	var w := viewport_width if viewport_width > 0.0 else viewport_height * 16.0 / 9.0
	var half_fov := deg_to_rad(camera_rig.camera.fov) * 0.5
	var cone := weapon.cone() if weapon != null else spread
	return tan(cone) / tan(half_fov) * w * 0.5


func heal(v: float) -> void:
	if v > 0.0:
		hp += v


func add_energy(v: float) -> void:
	energy += v


## True once hp reached zero (until the next reset).
func is_dead() -> bool:
	return _dead


const VEHICLE_HURT_GAP := 0.12          ## seconds between two hull-hit reactions (sound, shake, haptic) while driving
var _vehicle_hurt_t := -10.0


## w139-damage: ONE limit on every hit the hero takes (docs/sprint/score_w138.md: "monster damage is fair" NOT FIXED). Whatever deals it (a creature, a roster boss or its minions, a
## city striker's bolt or grenade, a kamikaze drone, a blast, a hazard, traffic, a train, a set piece, a crash), the hero loses at most HURT_CAP of his normal health
## (Upgrades.max_hp, never an inflated test value) per HURT_WINDOW seconds of GAME time, after every multiplier (difficulty, armour, cover). A hit over what is left is cut; a hit
## with nothing left does not land (no hp, no flinch). A hit of HURT_EXECUTE times the normal health or more is a deliberate death (a script, a test's killing blow) and is not
## limited: no attack in the game comes near it (the biggest blast deals 150 hp to the hero). The wave 138 limit sat in AlienWorld.hurt_hero only, so the city's strikers,
## kamikaze drones and blasts landed on top of a creature's capped 40 hp. W139D_OLD=1: the wave 138 code.
const HURT_WINDOW := 2.0
const HURT_CAP := 0.4
const HURT_EXECUTE := 3.0
static var hurt_cap_on := OS.get_environment("W139D_OLD") != "1"
var hurt_clock := 0.0                         ## game seconds the hero has been in play (the limit's clock: it stops with a pause, a menu, a death)
var hurt_clipped := 0.0                       ## hp the limit took off so far (tests)
var _hurt_log: Array[Vector2] = []            ## (hurt_clock, hp lost) of the hits in the last HURT_WINDOW seconds


## Every factor between a raw hit and the hp it costs (difficulty and chapter, the ARMOUR upgrade, the hero power, cover).
func taken_mult() -> float:
	return Difficulty.damage_taken(Difficulty.story_chapter()) * Upgrades.damage_taken() * HeroPower.f("taken") * (cover.damage_mult() if cover != null else 1.0)


## The hp a hit may still take now (HURT_CAP of the normal health per HURT_WINDOW), INF without the limit.
func hurt_room() -> float:
	if not hurt_cap_on:
		return INF
	var used := 0.0
	var i := _hurt_log.size() - 1
	while i >= 0:
		if hurt_clock - _hurt_log[i].x > HURT_WINDOW:
			_hurt_log.remove_at(i)
		else:
			used += _hurt_log[i].y
		i -= 1
	return maxf(Upgrades.max_hp() * HURT_CAP - used, 0.0)


## The hp a raw hit (`amount`, costing `loss` hp after the multipliers) takes under the limit, and logs it; -1 when nothing lands.
func _limit(amount: float, loss: float) -> float:
	if not hurt_cap_on or amount >= Upgrades.max_hp() * HURT_EXECUTE:
		return loss
	var room := hurt_room()
	if loss > room:
		hurt_clipped += loss - room
		loss = room
		if loss < 0.5:
			return -1.0
	_hurt_log.append(Vector2(hurt_clock, loss))
	return loss


## damage(amount, from_pos): hp loss with 1.5 s spawn invulnerability, a 5 s regeneration pause and a camera / audio reaction.
## While driving the hit goes to the vehicle at 60 %. Reaching zero calls Game.die() exactly once.
func damage(amount: float, from_pos := Vector3.ZERO) -> void:
	if amount <= 0.0 or invuln > 0.0 or _dead or not Game.is_playing() or TestMode.god:
		return
	if _vehicle_alive():
		var share := amount * VEHICLE_DAMAGE_SHARE
		var hull_at := (_vehicle as Node3D).global_position + Vector3(0.0, 0.8, 0.0)      # w146: read BEFORE the hit: a blast that wrecks the car throws the hero out (_vehicle is null after it; found by the first hour)
		if _vehicle.has_method(&"damage"):
			_vehicle.call(&"damage", share)
		if PlayerUtil.now() - _vehicle_hurt_t >= VEHICLE_HURT_GAP:        # the hull takes it: heard, seen and felt (throttled, automatic fire would drown everything)
			_vehicle_hurt_t = PlayerUtil.now()
			var heavy := amount >= 25.0
			Sfx.play_at(&"impact_metal", hull_at if HULL_W146 else (_vehicle as Node3D).global_position + Vector3(0.0, 0.8, 0.0), -1.0 if heavy else -4.0)
			if heavy:
				Sfx.play_at(&"impact_armor", hull_at, -3.0)
			GameFeel.fire(&"vehicle_heavy_hurt" if heavy else &"vehicle_hurt")
		last_hurt_time = PlayerUtil.now()                # the HUD vignette and attacker arc also show hits taken while driving
		last_hurt_from = from_pos
		hurt.emit(share)
		return
	if gadgets != null and gadgets.shield_absorb(amount):                  # the SHIELD EMITTER's dome took it
		last_hurt_from = from_pos
		return
	if SnakeWar.absorb(amount, from_pos):                                  # the snakes of SNAKE SHIELD took it
		last_hurt_from = from_pos
		return
	var mult := taken_mult()
	var loss := _limit(amount, amount * mult)
	if loss < 0.0:
		return
	if mult > 0.0:
		amount = minf(amount, loss / mult)                 # the reactions (flinch, shake, the hurt signal) follow what landed
	hp -= loss
	since_hurt = 0.0
	last_hurt_time = PlayerUtil.now()
	last_hurt_from = from_pos
	hurt.emit(amount)
	GameFeel.fire(&"heavy_hurt" if amount >= 25.0 else &"hurt")
	Sfx.play(&"hurt")
	body.flinch(clampf(amount / 25.0, 0.3, 1.5), from_pos)
	camera_rig.bump(clampf(amount / 40.0, 0.1, 0.6))
	if hp <= 0.0 and (Companion.rescue(self) or InteriorGameplay.rescue(self)):             # the ally pulls the hero back once per mission (hp and a short invulnerability are restored)
		return
	if hp <= 0.0:
		_die()


## The driver's own injury in a really hard crash (Vehicle.crash): goes to the hero, not to the car (damage() routes hits taken while driving to the car).
func hurt_driver(amount: float, from_pos := Vector3.ZERO) -> void:
	if amount <= 0.0 or invuln > 0.0 or _dead or not Game.is_playing() or TestMode.god:
		return
	var mult := Difficulty.damage_taken(Difficulty.story_chapter()) * HeroPower.f("taken")
	var loss := _limit(amount, amount * mult)
	if loss < 0.0:
		return
	if mult > 0.0:
		amount = minf(amount, loss / mult)
	hp -= loss
	since_hurt = 0.0
	last_hurt_time = PlayerUtil.now()
	last_hurt_from = from_pos
	hurt.emit(amount)
	Sfx.play(&"hurt")
	camera_rig.bump(clampf(amount / 40.0, 0.1, 0.6))
	if hp <= 0.0:
		_die()


func _die() -> void:
	verbs.cancel()
	snake.cancel()
	if _dead:
		return
	_dead = true
	death_pos = global_position
	hp = 0.0
	aiming = false
	sprinting = false
	input_strafe = 0.0
	input_move = Vector2.ZERO
	weapon.cancel_reload()
	body.set_dead(true)
	GameFeel.fire(&"die")
	Game.die()


# ---------------------------------------------------------------------------------------------------------------------
# vehicle mode
# ---------------------------------------------------------------------------------------------------------------------

func _vehicle_alive() -> bool:
	return _in_vehicle and is_instance_valid(_vehicle)


func _set_vehicle(v: Node3D) -> void:
	verbs.cancel()
	snake.cancel()
	var next: Node3D = v if is_instance_valid(v) else null
	if next == null and not _in_vehicle:
		_vehicle = null
		return
	if next != null and _in_vehicle and next == _vehicle:
		return
	_vehicle = next
	_in_vehicle = next != null
	_apply_vehicle_state()


func _apply_vehicle_state() -> void:
	if camera_rig == null:
		return
	if _in_vehicle:
		weapon.cancel_reload()
		aiming = false
		sprinting = false
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		body.visible = false
		camera_rig.mode = &"vehicle"
		camera_rig.follow_target = _vehicle
		global_position = _vehicle.global_position
		_snap_interpolation()
		camera_rig.snap()
	else:
		collision_layer = Game.L_PLAYER
		collision_mask = Game.L_WORLD | Game.L_VEHICLE | (FreedomData.RAMP_LAYER if FreedomData.solid_ramps else 0)
		body.visible = true
		camera_rig.mode = &"foot"
		camera_rig.follow_target = self
		yaw = camera_rig.get_aim_yaw()
		velocity = Vector3.ZERO
		_snap_interpolation()
		camera_rig.snap()


# ---------------------------------------------------------------------------------------------------------------------
# physics
# ---------------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_physics_process_body(delta)
	PerfTimers.stop(PerfTimers.PLAYER, t0)


func _physics_process_body(delta: float) -> void:
	# Somebody moved the node from outside (vehicle exit, a module assigning global_position): do not interpolate across the jump.
	# Between ticks only outside code can move the body, so any difference to where the last tick left it is such a move.
	if global_position.distance_squared_to(_phys_cur) > 1e-6:
		_snap_interpolation()
		_ground_known = false
		_was_on_floor = false
	_phys_prev = _phys_cur
	match Game.state:
		&"play":
			_tick(delta)
		&"dead", &"win", &"menu":
			_settle_tick(delta)
		# paused: everything stays exactly as it is
	_phys_cur = global_position


func _tick(dt: float) -> void:
	hurt_clock += dt
	invuln = maxf(0.0, invuln - dt)
	since_hurt += dt
	if hp < max_hp and since_hurt > REGEN_DELAY / HeroPower.f("regen") and not _dead:
		hp += REGEN_RATE * HeroPower.f("regen") * dt
	energy += (ENERGY_REGEN_DRIVING if _in_vehicle else ENERGY_REGEN) * Upgrades.regen_mult() * HeroPower.f("energy_regen") * dt
	if _dead:
		return
	if _in_vehicle:
		swim.reset()
		if is_instance_valid(_vehicle):
			global_position = _vehicle.global_position
		else:
			_set_vehicle(null)                              # the vehicle was freed under us (destroyed, despawned): on foot again, where it was
		return
	var y0 := global_position.y
	_foot_tick(dt)
	if WorldW137.fix("fall"):
		_fall_guard(y0)                                     # w137-world: the swim, the snakes (swing, zip, flight, free fall) and every other move of the tick, not only the walk
	if rescue_if_lost():
		return
	if global_position.y < VOID_Y:                      # fell out of the world: back to the spawn
		var keep := hp
		var kept_log := _hurt_log.duplicate()
		reset()
		hp = keep
		_hurt_log = kept_log                                # falling out of the world does not refill the damage limit
		invuln = SPAWN_INVULNERABILITY


## The physics of a body nobody drives (dead, victory, title): gravity and friction, no input, no weapon, no regeneration. A player killed in
## mid-air falls to the ground, one killed at a sprint slides to a stop; the body animation reads the same velocity.
func _settle_tick(dt: float) -> void:
	if _in_vehicle:
		if is_instance_valid(_vehicle):
			global_position = _vehicle.global_position
		else:
			_set_vehicle(null)
		return
	aiming = false
	sprinting = false
	input_strafe = 0.0
	var on_floor := is_on_floor() and _ground_known
	velocity.x = PlayerUtil.damp(velocity.x, 0.0, SETTLE_FRICTION, dt)
	velocity.z = PlayerUtil.damp(velocity.z, 0.0, SETTLE_FRICTION, dt)
	if not on_floor:
		velocity.y = maxf(-MAX_FALL_SPEED, velocity.y - GRAVITY * _event_gravity() * dt * 0.5)
	elif velocity.y < 0.0:
		velocity.y = 0.0
	var y0 := global_position.y
	move_and_slide()
	if WorldW137.fix("fall"):
		_fall_guard(y0)                                     # w137-world: a body nobody drives (dead, the title) sank through an unbuilt terrain chunk too
	_ground_known = true
	var landed := is_on_floor()
	air_time = 0.0 if landed else air_time + dt
	if not landed:
		velocity.y = maxf(-MAX_FALL_SPEED, velocity.y - GRAVITY * _event_gravity() * dt * 0.5)
	_was_on_floor = landed
	if global_position.y < VOID_Y:                      # fell out of the world while dead: back to the spawn, still dead
		global_position = Game.SPAWN
		velocity = Vector3.ZERO
		_ground_known = false


func _foot_tick(dt: float) -> void:
	# --- input
	var iv := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.05)     # x right+, y back+
	if control_hold:
		iv = Vector2.ZERO
	var forward_in := -iv.y
	input_strafe = iv.x
	input_move = iv
	aiming = Input.is_action_pressed(&"aim")
	var on_floor := is_on_floor() and _ground_known
	cover.update(dt, on_floor, Vector2(velocity.x, velocity.z).length())
	var want_sprint := Input.is_action_pressed(&"sprint") and not aiming and forward_in > 0.3 and not cover.crouching
	var jump_down := Input.is_action_pressed(&"jump") and not control_hold
	if jump_down and not _jump_was_down:
		_jump_buffer = JUMP_BUFFER
	_jump_was_down = jump_down
	var reload_down := Input.is_action_pressed(&"reload")
	var reload_pressed := reload_down and not _reload_was_down
	_reload_was_down = reload_down

	# --- horizontal velocity: world direction from the look yaw, exponential approach
	var look_yaw := camera_rig.yaw
	var fwd := Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	var right := Vector3(cos(look_yaw), 0.0, -sin(look_yaw))
	var wish := fwd * forward_in + right * iv.x
	var assist_fire := get_node_or_null("AimAssist") as AimAssist
	wish += combat_step.wish(self, dt, iv.length(), Input.is_action_pressed(&"fire") or (assist_fire != null and assist_fire.wants_auto_fire()), aiming, on_floor)     # a hero who shoots with the stick untouched side-steps (scripts/player/combat_step.gd)
	quick_blink.tick(self, dt, wish)                               # w150: TELEPORT under the thumb comes before every other movement: it cancels whatever runs
	verbs.slam_poll(self, dt)                                      # w150: SLAM from any state in the air (flight, rope, wall)
	if snake.tick(self, dt, iv, wish, on_floor, jump_down):       # QUANTUM SNAKES (swing, zip, climb, flight) own the body while they run
		_jump_buffer = 0.0
		sprinting = false
		_ground_known = false
		_was_on_floor = false
		_fall_speed = 0.0
		_coyote = 0.0
		air_time = maxf(air_time + dt, 0.3) if not snake.zip.is_landing() else 0.0
		weapon.poll_switch()
		weapon.tick(dt, Input.is_action_pressed(&"fire"), reload_pressed, aiming, false)
		return
	if traversal.tick(self, dt, forward_in, wish, _jump_buffer > 0.0):
		if traversal.consumed_jump:
			_jump_buffer = 0.0
		sprinting = false
		_ground_known = false
		_was_on_floor = false
		_fall_speed = 0.0
		_coyote = 0.0
		air_time = 0.0
		weapon.poll_switch()
		weapon.tick(dt, Input.is_action_pressed(&"fire"), reload_pressed, aiming, false)
		return
	if traversal.consumed_jump:
		_jump_buffer = 0.0
		_coyote = 0.0
	if swim.tick(self, dt, wish, jump_down, want_sprint):       # in water over his chest: swim (floats, strokes, drifts with the river); shallows only slow him (wade_mult)
		_jump_buffer = 0.0
		sprinting = false
		_ground_known = false
		_was_on_floor = false
		_fall_speed = 0.0
		_coyote = 0.0
		air_time = 0.0
		weapon.poll_switch()
		weapon.tick(dt, Input.is_action_pressed(&"fire"), reload_pressed, aiming, false)
		return
	var boost := speed_boost if speed_boost >= 1.0 else 1.0 + speed_boost
	var top_speed := (AIM_SPEED if aiming else WALK_SPEED) * (SPRINT_MULT * HeroPower.f("sprint") if want_sprint else 1.0) * boost * cover.speed_mult() * swim.wade_mult * DemoCaps.speed_k()
	var k := GROUND_ACCEL if on_floor else AIR_ACCEL * snake.air_k_scale()      # a released snake keeps its speed for a moment
	velocity.x = PlayerUtil.damp(velocity.x, wish.x * top_speed, k, dt)
	velocity.z = PlayerUtil.damp(velocity.z, wish.z * top_speed, k, dt)
	var horizontal := Vector2(velocity.x, velocity.z).length()
	cover.apply_velocity(dt)
	horizontal = Vector2(velocity.x, velocity.z).length()
	sprinting = want_sprint and horizontal > 3.0

	# --- vertical: coyote time, jump buffering, half-step gravity (exact parabola at any tick rate)
	if on_floor:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - dt)
	_jump_buffer = maxf(0.0, _jump_buffer - dt)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_SPEED * HeroPower.f("jump")
		_jump_buffer = 0.0
		_coyote = 0.0
		on_floor = false
	if not on_floor:
		velocity.y = maxf(-MAX_FALL_SPEED, velocity.y - GRAVITY * _event_gravity() * _hero_gravity(jump_down, dt) * dt * 0.5)
	elif velocity.y < 0.0:
		velocity.y = 0.0

	# w120-reach: a steep mountain face (terrain steeper than floor_max_angle) is climbed at a slow scramble while the stick pushes into it, not a wall
	scrambling = false
	_scramble_t = maxf(0.0, _scramble_t - dt)
	if PlayerSwim.reach_on and _scramble_t > 0.0 and wish.length_squared() > 0.09 and wish.normalized().dot(_scramble_dir) > 0.35:
		scrambling = true
		velocity.y = maxf(velocity.y, SCRAMBLE_UP)
		velocity.x = wish.x * SCRAMBLE_SPEED
		velocity.z = wish.z * SCRAMBLE_SPEED
	_round_wish = wish
	if _round_t > 0.0 and wish.length_squared() > 0.09:
		velocity.x = _round_dir.x * SCRAMBLE_SPEED
		velocity.z = _round_dir.z * SCRAMBLE_SPEED
	_round_t = maxf(0.0, _round_t - dt)
	if verbs.tick(self, dt, forward_in, wish, on_floor, _jump_buffer > 0.0):
		_jump_buffer = 0.0
	_fall_speed = 0.0 if on_floor else minf(_fall_speed, velocity.y)
	if on_floor and _hit_wall:
		_try_step_up(dt)
	_prev_feet_y = global_position.y
	move_and_slide()
	_ground_known = true
	_hit_wall = is_on_wall()
	if PINCH_W146:
		_pinch_step(dt, wish)
	if PlayerSwim.reach_on:
		_reach_after_slide()
	var landed := is_on_floor()
	air_time = 0.0 if landed else air_time + dt
	if not landed:
		velocity.y = maxf(-MAX_FALL_SPEED, velocity.y - GRAVITY * _event_gravity() * _hero_gravity(jump_down, 0.0) * dt * 0.5)
	if landed and not _was_on_floor:
		_on_land(_fall_speed)
	_was_on_floor = landed

	# --- weapon
	weapon.poll_switch()
	var assist := get_node_or_null("AimAssist") as AimAssist
	var auto := assist != null and assist.wants_auto_fire()
	weapon.tick(dt, (Input.is_action_pressed(&"fire") or auto) and not cover.sliding, reload_pressed, aiming, horizontal > 1.0 and not combat_step.active)     # the combat step is the hero's own sway: it never costs accuracy


## Hero verbs from HeroPower: holding jump in the air glides (fall speed capped), a sprint along a wall runs it (gravity almost off). Returns the gravity factor.
func _hero_gravity(jump_down: bool, _dt: float) -> float:
	wall_running = false
	gliding = false
	if _fall_speed > -0.01 and velocity.y >= 0.0:
		return 1.0
	if sprinting and _hit_wall and HeroPower.can_wall_run() and velocity.y < 2.0:
		wall_running = true
		return HeroPower.WALL_GRAVITY
	var cap := HeroPower.f("glide")
	if jump_down and cap > 0.0 and velocity.y < -cap:
		gliding = true
		velocity.y = -cap
		return 0.0
	return 1.0


func _on_land(fall_speed: float) -> void:
	var impact := clampf((-fall_speed - 6.0) / 18.0, 0.0, 1.0)
	_fall_speed = 0.0
	if impact > 0.0:
		camera_rig.bump(impact)
		FX.shake(impact * 0.22)
		sparks.dust(global_position + Vector3(0.0, 0.08, 0.0), impact)


## w120-reach, after each on-foot move: (1) remember a steep TERRAIN face under the stick for the scramble (buildings and props stay walls: only the terrain chunk colliders
## "Collider_i_j" count); (2) the fall-through guard: outside the city, feet that were on or above the terrain surface last step and are now more than 0.3 m under it at the
## same spot (or sank under it after being put back) went through a seam or a chunk whose collider was not built yet (the 3 x 3 colliders stream one per update): put them back on the surface. Caves, tunnels and
## interiors are below the surface from the start, so they never cross it in one step and are left alone.
func _reach_after_slide() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var o := c.get_collider() as Node
		if n.y > 0.12 and n.y < cos(floor_max_angle) + 0.02 and o != null and o.name.begins_with("Collider_"):
			_scramble_dir = -Vector3(n.x, 0.0, n.z).normalized()
			_scramble_t = 0.2
		elif round_trunks and n.y < -0.5 and o != null and o.name.begins_with("Trunk") and o.get_parent() is VegetationWorld and _round_wish.length_squared() > 0.09:
			# w147: a tree stands on the face above him and its trunk is a ceiling: ahead never gets past it, so he edges round it on the side he is already nearer to
			var across := Vector3(_round_wish.z, 0.0, -_round_wish.x).normalized()
			if _round_t <= 0.0:
				_round_dir = across * (1.0 if across.dot(global_position - (o as Node3D).global_position) >= 0.0 else -1.0)
			_round_t = 0.45
	_fall_guard(_prev_feet_y)


## The fall-through guard (see _reach_after_slide), for any move of the body: `prev_y` = the feet height before the move. w137-world: one helper, called after the
## walk, after the whole foot tick (swim, snakes) and after the settle tick. Returns true when it put the hero back on the surface.
var fall_saves := 0
static var guard_surface := OS.get_environment("W139G_OLD") != "1"     ## w139 CI: the guard holds him on TerrainWorld.mesh_height_at; W139G_OLD=1: on height_at (wave 138)


func _fall_guard(prev_y: float) -> bool:
	var gp := global_position
	if maxf(absf(gp.x), absf(gp.z)) <= CityLayout.WALK or InteriorSpace.contains(gp):
		return false
	var tw: Variant = Game.world.get(&"terrain") if is_instance_valid(Game.world) else null
	if tw is TerrainWorld and (tw as TerrainWorld).is_ground_ready(gp.x, gp.z):
		return false                                     # the collider is there: it holds him (its triangles sit a little under height_at on a ridge: no snapping to the curve)
	var g := (tw as TerrainWorld).mesh_height_at(gp.x, gp.z) if tw is TerrainWorld and guard_surface else TerrainHeight.height_at(gp.x, gp.z)    # w139 CI: on the surface the collider will have (the
	if prev_y >= g - 0.35 and gp.y < g - 0.05 and velocity.y <= 0.0:                         # mesh he sees): on a ridge height_at floats him up to 2 m over it, then he dropped when it came
		global_position.y = g + 0.05
		velocity.y = 0.0
		_snap_interpolation()
		fall_saves += 1
		return true
	return false


## Walk up a curb or a stair: if the way ahead is blocked by something lower than STEP_HEIGHT, lift the body onto it.
func _try_step_up(dt: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * dt
	if motion.length_squared() < 1e-6:
		return
	var xf := global_transform
	if not test_move(xf, motion, _kc, 0.002):
		return
	if _kc.get_normal().y >= cos(floor_max_angle):
		return                                           # a walkable slope: move_and_slide copes. (A curb corner touches the capsule's round bottom, its normal is steep but not a wall.)
	var up := Vector3.UP * STEP_HEIGHT
	if test_move(xf, up):
		return                                           # no headroom
	var raised := xf.translated(up)
	if test_move(raised, motion):
		return                                           # still blocked up there: a wall
	var ahead := raised.translated(motion.normalized() * (CAPSULE_RADIUS + 0.06))      # the whole capsule base over the step top
	if not test_move(ahead, Vector3.DOWN * (STEP_HEIGHT + 0.05), _kc2, 0.002):
		return                                           # no ground beyond: a drop, not a step
	if _kc2.get_normal().y < 0.7:
		return
	var rise := STEP_HEIGHT - _kc2.get_travel().length()
	if rise < 0.02:
		return
	global_position += Vector3.UP * (rise + 0.004)
	_step_offset -= rise


# ---------------------------------------------------------------------------------------------------------------------
# rendered frame
# ---------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_process_body(delta)
	PerfTimers.stop(PerfTimers.PLAYER, t0)


func _process_body(delta: float) -> void:
	var dt := minf(delta, 0.1)
	var playing := Game.is_playing()
	if playing and not _in_vehicle and not _dead:
		var sy := snake.facing_yaw()                          # a snake state faces the direction of travel
		yaw = PlayerUtil.damp_angle(yaw, camera_rig.get_aim_yaw() if is_nan(sy) else sy, 14.0 if is_nan(sy) else 9.0, dt)
	rotation.y = yaw
	_step_offset = PlayerUtil.damp(_step_offset, 0.0, 14.0, dt)
	camera_rig.pivot_y_offset = _step_offset - (cover.drop() if cover != null else 0.0)
	var view_pos := _phys_prev.lerp(_phys_cur, Engine.get_physics_interpolation_fraction())
	view_pos.y += _step_offset
	body.update_view(self, dt, view_pos, yaw)


## Gravity multiplier from a city-event rift zone under the player (1 outside; scripts/world/city_events.gd).
func _event_gravity() -> float:
	var ev := CityEventsScript.current
	return ev.gravity_scale_at(global_position) if is_instance_valid(ev) else 1.0
