extends Node
## Global state, shared constants, input map and the damage helpers every module uses.
## Modules register themselves here in _ready() (Game.player = self, ...), so they never need hard node paths.

signal message(text: String, seconds: float)
signal heat_changed(heat: float)
signal score_changed(score: int)
signal state_changed(state: StringName)
signal player_died
signal sector_cleared
signal quality_changed(level: int)
signal low_plus_changed(on: bool)       ## LOW+ (the tier below LOW) was switched; quality_changed(0) follows so every listener re-reads the tier
## Lifecycle: every module resets itself when these fire (see ARCHITECTURE.md).
signal exploded(pos: Vector3, radius: float)   ## every Game.explode (open world freedom: charges and cars next to a blast go off in a chain)
signal new_game             # fresh run: score/heat zeroed, player at spawn, new cores, patrols rebuilt
signal respawn              # after death: player restored at spawn, reinforcements removed, cores kept
signal next_sector          # after a win: new (larger) core set, patrols rebuilt, player restored

# --- city layout: metres, Y up, forward is -Z ---------------------------------------------------
const PITCH := 80.0          # distance between road centre lines
const ROAD := 20.0           # road width
const N := 26                # blocks per side (wave 84: 16 x 16, the original 8 x 8 city is the core in the middle)
const HALF := N * PITCH / 2.0
const CORE_HALF := 320.0     # the original city, |x|, |z| <= CORE_HALF: missions, shards and the first hours happen here
const LANE := 5.0            # lane centre offset from a road's centre line
const SPAWN := Vector3(-30.0, 0.0, 4.0)

# --- physics layers (bit values; names are set in project.godot) --------------------------------
const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 4
const L_VEHICLE := 8
const L_PROJECTILE := 16
const L_TRIGGER := 32

# --- registry: each module assigns itself in _ready() -------------------------------------------
var player: Node3D           # Player
var world: Node3D            # City
var enemies: Node            # EnemyManager
var vehicles: Node           # VehicleManager
var missions: Node           # Missions
var atmosphere: Node         # Atmosphere
var progress: Node           # Progress (scripts/progress/progress.gd, child of Missions): credits, upgrades, reputation, save file
var story: Node              # Story (scripts/story/story.gd): radio subtitles, cards, chapters
var camera: Camera3D         # the active gameplay camera

var state: StringName = &"menu":   # menu | play | paused | dead | win
	set(v):
		if state != v:
			state = v
			state_changed.emit(state)
var score := 0:
	set(v):
		score = v
		score_changed.emit(score)
var heat := 0.0:             # Observation level, 0..5
	set(v):
		heat = 0.0 if TestMode.no_heat else clampf(v, 0.0, 5.0)
		heat_changed.emit(heat)
var quiet := 0.0             # seconds since any drone last had the player in sight
## True when launched by tests/bots/shot tools (or --autostart): skip the menu and start playing at once.
var autostart := false
## Blood and gore-style effects. Off until the store rating is decided; a settings toggle and regional builds can flip it.
var damage_numbers := true     ## floating damage numbers at every hit (UiSettings.dmg_numbers, Options > SOUND AND MORE)
var civilian_casualties := true   ## the people in the street can be hurt and killed (a quantum dissolve, no gore); false = they only run, shots pass through them (UiSettings.civilians)
var graphic_violence := false
## Force the touch overlay on (desktop testing). The HUD also shows it automatically on touchscreens.
var force_touch := false
## Graphics tier 0 (low) .. 2 (high). Change it only through set_quality(), which reaches the world and the atmosphere.
## Tools take --quality=N; the settings screen persists the player's choice and re-applies it at startup.
var quality := 1
## LOW+ is the tier below LOW (quality stays 0 while it is on): render scale 0.55, no shadows / bloom / fog / MSAA / reflection / material v2 / quantum surface layers, fewer enemies,
## cars, crowd and particles, a slower HUD redraw. Change it only through set_low_plus() / set_tier_index(); any quality above 0 clears it.
var low_plus := false
## ULTRA is the tier above HIGH (quality stays 2 while it is on, scripts/common/ultra.gd): only the player switches it on. Change it only through set_tier_index() / set_quality() (which leaves it).
var ultra := false
const TIER_LABELS: Array[String] = ["LOW+", "LOW", "MED", "HIGH", "ULTRA"]       ## the player-facing tiers by tier_index()

