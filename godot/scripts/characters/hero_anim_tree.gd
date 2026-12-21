class_name HeroAnimTree
extends Node
## w144-hero-city (docs/sprint/score_w143.md, Animation 4: "the hero is one stiff pose ... no recoil / hit-react shown"): an AnimationTree that blends the hero's
## body-language clips on top of the captured locomotion (HeroClips, legs) and the procedural rig (CharacterRig, arms on the weapon):
##   run        held pose while running / sprinting: chest pitched into the run, arms pumping with the stride                         (BlendSpace1D rest .. run)
##   aim        squared, braced stance while aiming: knees soft, hips back (the chest is the aim solver's)                                            (Blend2)
##   recoil     one shot's body kick: shoulders thrown back, hips pushed back, a twist from the stock                                (OneShot, Add2)
##   hit_l/_r   hit reaction: the chest knocked back, rolled and spun away from the side the hit came from (signs of CharacterRig's directional flinch), the knees give                   (OneShot over a Blend2 of the two sides, Add2)
##   vault      a vault over an obstacle: chest dives forward over the hands, hips tucked, a side swing of the legs                  (OneShot, Add2)
## The clips are authored keyframe Animations in one AnimationLibrary ("hero") that animate THIS node's channels (radians / metres, all 0 at rest);
## PlayerBody advances the tree by its own (pausable) frame time and adds the channels to the rig inputs (see `apply_to`). The rig is never posed from here,
## so the arms stay on the weapon (two-hand IK) and the planted feet stay planted. Costs: 3 nodes, no draws, no allocations per frame.
## W144_OLD=1: no tree (the wave 143 hero).

const LIB := &"hero"
const RUN_LO := 2.4            ## m/s where the run pose starts to blend in ...
const RUN_HI := 5.5            ## ... and is full
## w146-world-hero (score_w145: "smoother gait"): the run and aim weights glide instead of snapping. The aim stance (knees 6 cm lower, hips back) came in and out in ONE frame
## at every FIRE press / release, and the run pose (chest 0.2 rad forward) vanished in one frame at every take-off at a run and came back in one frame at the landing.
## Now the aim weight eases in over AIM_IN s (out over AIM_OUT s) and the run weight follows the speed at most RUN_RATE per second (a jump fades it, the landing brings it back),
## both through a smoothstep, so no channel jumps between two frames. W146G_OLD=1: the wave 145 snap.
const AIM_IN := 0.2
const AIM_OUT := 0.26
const RUN_RATE := 3.2          ## blend units per second (0 -> 1 in about 0.3 s)

# --- channels (animated by the tree, read by apply_to)
var torso_pitch := 0.0         ## + bends the chest forward (radians)
var torso_twist := 0.0         ## + turns the chest left (radians, model y)
var torso_roll := 0.0          ## + rolls the chest (radians, model z)
var hips_y := 0.0              ## pelvis up (metres)
var hips_z := 0.0              ## pelvis back (metres, model +z is back)
var recoil := 0.0              ## 0..1 rifle kick (CharacterRig.recoil)
var flinch := 0.0              ## 0..1 hit snap (CharacterRig.flinch)
var arm_pump := 0.0            ## extra arm swing with the stride (CharacterRig.gait_arm)
var crouch := 0.0              ## metres lower on bent knees (CharacterRig.crouch)

var player: AnimationPlayer
var tree: AnimationTree
var shots := {}                ## one-shot name -> times fired (tests)
var aim_w := 0.0               ## w146: the gliding weights (before their smoothstep)
var run_w := 0.0
var _hit_side := 0.5


static func glide_old() -> bool:
	return OS.get_environment("W146G_OLD") == "1"


static func old() -> bool:
	return OS.get_environment("W144_OLD") == "1"


## W144_HITSCALE_OLD=1: every hit plays the full hit react whatever its strength (the builder's first version).
static func scale_old() -> bool:
	return OS.get_environment("W144_HITSCALE_OLD") == "1"


static func channels() -> Array[StringName]:
	return [&"torso_pitch", &"torso_twist", &"torso_roll", &"hips_y", &"hips_z", &"recoil", &"flinch", &"arm_pump", &"crouch"]


func _ready() -> void:
	if tree == null:
		build()


## Build the AnimationPlayer (the clip library) and the AnimationTree (the blend graph). Called once, by _ready or by the owner before it is in the tree.
func build() -> void:
	name = "HeroAnimTree"
	player = AnimationPlayer.new()
	player.name = "Clips"
	add_child(player)
	player.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	for k: String in CLIPS:
		lib.add_animation(StringName(k), _make_clip(k))
	player.add_animation_library(LIB, lib)
	var reset := AnimationLibrary.new()
	reset.add_animation(&"RESET", _make_clip("rest"))
	player.add_animation_library(&"", reset)
	tree = AnimationTree.new()
	tree.name = "Tree"
	add_child(tree)
	tree.root_node = NodePath("..")
	tree.anim_player = NodePath("../Clips")
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.tree_root = _graph()
	tree.active = true
	for shot: String in ["recoil", "hit", "vault"]:
		tree.set(StringName("parameters/add_%s/add_amount" % shot), 1.0)          # an Add2 adds nothing until its amount is set


