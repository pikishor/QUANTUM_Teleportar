class_name Drone
extends StaticBody3D
## Hovering Observer drone (sentinel, striker, heavy): the AI of src/enemies.js. Operative is the human subclass.
## Group "enemy", collision layer "enemy" (a sphere around the body centre, the rifle also ray-tests center() / radius). Pooled by the EnemyManager:
## setup() once, then activate() / deactivate() per life, so nothing is allocated while playing.
##
## Behaviour: idle wander near home -> aware (player within 32 m, or heat > 0 within 80 m, or damaged; alerts neighbours within 35 m) -> chase / back off /
## strafe at range with throttled line-of-sight rays, targets the player or the player's quantum clone (50 %), dodgeable energy bolts from the manager's pool,
## strikers explode on contact. Hit sparks, floating health bar, death: score, heat, energy refund, 30 % health / 30 % energy drops through Game.missions.

signal died(drone: Drone)

## w148 PHASE WARD (give_ward): a shell round the body that takes the damage in his place. A PULSE collapses it; fire only leaks WARD_LEAK of its damage into it (WARD_HP, so an amped
## carbine needs about ten seconds); WARD_BACK s after it fell it closes again.
const WARD_HP := 600.0
const WARD_LEAK := 0.1
const WARD_BACK := 8.0
var ward_hp := 0.0
var ward_max := 0.0
var _ward_back := 0.0
var _ward_node: MeshInstance3D
static var _ward_mesh: SphereMesh
static var ward_told := false

const FAR_GLOW := Vector2(9.0, 30.0)         ## metres: the body glow in the role colour grows from 0 to full (hero_body.gdshader far_k)
const FAR_SCALE := Vector2(12.0, 38.0)       ## metres: the drawn size grows from 1.0 to DIST_SCALE_MAX
const DIST_SCALE_MAX := 1.35
const AWARE_DIST := 32.0
const AWARE_HEAT_DIST := 80.0
const ALERT_RADIUS := 35.0
const LOS_RANGE := 90.0
const WORLD_LIMIT := CityLayout.WALK - 5.0
const DEATH_TIME := 0.7
const DROP_DELAY := 0.66        ## a death drops its pickup late in the death animation (the explosion peak of four deaths at once has faded; the pickups' draws do not stack on it)
const TELEGRAPH := 0.45          ## seconds before a shot that the muzzle charges and the aim line shows (the attack telegraph)
const BAR_SECONDS := 3.0
const ROTOR_SPEED := 46.0
## The living drones have no rotors: the `Fins` node (a frill of tendrils, a ring of thorns, a skirt of cilia) turns and pulses. rate rad/s, pulse = scale amplitude, axis in the model frame.
const FIN_ANIM := {
	&"sentinel": {"rate": 0.8, "pulse": 0.14, "axis": Vector3.UP, "freq": 3.4},
	&"striker": {"rate": 5.0, "pulse": 0.06, "axis": Vector3.BACK, "freq": 9.0},
	&"heavy": {"rate": 2.4, "pulse": 0.07, "axis": Vector3.UP, "freq": 5.0},
}

var type: StringName = &"sentinel"
var cfg: Dictionary = {}
var hp := 60.0
var max_hp := 60.0
var radius := 0.95
var aware := false
var aware_dist := AWARE_DIST        ## sight range; interiors lower it for stealthy guards (scripts/interiors_gameplay/interior_actors.gd), activate() resets it
var linked: Drone
var suspicion := 0.0          ## 0..1 (Stealth): seeing or hearing the player fills it; 1 = searching, sight at close range = alerted
var search_t := 0.0           ## seconds left searching `last_known` (Stealth.Level.SEARCHING)
var last_known := Vector3.ZERO
var _lost_t := 0.0
var _pip_t := 0.0            ## seconds the '!' pip still shows after becoming alerted
var _was_aware := false
var _unaware_hit := false     ## the damage in progress hits an unaware enemy (a silent takedown when it kills)
var dead := false
## w149-play: a kill flings the body (_fling), a SQUAD LINK shields it (guard_by, scripts/enemies/squad_tactics.gd), a boss PHASE DOME that only the PULSE breaks (dome_at / dome).
const LINK_LEAK := 0.2                        ## share of damage a linked body still takes
const DOME_TIME := 30.0                       ## s after which an ignored dome gives by itself (a fight is never locked)
var guard_by: Drone = null
var dome_at := 0.0                            ## share of max_hp at which the dome rises (0 = none)
var dome := false
var dome_t := 0.0
var domes := 0                                ## times its dome rose (tests)
var flung := 0.0                              ## m the corpse was thrown (tests)
var channel := 0.0                            ## w149-play: s left of standing still and signalling (SquadTactics)
var _fling := Vector3.ZERO
var _fling_floor := 0.0
var _last_hit := 0.0
var _spray_cd := 0.0
var slipped := 0                                ## physics ticks scaled by TIME SLIP (tests wait on it)
var reinforce := false
var active := false          ## in play (pooled drones are inactive, hidden and out of the group)
var remove := false          ## the death animation is over: the manager releases it
var buff_dmg := 1.0                  ## commander aura (TacticsTable.BUFF_*), refreshed by the EnemyManager
var buff_speed := 1.0
var camp: StringName = &""             ## FACTIONS camp (Factions.VAEL / GANG / DRONES), set by EnemyManager.spawn
var camp_speed := 1.0                  ## the camp's speed factor (Factions.BEHAVIOUR)
var heat_scale := 1.0                  ## share of the kill's heat that counts (an Encounters squad attacks unprovoked: killing it is not a crime); activate() resets it
var friendly := false                  ## an allied camp's unprovoked enemy: ignores the heat, never raises suspicion
var _camp_look: StringName = &""
var los := false             ## last throttled line-of-sight result to the current target
var searching := false       ## w130-ci-apk: this frame the target is the hunters' search point (Hunters.search_target), not the hero
## w130-ci-apk: a searching hunter walks straight to the search point (no flank angle, no cover, no orbit round an empty spot). W130CI_OLD=1: the old flanking walk.
static var search_direct := OS.get_environment("W130CI_OLD") != "1"
var home := Vector3.ZERO
var yaw := 0.0
var act_at := Vector3.INF          ## w149 checker: while unaware he stands and holds his gun on this point (a street robbery, a gang's stand-off: StreetHappenings)
var center_y := 0.95
var model: Node3D
var uses_model := false
var humanoid := {}                              ## HumanoidVariants variant of this enemy's model (empty: the old model)
var humanoid_body: MeshInstance3D
var muzzle: Node3D

