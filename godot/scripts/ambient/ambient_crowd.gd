extends RefCounted
## Pedestrian crowd of the living city: ONE MultiMesh of ONE clothed human-alien-hybrid citizen mesh (assets/models/citizen.glb, built by tools/blender/model_citizen.py, 6 archetypes
## chosen per person in assets/shaders/prop_crowd_core.gdshaderinc: hood, long coat, backpack, crest and visor, scarf, umbrella; walk cycle, build and palette in the vertex /
## fragment stage, so the crowd is still one draw call) that walk the sidewalk lines of the road grid, cross the roads on the zebras, sometimes turn at a
## corner and run away from gunfire.
##
## The sidewalk lines are the two kerb-side lines of every road (11.3 m from the road centre, along x and along z); the line continues straight over
## the zebra of the crossing road, and a pedestrian that reaches a corner turns onto the crossing line with probability TURN_CHANCE. A fixed pool
## (HIGH count) lives in a ring around the player: whoever leaves it re-appears in the outer part of the ring on another sidewalk, so nothing is
## created, freed or allocated while the game runs. The tiers change the pool in use and the ring (LOW: at most 24 people and nobody beyond 40 m).

const SHADER := preload("res://assets/shaders/prop_crowd.gdshader")
const MIRROR_SHADER := preload("res://assets/shaders/prop_crowd_mirror.gdshader")
const MB := preload("res://scripts/world/mesh_builder.gd")

const MODEL := "res://assets/models/citizen.glb"
const NEAR_CAP := 24                     ## people drawn with the full mesh (about 730 triangles): the nearest ones, within NEAR_RADIUS of the player
const NEAR_RADIUS := 24.0                ## everybody else is drawn with the cut-down mesh "CitizenFar" (about 250 triangles)
const ARCHETYPES := 6                    ## the shader shows archetype floor(seed * 5.999) of the citizen mesh
const BUILT := 100                       ## pool size = MultiMesh instances (the HIGH count)
const COUNTS: Array[int] = [48, 84, 96]            ## LOW 48 (was 24: the market street must always hold 20+ people within 40 m of the hero, see LifeCensus / test_slice_life)
const HELD_R := 230.0                                ## w149 checker: m: somebody a street happening needs stays this far out (it ends at 220 m)
const RADII: Array[float] = [42.0, 58.0, 68.0]
const LINE_OFF := 11.3                   ## sidewalk line offset from the road centre (kerb at 10, building faces from 12)
const ROAD_SPAN := 22.6                  ## the part of a line that lies on a crossing road (zebra) : 2 * LINE_OFF
const MIN_SPAWN := 7.0
const RESPAWN_MIN := 0.5                 ## a person who left the ring re-appears at least this share of the radius away (was 0.7: the street around the player stayed empty)
const TURN_CHANCE := 0.3
const FLEE_SPEED := 4.4
const FLEE_TIME := 5.0
const SHOT_RADIUS: Array[float] = [30.0, 38.0, 45.0]
const SPAWNS_PER_STEP := 10
const CORE_SHARE := 0.7                 ## share of the spawns that are drawn inside CORE_R of the hero whatever the tier's ring is
const CORE_R := 46.0
const VIEW_BIAS := 0.3                   ## share of the spawns that are refused when they would land behind the camera: the street in front of the hero fills first
const VENDOR_SEED := 0.7 / 6.0           ## seed of a stall vendor: group 0, archetype 9 (wide hat, tray of glowing wares)
const EDGE := CityLayout.HALF + 16.0
const STRIDE := 20
const OFF_MIN := -0.75                   ## lateral offset range around the sidewalk line (metres)
const OFF_MAX := 0.62
const GROUP_CHANCE := 0.15               ## a fresh spawn that starts a little group chatting on the pavement (2-3 people, facing each other)
const IDLE_CHANCE := 0.012               ## per second, for a walker: stop for a moment
const SHOP_STAY := Vector2(5.0, 14.0)    ## seconds a person lingers at a shop front / a bus stop (see _assign_goal, NpcLife)
const BUS_STAY := Vector2(10.0, 24.0)
const STOP_MID := 51.3                   ## middle of a sidewalk span, in line coordinates (from the span's road crossing)
const STOP_SHOP := 1
const STOP_BUS := 2
const HP := 28.0                         ## a person's health: two body hits of the carbine, one head hit (a shot at the head is 2x), a blast kills outright
const DIE_TIME := 1.6                    ## seconds from the hit to the last mote: fall (first FALL_AT), lie, then dissolve into quantum light (from DISSOLVE_FROM)
const FALL_AT := 0.2
const DISSOLVE_FROM := 0.6
const BODY_R := 0.36                     ## the hit cylinder of a standing person (the carbine's ray must find them in the street)
const BODY_H := 1.85
const HEAD_FROM := 1.45                  ## a hit above this is a head shot
const DISSOLVE_COLOR := Color(0.55, 0.95, 1.0)
const LOOK_ALONG := 0                    ## facing: along the walking direction / sideways (+ or - lateral) / along the line (+ or -)
const LOOK_LAT_POS := 1
const LOOK_LAT_NEG := 2
const LOOK_U_POS := 3
const LOOK_U_NEG := 4

# --- w147-models-anim (score_w146 gap 1: "civilians are static boxes"): real people, skinned in the crowd's own draw calls by a bone-animation texture (tools/citizen/, prop_crowd_core SKINNED).
# The crowd picks what each person does (`_anim`): a clip, the clip before it, their blend, and a gait phase that advances with the DISTANCE walked over the stride of that body, so the foot-locked
# clips never slide. W147_OLD=1 (or missing files): the old citizen.glb and its swinging limbs.
const SKIN_SHADER := "res://assets/shaders/prop_crowd_w147.gdshader"
const SKIN_MIRROR := "res://assets/shaders/prop_crowd_w147_mirror.gdshader"
const SKIN_ANIM := "res://assets/anim/citizen_w147.res"
const SKIN_MESH := "res://assets/models/citizen_w147_%s.res"
const CLIPS: Array[StringName] = [&"walk", &"stroll", &"run", &"panic", &"idle", &"talk", &"phone", &"fold", &"nod", &"cower", &"walk_umb", &"idle_umb", &"tray", &"walk_tray", &"sit", &"sit_talk", &"sit_drink", &"sit_phone"]
const C_WALK := 0
const C_STROLL := 1
const C_RUN := 2
const C_PANIC := 3
const C_IDLE := 4
const C_TALK := 5
const C_PHONE := 6
const C_FOLD := 7
const C_NOD := 8
const C_COWER := 9
const C_WALK_UMB := 10
const C_IDLE_UMB := 11
const C_TRAY := 12
const C_WALK_TRAY := 13
const C_SIT := 14
const C_SIT_TALK := 15
const C_SIT_DRINK := 16
const C_SIT_PHONE := 17
const BLEND_S := 0.3                     ## seconds a person takes from one clip to the next
const TURN_S := 7.0                      ## how fast a person's body turns to a new facing (1/s)
const STEER_S := 6.0                     ## how fast a walker turns into a step aside (1/s)
const STROLL_BELOW := 0.98               ## m/s: a slower walker takes the short stride
const HI_CAPS: Array[int] = [4, 5, 8]    ## people drawn with the detailed mesh (2900 triangles) per tier: the nearest ones
const HI_IN := 8.5                       ## metres: a person gets the detailed mesh nearer than this ...
const HI_OUT := 10.0                     ## ... and keeps it to here
const BUILD_Y: Array[float] = [1.0, 0.98, 1.0, 1.1, 0.95, 1.0, 1.2, 0.8, 1.08, 0.96, 1.02, 1.06, 0.62]          ## the shader's BUILD table (height, depth), read by the stride: test_w147_people compares them
const BUILD_X: Array[float] = [1.0, 1.0, 1.0, 0.92, 0.97, 1.2, 0.8, 1.3, 1.0, 1.08, 1.08, 1.12, 0.62]
const BUILD_Z: Array[float] = [1.0, 1.0, 1.0, 0.92, 0.97, 1.15, 0.82, 1.25, 1.0, 1.12, 1.05, 1.12, 0.62]
const ARCH_OPT: Array = [[0, 9, 11], [1, 12, 12], [2, 8, 8], [3, 6, 6], [4, 10, 10], [5, 7, 7]]
const ARCH_CUT: Array = [[0.52, 0.85], [0.6, 1.0], [0.76, 1.0], [0.6, 1.0], [0.55, 1.0], [0.5, 1.0]]
## w148-look: ON (W148_OLD=1 or W147_HI=0: off, the nearest people are drawn with the near mesh). It needs a MultiMesh family of its own; the plaza sets gave theirs up (CityKit.PLAZA), so the
## city still has 45 (tests/test_art_library.gd).
static var hi_on := OS.get_environment("W147_HI") != "0" and OS.get_environment("W148_OLD") != "1"
var skinned := false
var mm_hi: MultiMesh                     ## the nearest few people (detailed mesh); null with the old models; in the scene only with hi_on
var _hi_n := 0                           ## people who hold a detailed slot now (they come out of the near crowd's NEAR_CAP)
var hi_cap := 0
var _nh := 0
var _hbuf := PackedFloat32Array()
var _hi := PackedByteArray()
var _d2 := PackedFloat32Array()          ## squared distance to the hero at the last step (picks the detailed ones)
var _clip := PackedByteArray()
var _clip_was := PackedByteArray()
var _clip_t := PackedFloat32Array()      ## 0..1 blend from the clip before
var _ph01 := PackedFloat32Array()        ## gait phase 0..1, by distance
var _yaw := PackedFloat32Array()         ## the drawn facing (eases to person_yaw)
var _steer := PackedFloat32Array()       ## angle of the walk against the line while he steps round something
var _bend := PackedFloat32Array()        ## the part of _yaw that comes from it
var _yaw_life := PackedInt32Array()
var _arch_seed := PackedFloat32Array()
var _arch := PackedByteArray()
var _stride := PackedFloat32Array()      ## per clip: metres per cycle on the reference body (0 = plays by time)
var _time := 0.0
static var _skin_files := {}

