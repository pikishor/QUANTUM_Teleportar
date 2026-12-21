extends RefCounted
## w146-world-hero (docs/sprint/score_w145.md, Animation 6: "the hero is stiff"; task: "smoother gait"). The real main scene as a phone (844x390), every action by a REAL finger
## (tests/w116_fingers.gd: InputEventScreenTouch / Drag). The hero's body-language weights (HeroAnimTree) snapped: the aim stance (knees 6 cm down, hips back) came in and went out
## in ONE frame at every FIRE press and release, and the run pose (chest 0.2 rad into the run) vanished in one frame at every take-off at a run and came back in one at the landing.
##  G1 aim in    a finger on FIRE: the aim weight needs >= 0.05 s of game time from its first move to 95 %, and no frame moves the stance's crouch by more than 40 % of its depth  [old fails]
##  G2 aim out   the finger lifted: the stance eases out over >= 0.05 s the same way                                                                                    [old fails]
##  G3 jump      the thumb pushed to the top (a run) and a finger on JUMP: across the take-off and the landing no frame moves the run weight by more than 0.35
##               (the chest's run lean by more than 0.07 rad), while the run pose still carries >= 0.8 of the blend at the run                                         [old fails]
##  G4 hips      the hip bone (skeleton, after CharacterRig.apply) never drops more than 3.0 cm between two frames while the stance comes in (the knees bend, they do not buckle)
## W146G_OLD=1: the wave 145 snap. Run: tools/test.sh tests/test_w146_gait_glide.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var p: Player
var b: PlayerBody
var at: HeroAnimTree


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	p = L.p
	b = p.body as PlayerBody
	await L.f(10)
	at = b.anim_tree if "anim_tree" in b else null
	if at == null or at.tree == null:
		TestLib.check(false, "the hero has no AnimationTree (wave 143 build)")
		await L.finish()
		return
	await L.tp(Vector3(12.5, 0.5, 40.0), 0.0)
	await L.f(20)
	await _aim()
	await L.tp(Vector3(12.5, 0.5, 80.0), 0.0)
	await L.f(20)
	await _jump()
	await L.finish()


func _hip_y() -> float:
	var r := b.rig
	var g := r.skeleton.global_transform * r.skeleton.get_bone_global_pose(r._idx[CharacterRig.HIPS]).origin
	return (b.global_transform.affine_inverse() * g).y


## Samples the aim weight (and the crouch, the hip) each frame for `n` frames: [rise time (s) from the first move to 95 % of the way, the largest one-frame crouch step,
## the largest one-frame hip drop, the final weight].
func _watch(n: int, rising: bool) -> Array:
	var t := 0.0
	var t_first := -1.0
	var t_95 := -1.0
	var w0 := float(at.tree.get(&"parameters/aim/blend_amount"))
	var cr_prev := at.crouch
	var hip_prev := _hip_y()
	var step_max := 0.0
	var drop_max := 0.0
	var w := w0
	for i in n:
		await L.f(1)
		t += h_dt()
		w = float(at.tree.get(&"parameters/aim/blend_amount"))
		var moved := absf(w - w0) > 0.002
		if moved and t_first < 0.0:
			t_first = t - h_dt()
		var done := w >= 0.95 if rising else w <= 0.05
		if done and t_95 < 0.0:
			t_95 = t
		step_max = maxf(step_max, absf(at.crouch - cr_prev))
		cr_prev = at.crouch
		var hy := _hip_y()
		drop_max = maxf(drop_max, hip_prev - hy)
		hip_prev = hy
	return [t_95 - t_first if t_first >= 0.0 and t_95 >= 0.0 else -1.0, step_max, drop_max, w]


func h_dt() -> float:
	return L.host.get_process_delta_time() * Engine.time_scale


func _aim() -> void:
	TestLib.check(L.fg.press(5, &"fire"), "G1 a finger holds FIRE (on the street FIRE is the aim)")
	var r: Array = await _watch(40, true)
	var depth := 0.06
	TestLib.check(float(r[0]) >= 0.05 and float(r[1]) <= 0.4 * depth and float(r[3]) >= 0.99,
		"G1 the aim stance eases in over %.3f s (>= 0.05), the largest one-frame crouch step is %.1f cm (<= %.1f), the weight ends at %.2f [old fails]" % [r[0], float(r[1]) * 100.0, 0.4 * depth * 100.0, r[3]])
	TestLib.check(float(r[2]) <= 0.03, "G4 the hip bone drops at most %.1f cm between two frames while the stance comes in (<= 3.0)" % (float(r[2]) * 100.0))
	L.fg.up(5)
	await L.f(1)
	var r2: Array = await _watch(70, false)                  # the aim holds 0.8 s after the last shot (PlayerBody._since_fire), then eases out
	TestLib.check(float(r2[0]) >= 0.05 and float(r2[1]) <= 0.4 * depth and float(r2[3]) <= 0.01,
		"G2 the finger lifted: the stance eases out over %.3f s (>= 0.05), largest one-frame crouch step %.1f cm, weight ends at %.2f [old fails]" % [r2[0], float(r2[1]) * 100.0, r2[3]])


func _jump() -> void:
	L.fg.stick(Vector2(0.0, -1.0))
	var best := 0.0
	for i in 70:
		await L.f(1)
		best = maxf(best, float(at.tree.get(&"parameters/loco/blend_position")))
	var w_prev := float(at.tree.get(&"parameters/loco/blend_position"))
	var p_prev := at.torso_pitch
	var step_max := 0.0
	var pitch_max := 0.0
	var air := false
	var landed := false
	var jumped := L.fg.press(6, &"jump")
	for i in 120:
		await L.f(1)
		if i == 6:
			L.fg.up(6)
		var w := float(at.tree.get(&"parameters/loco/blend_position"))
		step_max = maxf(step_max, absf(w - w_prev))
		pitch_max = maxf(pitch_max, absf(at.torso_pitch - p_prev))
		w_prev = w
		p_prev = at.torso_pitch
		if not p.is_on_floor():
			air = true
		elif air:
			landed = true
	L.fg.stick(Vector2.ZERO)
	await L.f(20)
	TestLib.check(jumped and air and landed, "G3 a finger on JUMP at a run: the hero leaves the ground and lands (air %s, landed %s)" % [air, landed])
	TestLib.check(best >= 0.8, "G3 at the run the run pose carries %.2f of the blend (>= 0.8)" % best)
	TestLib.check(step_max <= 0.35 and pitch_max <= 0.07,
		"G3 across the take-off and the landing the run weight moves at most %.2f per frame (<= 0.35) and the chest lean %.3f rad (<= 0.07) [old fails]" % [step_max, pitch_max])