var _t := 0.0
var _dead_t := 0.0
var _retarget := 0.0
var _want_clone := false
var _tgt := Vector3.ZERO
var _tgt_ok := false
var _tgt_clone := false      ## the current target is the quantum clone
var _fire_t := 1.0
var _los_t := 0.0
var _strafe := 1.0
var _strafe_t := 2.0
var _wander_t := 0.0
var _wdir := 0.0
var _mx := 0.0
var _mz := 0.0
var _speed := 0.0
var _moved := 0.0
## w131-ci-apk: the flying kinds (sentinel, striker, ...) had no blocked-walker watchdog: aware without sight they fly straight at the hero or the hunters' search point,
## and `_step` stops them dead against a building face they meet head on (test_hunters_w130_c on CI: "striker / sentinel at (-191, -119)" still for 9 s). Like
## Operative._unstick: blocked for DRONE_UNSTICK_AFTER s, they slide along the face for DRONE_UNSTICK_FOR s. W131CI_OLD=1: the old straight push.
const DRONE_UNSTICK_AFTER := 0.8
const DRONE_UNSTICK_FOR := 1.8
static var W131CI_OLD := OS.get_environment("W131CI_OLD") == "1"
var drone_unsticks := 0
var _d_blk_t := 0.0
var _d_unstick_t := 0.0
var _d_unstick_dir := 1.0
var _d_last_xz := Vector2.INF
var _bar_t := 0.0
var _bank := 0.0
var _flash := 0.0
var _stagger := 0.0
var _off := 0.0              ## COLLAPSE: seconds left switched off (no thinking, no shooting, glow flickers)
var _hover := 0.35
var _rotors: Array[Node3D] = []
var _fins: Node3D                      ## the `Fins` node of the living models (null for the primitive stand-in, which spins its rotors)
var _tele := 0.0                       ## 0..1: how far the next shot is charged (EnemyMarks draws the telegraph from it)
var _base_scale := 1.0
var scale_mult := 1.0                          ## a mission actor drawn bigger (the interior officer: set_size); multiplies the look and distance scale, back to 1 when the pooled drone is released
var _look_scale := Vector3.ONE                  ## the body shape of the roster look (HumanoidVariants.VAEL_CLASSES): wider gunners, slim scouts
var _far_k := 0.0
var _dist_scale := 1.0                 ## readability: a trooper far from the camera is drawn a little bigger (1.0 up to NEAR_FULL m, DIST_SCALE_MAX at FAR_FULL m); hit shapes follow
var force_look := -1                   ## the encounter director builds a trooper of this roster look (index into HumanoidVariants.VAEL_CLASSES) before setup(); -1 = by role / seed
var _flare := 0.0                      ## 0..1: the striker's thorns flare as it closes in to burst
var _glow: Array[BaseMaterial3D] = []
var _body_mi: MeshInstance3D           ## the `Body` mesh (shadow caster) of the model, for the distance LOD
var _lights: Array[Light3D] = []
var _lod_lights := true
var _drop_pending := false
var _lod_shadow := true                ## LOD state (update_lod): casts a shadow / small parts shown / model shown
var _lod_parts := true
var _lod_shown := true
var _ray := PhysicsRayQueryParameters3D.new()
var _exclude: Array[RID] = []


## Build the visuals and the collider once. `t` is a key of EnemyTypes.TYPES.
func setup(t: StringName) -> void:
	type = t
	cfg = EnemyTypes.get_cfg(t)
	radius = cfg["radius"]
	center_y = cfg["center_y"]
	max_hp = cfg["hp"]
	hp = max_hp
	_hover = cfg["hover"]
	name = String(t).capitalize()
	collision_layer = 0
	collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = _make_shape()
	cs.position = Vector3(0.0, center_y, 0.0)
	add_child(cs)
	_build_visual()
	_ray.collision_mask = Game.L_WORLD | Game.L_VEHICLE            # a parked car stops a rifle round, so it also breaks the sight line (a trooper behind an SUV came no closer for 30 s: it believed it saw the hero)
	_ray.collide_with_areas = false
	visible = false
	set_physics_process(false)


func _make_shape() -> Shape3D:
	var sph := SphereShape3D.new()
	sph.radius = radius
	return sph


## Start a life at `pos` (ground position). Safe to call on a pooled drone.
func activate(pos: Vector3, is_aware := false, is_reinforce := false) -> void:
	hp = max_hp
	dead = false
	_self_blast = false
	remove = false
	_d_blk_t = 0.0                  # w131-ci-apk: a pooled drone starts with no blocked time and no slide
	_d_unstick_t = 0.0
	_d_last_xz = Vector2.INF
	drone_unsticks = 0
	ward_max = 0.0
	ward_hp = 0.0
	_ward_back = 0.0
	if _ward_node != null:
		_ward_node.visible = false
	guard_by = null
	channel = 0.0
	dome_at = 0.0
	dome = false
	domes = 0
	_fling = Vector3.ZERO
	flung = 0.0
	_last_hit = 0.0
	buff_dmg = 1.0
	buff_speed = 1.0
	camp = &""
	camp_speed = 1.0
	friendly = false
	heat_scale = 1.0
	aware = is_aware
	_was_aware = is_aware
	suspicion = 0.0
	search_t = 0.0
	_lost_t = 0.0
	aware_dist = AWARE_DIST
	act_at = Vector3.INF
	reinforce = is_reinforce
	linked = null
	los = false
	home = Vector3(pos.x, 0.0, pos.z)
	_t = randf() * 10.0
	_dead_t = 0.0
	_flare = 0.0
	_retarget = 0.0
	_want_clone = false
	_fire_t = randf_range(0.5, 1.5)
	_los_t = 0.0
	_strafe = 1.0 if randf() < 0.5 else -1.0
	_strafe_t = randf_range(1.0, 3.0)
	_wander_t = 0.0
	_wdir = randf() * TAU
	_mx = 0.0
	_mz = 0.0
	_speed = 0.0
	_bar_t = 0.0
	_bank = 0.0
	_flash = 0.0
	_stagger = 0.0
	_off = 0.0
	yaw = randf() * TAU
	rotation = Vector3(0.0, yaw, 0.0)
	var fy := TowerFloors.floor_under(pos.x, pos.z, pos.y) if TowerFloors.critic_on and TowerFloors.inside(pos) else NAN     # w121-critic: put on a tower floor, it stays on that floor
	global_position = Vector3(pos.x, _hover + (0.0 if is_nan(fy) else fy), pos.z)
	if model != null:
		model.rotation = Vector3.ZERO
		model.position = Vector3.ZERO
		model.scale = _look_scale * _base_scale * scale_mult * _dist_scale
	_tele = 0.0
	_drop_pending = false
	_set_glow(2.0)
	_reset_lod()
	_on_activate()
	collision_layer = Game.L_ENEMY
	if not is_in_group(&"enemy"):
		add_to_group(&"enemy")
	visible = true
	active = true
	set_physics_process(true)


## Draw this drone `target` times a standard model wide whatever its roster look is (the interior officer): the scale of the look is divided out and the result survives the animation's per-frame scale.
func set_size(target: float) -> void:
	scale_mult = target / maxf(_look_scale.x * _base_scale, 0.05)
	if model != null:
		model.scale = _look_scale * _base_scale * scale_mult * _dist_scale


func deactivate() -> void:
	scale_mult = 1.0
	active = false
	dead = false
	visible = false
	collision_layer = 0
	linked = null
	if is_in_group(&"enemy"):
		remove_from_group(&"enemy")
	set_physics_process(false)


## Alert: this drone knows where the player is.
func alert() -> void:
	aware = true


## Alert level (Stealth.Level) for the indicator.
func alert_level() -> int:
	return Stealth.level_of(aware, search_t, suspicion)


## Alert pip shown above the head: 0 none, 1 suspicious '?', 2 searching '?', 3 alerted '!' (briefly after the alert).
func alert_pip() -> int:
	if dead or not active:
		return 0
	var lv := alert_level()
	if lv == Stealth.Level.ALERTED:
		return 3 if _pip_t > 0.0 else 0
	return lv