var mm: MultiMesh                        ## the far crowd (cut-down mesh, every pool slot; a person who is near has a zero-scale record here)
var mm_near: MultiMesh                   ## the near crowd (full mesh), compacted every step
var material: ShaderMaterial
var mirror_material: ShaderMaterial
var count := 0                           ## pool in use (tier)
var radius := 70.0
var quality := 1
var rng := RandomNumberGenerator.new()

var _u := PackedFloat32Array()           ## position along the line
var _lat := PackedFloat32Array()         ## the line (fixed coordinate)
var _off := PackedFloat32Array()         ## this person's own sideways offset from the line (the sidewalk is about 2 m wide: nobody walks in a ruler-straight file)
var _idle := PackedFloat32Array()        ## seconds left standing still (a chat, a glance at the phone); the animation stops with it
var _dir := PackedFloat32Array()         ## +1 / -1 along the line
var _spd := PackedFloat32Array()         ## walking speed
var _phase := PackedFloat32Array()
var _flee := PackedFloat32Array()        ## seconds of running left
var _age := PackedFloat32Array()         ## fade-in time after (re)spawning
var _seed := PackedFloat32Array()
var _size := PackedFloat32Array()
var _umb := PackedFloat32Array()
var _axis := PackedByteArray()           ## 0: walks along x (z = line), 1: along z
var _alive := PackedByteArray()
var _first := PackedByteArray()          ## 1 until the first successful spawn after a reset: the first fill may use the whole ring
var _reg := PackedInt32Array()           ## region id along the line (sidewalk / zebra spans), a change = a corner was passed
var _buf := PackedFloat32Array()
var _out := PackedFloat32Array()         ## w147: the far records that show somebody, packed: a hidden slot is not submitted any more (a zero-scale person cost as many triangles as a visible one)
var _behind := false                     ## w147: the camera looks level enough that nobody behind it can be on the screen
var _nbuf := PackedFloat32Array()
var _nn := 0                             ## people in the near buffer this step
var _fled := 0                           ## people sent running so far (tests, debugging)
var _look := PackedByteArray()           ## LOOK_* while a person stands (facing a shop, the road, the player); 0 = along the walk
var _cower := PackedFloat32Array()       ## seconds left crouching still (a scare that did not make them run)
var _goal := PackedFloat32Array()        ## the next stop (position along the line) when _gkind != 0
var _gkind := PackedByteArray()          ## 0 none, STOP_SHOP, STOP_BUS
var _stopk := PackedByteArray()          ## the kind of the last stop person i made (shop / bus), for the right bark
var _dodge := PackedFloat32Array()      ## w123-critic: sideways step around a kerb prop (crowd_dodge.gd), added to the lateral position
const Dodge := preload("res://scripts/ambient/crowd_dodge.gd")
var _sit := PackedByteArray()            ## w123-life: 1 = a pinned person sits on a bench (StreetLife): the shader seats them (INSTANCE_CUSTOM.w bit 2)
var _pin := PackedByteArray()            ## 1: a stall vendor, stands where it is (StreetVendors) until scared, shot or the hero leaves
var _gy := PackedFloat32Array()          ## ground height under a pinned person (0 in the city; the folk of the outskirts towns stand on their pads: SettlementFolk, wave 112)
var life := PackedInt32Array()          ## w133-identity: +1 each time slot i becomes a new person (a spawn, a vendor / sitter pin): CitizenActors keeps one look for one life
var _seed0 := PackedFloat32Array()       ## the slot's own seed (a vendor borrows the vendor look)
var _cam_fwd := Vector2.ZERO             ## flat camera forward (spawn bias), set every step
var _cam_p := Vector2.ZERO               ## w133-critic: flat camera position, set every step
var _fresh := 0.0                        ## w133-critic: seconds since a reset or a jump of the hero (a teleport): until FRESH_S a spawn may land anywhere (the whole street appears with the place)
var _last_c := Vector3.INF
const FRESH_S := 1.5
const JUMP_M := 12.0                     ## w133-critic: the hero moved this far in one step: a teleport (a scene cut), the street may appear with the place
const FADE_W := 6.0                      ## w133-critic: people dissolve (screen-door dither, prop_crowd_core) over the last metres of the ring instead of a one-frame cut, and over their first second
const PIN_SEEN := 0.6                    ## w133-critic: a pin spot the camera sees nearer than this share of the ring is not filled now (a person would appear on it in plain view)
## w133-critic (owner round 8: "I see things popping up"): a person who re-enters the ring is never born where the camera sees him (he grew out of the pavement in plain view at
## 21-42 m; VIEW_BIAS even preferred the view). W133C_OLD=1 = the old spawn.
static var critic_spawn := OS.get_environment("W133C_OLD") != "1"
var _hide := PackedByteArray()           ## 1: this person is drawn by a real 3D actor (CitizenActors), the MultiMesh skips them
var _hp := PackedFloat32Array()          ## health per person (HP at spawn)
var _dying := PackedFloat32Array()       ## seconds of the death left (0 = not dying): the person stands still, falls, dissolves; then the slot is free and respawns elsewhere
var _fall := PackedFloat32Array()        ## +1 falls backwards, -1 forwards
var _film := PackedFloat32Array()        ## w149-freedom: seconds left of filming the hero or a crash (0 = not filming)
var killed_total := 0                    ## people killed so far (tests, stats); a dying person is not alive (is_alive) and is not scared, promoted or drawn by a 3D actor
var _lingers := 0                        ## stops made at shops / bus stops so far (tests, debugging)


func build(light_map: Texture2D) -> void:
	rng.seed = 424242
	var meshes := _person_meshes()
	var sk := skin_files()
	skinned = not sk.is_empty()
	if skinned:
		meshes = [sk["near"], sk["far"]]
		mm_hi = MB.new_multimesh(sk["hi"], HI_CAPS[2], true, true)
		_hbuf.resize(HI_CAPS[2] * STRIDE)
	mm_near = MB.new_multimesh(meshes[0], NEAR_CAP, true, true)
	mm = MB.new_multimesh(meshes[1], BUILT, true, true)
	_nbuf.resize(NEAR_CAP * STRIDE)
	for i in NEAR_CAP:
		for c in 4:
			_nbuf[i * STRIDE + 12 + c] = 1.0
	for a: PackedFloat32Array in [_u, _lat, _off, _idle, _dir, _spd, _phase, _flee, _age, _seed, _size, _umb]:
		a.resize(BUILT)
	_axis.resize(BUILT)
	_alive.resize(BUILT)
	_first.resize(BUILT)
	_first.fill(1)
	_reg.resize(BUILT)
	_look.resize(BUILT)
	_gkind.resize(BUILT)
	_stopk.resize(BUILT)
	_hide.resize(BUILT)
	_pin.resize(BUILT)
	_sit.resize(BUILT)
	_dodge.resize(BUILT)
	_gy.resize(BUILT)
	_seed0.resize(BUILT)
	life.resize(BUILT)
	for a: PackedFloat32Array in [_cower, _goal, _hp, _dying, _fall, _film]:
		a.resize(BUILT)
	_hp.fill(HP)
	for a: PackedFloat32Array in [_d2, _clip_t, _ph01, _yaw, _arch_seed, _steer, _bend]:
		a.resize(BUILT)
	for a: PackedByteArray in [_hi, _clip, _clip_was, _arch]:
		a.resize(BUILT)
	_yaw_life.resize(BUILT)
	_yaw_life.fill(-1)
	_clip_t.fill(1.0)
	_d2.fill(1.0e9)
	_arch_seed.fill(-1.0)
	_buf.resize(BUILT * STRIDE)
	for i in BUILT:
		_seed[i] = (float(i % ARCHETYPES) + 0.02 + 0.96 * rng.randf()) / float(ARCHETYPES)        # archetype = i % 6 (an even mix), the rest of the seed picks the palette
		_size[i] = 0.93 + 0.14 * rng.randf()
		_seed0[i] = _seed[i]
		_umb[i] = 1.0 if (i % ARCHETYPES == 2 or rng.randf() < 0.1) else 0.0
		for c in 4:
			_buf[i * STRIDE + 12 + c] = 1.0                       # white instance colour (vertex colours need one in the Compatibility renderer)
	material = ShaderMaterial.new()
	material.shader = load(SKIN_SHADER) if skinned else SHADER
	mirror_material = ShaderMaterial.new()
	mirror_material.shader = load(SKIN_MIRROR) if skinned else MIRROR_SHADER
	for m: ShaderMaterial in [material, mirror_material]:
		m.set_shader_parameter(&"light_map", light_map)
		if skinned:
			skin_params(m)
	mm.buffer = _buf
	mm_near.buffer = _nbuf
	mm_near.visible_instance_count = 0
	if mm_hi != null:
		mm_hi.buffer = _hbuf
		mm_hi.visible_instance_count = 0
	set_tier(quality)