const ACTION_KEYS := {
	&"move_forward": [KEY_W, KEY_UP], &"move_back": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
	&"jump": [KEY_SPACE], &"sprint": [KEY_SHIFT], &"reload": [KEY_R],
	&"blink": [KEY_Q], &"entangle": [KEY_E], &"superpose": [KEY_G], &"collapse": [KEY_C],
	&"interact": [KEY_F], &"leave_building": [KEY_BACKSPACE], &"crouch": [KEY_CTRL], &"takedown": [KEY_V], &"pause": [KEY_ESCAPE],
	&"weapon_1": [KEY_1], &"weapon_2": [KEY_2], &"weapon_3": [KEY_3], &"weapon_4": [KEY_4], &"weapon_5": [KEY_5], &"weapon_6": [KEY_6], &"weapon_7": [KEY_7], &"weapon_8": [KEY_8], &"swap": [KEY_X], &"altfire": [KEY_B], &"ammo_type": [KEY_T], &"inspect": [KEY_Z], &"grab": [KEY_H], &"melee": [KEY_N], &"throw_item": [KEY_J], &"gadget": [KEY_K], &"charge_place": [KEY_P], &"detonate": [KEY_L], &"shield": [KEY_Y], &"slip": [KEY_U], &"arc": [KEY_I], &"ultimate": [KEY_O], &"snake": [KEY_TAB], &"fly": [KEY_BACKSLASH],
	&"snake_pull": [KEY_BRACKETLEFT], &"snake_net": [KEY_BRACKETRIGHT], &"snake_shield": [KEY_SEMICOLON], &"snake_bomb": [KEY_APOSTROPHE],
}


func _ready() -> void:
	_setup_input_map()
	MatKeep.install(get_tree())                             # w145: no "Parameter material is null" when a freshly dressed mesh node is freed (scripts/common/mat_keep.gd)
	# Global shader parameters every material may read (declare in a shader as: global uniform float wetness;).
	# wetness 0..1 = how wet/reflective surfaces look; rain 0..1 = rain intensity. The Atmosphere module drives them.
	RenderingServer.global_shader_parameter_add(&"wetness", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.8)
	RenderingServer.global_shader_parameter_add(&"rain", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	RenderingServer.global_shader_parameter_add(&"relief_mark", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)     # w150: the eye and the radius of the facade relief (FacadeRelief), for the damage marks
	RenderingServer.global_shader_parameter_add(&"fire_lamp", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)       # w150: the nearest fire (place, strength), for the unshaded walk-in buildings
	RenderingServer.global_shader_parameter_add(&"night", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)      # 0 day .. 1 night, driven by DayNight (windows and lamp pools read it)
	Haptics.node()              # w150: the vibration's node lives with the game, not with a scene
	CitySunShadow.register()    # w143: global `city_sun` (towards the sun + shadow strength) for the height-map building shadows
	DaylightW149.register()     # w149: global `day_look` (0 night .. 1 clear noon): the surfaces' day paint and the sky in the glass
	MaterialsV2.register()      # global `mv2_amount`: materials v2 strength by tier (macro variation, decals, wear, glass, sign flicker)
	RenderingServer.global_shader_parameter_add(LightingPolish.MOOD_PARAM, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 1, 1, 1))     # lit-window tint + lit share by hour (DayNight)
	for a in OS.get_cmdline_user_args():
		if a in ["--autostart", "--shot", "--bot", "--shot-seq"] or a.begins_with("--shot=") or a.begins_with("--bot=") or a.begins_with("--shot-seq="):
			autostart = true
		if a == "--touch":
			force_touch = true
		if a.begins_with("--quality="):
			quality = clampi(a.get_slice("=", 1).to_int(), 0, 2)
			ultra = a.get_slice("=", 1).to_int() >= 3                 # w150: --quality=3 is ULTRA
		if a == "--low-plus":
			quality = 0
			low_plus = true