## Heard a noise at `pos`: suspicion rises; at 1.0 the enemy searches the spot.
func hear(pos: Vector3, amount: float) -> void:
	if aware or dead:
		return
	suspicion = minf(suspicion + amount, 1.0)
	last_known = Vector3(pos.x, 0.0, pos.z)
	if suspicion >= 1.0:
		search_t = Stealth.t("search_sec")


func _tick_stealth(delta: float, d: float) -> void:
	var seen := _tgt_ok and not aware and not (friendly and Hunters.on) and (d < aware_dist * Weather.sight_mult())      # w130-hunters: a friendly (or calmed) enemy never raises suspicion, as the flag says
	if seen:
		suspicion = minf(suspicion + delta * Stealth.sight_rate(d, aware_dist), 1.0)
		last_known = Vector3(_tgt.x, 0.0, _tgt.z)
		if suspicion >= 1.0:
			aware = true
	elif not aware:
		suspicion = maxf(suspicion - delta * Stealth.t("susp_decay"), 0.0) if search_t <= 0.0 else suspicion
	if aware:
		if not _was_aware:
			Stealth.alerts += 1
			_pip_t = 1.5
		_pip_t = maxf(_pip_t - delta, 0.0)
		suspicion = 1.0
		search_t = 0.0
		if not reinforce and Game.heat <= 0.0 and not los and _tgt_ok:
			_lost_t += delta
			if _lost_t > Stealth.t("lose_sec"):
				aware = false
				_lost_t = 0.0
				suspicion = 0.5
				search_t = Stealth.t("search_sec")
				last_known = Vector3(_tgt.x, 0.0, _tgt.z)
		else:
			_lost_t = 0.0
	elif search_t > 0.0:
		search_t -= delta
		if search_t <= 0.0:
			suspicion = 0.0
	_was_aware = aware


func center() -> Vector3:
	return global_position + Vector3(0.0, center_y, 0.0)


## The standing box of this enemy for the HUD brackets: [bottom centre, top centre, half width] in world space (a drone: its body sphere).
func body_box() -> Array:
	var c := center()
	return [c - Vector3(0.0, radius, 0.0), c + Vector3(0.0, radius, 0.0), radius]


## Where a ray meets this enemy ({t, zone, point}, {} for a miss; HitZones.of asks, the rifle uses it): the body sphere, `head` in its upper part. People override it with a real shape.
func hit_ray(o: Vector3, d: Vector3) -> Dictionary:
	var c := center()
	var t := PlayerUtil.ray_sphere(o, d, c, radius)
	if t == INF:
		return {}
	var pt := o + d * t
	return {"t": t, "zone": HitZones.HEAD if pt.y > c.y + radius * PlayerWeapon.CRIT_HEIGHT else HitZones.BODY, "point": pt}


## The damage contract (see the player's enemy contract): crit only changes the effect, the amount is already scaled by the weapon.
## mirrored = damage that came through a quantum link (does not alert neighbours nor bounce back).
## Weapon hit reaction: power 0.4 (carbine) .. 1.5 (lance) lengthens the stagger (the body slows and leans) and deepens the flinch.
func stagger(power: float) -> void:
	if dead:
		return
	_stagger = maxf(_stagger, 0.15 + 0.25 * power)
	if "_flinch" in self:
		set("_flinch", maxf(float(get("_flinch")), clampf(0.4 + 0.4 * power, 0.0, 1.0)))


## COLLAPSE: the drone is flipped off for `seconds` (it drifts to a stop, does not think or shoot, its glow flickers).
func disable(seconds: float) -> void:
	if dead or not active:
		return
	_off = maxf(_off, seconds)
	_stagger = maxf(_stagger, seconds)


## w148: this body gets a phase ward (EnemyManager.maybe_ward, the jobs' lock guards).
func give_ward() -> void:
	ward_max = WARD_HP
	ward_hp = ward_max
	_ward_back = 0.0
	if _ward_node == null:
		if _ward_mesh == null:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_texture = EnemyTells.shield_texture()
			m.uv1_scale = Vector3(4.0, 2.0, 1.0)
			m.albedo_color = Color(1.0, 0.35, 1.0, 0.75)
			_ward_mesh = SphereMesh.new()
			_ward_mesh.radius = 1.0
			_ward_mesh.height = 2.0
			_ward_mesh.radial_segments = 16
			_ward_mesh.rings = 8
			_ward_mesh.material = m
		_ward_node = MeshInstance3D.new()
		_ward_node.name = "Ward"
		_ward_node.mesh = _ward_mesh
		_ward_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ward_node)
	_ward_node.position = Vector3(0.0, center_y, 0.0)
	_ward_node.scale = Vector3(0.95, 1.35, 0.95)
	_ward_node.visible = true


func break_ward() -> void:
	if ward_hp <= 0.0:
		return
	ward_hp = 0.0
	_ward_back = WARD_BACK
	if dome:
		dome = false
		ward_max = 0.0                                  # a boss dome does not come back
		disable(3.0)
		Spectacle.shatter(center(), Vector3.ZERO, Color(1.0, 0.4, 1.0), true, global_position.y)
		Spectacle.ring(Vector3(global_position.x, global_position.y + 0.15, global_position.z), 12.0, Color(1.0, 0.6, 1.0), 0.7)
		FX.shake(0.8)
		GameFeel.fire(&"slam")
	if _ward_node != null:
		_ward_node.visible = false
	_burst(center(), Color(1.0, 0.4, 1.0), 24, 9.0, 0.6, 6.0, 1.6)
	Sfx.play_at(&"boom", center(), -6.0, 1.9)
	Game.say("WARD DOWN: SHOOT!", 1.4)


func _ward_absorb(amount: float) -> void:
	aware = true
	friendly = false
	_bar_t = BAR_SECONDS
	if dome:
		_ward_node.scale = Vector3(3.6, 3.0, 3.6)
		Sfx.play_at(&"hit", center(), -4.0, 1.8)
		return
	ward_hp -= amount * WARD_LEAK
	if _ward_node != null:
		_ward_node.scale = Vector3(1.1, 1.5, 1.1)
	Sfx.play_at(&"hit", center(), -4.0, 1.8)
	if not ward_told:
		ward_told = true
		Game.say("PHASE WARD: GUNS BOUNCE. GET CLOSE AND PULSE!", 3.5)
	if ward_hp <= 0.0:
		ward_hp = 0.001
		break_ward()


func _tick_ward(delta: float) -> void:
	if ward_hp > 0.0:
		var k := 1.0 + 0.05 * sin(_t * 7.0)
		var size := Vector3(3.4, 2.8, 3.4) if dome else Vector3(0.95, 1.35, 0.95)
		_ward_node.scale = _ward_node.scale.lerp(size * k, minf(delta * 10.0, 1.0))
		if dome:
			dome_t -= delta
			if dome_t <= 0.0:
				break_ward()
		return
	_ward_back -= delta
	if _ward_back <= 0.0:
		give_ward()


## The share of a blow that gets through: a live, working shielder within reach takes most of it.
func link_factor() -> float:
	var g := guard_by
	if not is_instance_valid(g) or g == self or g.dead or not g.active or g.is_disabled():
		return 1.0
	return LINK_LEAK