## The skinned people's files {hi, near, far, anim}; empty when absent or with W147_OLD=1 (then the crowd is the old one).
static func skin_files() -> Dictionary:
	if OS.get_environment("W147_OLD") == "1":
		return {}
	if _skin_files.is_empty() and ResourceLoader.exists(SKIN_ANIM):
		var d := {"anim": load(SKIN_ANIM)}
		for k: String in ["hi", "near", "far"]:
			if not ResourceLoader.exists(SKIN_MESH % k):
				return {}
			d[k] = load(SKIN_MESH % k)
		_skin_files = d
	return _skin_files


## The clip table of the animation texture: name -> {row, n, dur, stride}.
static func clip_table() -> Dictionary:
	var f := skin_files()
	return {} if f.is_empty() else (f["anim"] as Texture2D).get_meta(&"clips")


## Give a crowd material (SKIN_SHADER) the animation texture and its clip table (also the look-dev scenes).
static func skin_params(m: ShaderMaterial) -> void:
	var t := clip_table()
	var a := PackedVector4Array()
	for c in CLIPS:
		var e: Dictionary = t[String(c)]
		a.append(Vector4(float(e["row"]), float(e["n"]), float(e["dur"]), 1.0 if float(e["stride"]) > 0.0 else 0.0))
	m.set_shader_parameter(&"anim", skin_files()["anim"])
	m.set_shader_parameter(&"anim_clip", a)
	m.set_shader_parameter(&"live_look", 0.0 if DaylightW149.old() else 1.0)      # w149: they look round, lean and talk with their hands


## The archetype a seed decodes to (archetype_of() of the shader).
static func arch_of(seed_v: float) -> int:
	var g := clampf(seed_v * 6.0, 0.0, 5.999)
	var gi := int(g)
	var r := g - float(gi)
	var o: Array = ARCH_OPT[gi]
	var c: Array = ARCH_CUT[gi]
	return o[0] if r < float(c[0]) else (o[1] if r < float(c[1]) else o[2])


func arch(i: int) -> int:
	if _arch_seed[i] != _seed[i]:
		_arch_seed[i] = _seed[i]
		_arch[i] = arch_of(_seed[i])
	return _arch[i]


## Metres person `i` travels in one cycle of clip `c` (0 for the clips played by time).
func stride_of(i: int, c: int) -> float:
	if _stride.is_empty():
		var t := clip_table()
		for k in CLIPS:
			_stride.append(float((t[String(k)] as Dictionary)["stride"]) if t.has(String(k)) else 0.0)
	return _stride[c] * BUILD_Z[arch(i)] * _size[i]


## What person `i` does now, as an index into CLIPS.
func clip_for(i: int) -> int:
	var a := arch(i)
	var h4 := fposmod(_seed[i] * 53.7 + 0.29, 1.0)
	var h5 := fposmod(_seed[i] * 23.9 + 0.57, 1.0)
	if _dying[i] > 0.0:
		return C_IDLE
	if _flee[i] > 0.0:
		return C_PANIC if (h5 < 0.5 or a == 12) and a != 11 else C_RUN
	if _cower[i] > 0.0:
		return C_COWER
	if _film[i] > 0.0:
		if _idle[i] > 0.0:
			return C_PHONE
		_film[i] = 0.0                                           # something moved him on: the phone goes down
	if _sit[i] == 1:                                             # a table or a bench: talk, a coffee, the phone, just sit; everybody changes now and then
		var k := (int(_time / 9.0 + h5 * 7.0) + int(h4 * 11.0)) % 6
		return [C_SIT_TALK, C_SIT_DRINK, C_SIT, C_SIT_TALK, C_SIT_PHONE, C_SIT_DRINK][k]
	if _sit[i] == 3 and a != 11:                                 # w148: two people talking: one speaks, the other nods, they change every few seconds
		return C_TALK if (int(_time / 4.0) + (0 if _look[i] == LOOK_LAT_POS else 1)) % 2 == 0 else C_NOD
	if _sit[i] == 4 and a != 11:                                 # w148: a shop keeper: busy at the counter, a word to the street, a pause
		return [C_TRAY, C_TALK, C_IDLE, C_FOLD][(int(_time / 7.0) + int(h4 * 8.0)) % 4]
	var umb := _umb[i] > 0.5 and a <= 5
	if _idle[i] > 0.0 or _pin[i] != 0:
		if a == 9:
			return C_TRAY
		if umb:
			return C_IDLE_UMB
		if a == 11:
			return C_IDLE if h4 < 0.5 else C_FOLD
		if _gkind[i] == 0 and _look[i] == LOOK_ALONG and _pin[i] == 0:      # a chat: they take turns to speak
			return C_TALK if (int(_time / 5.0) + i) % 2 == 0 else C_NOD
		return C_TALK if h4 < 0.25 else (C_IDLE if h4 < 0.55 else (C_PHONE if h4 < 0.8 else C_FOLD))
	if a == 9:
		return C_WALK_TRAY
	if umb:
		return C_WALK_UMB
	return C_STROLL if _spd[i] < STROLL_BELOW else C_WALK


## One frame of person `i`'s animation state: `moved` metres walked along his line and `aside` metres across it since the last one. He faces where he really goes, so his planted feet stay put.
func _anim(i: int, delta: float, moved: float, aside := 0.0) -> void:
	var c := clip_for(i)
	var want := person_yaw(i)
	var bend := 0.0                                              # the angle of his real way against his line
	var went := _forward(i) * moved                               # what step() has added to his place
	if aside != 0.0 and moved > 0.0:
		var g := went + (Vector2(0.0, aside) if _axis[i] == 0 else Vector2(aside, 0.0))
		bend = wrapf(atan2(-g.x, -g.y) - want, -PI, PI)
		moved = g.length()
		went = g
	if _yaw_life[i] != life[i]:                                  # a new person: no turn and no blend from the last one
		_yaw_life[i] = life[i]
		_yaw[i] = want
		_clip[i] = c
		_clip_was[i] = c
		_clip_t[i] = 1.0
		_ph01[i] = fposmod(_phase[i] / TAU, 1.0)
		bend = 0.0
	elif _sit[i] == 1:
		_yaw[i] = want
		bend = 0.0
	else:
		var was := _yaw[i]
		_yaw[i] = lerp_angle(_yaw[i] - _bend[i], want, 1.0 - exp(-TURN_S * delta)) + bend
		if moved > 0.0 and _flee[i] <= 0.0 and (_yaw[i] != was or absf(wrapf(_yaw[i] - bend - want, -PI, PI)) > 0.002):
			# he turns about the foot he stands on, not about his middle (the body swings round it, the sole stays), and he goes where he faces: a corner is an arc, not a sideways glide
			var ph := _ph01[i]
			var left := ph >= 0.02 and ph < 0.52                     # (the left foot, x < 0, stands for this half of the cycle: measured on the clips)
			var fx := (-0.137 if left else 0.137) * BUILD_X[arch(i)] * _size[i]
			var fp := ph if left else (ph - 0.5 if ph >= 0.52 else ph + 0.5)
			var fz := stride_of(i, c) * (fp - (0.11 if fp < 0.11 else 0.235))          # first the heel carries him, then the ball of the foot
			var px := (cos(was) - cos(_yaw[i])) * fx + (sin(was) - sin(_yaw[i])) * fz
			var pz := (sin(_yaw[i]) - sin(was)) * fx + (cos(was) - cos(_yaw[i])) * fz
			px += -sin(_yaw[i]) * moved - went.x
			pz += -cos(_yaw[i]) * moved - went.y
			if StreetLife.critic and _gy[i] == 0.0:
				_dodge[i] += pz if _axis[i] == 0 else px                 # (the dodge steers him back)
			else:
				_off[i] = clampf(_off[i] + (pz if _axis[i] == 0 else px), OFF_MIN, OFF_MAX)
			if _gkind[i] == 0 or absf(_u[i] - _goal[i]) > 0.4:
				_u[i] += px if _axis[i] == 0 else pz
	_bend[i] = bend
	if c != _clip[i]:
		_clip_was[i] = _clip[i]
		_clip[i] = c
		_clip_t[i] = 0.0
	_clip_t[i] = minf(1.0, _clip_t[i] + delta / BLEND_S)
	var st := stride_of(i, c)
	if st <= 0.0:
		st = stride_of(i, _clip_was[i])
	if st > 0.0:
		_ph01[i] = fposmod(_ph01[i] + moved / st, 1.0)