## The blend graph: loco (BlendSpace1D rest..run) -> aim (Blend2) -> +recoil -> +hit -> +vault -> output.
func _graph() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 1.0
	loco.add_blend_point(_anim("rest"), 0.0)
	loco.add_blend_point(_anim("run"), 1.0)
	bt.add_node(&"loco", loco, Vector2(0, 0))
	bt.add_node(&"aim_pose", _anim("aim"), Vector2(0, 160))
	bt.add_node(&"aim", AnimationNodeBlend2.new(), Vector2(220, 0))
	bt.connect_node(&"aim", 0, &"loco")
	bt.connect_node(&"aim", 1, &"aim_pose")
	var last := &"aim"
	var x := 440.0
	for shot: String in ["recoil", "hit", "vault"]:
		var os := AnimationNodeOneShot.new()
		os.fadein_time = 0.03 if shot == "recoil" else 0.06
		os.fadeout_time = 0.08 if shot == "recoil" else 0.18
		bt.add_node(StringName(shot), os, Vector2(x, 200))
		bt.add_node(StringName(shot + "_rest"), _anim("rest"), Vector2(x - 200, 260))
		bt.connect_node(StringName(shot), 0, StringName(shot + "_rest"))
		if shot == "hit":
			var side := AnimationNodeBlend2.new()
			bt.add_node(&"hit_side", side, Vector2(x - 200, 360))
			bt.add_node(&"hit_l", _anim("hit_l"), Vector2(x - 400, 340))
			bt.add_node(&"hit_r", _anim("hit_r"), Vector2(x - 400, 420))
			bt.connect_node(&"hit_side", 0, &"hit_l")
			bt.connect_node(&"hit_side", 1, &"hit_r")
			bt.connect_node(&"hit", 1, &"hit_side")
		else:
			bt.add_node(StringName(shot + "_clip"), _anim(shot), Vector2(x - 200, 360))
			bt.connect_node(StringName(shot), 1, StringName(shot + "_clip"))
		var add := AnimationNodeAdd2.new()
		var an := StringName("add_" + shot)
		bt.add_node(an, add, Vector2(x + 200, 0))
		bt.connect_node(an, 0, last)
		bt.connect_node(an, 1, StringName(shot))
		last = an
		x += 440.0
	bt.connect_node(&"output", 0, last)
	return bt