func _away() -> Vector3:
	var pl := Game.player as Node3D
	if pl == null or not is_instance_valid(pl):
		return Vector3.ZERO
	var d := global_position - pl.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO


func _hit_spray() -> void:
	if not Spectacle.on or hp <= 0.0 or _spray_cd > 0.0:
		return
	_spray_cd = 0.12
	Spectacle.spray(center(), _away(), Color(0.55, 0.95, 1.0))


## A kill: the body is thrown back (higher for a blow far past what was needed) and bursts into shards over a shock ring. A silent takedown stays quiet.
func _kill_fling() -> void:
	_fling = Vector3.ZERO
	if not Spectacle.on or (_unaware_hit and InteriorGameplay.active):
		return
	var away := _away()
	var heavy := _last_hit >= max_hp * 0.6 or bool(cfg.get("boss", false))
	_fling_floor = global_position.y
	_fling = away * (9.0 if heavy else 6.0) + Vector3(0.0, 5.5 if heavy else 3.2, 0.0)
	var col: Color = cfg.get("color", Color(0.55, 0.95, 1.0))
	Spectacle.shatter(center(), away, col.lerp(Color(1.0, 0.55, 0.15), 0.6), heavy, _fling_floor)      # amber: it reads against the cyan and magenta street


func _tick_fling(delta: float) -> void:
	if _fling == Vector3.ZERO:
		return
	var from := global_position
	var y := global_position.y
	_step(_fling.x * delta, _fling.z * delta)
	_fling.y -= 20.0 * delta
	y = maxf(y + _fling.y * delta, _fling_floor)
	global_position.y = y
	flung += Vector2(global_position.x - from.x, global_position.z - from.z).length()
	if y <= _fling_floor and _fling.y < 0.0:
		_fling = Vector3.ZERO


## The boss phase: a dome of phase glass round it. Guns bounce; only the PULSE (from close) opens it, or DOME_TIME.
func raise_dome() -> void:
	if dome or dome_at <= 0.0:
		return
	dome_at = 0.0
	give_ward()
	dome = true
	dome_t = DOME_TIME
	domes += 1
	_ward_node.scale = Vector3(3.4, 2.8, 3.4)
	Spectacle.ring(Vector3(global_position.x, global_position.y + 0.15, global_position.z), 9.0, Color(1.0, 0.35, 1.0), 0.8)
	FX.shake(0.5)
	Sfx.play_at(&"boom", center(), -2.0, 0.6)
	Game.say("PHASE DOME! GET CLOSE AND PULSE IT", 3.5)
	var pl := Game.player as Player
	if pl != null and is_instance_valid(pl) and pl.pulse != null:
		pl.add_energy(60.0)
		pl.pulse.cool = 0.0


func is_disabled() -> bool:
	return _off > 0.0


func damage(amount: float, crit := false, mirrored := false) -> void:
	if dead or not active:
		return
	_unaware_hit = not aware and not mirrored
	if ward_hp > 0.0 and (dome or not mirrored):
		_ward_absorb(amount)
		return
	if guard_by != null:
		amount *= link_factor()
	if dome_at > 0.0 and hp - amount < max_hp * dome_at:          # the boss phase: no single blow skips it
		hp = max_hp * dome_at
		raise_dome()
		return
	_last_hit = amount
	hp -= amount
	aware = true
	friendly = false                     # provoked: an allied camp's enemy fights back
	_bar_t = BAR_SECONDS
	_stagger = 0.25
	_flash = 0.1
	_hit_kick(amount, crit)
	_hit_effect(crit)
	_hit_spray()
	Sfx.play_at(&"hit", center(), -5.0)
	if not mirrored:
		var mgr := Game.enemies as EnemyManager
		if mgr != null and not (hp <= 0.0 and _unaware_hit and InteriorGameplay.active):          # inside a room a killing blow on an unaware guard is silent: the others hear nothing
			mgr.alert_near(global_position, ALERT_RADIUS, self)
		if is_instance_valid(linked) and not linked.dead and linked.active:
			var other := linked
			other.damage(amount * SkillTree.share_mult(), false, true)
			FX.burst(other.center(), Color(0.5, 0.98, 1.0), 8, 6.0, 0.4, 2.0)
	if hp <= 0.0:
		die()


func _hit_effect(_crit: bool) -> void:
	if hp <= 0.0:
		return                                   # the killing blow gets the death effect only
	_burst(center(), cfg["color"], 4, 4.0, 0.25, 4.0)


## A decorative particle burst through the manager's budget (each live emitter is a draw call: four enemies dying at once must not add dozens). Without a manager it just plays.
func _burst(pos: Vector3, color: Color, count: int, speed: float, life: float, gravity: float, size := 1.0) -> void:
	var mgr := Game.enemies as EnemyManager
	if mgr == null or mgr.fx_token():
		FX.burst(pos, color, count, speed, life, gravity, size)


## w130-critic: true while the body is inside CriticW130.CAM_HIDE of the camera (hidden: on a phone a body there covered the whole screen). EnemyManager sets it every frame.
var _cam_near := false


func set_cam_near(n: bool) -> void:
	if n == _cam_near:
		return
	_cam_near = n
	if model != null:
		model.visible = _lod_shown and not n


## w130-critic: true once a kamikaze set off its own blast (die() then adds no heat: the hero did nothing).
var _self_blast := false


func die() -> void:
	if dead:
		return
	dead = true
	if _ward_node != null:
		_ward_node.visible = false
	_lod_shadow = false                    # a dissolving corpse casts no shadow: four deaths at once would cost a shadow draw per body surface in the death-spike frames
	_apply_shadow(false)
	_lod_parts = false
	_apply_parts(false)                     # the fins vanish with the shell
	hp = minf(hp, 0.0)
	_dead_t = 0.0
	_flare = 0.0
	linked = null
	collision_layer = 0
	if is_in_group(&"enemy"):
		remove_from_group(&"enemy")           # corpses are not targets, minimap dots or explosion victims
	_death_effect()
	_kill_fling()
	_drop_pending = true
	Game.score += int(cfg["score"])
	SkillTree.add_xp(SkillTree.kill_xp(int(cfg["score"])))
	Crafting.on_kill(int(cfg["score"]), bool(cfg.get("boss", false)))         # weapon parts and blueprints
	var silent := _unaware_hit and not reinforce
	if camp != &"" and not InteriorGameplay.active:
		Factions.on_kill(Game.progress, camp)
	if silent:
		Game.add_score(Stealth.takedown_bonus())
		Stealth.takedowns += 1
		Game.say("SILENT TAKEDOWN  +%d" % Stealth.takedown_bonus(), 1.2)
	_unaware_hit = false
	if not (silent and InteriorGameplay.active):                           # a silent takedown inside a room raises no heat: the other guards hear nothing
		if not (_self_blast and CriticW130.fix("striker")):                  # w130-critic: nor does a striker that blew itself up (the bang still breaks the quiet)
			Game.heat += float(cfg["heat"]) * Difficulty.mult("heat") * heat_scale
		Game.quiet = 0.0
	var p := Game.player
	if is_instance_valid(p) and p.has_method(&"add_energy"):
		p.call(&"add_energy", EnemyTypes.ENERGY_REFUND)
	died.emit(self)