## The nearest people of the last step get the detailed mesh (with a hold band, so nobody flickers between two meshes).
func _pick_hi() -> void:
	var n := 0
	for i in count:
		if _hi[i] != 0:
			if _d2[i] < HI_OUT * HI_OUT and _alive[i] != 0 and _hide[i] == 0 and n < hi_cap:
				n += 1
			else:
				_hi[i] = 0
	_hi_n = n
	while n < hi_cap:
		var best := -1
		var bd := HI_IN * HI_IN
		for i in count:
			if _hi[i] == 0 and _d2[i] < bd and _alive[i] != 0 and _hide[i] == 0:
				bd = _d2[i]
				best = i
		if best < 0:
			return
		_hi[best] = 1
		n += 1
		_hi_n = n


## The two citizen meshes of the model [near, far] (1.76 m, origin at the feet, facing -Z, vertex colours = surface / piece / shadow / part tag); the box silhouette below
## is only the fallback of a checkout whose models were not imported yet.
static func _person_meshes() -> Array[Mesh]:
	var near: Mesh = null
	var far: Mesh = null
	var ps := load(MODEL) as PackedScene
	if ps != null:
		var root := ps.instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			if String(mi.name).begins_with("CitizenFar"):
				far = mi.mesh
			elif String(mi.name).begins_with("Citizen"):
				near = mi.mesh
		root.free()
	if near == null:
		near = _box_person_mesh()
	if far == null:
		far = near
	return [near, far]


## COLOR.r = surface (0 skin, 0.5 trousers, 1 coat), g = piece 0, b = 1 (lit), a = part tag (see the shader).
static func _box_person_mesh() -> ArrayMesh:
	var b := MB.new()
	b.uv2 = Vector2(0.0, 0.8)
	var coat := 1.0
	var legs := 0.5
	var skin := 0.0
	b.box(Vector3(-0.1, 0.45, 0.0), Vector3(0.17, 0.9, 0.2), Color(legs, 0, 1, 0.2), false)
	b.box(Vector3(0.1, 0.45, 0.0), Vector3(0.17, 0.9, 0.2), Color(legs, 0, 1, 0.4), false)
	b.box(Vector3(0.0, 1.17, 0.0), Vector3(0.46, 0.58, 0.25), Color(coat, 0, 1, 0.0))
	b.box(Vector3(0.0, 0.93, 0.0), Vector3(0.44, 0.1, 0.24), Color(legs, 0, 1, 0.0), false)
	b.box(Vector3(-0.285, 1.14, 0.0), Vector3(0.11, 0.56, 0.13), Color(coat, 0, 1, 0.6), false)
	b.box(Vector3(0.285, 1.14, 0.0), Vector3(0.11, 0.56, 0.13), Color(coat, 0, 1, 0.8), false)
	b.sphere(Vector3(0.0, 1.62, 0.0), Vector3(0.105, 0.125, 0.115), 6, 3, Color(skin, 0, 1, 0.0))
	b.box(Vector3(0.0, 1.5, 0.0), Vector3(0.12, 0.08, 0.12), Color(skin, 0, 1, 0.0), false)
	b.cylinder(Vector3(0.0, 1.5, 0.0), 0.012, 0.5, 4, Color(legs, 0, 1, 1.0), -1.0, false)
	b.cylinder(Vector3(0.0, 1.98, 0.0), 0.62, 0.1, 8, Color(coat, 0, 1, 1.0), 0.04, true)
	return b.build(null, true, true)


## The tier: pool in use, ring radius. Newly used people appear at once; the ones no longer used stay where they are (not drawn).
func set_tier(level: int, density := 1.0) -> void:
	quality = clampi(level, 0, 2)
	var n := mini(LowPlus.scaled(int(COUNTS[quality] * density), LowPlus.CROWD_SHARE, 4) if quality == 0 else int(COUNTS[quality] * density), BUILT)
	for i in range(n, count):
		_alive[i] = 0
		_unpin(i)
	for i in range(count, n):
		_alive[i] = 0
		_first[i] = 1
	count = n
	radius = RADII[quality]
	mm.visible_instance_count = count
	hi_cap = (HI_CAPS[quality] if not (quality == 0 and Game.low_plus) else 2) if skinned and hi_on else 0


## Everybody is put on a sidewalk again around `center` (new game, respawn, next sector).
func reset() -> void:
	_fresh = 0.0
	for i in BUILT:
		_alive[i] = 0
		_first[i] = 1
	_hide.fill(0)
	_gy.fill(0.0)
	for i in BUILT:
		_unpin(i)
	_dying.fill(0.0)
	_hp.fill(HP)
	_fled = 0


## Gunfire at `pos`: pedestrians within the shot radius run away along their sidewalk (cheap: one pass over the pool in use).
func on_shot(pos: Vector3) -> int:
	return scare_from(pos, SHOT_RADIUS[quality])


## Everybody within `r` metres of `pos` runs away from it (gunfire, explosions, a speeding car). Returns how many were sent running.
func scare_from(pos: Vector3, r: float) -> int:
	var r2 := r * r
	var n := 0
	for i in count:
		if _alive[i] == 0 or _dying[i] > 0.0:
			continue
		var p := _position(i)
		var dx := p.x - pos.x
		var dz := p.z - pos.z
		if dx * dx + dz * dz < r2:
			scare_person(i, pos)
			n += 1
	return n


## Person `i` runs away from `pos` (along its sidewalk line, away from the point's coordinate).
func scare_person(i: int, pos: Vector3) -> void:
	if _pin[i] == 2:
		return                                               # w149 checker: held at gunpoint: he does not dare to run
	_unpin(i)
	var along := pos.x if _axis[i] == 0 else pos.z
	var d := signf(_u[i] - along)
	_dir[i] = d if d != 0.0 else (1.0 if rng.randf() < 0.5 else -1.0)
	_flee[i] = FLEE_TIME + rng.randf() * 2.0
	_cower[i] = 0.0
	_idle[i] = 0.0
	_look[i] = LOOK_ALONG
	_fled += 1


## Person `i` freezes and crouches for `seconds` (no walk, no animation).
func cower_person(i: int, seconds: float) -> void:
	_flee[i] = 0.0
	_idle[i] = 0.0
	_look[i] = LOOK_ALONG
	_cower[i] = seconds


## Person `i` stops for `seconds` and turns to face `toward` (pointing, listening, answering).
func attend(i: int, toward: Vector3, seconds: float) -> void:
	var p := _position(i)
	var d := toward - p
	var lat := d.z if _axis[i] == 0 else d.x
	var al := d.x if _axis[i] == 0 else d.z
	if absf(lat) >= absf(al):
		_look[i] = LOOK_LAT_POS if lat > 0.0 else LOOK_LAT_NEG
	else:
		_look[i] = LOOK_U_POS if al > 0.0 else LOOK_U_NEG
	_flee[i] = 0.0
	_cower[i] = 0.0
	_idle[i] = seconds


## w149-freedom: person `i` stops, turns to `toward` and holds his phone up to it for `seconds`.
func film(i: int, toward: Vector3, seconds: float) -> void:
	_unpin(i)
	attend(i, toward, seconds)
	_film[i] = seconds


## w149-freedom: how many people hold a phone up right now (tests).
func filming() -> int:
	var n := 0
	for i in count:
		if _alive[i] != 0 and _film[i] > 0.0:
			n += 1
	return n


## What person `i` does now: &"flee", &"cower", &"linger" (at a shop or bus stop or turned to someone), &"idle" (a chat) or &"walk".
func state_of(i: int) -> StringName:
	if _alive[i] == 0:
		return &"gone"
	if _flee[i] > 0.0:
		return &"flee"
	if _cower[i] > 0.0:
		return &"cower"
	if _idle[i] > 0.0:
		return &"linger" if _look[i] != LOOK_ALONG else &"idle"
	return &"walk"


## 0 / STOP_SHOP / STOP_BUS: the stop person `i` is walking to.
func goal_kind(i: int) -> int:
	return _gkind[i]


func goal_u(i: int) -> float:
	return _goal[i]


func is_cowering(i: int) -> bool:
	return _cower[i] > 0.0


func last_stop_kind(i: int) -> int:
	return _stopk[i]


func lingers_total() -> int:
	return _lingers


## The kind of stop in span `k` of the line (axis, lateral coordinate): a pure hash, so a street keeps its shops and bus stops.
static func stop_kind(axis: int, lat: float, k: int) -> int:
	var h := ((axis + 1) * 73856093) ^ (int(roundf(lat)) * 19349663) ^ (k * 83492791)
	h = (h ^ (h >> 15)) * 0x2c1b3c6d
	h = h ^ (h >> 12)
	match (h & 0x7fffffff) % 4:
		0:
			return STOP_BUS
		1, 2:
			return STOP_SHOP
	return 0