func is_playing() -> bool:
	return state == &"play"


## True while the hero drives a vehicle (the traversal effects and the touch SNAKE button step aside).
func player_in_vehicle() -> bool:
	return is_instance_valid(player) and player.get(&"vehicle") != null


## The one switch for everything that scales with the graphics tier: the world (shadows, reflections, render scale, MSAA) and the
## atmosphere (rain density, post effects). Safe to call at any time, with or without those modules present.
func set_quality(level: int, want_ultra := false) -> void:
	ultra = want_ultra and level >= 2                # w150: every plain quality change leaves ULTRA
	if clampi(level, 0, 2) != quality:
		RenderRes.on_tier_changed()          # a governor resolution step belongs to the tier it lowered
	quality = clampi(level, 0, 2)
	if quality > 0 and low_plus:
		low_plus = false                       # leaving LOW leaves LOW+ (the world and the atmosphere read the flag when they apply the tier)
		low_plus_changed.emit(false)
	if is_instance_valid(world) and world.has_method(&"set_quality"):
		world.call(&"set_quality", quality)
	if is_instance_valid(atmosphere) and atmosphere.has_method(&"set_quality"):
		atmosphere.call(&"set_quality", quality)
	quality_changed.emit(quality)


## 0 LOW+, 1 LOW, 2 MED, 3 HIGH, 4 ULTRA: the tier the player sees (quality 0..2 plus the LOW+ and ULTRA flags).
func tier_index() -> int:
	if ultra and quality == 2:
		return 4
	return 0 if (quality == 0 and low_plus) else quality + 1


func tier_label() -> String:
	return TIER_LABELS[tier_index()]


func set_tier_index(i: int) -> void:
	i = clampi(i, 0, 4)
	if i == 0:
		set_low_plus(true)
	else:
		if i == 1 and low_plus:
			set_low_plus(false)
		set_quality(mini(i - 1, 2), i == 4)


## LOW+ on / off. On forces quality 0. Everything that scales with the tier re-reads the flag through quality_changed.
func set_low_plus(on: bool) -> void:
	if on and quality != 0:
		set_quality(0)
	if low_plus == on:
		return
	low_plus = on
	RenderRes.on_tier_changed()
	if is_instance_valid(world) and world.has_method(&"set_quality"):
		world.call(&"set_quality", quality)            # the world / atmosphere re-apply tier 0 with the new flag
	if is_instance_valid(atmosphere) and atmosphere.has_method(&"set_quality"):
		atmosphere.call(&"set_quality", quality)
	low_plus_changed.emit(on)
	quality_changed.emit(quality)