func _death_effect() -> void:
	var c: Color = cfg["color"]
	var pos := center()
	var mgr := Game.enemies as EnemyManager
	if mgr == null or mgr.death_blast():
		FX.blast(pos, 2.5 * maxf(0.85, radius), c, 0.35, -1, 0.0, Game.quality < 2)             # (HIGH: the dissolve dust below replaces the ember burst) the burst: fireball, ring, sparks (one pooled slot), then the shell dissolves
	else:
		_burst(pos, c, 18, 6.0, 0.5, 2.0, 2.2)                       # the tier's blast slots are busy (4 deaths at once): one particle draw (if the budget allows) instead of a slot
	FX.qvfx.death_dust(pos, 1.7 * maxf(0.85, radius), 0.45 * maxf(0.85, radius), c)           # the shell dissolves into quantum dust (MED / HIGH)
	if Game.graphic_violence:
		ichor(pos, 1.0)
	if FX.marks != null:                                                    # the alien fluid of the shell pools on the street under it, then dries and fades
		var g: Vector3 = FX.marks.ground_under(pos, 5.0)
		if g != Vector3.INF:
			FX.marks.splat(g, Vector3.UP, 1.5 * maxf(0.85, radius) + randf() * 0.6, Color(c.r, c.g, c.b).lerp(BlastElements.color(BlastElements.of_color(c), "fluid"), 0.5))
	Sfx.play_at(&"boom", pos, -3.0)


## Vael ichor: a spray of acid-green drops and a low cloud of teal goo. Only behind Game.graphic_violence (the non-violent build dissolves into light motes).
static func ichor(pos: Vector3, k: float) -> void:
	FX.burst(pos, Color(0.5, 1.0, 0.2), int(24.0 * k), 7.0 * k, 1.0, 12.0, 2.6)


func _drop() -> void:
	var m := Game.missions
	if not is_instance_valid(m) or not m.has_method(&"drop"):
		return
	var r := randf()
	var at := Vector3(global_position.x, 0.0, global_position.z)
	if r < 0.25:
		m.call(&"drop", &"health", at)
	elif r < 0.45:
		m.call(&"drop", &"energy", at)
	elif r < 0.8 and cfg.get("drops_weapon", true) and m.has_method(&"drop_weapon"):
		# ammo for the gun in hand (always when it is dry), the next weapon of the ladder, or ammo for another owned weapon (scripts/progress/weapon_ladder.gd)
		var cur: StringName = &"carbine"
		var res := -1
		var pl: Variant = Game.player
		if is_instance_valid(pl) and pl.get(&"weapon") is PlayerWeapon:
			cur = (pl.get(&"weapon") as PlayerWeapon).current
			res = (pl.get(&"weapon") as PlayerWeapon).reserve
		var wid := WeaponLadder.enemy_drop(type, randf(), randf(), cur, res)
		if wid != &"":
			m.call(&"drop_weapon", wid, at)


# --- simulation -----------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_physics_process_body(delta)
	PerfTimers.stop(PerfTimers.ENEMY_AI, t0)


func _physics_process_body(delta: float) -> void:
	if not Game.is_playing() or (TestMode.freeze and not dead):
		return
	if dead:
		_tick_fling(delta)
		_tick_dead(delta)
		return
	_spray_cd -= delta
	if QuantumVerbs.slip_on:                                    # TIME SLIP bubble: this enemy runs slower while inside it (flankers / stalkers resist, bosses most)
		var ss := QuantumVerbs.slip_scale(global_position, cfg.get("role", &""), self is Overseer or self is VerbBoss)
		if ss < 1.0:
			delta *= ss
			slipped += 1
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	_stagger = maxf(0.0, _stagger - delta)
	if _off > 0.0:
		_off -= delta
		_mx = 0.0
		_mz = 0.0
		_speed = 0.0
		_moved = 0.0
		_tele = 0.0
		_place(delta)
		_animate(delta)
		_bar_t = maxf(_bar_t - delta, 0.0)
		return
	if ward_max > 0.0:
		_tick_ward(delta)
	var p := Game.player
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = randf_range(0.6, 1.4)
		_want_clone = randf() < 0.5
	_tgt_ok = _pick_target(p)
	var pos := global_position
	var dx := _tgt.x - pos.x
	var dz := _tgt.z - pos.z
	var d := maxf(sqrt(dx * dx + dz * dz), 0.001)
	if _tgt_ok and not aware and not friendly and Game.heat > 0.0 and d < AWARE_HEAT_DIST:
		aware = true
	_tick_stealth(delta, d)
	_mx = 0.0
	_mz = 0.0
	_speed = 0.0
	_tele = 0.0
	if not aware or not _tgt_ok:
		searching = false
		_think_idle(delta)
	else:
		_los_t -= delta
		if _los_t <= 0.0:
			_los_t = randf_range(0.25, 0.4)
			los = d < LOS_RANGE and _line_clear(center(), _tgt)
		searching = false
		if Hunters.on and not _tgt_clone and Hunters.current != null and Game.heat > 0.0:     # w130-hunters: out of sight the hunter goes where the hero was last known, not through the walls to him
			var sp := Hunters.current.search_target(self, d, los)
			if sp.is_finite():
				searching = search_direct
				_tgt = sp
				dx = _tgt.x - pos.x
				dz = _tgt.z - pos.z
				d = maxf(sqrt(dx * dx + dz * dz), 0.001)
		_think_aware(delta, dx, dz, d)
		if dead:
			return
	if channel > 0.0:
		channel -= delta
		_mx = 0.0
		_mz = 0.0
		_tele = 0.0
	_separate()
	var sp := _speed * buff_speed * camp_speed * (0.35 if _stagger > 0.0 else 1.0)
	_moved = sp
	_step(_mx * sp * delta, _mz * sp * delta)
	_place(delta)
	_animate(delta)
	_bar_t = maxf(_bar_t - delta, 0.0)


func _on_activate() -> void:
	pass


## Target point: the player's chest, or the quantum clone half of the time. Returns false when there is nothing to aim at.
func _pick_target(p: Node3D) -> bool:
	_tgt_clone = false
	if _want_clone:
		var mgr := Game.enemies as EnemyManager
		var c: Node3D = mgr.get_clone() if mgr != null else null
		if c != null:
			_tgt = c.global_position + Vector3(0.0, 1.0, 0.0)
			_tgt_clone = true
			return true
	if not is_instance_valid(p):
		return false
	_tgt = p.call(&"chest_position") if p.has_method(&"chest_position") else p.global_position + Vector3(0.0, 1.2, 0.0)
	return true