## The next shop front / bus stop ahead of person `i` along its line (a middle of a sidewalk span); none = keep walking.
func _assign_goal(i: int) -> void:
	_gkind[i] = 0
	var d := _dir[i]
	var step := 1 if d > 0.0 else -1
	var k0 := floori((_u[i] + CityLayout.HALF + LINE_OFF) / 80.0)
	for n in 6:
		var kk := k0 + n * step
		var mid := 80.0 * float(kk) + STOP_MID - CityLayout.HALF - LINE_OFF
		if (mid - _u[i]) * d < 0.8:
			continue
		if absf(mid) > EDGE - 4.0:
			return
		var kind := stop_kind(_axis[i], _lat[i], kk)
		if kind != 0:
			_goal[i] = mid
			_gkind[i] = kind
			return


## Arrived at the stop: stand there for a while facing the shop window (shop) or the road (bus stop).
func _start_linger(i: int, kind: int) -> void:
	var building := 1 if fposmod(_lat[i] + CityLayout.HALF, 80.0) < 40.0 else -1
	var face := building if kind == STOP_SHOP else -building
	_look[i] = LOOK_LAT_POS if face > 0 else LOOK_LAT_NEG
	var r := SHOP_STAY if kind == STOP_SHOP else BUS_STAY
	_idle[i] = rng.randf_range(r.x, r.y)
	_gkind[i] = 0
	_stopk[i] = kind
	_lingers += 1


func _end_linger(i: int) -> void:
	_look[i] = LOOK_ALONG
	_assign_goal(i)


func _forward(i: int) -> Vector2:
	var lk := _look[i]
	var ax := _axis[i]
	if lk == LOOK_LAT_POS or lk == LOOK_LAT_NEG:
		var l := 1.0 if lk == LOOK_LAT_POS else -1.0
		return Vector2(0.0, l) if ax == 0 else Vector2(l, 0.0)
	var a := _dir[i]
	if lk == LOOK_U_POS or lk == LOOK_U_NEG:
		a = 1.0 if lk == LOOK_U_POS else -1.0
	return Vector2(a, 0.0) if ax == 0 else Vector2(0.0, a)


func fled_total() -> int:
	return _fled


## A person drawn by a real actor is skipped by both MultiMeshes.
func set_hidden(i: int, on: bool) -> void:
	_hide[i] = 1 if on else 0


func is_hidden(i: int) -> bool:
	return _hide[i] != 0


## Facing (yaw about +Y, model forward = -Z) and walking speed of person `i` (0 while standing, lingering or cowering), for the 3D actors.
func person_yaw(i: int) -> float:
	var f := _forward(i)
	return atan2(-f.x, -f.y)


func person_speed(i: int) -> float:
	if _idle[i] > 0.0 or _cower[i] > 0.0 or _dying[i] > 0.0:
		return 0.0
	return FLEE_SPEED if _flee[i] > 0.0 else _spd[i]


func is_alive(i: int) -> bool:
	return _alive[i] != 0 and _dying[i] <= 0.0


## A stall vendor (pinned behind his counter). A shot at him passes over the counter: the stall is a waist-high table, not a wall (director review 5, defect 5).
func is_vendor(i: int) -> bool:
	return i >= 0 and i < count and _pin[i] != 0 and _sit[i] == 0


## w123-life: person `i` sits on a bench (a pinned slot, StreetLife).
func is_sitting(i: int) -> bool:
	return i >= 0 and i < count and _sit[i] == 1 and _alive[i] != 0 and _flee[i] <= 0.0


## w123-life: pin slot `i` at (x, z) facing +lat (face 1) or -lat (face -1) of a line along `axis`, keeping its own look: `kind` 1 seated on a bench, 2 standing at a bus stop.
## w148: 3 stands and talks to whoever is opposite, 4 keeps a shop (scripts/ambient/district_life.gd).
func pin_sitter(i: int, x: float, z: float, face: int, axis := 0, kind := 1) -> void:
	if axis == 0:
		pin_vendor(i, 0, z, x, 0.0, face, _seed0[i])
	else:
		pin_vendor(i, 1, x, z, 0.0, face, _seed0[i])
	_sit[i] = kind


## w148: person `i` is posed at a place (sits, talks, keeps a shop): the crowd's skinned mesh acts it, a walking 3D actor (CitizenActors) would only stand there, arms down.
func is_posed(i: int) -> bool:
	return is_sitting(i) or is_seated(i, 3) or is_seated(i, 4)


## w148: person `i` holds a place of `kind` (pin_sitter) and is alive and calm.
func is_seated(i: int, kind: int) -> bool:
	return i >= 0 and i < count and _sit[i] == kind and _alive[i] != 0 and _flee[i] <= 0.0


## w123-critic: a bench sitter stands up and walks on: back on the nearest sidewalk line, eased over from the seat by the side-step (no walk along the building fronts).
func stand_up(i: int) -> void:
	_unpin(i)


func _reline(i: int) -> void:
	var seat := _position(i)
	var lat := seat.z if _axis[i] == 0 else seat.x
	var road := roundi((lat + CityLayout.HALF) / CityLayout.PITCH)
	var cen := -CityLayout.HALF + road * CityLayout.PITCH
	var line := cen + (LINE_OFF if lat > cen else -LINE_OFF)
	_lat[i] = line
	_off[i] = rng.randf_range(OFF_MIN, OFF_MAX)
	_dodge[i] = lat - line - _off[i]
	_assign_goal(i)


## w123-life: person `i` waits at a bus stop (StreetLife).
func is_waiting(i: int) -> bool:
	return i >= 0 and i < count and _sit[i] == 2 and _alive[i] != 0 and _flee[i] <= 0.0


## w123-life: person `i` gets on the bus: gone from the street (the slot respawns at the ring's edge).
func board(i: int) -> void:
	_unpin(i)
	_alive[i] = 0


func is_dying(i: int) -> bool:
	return _alive[i] != 0 and _dying[i] > 0.0


func is_fleeing(i: int) -> bool:
	return _flee[i] > 0.0


func _position(i: int) -> Vector3:
	var l := _lat[i] + _off[i] + _dodge[i]
	return Vector3(_u[i], _gy[i], l) if _axis[i] == 0 else Vector3(l, _gy[i], _u[i])


## World position of pedestrian `i` (tests, hooks).
func person_position(i: int) -> Vector3:
	return _position(i)


## Living pedestrians within `r` metres (flat distance) of `pos`: the visual QA street check.
func count_near(pos: Vector3, r: float) -> int:
	var n := 0
	for i in count:
		if _alive[i] == 1:
			var d := _position(i) - pos
			if d.x * d.x + d.z * d.z <= r * r:
				n += 1
	return n


func alive_count() -> int:
	var n := 0
	for i in count:
		n += _alive[i]
	return n


## Slot for a new stall vendor: a free one, else the walker farthest from `center` (not a vendor, not drawn by an actor, not dying). -1 when the pool is empty.
func claim_slot(center: Vector3) -> int:
	var best := -1
	var best_d := -1.0
	var cam: Camera3D = Game.camera if VehicleSpecs.identity_on and is_instance_valid(Game.camera) and Game.camera.is_inside_tree() else null
	for i in count:
		if _pin[i] != 0 or _hide[i] != 0 or _dying[i] > 0.0:
			continue
		if _alive[i] == 0:
			return i
		if cam != null and seen(cam, i):
			continue                                         # w133-identity: a person the hero sees is never taken away (to stand behind a stall in another look); W133_OLD=1: the farthest, seen or not
		var p := _position(i) - center
		var d := p.x * p.x + p.z * p.z
		if d > best_d:
			best_d = d
			best = i
	return best


## w133-critic: a pinned spot (stall, bench, bus stop) at `p` that the camera sees within the ring: nobody may be put there now (he would appear on it in plain view).
func spot_seen(p: Vector3) -> bool:
	if not critic_spawn or _fresh <= FRESH_S or not is_instance_valid(Game.camera) or not Game.camera.is_inside_tree():
		return false
	var cam := Game.camera
	var to := Vector2(p.x - cam.global_position.x, p.z - cam.global_position.z)
	var cf := -cam.global_transform.basis.z
	var fl := Vector2(cf.x, cf.z)
	if fl.length_squared() < 0.04:
		return cam.is_position_in_frustum(p + Vector3(0.0, 1.0, 0.0))
	var dd := to.length()
	return dd < radius * PIN_SEEN and to.dot(fl.normalized()) > 0.2 * dd   # the spawn rule's window (wider than the phone's view); farther spots and spots behind the lens fill dissolving in


## w133-identity: person `i` is in view of `cam` (in the frustum, within 400 m).
func seen(cam: Camera3D, i: int) -> bool:
	var p := _position(i) + Vector3(0.0, 1.0, 0.0)
	return cam.global_position.distance_squared_to(p) < 160000.0 and cam.is_position_in_frustum(p)


## Person `i` becomes the vendor of a stall: stands on sidewalk line `lat` of axis `axis` at `u`, offset `off` from the line, facing sideways towards the road (`face` +1 / -1).
func pin_vendor(i: int, axis: int, lat: float, u: float, off: float, face: int, seed_v := VENDOR_SEED, gy := 0.0) -> void:
	_dodge[i] = 0.0
	_gy[i] = gy
	_axis[i] = axis
	_lat[i] = lat
	_u[i] = u
	_off[i] = off
	_dir[i] = 1.0
	_spd[i] = 0.0
	_phase[i] = rng.randf() * TAU
	_flee[i] = 0.0
	_cower[i] = 0.0
	_age[i] = 0.0
	_reg[i] = _region(u)
	_alive[i] = 1
	_hp[i] = HP
	_dying[i] = 0.0
	_look[i] = LOOK_LAT_POS if face > 0 else LOOK_LAT_NEG
	_idle[i] = 1.0e9
	_gkind[i] = 0
	_first[i] = 0
	_pin[i] = 1
	_seed[i] = seed_v
	life[i] += 1