## Instantiate res://assets/models/<name>.glb, or null when the model has not been made yet.
## Modules must fall back to primitive meshes on null so the game always runs.
func load_model(model_name: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_name
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene:
			return scene.instantiate() as Node3D
	return null


func start_new_game() -> void:
	score = 0
	heat = 0.0
	quiet = 0.0
	if progress != null and progress.has_method(&"prime_new_game"):
		progress.call(&"prime_new_game")         # w137-stability: fresh_game / continued are right for EVERY new_game listener, whatever order they connected in
	new_game.emit()
	state = &"play"


func do_respawn() -> void:
	heat = 0.0
	quiet = 0.0
	respawn.emit()
	state = &"play"


func do_next_sector() -> void:
	heat = 0.0
	quiet = 0.0
	next_sector.emit()
	state = &"play"


## Called by the Player when hp reaches 0.
func die() -> void:
	if state == &"play":
		state = &"dead"
		player_died.emit()


## Called by Missions when the last core is collected.
func win() -> void:
	if state == &"play":
		state = &"win"
		sector_cleared.emit()


## Gameplay reads only these actions. Touch controls and the dev bot drive them with Input.action_press().
func _setup_input_map() -> void:
	for action: StringName in ACTION_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: int in ACTION_KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			InputMap.action_add_event(action, ev)
	for pair: Array in [[&"fire", MOUSE_BUTTON_LEFT], [&"aim", MOUSE_BUTTON_RIGHT], [&"melee", MOUSE_BUTTON_MIDDLE], [&"weapon_prev", MOUSE_BUTTON_WHEEL_UP], [&"weapon_next", MOUSE_BUTTON_WHEEL_DOWN]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1] as MouseButton
		InputMap.action_add_event(pair[0], mb)


func add_heat(v: float) -> void:
	heat += v * (Difficulty.mult("heat") if v > 0.0 else 1.0)
	quiet = 0.0


func add_score(v: int) -> void:
	score += v


func say(text: String, seconds := 2.0) -> void:
	message.emit(text, seconds)


## Area damage plus the explosion effect (FX.blast: fireball, smoke, ground ring, sparks, debris, light, heat haze). The numbers come from the blast table (scripts/combat/blast_table.gd): a table id in
## opts.blast (BlastTable.apply: radius, falloff curve, damage per target type, knockback, status, look) or, for the callers that pass their own numbers, the same resolver with the old falloff and reach.
## opts: enemy_dmg (60), car_dmg (60), player_dmg (30), color (orange), burn (seconds a wreck keeps burning: default 6 from radius 8 up, 0 below), style (optional, FX.blast: -1 auto from colour and radius),
## element, quiet (no boom, shake or slow motion), blast (a BlastTable id), source (who caused it), dmg_mult, radius_mult, by_hero, dir. Returns what the blast hit (BlastTable result dictionary).
func explode(pos: Vector3, radius: float, opts := {}) -> Dictionary:
	return BlastTable.explode(pos, radius, opts)


const BLAST_SLOWMO_RADIUS := 7.0            ## a blast this big (and close to the camera) plays a short slow motion
const BLAST_SLOWMO_RANGE := 26.0
const BLAST_SLOWMO_GAP := 4.0               ## real seconds between two blast slow motions
var _slowmo_last := -100.0


## Slow motion on a big blast close to the camera: 0.3 s at 40 % speed, eased back (Stability owns Engine.time_scale; never during tools and tests, off with Reduce motion,
## never over another slow motion, never in a menu). Returns true when it started.
func blast_feel(radius: float, cam_dist: float, force := false) -> bool:
	if radius < BLAST_SLOWMO_RADIUS or cam_dist > BLAST_SLOWMO_RANGE or UiSettings.s_reduce_motion or state != &"play":
		return false
	if autostart and not force:
		return false
	var now := Time.get_ticks_msec() * 0.001
	if now - _slowmo_last < BLAST_SLOWMO_GAP:
		return false
	var stab := Stability.current
	if not is_instance_valid(stab) or stab.slowmo_active or Engine.time_scale < 0.95:
		return false
	_slowmo_last = now
	stab.begin_slowmo(0.4, 0.2, 0.35)
	return true


const BLAST_COVER := 0.35           ## share of a blast's damage that reaches a target standing behind a wall (line of sight from the centre is blocked)


## 1.0 when nothing solid stands between a blast at `from` and a target at `to`, BLAST_COVER when the world does (walls, buildings, cover): shelter works, the blast does not go round corners at full strength.
func blast_cover(from: Vector3, to: Vector3) -> float:
	var vp := get_tree().root
	if vp == null or vp.world_3d == null:
		return 1.0
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0.0, 0.3, 0.0), to)
	q.collision_mask = L_WORLD
	q.collide_with_areas = false
	return BLAST_COVER if not vp.world_3d.direct_space_state.intersect_ray(q).is_empty() else 1.0


func _exit_tree() -> void:
	MatKeep.clear()                                          # w145: the keeper holds no material past the quit