func _think_idle(delta: float) -> void:
	var pos := global_position
	if act_at.is_finite() and search_t <= 0.0:
		yaw = lerp_angle(yaw, atan2(-(act_at.x - pos.x), -(act_at.z - pos.z)), 1.0 - exp(-6.0 * delta))
		return
	if search_t > 0.0 or suspicion > 0.05:
		var sx := last_known.x - pos.x
		var sz := last_known.z - pos.z
		var sd := sqrt(sx * sx + sz * sz)
		if search_t > 0.0 and sd > Stealth.t("search_arrive"):
			_mx = sx / sd
			_mz = sz / sd
			_speed = _idle_speed() * 1.8
			yaw = lerp_angle(yaw, atan2(-_mx, -_mz), 1.0 - exp(-4.0 * delta))
			return
		if sd > 0.5:                                  # suspicious or arrived: stand and face the spot (look around)
			yaw = lerp_angle(yaw, atan2(-sx, -sz) + sin(_t * 1.3) * 0.6 * float(search_t > 0.0), 1.0 - exp(-4.0 * delta))
			return
	_wander_t -= delta
	if _wander_t <= 0.0:
		_wander_t = randf_range(2.0, 5.0)
		_wdir = randf() * TAU if randf() < 0.4 else atan2(home.x - pos.x, home.z - pos.z) - PI
	var hx := home.x - pos.x
	var hz := home.z - pos.z
	var hd := sqrt(hx * hx + hz * hz)
	if hd < 14.0:
		_mx = -sin(_wdir)
		_mz = -cos(_wdir)
		_speed = _idle_speed()
	else:
		_mx = hx / hd
		_mz = hz / hd
		_speed = _idle_speed() * 1.8
	yaw = lerp_angle(yaw, atan2(-_mx, -_mz), 1.0 - exp(-3.0 * delta))


func _idle_speed() -> float:
	return 1.4


func _think_aware(delta: float, dx: float, dz: float, d: float) -> void:
	var speed: float = cfg["speed"]
	var rng: float = cfg["range"]
	yaw = lerp_angle(yaw, atan2(-dx, -dz), 1.0 - exp(-9.0 * delta))
	var ux := dx / d
	var uz := dz / d
	var kamikaze: bool = cfg["kamikaze"]
	var sliding := not W131CI_OLD and _drone_unstick(delta, ux, uz, speed)
	if kamikaze:
		if not sliding:
			_mx = ux
			_mz = uz
			_speed = speed
		if d < 2.4:
			_explode()
		return
	if sliding:
		pass
	elif d > rng * 0.95 or not los:
		_mx = ux
		_mz = uz
		_speed = speed
	elif d < rng * 0.45:
		_mx = -ux
		_mz = -uz
		_speed = speed * 0.8
	else:
		_strafe_t -= delta
		if _strafe_t <= 0.0:
			_strafe_t = randf_range(1.2, 3.0)
			_strafe = -_strafe
		_mx = -uz * _strafe
		_mz = ux * _strafe
		_speed = speed * 0.6
	_fire_t -= delta
	if los and d < rng * 1.15:
		_tele = clampf(1.0 - _fire_t / TELEGRAPH, 0.0, 1.0)       # the muzzle charges and the aim line shows for the last 0.45 s
	if los and d < rng * 1.15 and _fire_t <= 0.0:
		var f: Vector2 = cfg["fire"]
		_fire_t = randf_range(f.x, f.y) / Difficulty.mult("aggr")
		_fire()


## The flying kinds' blocked watchdog (see DRONE_UNSTICK_AFTER). True while the slide along the obstacle drives the frame.
func _drone_unstick(delta: float, ux: float, uz: float, speed: float) -> bool:
	var cur := Vector2(global_position.x, global_position.z)
	if _d_last_xz.is_finite():
		var wanted := _moved * delta
		if wanted > 0.01 and cur.distance_to(_d_last_xz) < wanted * 0.25:
			_d_blk_t += delta
		else:
			_d_blk_t = maxf(0.0, _d_blk_t - delta)
	_d_last_xz = cur
	if _d_unstick_t <= 0.0 and _d_blk_t > DRONE_UNSTICK_AFTER:
		_d_unstick_t = DRONE_UNSTICK_FOR
		_d_unstick_dir = 1.0 if randf() < 0.5 else -1.0
		_d_blk_t = 0.0
		drone_unsticks += 1
	if _d_unstick_t <= 0.0:
		return false
	_d_unstick_t -= delta
	_mx = ux * 0.2 - uz * _d_unstick_dir
	_mz = uz * 0.2 + ux * _d_unstick_dir
	_speed = speed
	return true


func _fire() -> void:
	var mgr := Game.enemies as EnemyManager
	if mgr == null:
		return
	var from := muzzle.global_position if muzzle != null else center()
	for i in int(cfg["burst"]):
		mgr.bolt(from, _tgt, type, i * 0.12)
	Sfx.play_at(&"enemy_shot", from, -4.0)


func _explode() -> void:
	_self_blast = true                       # w130-critic: its own blast is not the hero's crime (no heat for him)
	Game.explode(center(), 4.5, {"enemy_dmg": 0.0, "car_dmg": 30.0, "player_dmg": float(cfg["dmg"]), "color": cfg["color"]})
	hp = 0.0
	die()


## Keep a little room between enemies.
func _separate() -> void:
	var mgr := Game.enemies as EnemyManager
	if mgr == null:
		return
	var pos := global_position
	for e in mgr.list:
		if e == self or e.dead or not e.active:
			continue
		var ex := pos.x - e.global_position.x
		var ez := pos.z - e.global_position.z
		var ed := sqrt(ex * ex + ez * ez)
		if ed < 2.0 and ed > 0.001:
			_mx += ex / ed * 0.8
			_mz += ez / ed * 0.8


## Move in the XZ plane. Streets have no prop colliders, buildings do: a step into a building is cancelled per axis (slides along walls).
func _step(sx: float, sz: float) -> void:
	var pos := global_position
	var nx := pos.x + sx
	var nz := pos.z + sz
	if InteriorSpace.contains_xz(pos.x, pos.z):      # inside a generated interior: slide along its walls and props; the street map's clamp and buildings do not apply there
		var rs := InteriorSpace.resolve(pos.x, pos.z, nx, nz, radius * 0.7)
		global_position = Vector3(rs.x, _ground_y(rs.x, rs.y), rs.y)
		return
	var city := Game.world as City
	if city != null:
		var m := radius * 0.7
		var ax := signf(sx) * m
		var az := signf(sz) * m
		var cy := pos.y + 1.0 if TowerFloors.critic_on and TowerFloors.inside(pos) else 1.0     # w121-critic: in an open walk-in tower the walls of the enemy's own floor
		var wr := m if TowerFloors.critic134 and not TowerFloors.walker_blocks(Vector3(pos.x, cy, pos.z), m) else -1.0     # w134-critic: the inner blocks test his whole body at the new spot (one already caught in one walks out)
		if city.is_inside_building(Vector3(nx + ax, cy, nz + az)) or _wblock(nx, nz, ax, az, cy, wr):          # w134: and the open building's inner walls
			if city.is_inside_building(Vector3(nx + ax, cy, pos.z + az)) or _wblock(nx, pos.z, ax, az, cy, wr):
				nx = pos.x
			if city.is_inside_building(Vector3(pos.x + ax, cy, nz + az)) or _wblock(pos.x, nz, ax, az, cy, wr):
				nz = pos.z
			if nx == pos.x + sx and nz == pos.z + sz:
				nx = pos.x
				nz = pos.z
	var lim := WORLD_LIMIT if not (Hunters.on and reinforce) else CityLayout.PLAY_HALF - 20.0     # w130-hunters: the wanted hunters follow the hero into the open world
	nx = clampf(nx, -lim, lim)
	nz = clampf(nz, -lim, lim)
	global_position = Vector3(nx, _ground_y(nx, nz), nz)


## w134-critic: the open building's inner blocks at (x, z): his body of radius wr there (wr < 0: the old leading-point test, x + ax, z + az).
func _wblock(x: float, z: float, ax: float, az: float, cy: float, wr: float) -> bool:
	if wr < 0.0:
		return TowerFloors.walker_blocks(Vector3(x + ax, cy, z + az))
	return TowerFloors.walker_blocks(Vector3(x, cy, z), wr)