func _unpin(i: int) -> void:
	var was_sit := _sit[i] == 1 or _sit[i] >= 3
	_sit[i] = 0
	if _pin[i] != 0:
		_pin[i] = 0
		if not VehicleSpecs.identity_on:
			_seed[i] = _seed0[i]                             # W133_OLD: the vendor turned into another person where he stood (w133-identity: he keeps his look until his next life)
		if _idle[i] > 1.0e8:
			_idle[i] = 0.0
			_look[i] = LOOK_ALONG
		if _sit[i] == 0 and was_sit and StreetLife.critic:
			_reline(i)                                       # w123-critic: a sitter who stands up or runs off goes back to the sidewalk line


## w149 checker: a walker stays where he is, as himself, until unpin_here (the one who is robbed: no stall or bench takes him away meanwhile). A new life ends it too. He stays out to HELD_R, past the ring (_pin 2).
func pin_here(i: int) -> void:
	_pin[i] = 2


## He walks on (somebody put there by pin_vendor has no pace of his own yet).
func unpin_here(i: int) -> void:
	_unpin(i)
	_cower[i] = 0.0
	if _spd[i] <= 0.0:
		_spd[i] = rng.randf_range(1.05, 1.65)


func is_pinned(i: int) -> bool:
	return _pin[i] != 0


func vendors_near(pos: Vector3, r: float) -> int:
	var n := 0
	for i in count:
		if _pin[i] != 0 and _sit[i] == 0 and _alive[i] == 1:
			var d := _position(i) - pos
			if d.x * d.x + d.z * d.z <= r * r:
				n += 1
	return n


## World (x, z) of the living people who are crossing a road right now (on a zebra), written into `out` (at most its size); returns how many. The near traffic stops for them.
func fill_crossing(out: PackedVector2Array) -> int:
	var n := 0
	for i in count:
		if _alive[i] == 1 and _dying[i] <= 0.0 and (_reg[i] & 1) == 0:
			var p := _position(i)
			out[n] = Vector2(p.x, p.z)
			n += 1
			if n >= out.size():
				break
	return n


# --- being shot (scripts/npc/npc_life.gd decides the consequences) -----------------------------------------------------------

## Pose of a dying person: x the fall angle about the body's side axis (radians), y the scale (1 -> 0 while the body dissolves), z the lift of the origin.
func death_pose(i: int) -> Vector3:
	if _dying[i] <= 0.0:
		return Vector3(0.0, 1.0, 0.0)
	var t := 1.0 - _dying[i] / DIE_TIME
	var f := smoothstep(0.0, FALL_AT, t)
	var dis := smoothstep(DISSOLVE_FROM, 1.0, t)
	return Vector3(_fall[i] * f * (PI * 0.5 - 0.1), 1.0 - dis, 0.12 * f - 0.25 * dis)


## Death progress 0..1 of person i (0 not dying): tests and the look bots read it.
func death_t(i: int) -> float:
	return 0.0 if _dying[i] <= 0.0 else 1.0 - _dying[i] / DIE_TIME


func _tick_dying(i: int, delta: float, center: Vector3, r2: float) -> void:
	var was := 1.0 - _dying[i] / DIE_TIME
	_dying[i] -= delta
	_age[i] += delta
	var now := 1.0 - _dying[i] / DIE_TIME
	var p := _position(i)
	if was < DISSOLVE_FROM and now >= DISSOLVE_FROM:                       # the body starts to come apart: a column of quantum light
		FX.burst(p + Vector3(0.0, 0.9, 0.0), DISSOLVE_COLOR, 16, 3.5, 0.9, -1.2, 1.4)
	if _dying[i] <= 0.0:
		_dying[i] = 0.0
		_alive[i] = 0
		_hide[i] = 0
		_write(i, 0.0, false)
		return
	var dx := p.x - center.x
	var dz := p.z - center.z
	_write(i, 1.0, dx * dx + dz * dz < NEAR_RADIUS * NEAR_RADIUS)


## First person a ray hits within `max_t` metres: Vector3(index, t, 1 for a head shot else 0), index -1 when nobody is hit. A person is a vertical cylinder; nobody is hit from inside it.
func ray(origin: Vector3, dir: Vector3, max_t: float) -> Vector3:
	var best := Vector3(-1.0, max_t, 0.0)
	var a := dir.x * dir.x + dir.z * dir.z
	if a < 1.0e-6:
		return best
	var reach := max_t + BODY_R + 1.0
	for i in count:
		if _alive[i] == 0 or _dying[i] > 0.0:
			continue
		var p := _position(i)
		var ox := origin.x - p.x
		var oz := origin.z - p.z
		if ox * ox + oz * oz > reach * reach:
			continue
		var h := _size[i]
		var b := 2.0 * (ox * dir.x + oz * dir.z)
		var c := ox * ox + oz * oz - BODY_R * BODY_R
		if c < 0.0:
			continue
		var disc := b * b - 4.0 * a * c
		if disc < 0.0:
			continue
		var t := (-b - sqrt(disc)) / (2.0 * a)
		if t < 0.0 or t >= best.y:
			continue
		var y := origin.y + dir.y * t - p.y
		if y < 0.0 or y > BODY_H * h:
			continue
		best = Vector3(float(i), t, 1.0 if y > HEAD_FROM * h else 0.0)
	return best


## Person i takes `amount` from a source at `from`. Returns true when it killed. A hurt survivor runs.
func damage_person(i: int, amount: float, from: Vector3) -> bool:
	if _alive[i] == 0 or _dying[i] > 0.0:
		return false
	_hp[i] -= amount
	if _hp[i] <= 0.0:
		kill_person(i, from)
		return true
	scare_person(i, from)
	return false


## Person i dies now: stands still, falls away from `from`, dissolves (see death_pose), then the slot respawns elsewhere.
func kill_person(i: int, from: Vector3) -> void:
	if _alive[i] == 0 or _dying[i] > 0.0:
		return
	var p := _position(i)
	var f := _forward(i)
	var to_src := Vector2(from.x - p.x, from.z - p.z)
	_fall[i] = 1.0 if (to_src.dot(f) > 0.0 or to_src.length() < 0.1) else -1.0       # shot from the front: falls on the back; from behind: on the face
	_unpin(i)
	_hp[i] = 0.0
	_dying[i] = DIE_TIME
	_flee[i] = 0.0
	_cower[i] = 0.0
	_idle[i] = 0.0
	_look[i] = LOOK_ALONG
	_gkind[i] = 0
	killed_total += 1
	FX.burst(p + Vector3(0.0, 1.1, 0.0), DISSOLVE_COLOR, 10, 4.5, 0.45, 1.0, 1.1)       # the hit: a puff of light at the chest, the body follows


## Everybody within `r` metres (flat) of `pos` takes `amount` (a blast, a swing, a car); returns the killed. Damage falls off to 40 % at the edge.
func damage_in_radius(pos: Vector3, r: float, amount: float) -> int:
	var killed := 0
	var r2 := r * r
	for i in count:
		if _alive[i] == 0 or _dying[i] > 0.0:
			continue
		var p := _position(i)
		var dx := p.x - pos.x
		var dz := p.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 >= r2:
			continue
		if damage_person(i, amount * (1.0 - 0.6 * sqrt(d2) / maxf(r, 0.01)), pos):
			killed += 1
	return killed


static func _region(u: float) -> int:
	var s := u + CityLayout.HALF + LINE_OFF
	var k := floori(s / 80.0)
	return 2 * k + (0 if s - float(k) * 80.0 < ROAD_SPAN else 1)