func _anim(clip: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = StringName("%s/%s" % [LIB, clip]) if clip != "rest" else &"hero/rest"
	return a


## Clip keyframes: clip -> [length, loop, {channel: [[t, v], ...]}]. Unlisted channels hold 0.
const CLIPS := {
	"rest": [0.5, true, {}],
	"run": [0.6, true, {"torso_pitch": [[0.0, 0.2]], "arm_pump": [[0.0, 0.85]]}],          # no pelvis channels: the captured gait keeps the planted feet (test_hero_motion_hold)
	"aim": [0.5, true, {"crouch": [[0.0, 0.06]], "hips_z": [[0.0, 0.025]]}],     # legs and hips only: the chest stays where the aim solver put it, both hands stay on the grips (test_hero_motion_hold)
	"recoil": [0.32, false, {
		"recoil": [[0.0, 0.0], [0.035, 1.0], [0.12, 0.45], [0.32, 0.0]],
		"torso_pitch": [[0.0, 0.0], [0.04, -0.2], [0.14, -0.08], [0.32, 0.0]],
		"torso_twist": [[0.0, 0.0], [0.04, 0.08], [0.32, 0.0]],
		"hips_z": [[0.0, 0.0], [0.05, 0.05], [0.32, 0.0]]}],
	"hit_l": [0.6, false, {
		"flinch": [[0.0, 0.0], [0.07, 1.0], [0.25, 0.55], [0.6, 0.0]],
		"torso_pitch": [[0.0, 0.0], [0.08, -0.36], [0.26, -0.14], [0.6, 0.0]],
		"torso_twist": [[0.0, 0.0], [0.08, 0.34], [0.3, 0.12], [0.6, 0.0]],
		"torso_roll": [[0.0, 0.0], [0.08, -0.24], [0.3, -0.08], [0.6, 0.0]],
		"hips_y": [[0.0, 0.0], [0.12, -0.08], [0.3, -0.11], [0.6, 0.0]],
		"hips_z": [[0.0, 0.0], [0.1, 0.1], [0.6, 0.0]]}],
	"hit_r": [0.6, false, {
		"flinch": [[0.0, 0.0], [0.07, 1.0], [0.25, 0.55], [0.6, 0.0]],
		"torso_pitch": [[0.0, 0.0], [0.08, -0.36], [0.26, -0.14], [0.6, 0.0]],
		"torso_twist": [[0.0, 0.0], [0.08, -0.34], [0.3, -0.12], [0.6, 0.0]],
		"torso_roll": [[0.0, 0.0], [0.08, 0.24], [0.3, 0.08], [0.6, 0.0]],
		"hips_y": [[0.0, 0.0], [0.12, -0.08], [0.3, -0.11], [0.6, 0.0]],
		"hips_z": [[0.0, 0.0], [0.1, 0.1], [0.6, 0.0]]}],
	"vault": [0.5, false, {
		"torso_pitch": [[0.0, 0.0], [0.1, 0.55], [0.3, 0.4], [0.5, 0.0]],
		"torso_roll": [[0.0, 0.0], [0.12, 0.2], [0.32, 0.1], [0.5, 0.0]],
		"crouch": [[0.0, 0.0], [0.12, 0.2], [0.32, 0.12], [0.5, 0.0]],
		"hips_y": [[0.0, 0.0], [0.15, 0.06], [0.5, 0.0]],
		"arm_pump": [[0.0, 0.0], [0.1, 0.0], [0.5, 0.0]]}],
}


func _make_clip(clip: String) -> Animation:
	var spec: Array = CLIPS[clip]
	var a := Animation.new()
	a.length = float(spec[0])
	a.loop_mode = Animation.LOOP_LINEAR if bool(spec[1]) else Animation.LOOP_NONE
	var keys: Dictionary = spec[2]
	for ch: StringName in channels():
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(".:%s" % ch))
		a.value_track_set_update_mode(t, Animation.UPDATE_CONTINUOUS)
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC if clip != "recoil" else Animation.INTERPOLATION_LINEAR)
		var ks: Array = keys.get(String(ch), [[0.0, 0.0]])
		for kv: Array in ks:
			a.track_insert_key(t, float(kv[0]), float(kv[1]))
	return a


# --- inputs from the owner -------------------------------------------------------------------------------------------------------

## Fire a one-shot clip: &"recoil", &"hit" (side: -1 hit from the left .. +1 from the right), &"vault".
## `strength` scales the hit react (Player.damage: hp / 25, so a graze staggers less than a heavy hit; 1.0 and above = the full clip).
func fire(shot: StringName, side := 0.0, strength := 1.0) -> void:
	if tree == null:
		return
	if shot == &"hit":
		tree.set(&"parameters/add_hit/add_amount", 1.0 if scale_old() else clampf(strength, 0.3, 1.0))
		_hit_side = clampf(0.5 + 0.5 * side, 0.0, 1.0)
		tree.set(&"parameters/hit_side/blend_amount", _hit_side)
	tree.set(StringName("parameters/%s/request" % shot), AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	shots[shot] = int(shots.get(shot, 0)) + 1


## True while the one-shot plays.
func playing(shot: StringName) -> bool:
	return tree != null and bool(tree.get(StringName("parameters/%s/active" % shot)))


## Advance the tree by `dt` with the hero's ground speed (m/s) and aim state.
func step(dt: float, speed: float, grounded: bool, aiming: bool) -> void:
	if tree == null or dt <= 0.0:
		return
	var run_k := clampf((speed - RUN_LO) / (RUN_HI - RUN_LO), 0.0, 1.0) if grounded else 0.0
	if glide_old():
		tree.set(&"parameters/loco/blend_position", run_k)
		tree.set(&"parameters/aim/blend_amount", 1.0 if aiming else 0.0)
		tree.advance(dt)
		return
	run_w = move_toward(run_w, run_k, RUN_RATE * dt)
	aim_w = move_toward(aim_w, 1.0 if aiming else 0.0, dt / (AIM_IN if aiming else AIM_OUT))
	tree.set(&"parameters/loco/blend_position", smoothstep(0.0, 1.0, run_w))
	tree.set(&"parameters/aim/blend_amount", smoothstep(0.0, 1.0, aim_w))
	tree.advance(dt)


## Add the channels to the rig's inputs. Call once per posed frame, after Locomotion / HeroAnimPolish / HeroCast wrote theirs and before CharacterRig.apply().
func apply_to(rig: CharacterRig) -> void:
	rig.extra_torso += Vector3(-torso_pitch, torso_twist, torso_roll)
	rig.pose_hips += Vector3(0.0, hips_y, hips_z)
	rig.recoil = maxf(rig.recoil, recoil)
	rig.flinch = maxf(rig.flinch, flinch)
	rig.gait_arm = maxf(rig.gait_arm, arm_pump)
	rig.crouch += crouch