## Drones hover with a bob; an operative overrides this to stand on the ground.
func _ground_y(_x: float, _z: float) -> float:
	var base := InteriorSpace.floor_y if InteriorSpace.contains_xz(global_position.x, global_position.z) else 0.0
	if Hunters.on and (absf(_x) > TerrainHeight.CITY_HALF or absf(_z) > TerrainHeight.CITY_HALF):
		base = TerrainHeight.height_at(_x, _z)                 # w130-hunters: a flying hunter in the open world hovers over the hills, not inside them
	return _hover + sin(_t * 2.2) * 0.12 + base


## w141b-impact: em:* foes recoil like the roster foes (score_w140: 0.000 rad): a spring on the root's tilt away from the hero.
var kick := 0.0
var kicks := 0
var _kick_v := 0.0
var _kick_dir := Vector2(0.0, 1.0)


func _hit_kick(amount: float, crit: bool) -> void:
	if not AlienCreature.kick_on:
		return
	var k := clampf(0.35 + 8.0 * amount / maxf(max_hp, 1.0), 0.35, 1.0) * (1.35 if crit else 1.0)
	var pl := Game.player as Node3D
	if pl != null and is_instance_valid(pl):
		var l := Basis(Vector3.UP, yaw).inverse() * (global_position - pl.global_position)
		var l2 := Vector2(l.x, l.z)
		if l2.length() > 0.05:
			_kick_dir = l2.normalized()
	_kick_v = minf(_kick_v + 2.8 * k, 4.5)
	kicks += 1


func _tick_kick(dt: float) -> void:
	if kick == 0.0 and _kick_v == 0.0:
		return
	var left := minf(dt, 0.05)
	while left > 0.0:
		var hh := minf(left, 0.01)
		_kick_v += (-260.0 * kick - 20.0 * _kick_v) * hh
		kick = clampf(kick + _kick_v * hh, -0.2, 0.2)
		left -= hh
	if absf(kick) < 0.001 and absf(_kick_v) < 0.01:
		kick = 0.0
		_kick_v = 0.0
	rotation.x = -_kick_dir.y * kick
	rotation.z = _kick_dir.x * kick


func _place(delta: float) -> void:
	rotation.y = yaw
	_tick_kick(delta)
	if model != null:
		_bank = lerpf(_bank, clampf(-_mx * 0.15, -0.2, 0.2), 1.0 - exp(-5.0 * delta))
		model.rotation.z = _bank


func _animate(delta: float) -> void:
	var s := ROTOR_SPEED * delta
	for i in _rotors.size():
		_rotors[i].rotate_y(s if i % 2 == 0 else -s)
	var flare_target := 0.0
	if bool(cfg["kamikaze"]) and aware and Game.player != null:
		flare_target = clampf((9.0 - global_position.distance_to((Game.player as Node3D).global_position)) / 5.0, 0.0, 1.0)
	_flare = move_toward(_flare, flare_target, delta * 3.0)
	if _fins != null:
		var fa: Dictionary = FIN_ANIM.get(type, FIN_ANIM[&"sentinel"])
		var spin: float = fa["rate"] * (1.0 + 4.0 * _flare)
		_fins.rotate_object_local(fa["axis"], spin * delta)
		var pulse: float = sin(_t * float(fa["freq"]) * (1.0 + _flare)) * float(fa["pulse"])
		var k := 1.0 + 0.55 * _flare
		if type == &"sentinel":                                      # a jelly pulse: long and thin, then short and wide
			_fins.scale = Vector3(k * (1.0 - pulse * 0.4), k * (1.0 + pulse), k * (1.0 - pulse * 0.4))
		else:
			_fins.scale = Vector3(k * (1.0 + pulse), k * (1.0 + pulse), k * (1.0 + pulse))
	if _off > 0.0:
		_set_glow(2.0 if int(floor(_t * 14.0)) % 2 == 0 else 0.2)
	elif _flash > 0.0:
		_set_glow(5.0 if _flash > 0.05 else 2.0)
	elif _flare > 0.02:
		_set_glow(2.0 + 2.2 * _flare)


## The pickup of a death appears DROP_DELAY after it (both death animations call this).
func _tick_drop() -> void:
	if _drop_pending and _dead_t >= DROP_DELAY:
		_drop_pending = false
		_drop()


func _tick_dead(delta: float) -> void:
	_dead_t += delta
	_tick_drop()
	var k := clampf(_dead_t / DEATH_TIME, 0.0, 1.0)
	if model != null:
		model.rotation.z += delta * 4.0
		model.position.y -= delta * 2.5
		model.scale = _look_scale * _base_scale * scale_mult * _dist_scale * (1.0 - 0.85 * k * k)            # dissolve: it shrinks away while it burns white-hot
	_set_glow(2.0 + 9.0 * sin(k * PI))
	if _dead_t > DEATH_TIME:
		_burst(center(), cfg["color"], 14, 5.0, 0.8, -1.5, 1.6)                   # the last motes of light drift up
		remove = true
		set_physics_process(false)
		visible = false


## Throttled-ray visibility. Origin and target are world points; the ray only sees the world layer (buildings, walls).
func _line_clear(from: Vector3, to: Vector3) -> bool:
	_ray.from = from
	_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return true
	var pl := Game.player as Player
	return pl != null and pl.vehicle != null and hit.get("collider") == pl.vehicle          # the hero's own car is not cover


# --- visuals --------------------------------------------------------------------------------------------------------

## "humanoid": a HumanoidVariants kind (Vael trooper on the Superhero base meshes); null when the files are absent (the old model stays).
## Index of this body's roster look in HumanoidVariants.VAEL_CLASSES (-1 for anything that is not a Vael humanoid).
func look_index() -> int:
	if humanoid.is_empty() or not humanoid.has("class"):
		return -1
	for i in HumanoidVariants.VAEL_CLASSES.size():
		if HumanoidVariants.VAEL_CLASSES[i]["name"] == humanoid["class"]:
			return i
	return -1


func _humanoid_model() -> Node3D:
	if not cfg.has("humanoid"):
		return null
	var r := HumanoidVariants.build(StringName(cfg["humanoid"]), get_instance_id() + int(cfg.get("hp", 0)), force_look if force_look >= 0 else int(HumanoidVariants.ROLE_CLASS.get(StringName(cfg.get("role", &"")), -1)))
	if r["root"] == null:
		return null
	if not bool(r["ok"]):
		(r["root"] as Node).free()
		return null
	humanoid = r["variant"]
	humanoid_body = r["body"]
	return r["root"]