func _spawn(i: int, c: Vector3, min_dist: float) -> bool:
	_gy[i] = 0.0
	for attempt in 12:
		var rr := radius if rng.randf() >= CORE_SHARE else minf(radius, CORE_R)          # half of the spawns land in the core: the street around the hero is as full on MED / HIGH as on LOW
		var ax := rng.randi() & 1
		var perp := c.z if ax == 0 else c.x
		var along_c := c.x if ax == 0 else c.z
		var lo := maxi(0, ceili((perp - rr + CityLayout.HALF - LINE_OFF) / 80.0))
		var hi := mini(CityLayout.N, floori((perp + rr + CityLayout.HALF + LINE_OFF) / 80.0))
		if hi < lo:
			continue
		var k := lo + rng.randi() % (hi - lo + 1)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var line := -CityLayout.HALF + 80.0 * float(k) + side * (LINE_OFF + rng.randf_range(-0.2, 0.2))
		var dl := line - perp
		if absf(dl) >= rr:
			continue
		var half := sqrt(rr * rr - dl * dl)
		var u := along_c + rng.randf_range(-half, half)
		if absf(u) > EDGE or Vector2(dl, u - along_c).length() < min_dist:
			continue
		if fposmod(u + CityLayout.HALF + LINE_OFF, 80.0) < ROAD_SPAN + 1.5:          # only on the sidewalk spans, never in the road
			continue
		if critic_spawn and _fresh > FRESH_S and _cam_fwd != Vector2.ZERO:
			var to := (Vector2(u, line) if ax == 0 else Vector2(line, u)) - _cam_p
			var dd := to.length()
			if dd < radius + 4.0 and (dd < 10.0 or to.dot(_cam_fwd) > 0.2 * dd):
				continue
		elif _cam_fwd != Vector2.ZERO and rng.randf() < VIEW_BIAS:
			var to := Vector2(dl, u - along_c) if ax == 1 else Vector2(u - along_c, dl)
			if to.normalized().dot(_cam_fwd) < 0.3:
				continue
		_axis[i] = ax
		_lat[i] = line
		_u[i] = u
		_dir[i] = 1.0 if rng.randf() < 0.5 else -1.0
		_spd[i] = rng.randf_range(1.05, 1.65) if rng.randf() > 0.18 else rng.randf_range(0.55, 0.95)      # a few dawdlers; the rest a brisk, uneven mix
		_off[i] = rng.randf_range(OFF_MIN, OFF_MAX)
		_dodge[i] = 0.0
		_idle[i] = 0.0
		_phase[i] = rng.randf() * TAU
		_flee[i] = 0.0
		_age[i] = 0.0
		_reg[i] = _region(u)
		_alive[i] = 1
		_hp[i] = HP
		_dying[i] = 0.0
		_look[i] = LOOK_ALONG
		_cower[i] = 0.0
		life[i] += 1
		_seed[i] = _seed0[i]                                 # a new person: the slot's own look (a former vendor's hat stays with the vendor's life)
		_assign_goal(i)
		if rng.randf() < GROUP_CHANCE:
			_spawn_group(i)
		return true
	return false


## Two or three people stand together around person `i` (the next free slots), facing each other, until the chat ends and they drift apart.
func _spawn_group(i: int) -> void:
	var stay := rng.randf_range(8.0, 24.0)
	_idle[i] = stay
	var made := 0
	var want := 1 + (rng.randi() & 1)
	for j in range(i + 1, count):
		if made >= want:
			break
		if _alive[j] != 0:
			continue
		made += 1
		_gy[j] = _gy[i]
		_axis[j] = _axis[i]
		_lat[j] = _lat[i]
		_off[j] = clampf(_off[i] + rng.randf_range(-0.6, 0.6), OFF_MIN, OFF_MAX)
		_dodge[j] = 0.0
		_u[j] = _u[i] + float(made) * rng.randf_range(0.75, 1.25) * (1.0 if (made & 1) == 1 else -1.0)
		_dir[j] = -_dir[i] if made == 1 else (1.0 if rng.randf() < 0.5 else -1.0)
		_spd[j] = rng.randf_range(1.0, 1.5)
		_phase[j] = rng.randf() * TAU
		_flee[j] = 0.0
		_age[j] = 0.0
		_idle[j] = stay + rng.randf_range(-2.0, 3.0)
		_reg[j] = _region(_u[j])
		_alive[j] = 1
		life[j] += 1
		if VehicleSpecs.identity_on:
			_seed[j] = _seed0[j]
		_hp[j] = HP
		_dying[j] = 0.0
		_look[j] = LOOK_ALONG
		_cower[j] = 0.0
		_gkind[j] = 0
		_first[j] = 0


## Advance everything by `delta` seconds around `center` and refresh the MultiMesh (one buffer write).
static var near_cam_fade := OS.get_environment("W150C_OLD") != "1"       ## w150: W150C_OLD=1: a head may fill the picture, the hero walks through people
static var hero_room := OS.get_environment("W150C_OLD") != "1"
const CAM_FADE_NEAR := 1.0                 ## m from the lens: gone at this, whole again at CAM_FADE_FAR
const CAM_FADE_FAR := 2.1
const HERO_ROOM := 0.85                    ## m between the hero and a person on the sidewalk
var made_room := 0                         ## steps somebody made aside for the hero (tests)


func step(delta: float, center: Vector3) -> void:
	var spawned := 0
	_nn = 0
	_nh = 0
	_time += delta
	if skinned:
		_pick_hi()
	_fresh += delta
	if _last_c == Vector3.INF or Vector2(center.x - _last_c.x, center.z - _last_c.z).length() > JUMP_M:
		_fresh = 0.0
	_last_c = center
	var r2 := radius * radius * 1.04
	_cam_fwd = Vector2.ZERO
	_behind = false
	if is_instance_valid(Game.camera):
		var cf := -Game.camera.global_transform.basis.z
		var cv := Vector2(cf.x, cf.z)
		if cv.length_squared() > 0.04:
			_cam_fwd = cv.normalized()
			_cam_p = Vector2(Game.camera.global_position.x, Game.camera.global_position.z)
			_behind = skinned and cv.length() > 0.8 and Game.camera.is_current()          # (a photo or cutscene camera: everybody is drawn)
	for i in count:
		if _alive[i] == 0:
			if spawned < SPAWNS_PER_STEP:
				spawned += 1
				# first fill: anywhere in the ring; later: at its outer edge, so nobody pops into the street in front of the player
				if _spawn(i, center, MIN_SPAWN if _first[i] == 1 else radius * RESPAWN_MIN):
					_first[i] = 0
			_write(i, 0.0, false)
			continue
		if _dying[i] > 0.0:
			_tick_dying(i, delta, center, r2)
			continue
		if _pin[i] != 0:                                   # a stall vendor: stands, fades in, leaves with the ring
			_age[i] += delta
			var pp := _position(i)
			var pdx := pp.x - center.x
			var pdz := pp.z - center.z
			if pdx * pdx + pdz * pdz > (HELD_R * HELD_R if _pin[i] == 2 else r2):
				_unpin(i)
				_alive[i] = 0
				_write(i, 0.0, false)
				continue
			_d2[i] = pdx * pdx + pdz * pdz
			if skinned:
				_anim(i, delta, 0.0)
			_write(i, minf(1.0, _age[i] * 1.5), pdx * pdx + pdz * pdz < NEAR_RADIUS * NEAR_RADIUS)
			continue
		var fleeing := _flee[i] > 0.0
		var sp := FLEE_SPEED if fleeing else _spd[i]
		if fleeing:
			_idle[i] = 0.0
			_cower[i] = 0.0
			_look[i] = LOOK_ALONG
		elif _cower[i] > 0.0:
			_cower[i] -= delta                           # crouching: no walk, no animation
			sp = 0.0
		elif _idle[i] > 0.0:
			_idle[i] -= delta                            # standing: no walk, no animation
			sp = 0.0
			if _idle[i] <= 0.0 and _look[i] != LOOK_ALONG:
				_end_linger(i)
		elif rng.randf() < IDLE_CHANCE * delta:
			_idle[i] = rng.randf_range(4.0, 12.0)
		else:
			_idle[i] = 0.0
		_flee[i] = maxf(0.0, _flee[i] - delta)
		if fleeing and _flee[i] <= 0.0:
			_assign_goal(i)
		var prev_u := _u[i]
		var aside := 0.0                                       # metres sideways in this step (the dodge)
		var u := _u[i] + _dir[i] * sp * delta
		_phase[i] += sp * delta * 2.7
		_age[i] += delta
		if absf(u) > EDGE:
			_dir[i] = -_dir[i]
			u = clampf(u, -EDGE, EDGE)
			_u[i] = u
			_assign_goal(i)
		var reg := _region(u)
		if reg != _reg[i]:
			_reg[i] = reg
			if rng.randf() < TURN_CHANCE:
				# a corner: turn onto the crossing line (the corner point is where this pedestrian stands)
				var s := u + CityLayout.HALF + LINE_OFF
				var kk := floorf(s / 80.0)
				var rem := s - kk * 80.0
				var th := kk * 80.0 - CityLayout.HALF - LINE_OFF                  # the span boundary just crossed: at rem 0 / ROAD_SPAN, or at 80 when walking down
				if rem > ROAD_SPAN + 28.7:
					th += 80.0
				elif rem > LINE_OFF:
					th += ROAD_SPAN
				var old_lat := _lat[i] + _off[i] + _dodge[i]
				_dodge[i] = 0.0
				_lat[i] = th
				_off[i] = rng.randf_range(OFF_MIN, OFF_MAX)
				if skinned:                                                # w147: he keeps his place and walks over to his new line (the dodge), he does not jump onto it
					_off[i] = clampf(u - th + rng.randf_range(-0.2, 0.2), OFF_MIN, OFF_MAX)
					_dodge[i] = u - th - _off[i]
				u = old_lat
				_axis[i] = 1 - _axis[i]
				_dir[i] = 1.0 if rng.randf() < 0.5 else -1.0
				_reg[i] = _region(u + _dir[i] * 0.02)
				_u[i] = u
				_assign_goal(i)
		elif _gkind[i] != 0 and not fleeing and sp > 0.0 and (prev_u - _goal[i]) * _dir[i] < 0.0 and (u - _goal[i]) * _dir[i] >= 0.0:
			u = _goal[i]
			_start_linger(i, _gkind[i])
		_u[i] = u
		if StreetLife.critic and _gy[i] == 0.0:                   # w123-critic: step around the kerb props instead of through them
			if Dodge.built_for != Game.world and Game.world is City:
				Dodge.build(Game.world)
			var dw := Dodge.want(_axis[i], _lat[i], _lat[i] + _off[i], u, _dir[i])
			if skinned:                                                # (he walks aside, that takes longer than the old slide: he looks further ahead)
				var dw2 := Dodge.want(_axis[i], _lat[i], _lat[i] + _off[i], u + _dir[i] * 0.7, _dir[i])
				dw = dw2 if absf(dw2) > absf(dw) else dw
			var side := delta * (1.8 if not skinned or fleeing or _age[i] < 0.5 else (0.8 * sp if sp > 0.0 else 0.6))          # w147: a step aside is walked, not slid: never faster than the feet go (who stops beside a prop still shuffles clear of it)
			var dd := clampf((dw - _dodge[i]) * minf(1.0, delta * Dodge.EASE * (1.0 + sp)), -side, side)
			if skinned and sp > 0.0 and not fleeing and _age[i] >= 0.5:                                 # he turns into the step and out of it again (STEER_S), and goes where he faces
				_steer[i] += (atan2(dd, sp * delta) - _steer[i]) * (1.0 - exp(-STEER_S * delta))
				dd = sp * delta * tan(_steer[i])
			else:
				_steer[i] = 0.0
			_dodge[i] += dd
			aside = dd
			if hero_room and not fleeing and absf(center.y - _gy[i]) < 1.6:       # w150: he makes room for the hero (who walked through people): an arm's length, to the side he is on already
				var hu := center.x if _axis[i] == 0 else center.z
				var hl := center.z if _axis[i] == 0 else center.x
				var away := _lat[i] + _off[i] + _dodge[i] - hl
				var along := absf(u - hu)
				if along < HERO_ROOM * 1.6 and absf(away) < HERO_ROOM:
					var reach := HERO_ROOM * clampf(1.6 - along / HERO_ROOM, 0.0, 1.0)
					if absf(away) < reach:
						var stp := minf(reach - absf(away), delta * 5.0) * (1.0 if away >= 0.0 else -1.0)
						_dodge[i] += stp
						aside += stp
						made_room += 1
		var p := _position(i)
		var dx := p.x - center.x
		var dz := p.z - center.z
		if dx * dx + dz * dz > r2:
			_alive[i] = 0
			_write(i, 0.0, false)
			continue
		_d2[i] = dx * dx + dz * dz
		if skinned:
			_anim(i, delta, sp * delta, aside)
		_write(i, minf(1.0, _age[i] * 1.5), dx * dx + dz * dz < NEAR_RADIUS * NEAR_RADIUS)
	_upload_far()
	mm_near.buffer = _nbuf
	mm_near.visible_instance_count = _nn
	if mm_hi != null:
		mm_hi.buffer = _hbuf
		mm_hi.visible_instance_count = _nh