func _build_visual() -> void:
	var m: Node3D = EmLookW136.make(type, cfg["color"])      # w136-leftovers: the monsters' and bosses' own Blender bodies (else as before)
	if m == null:
		m = _humanoid_model()
	if m == null:
		m = CharacterImport.instantiate(String(cfg["body"])) if cfg.has("body") else Game.load_model(String(cfg["model"]))   # "body": imported creature kit (assets_incoming/characters), falls back to the model
	uses_model = m != null
	if m == null:
		m = _make_fallback()
	_base_scale = float(cfg.get("scale", 1.0))
	_look_scale = humanoid.get("scale3", Vector3.ONE) if not humanoid.is_empty() else Vector3.ONE
	m.scale = _look_scale * _base_scale
	add_child(m)
	model = m
	muzzle = m.get_node_or_null("Muzzle") as Node3D
	_fins = m.get_node_or_null("Fins") as Node3D
	for n: String in ["RotorFL", "RotorFR", "RotorRL", "RotorRR"]:
		var r := m.get_node_or_null(n) as Node3D
		if r != null:
			_rotors.append(r)
	_lights = DynamicFill.trim_lights(m)                   # the model's own fill / rim / eye lights stay (a trooper is a black cut-out without them), on only within PerfTiers.light_range()
	DynamicFill.apply(m, cfg["color"])
	for mi: MeshInstance3D in DynamicFill._meshes(m):
		if mi.name == &"Body" and _body_mi == null:
			_body_mi = mi
		if mi.name != &"Body":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # fins, rotors and the eye are small: every shadow-cast surface is a draw call per cascade
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(s) as BaseMaterial3D
			if mat != null and mat.emission_enabled and mat.emission_energy_multiplier >= 1.0 and (mi.name == &"Eye" or String(mat.resource_name).contains("Glow")):
				_glow.append(mat)


## Distance LOD (EnemyManager calls it a few times a second with the camera distance): the shadow only within PerfTiers.SHADOW_RANGE, the small parts (fins) within
## PART_RANGE, the whole model hidden beyond MODEL_RANGE (the marks stop at 90 m). Hysteresis, so nothing flickers at a border; only changes are written.
func update_lod(dist: float) -> void:
	if humanoid_body != null:
		HumanoidVariants.set_lod(humanoid_body, humanoid, dist)
		var fk := smoothstep(FAR_GLOW.x, FAR_GLOW.y, dist) * (1.0 if aware and not dead else 0.0)
		if absf(fk - _far_k) > 0.02:                             # only changes are written (an instance parameter is a renderer call)
			_far_k = fk
			humanoid_body.set_instance_shader_parameter(&"far_k", fk)
		_dist_scale = lerpf(1.0, DIST_SCALE_MAX, smoothstep(FAR_SCALE.x, FAR_SCALE.y, dist))
	var sh := Game.quality >= 1 and dist < PerfTiers.shadow_range() + (4.0 if _lod_shadow else 0.0)
	if sh != _lod_shadow:
		_lod_shadow = sh
		_apply_shadow(sh)
	var lit := dist < PerfTiers.light_range(Game.quality) + (4.0 if _lod_lights else 0.0)
	if lit != _lod_lights:
		_lod_lights = lit
		DynamicFill.set_lights_visible(_lights, lit)
	var parts := dist < PerfTiers.PART_RANGE + (6.0 if _lod_parts else 0.0)
	if parts != _lod_parts:
		_lod_parts = parts
		_apply_parts(parts)
	var shown := dist < PerfTiers.MODEL_RANGE + (10.0 if _lod_shown else 0.0)
	if shown != _lod_shown:
		_lod_shown = shown
		if model != null:
			model.visible = shown and not _cam_near


func _reset_lod() -> void:
	_cam_near = false
	_lod_shown = true
	_lod_parts = true
	_lod_lights = true
	DynamicFill.set_lights_visible(_lights, true)
	_lod_shadow = Game.quality >= 1
	if model != null:
		model.visible = true
	_apply_parts(true)
	_apply_shadow(_lod_shadow)


func _apply_shadow(on: bool) -> void:
	if _body_mi != null:
		_body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _apply_parts(on: bool) -> void:
	if _fins != null:
		_fins.visible = on


## Pre-warm: show every mark of this enemy (rim ring, muzzle flare and aim line, health bar) on the next refresh. Only used while the game is not playing (the loading overlay).
func warm_marks() -> void:
	_tgt_ok = true                              # the aim line needs a target
	_tgt = global_position + Vector3(0.0, 1.0, 6.0)
	_tele = 0.6
	_bar_t = BAR_SECONDS
	_flash = 0.1


func lod_state() -> Dictionary:
	return {"shadow": _lod_shadow, "parts": _lod_parts, "shown": _lod_shown, "lights": _lod_lights}


func _set_glow(energy: float) -> void:
	for m in _glow:
		m.emission_energy_multiplier = energy


## Primitive stand-in with the same node names as the real model (Body, Eye, Muzzle, RotorXX).
func _make_fallback() -> Node3D:
	var root := Node3D.new()
	var col: Color = cfg["color"]
	var s := radius / 0.95
	var body := MeshInstance3D.new()
	body.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.5, 1.0) * s
	body.mesh = bm
	bm.material = _flat(Color(0.16, 0.16, 0.2), 0.6)
	body.position = Vector3(0.0, center_y, 0.0)
	root.add_child(body)
	var eye := MeshInstance3D.new()
	eye.name = "Eye"
	var sm := SphereMesh.new()
	sm.radius = 0.14 * s
	sm.height = 0.28 * s
	var em := _flat(Color.BLACK, 0.5)
	em.emission_enabled = true
	em.emission = col
	em.emission_energy_multiplier = 2.0
	em.resource_name = "Glow"
	sm.material = em
	eye.mesh = sm
	eye.position = Vector3(0.0, center_y + 0.05, -0.5 * s)
	root.add_child(eye)
	var mz := Node3D.new()
	mz.name = "Muzzle"
	mz.position = Vector3(0.0, center_y, -0.55 * s)
	root.add_child(mz)
	var k := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var r := MeshInstance3D.new()
			r.name = ["RotorFL", "RotorFR", "RotorRL", "RotorRR"][k]
			k += 1
			var cm := CylinderMesh.new()
			cm.top_radius = 0.28 * s
			cm.bottom_radius = 0.28 * s
			cm.height = 0.03
			cm.material = _flat(Color(0.1, 0.1, 0.12), 0.7)
			r.mesh = cm
			r.position = Vector3(sx * 0.55 * s, center_y + 0.25 * s, sz * 0.45 * s)
			root.add_child(r)
	return root


static func _flat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = 0.4
	return m


## --- EnemyMarks API (scripts/enemies/enemy_marks.gd draws the threat marker, the attack telegraph and the health bar for every enemy) ---------------

func mark_color() -> Color:
	var c: Color = cfg["color"]
	return Color(minf(c.r * 1.25, 1.0), minf(c.g * 1.25, 1.0), minf(c.b * 1.25, 1.0))


## World diameter of the threat ring (not the collider).
func mark_size() -> float:
	return radius * 2.5


## 0..1: how far the next attack is charged (a striker: how close it is to bursting).
func threat_charge() -> float:
	if dead:
		return 0.0
	return _flare if bool(cfg["kamikaze"]) else _tele


func muzzle_world() -> Vector3:
	return muzzle.global_position if muzzle != null else center()


func aim_point() -> Vector3:
	return _tgt


func shows_aim_line() -> bool:
	return not bool(cfg["kamikaze"]) and _tele > 0.0 and _tgt_ok


func hit_flash() -> float:
	return clampf(_flash / 0.1, 0.0, 1.0)


## Seconds the health bar stays up after a hit (0 = hidden).
func bar_time() -> float:
	return 0.0 if dead else maxf(_bar_t, 0.0)


func death_progress() -> float:
	return clampf(_dead_t / DEATH_TIME, 0.0, 1.0)