## The far crowd: only the slots that show somebody go to the GPU.
func _upload_far() -> void:
	if not skinned:
		mm.buffer = _buf
		return
	_out.clear()
	var n := 0
	for i in count:
		var b := i * STRIDE
		if _buf[b + 5] != 0.0 or _buf[b + 6] != 0.0:              # the up axis: 0 = nobody here (a fallen person lies along +6)
			_out.append_array(_buf.slice(b, b + STRIDE))
			n += 1
	_out.resize(BUILT * STRIDE)
	mm.buffer = _out
	mm.visible_instance_count = n


## Behind the camera of the frame (3 m of slack): not drawn, he still walks.
func _off_screen(i: int) -> bool:
	if not _behind:
		return false
	var p := _position(i)
	return (p.x - _cam_p.x) * _cam_fwd.x + (p.z - _cam_p.y) * _cam_fwd.y < -3.0


func _write(i: int, fade: float, near: bool) -> void:
	if _hide[i] != 0 or (_behind and _off_screen(i)):
		_fill(_buf, i * STRIDE, i, 0.0)
		return
	if near and skinned and _hi[i] != 0 and _nh < hi_cap and _alive[i] != 0:
		_fill(_hbuf, _nh * STRIDE, i, fade)
		_nh += 1
		_fill(_buf, i * STRIDE, i, 0.0)
	elif near and _nn < NEAR_CAP - _hi_n and _alive[i] != 0:
		_fill(_nbuf, _nn * STRIDE, i, fade)
		_nn += 1
		_fill(_buf, i * STRIDE, i, 0.0)                              # the far mesh draws nobody who is drawn near
	else:
		_fill(_buf, i * STRIDE, i, fade)


func _fill(buf: PackedFloat32Array, o: int, i: int, fade: float) -> void:
	var k := _size[i] * fade
	var hide := 0.0
	if critic_spawn and fade > 0.0 and _dying[i] <= 0.0 and _last_c != Vector3.INF:
		k = _size[i]                                         # w133-critic: no growing out of the pavement: a new person dissolves in, a person at the ring's edge dissolves out
		var pp := _position(i)
		var dh := 1.0 - clampf((radius - Vector2(pp.x - _last_c.x, pp.z - _last_c.z).length()) / FADE_W, 0.0, 1.0)
		hide = maxf(dh, 1.0 - fade)
		if near_cam_fade and _behind:                          # w150: a passer-by close to the lens dissolves instead of filling the picture with his head
			var dc := Vector2(pp.x - _cam_p.x, pp.z - _cam_p.y).length()
			if dc < CAM_FADE_FAR:
				hide = maxf(hide, 1.0 - clampf((dc - CAM_FADE_NEAR) / (CAM_FADE_FAR - CAM_FADE_NEAR), 0.0, 1.0))
	var f := _forward(i)
	var c := -f.y                                             # forward is -Z in the model: Basis(UP, yaw) maps it to (-s, -c)
	var s := -f.x
	if skinned:
		if _yaw_life[i] == life[i] and _dying[i] <= 0.0:
			c = cos(_yaw[i])
			s = sin(_yaw[i])
		buf[o + 12] = float(_clip[i] if _dying[i] <= 0.0 else C_IDLE)
		buf[o + 13] = float(_clip_was[i])
		buf[o + 14] = _clip_t[i] * _clip_t[i] * (3.0 - 2.0 * _clip_t[i])
		buf[o + 15] = _ph01[i]
	var l := _lat[i] + _off[i] + _dodge[i]
	var x := _u[i] if _axis[i] == 0 else l
	var z := l if _axis[i] == 0 else _u[i]
	if _alive[i] == 0:
		x = 0.0
		z = 0.0
		k = 0.0
		s = 0.0
		c = 0.0
	var ca := 1.0
	var sa := 0.0
	var lift := 0.0
	var dying := _dying[i] > 0.0
	if dying:
		var pose := death_pose(i)
		ca = cos(pose.x)
		sa = sin(pose.x)
		k *= pose.y
		lift = pose.z
	# Basis(UP, yaw) * Basis(RIGHT, fall angle), scaled by k, row-major 3x4: standing it is [c 0 s x; 0 1 0 y; -s 0 c z]; a fallen person lies along the walking line
	buf[o] = c * k
	buf[o + 1] = s * sa * k
	buf[o + 2] = s * ca * k
	buf[o + 3] = x
	buf[o + 4] = 0.0
	buf[o + 5] = ca * k
	buf[o + 6] = -sa * k
	buf[o + 7] = lift + _gy[i]
	buf[o + 8] = -s * k
	buf[o + 9] = c * sa * k
	buf[o + 10] = c * ca * k
	buf[o + 11] = z
	buf[o + 16] = _seed[i]
	buf[o + 17] = _phase[i]
	buf[o + 18] = 0.0 if (dying or ((_idle[i] > 0.0 or _cower[i] > 0.0) and _flee[i] <= 0.0)) else 0.5 + 0.38 * (FLEE_SPEED if _flee[i] > 0.0 else _spd[i])
	if _cower[i] > 0.0 and _flee[i] <= 0.0:
		buf[o + 18] = -1.0                                           # the shader crouches them, hands over the head
	# w: bit 0 umbrella, bit 1 (+2) a chatting group (standing, not at a shop / stop, not looking anywhere): the shader gestures and nods
	buf[o + 19] = _umb[i] + (2.0 if (_idle[i] > 0.0 and _cower[i] <= 0.0 and _flee[i] <= 0.0 and _gkind[i] == 0 and _look[i] == LOOK_ALONG) else 0.0)
	if _sit[i] == 1 and _flee[i] <= 0.0 and _cower[i] <= 0.0 and not dying:
		buf[o + 18] = 0.0
		buf[o + 19] = 4.0                                           # w123-life: seated on a bench (no umbrella, no talk)
	if hide > 0.0:
		buf[o + 19] += 8.0 * roundf(hide * 15.0)                    # w133-critic: the dissolved share in 15 steps over the flags (w < 8)
