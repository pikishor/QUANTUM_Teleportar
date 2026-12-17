extends RefCounted
## w144-hero-city (docs/sprint/score_w143.md, Animation 4: "the hero is one stiff pose ... no recoil / hit-react shown"). The real main scene as a phone (844x390),
## every action by a REAL finger (tests/w116_fingers.gd: InputEventScreenTouch / Drag) except the hit, which is real damage through Player.damage (a foe's shot).
## The hero's body language is an AnimationTree (scripts/characters/hero_anim_tree.gd) blended over the captured gait and the rig.
##  #1 tree       the hero carries an AnimationTree with the run, aim, recoil, hit_l, hit_r and vault clips, a BlendSpace1D, a Blend2, three OneShots   [old fails: no tree]
##  #2 recoil     a finger on FIRE: every shot fires the recoil clip; each kick throws the head back >= 6 cm (W143: about 2 cm)                         [old fails]
##  #3 hit react  a 30 hp hit from the hero's right: the hit clip plays, the head is knocked >= 9 cm and to the LEFT (away from the hit)            [old fails]
##  #4 run        the left thumb pushed to the top: at a run the run clip carries >= 0.8 of the blend, the chest leans forward >= 0.15 rad more than
##                standing and the arms pump with the stride (gait_arm >= 0.8)                                                                       [old fails]
##  #5 aim        a finger on FIRE (the street aim, auto-aim): the aim clip blends in fully and braces the stance (soft knees)                         [old fails]
##  #6 vault      a 0.9 m wall ahead, the thumb forward and a finger on JUMP: the hero vaults it, the vault clip plays and the chest dives >= 0.3 rad [old fails]
## W144_OLD=1: the wave 143 hero (no tree). Run: tools/test.sh tests/test_w144_hero_anim.gd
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
	_tree()
	if at == null:
		TestLib.check(false, "[#2..#6] skipped: the hero has no AnimationTree [old fails]")
		await L.finish()
		return
	var spot := Vector3(12.5, 0.5, 40.0)
	await L.tp(spot, 0.0)
	await _recoil()
	await L.tp(spot, 0.0)
	await _hit()
	await L.tp(spot, 0.0)
	await _aim()
	await L.tp(Vector3(12.5, 0.5, 80.0), 0.0)
	await _run()
	await _vault()
	await L.finish()


## The head in the body's own frame (x right, y up, -z forward: the frame of PlayerBody, whatever way the model faces in its skeleton).
func _head() -> Vector3:
	var r := b.rig
	var g := r.skeleton.global_transform * r.skeleton.get_bone_global_pose(r._idx[CharacterRig.HEAD]).origin
	return b.global_transform.affine_inverse() * g


# --- #1 ---------------------------------------------------------------------------------------------------------------------------

func _tree() -> void:
	at = b.anim_tree if "anim_tree" in b else null
	TestLib.check(at != null and at.tree != null and at.tree.active, "[#1] the hero carries an active AnimationTree [old fails]")
	if at == null:
		return
	var lib := at.player.get_animation_library(HeroAnimTree.LIB)
	var names := []
	for n in ["run", "aim", "recoil", "hit_l", "hit_r", "vault"]:
		if lib != null and lib.has_animation(StringName(n)) and lib.get_animation(StringName(n)).get_track_count() > 0:
			names.append(n)
	TestLib.check(names.size() == 6, "[#1] the clip library holds run, aim, recoil, hit_l, hit_r, vault (%s)" % [names])
	var bt := at.tree.tree_root as AnimationNodeBlendTree
	var ok: bool = bt != null and bt.get_node(&"loco") is AnimationNodeBlendSpace1D and bt.get_node(&"aim") is AnimationNodeBlend2 \
			and bt.get_node(&"recoil") is AnimationNodeOneShot and bt.get_node(&"hit") is AnimationNodeOneShot and bt.get_node(&"vault") is AnimationNodeOneShot
	TestLib.check(ok, "[#1] the graph blends a BlendSpace1D (rest..run), a Blend2 (aim) and three OneShots (recoil, hit, vault)")


# --- #2 ---------------------------------------------------------------------------------------------------------------------------

func _recoil() -> void:
	await L.f(20)
	var n0 := int(at.shots.get(&"recoil", 0))
	TestLib.check(L.fg.press(5, &"fire"), "[#2] a finger holds FIRE")
	var zs := PackedFloat32Array()
	var ks := PackedFloat32Array()
	for i in 45:
		await L.f(1)
		if i >= 12:                                   # the fire stance has settled: what moves now is the kick of each shot
			zs.append(_head().z)
			ks.append(b.rig.recoil)
	L.fg.up(5)
	await L.f(4)
	var n := int(at.shots.get(&"recoil", 0)) - n0
	var lo := INF
	var hi := -INF
	var z_kick := 0.0
	var z_calm := 0.0
	var k_hi := -1.0
	var k_lo := 99.0
	for i in zs.size():
		lo = minf(lo, zs[i])
		hi = maxf(hi, zs[i])
		if ks[i] > k_hi:
			k_hi = ks[i]
			z_kick = zs[i]
		if ks[i] < k_lo:
			k_lo = ks[i]
			z_calm = zs[i]
	TestLib.check(n >= 3, "[#2] FIRE by finger plays the recoil clip on the shots (%d clips)" % n)
	TestLib.check(hi - lo >= 0.06, "[#2] each shot throws the head %.1f cm (>= 6 cm; W143 about 2 cm) [old fails]" % ((hi - lo) * 100.0))
	TestLib.check(z_kick - z_calm > 0.03, "[#2] ... backward, away from the gun (+z body frame %.1f cm at the kick)" % ((z_kick - z_calm) * 100.0))


# --- #3 ---------------------------------------------------------------------------------------------------------------------------

func _hit() -> void:
	await L.f(30)
	var h0 := _head()
	var n0 := int(at.shots.get(&"hit", 0))
	var yw := b.rotation.y
	var right := Vector3(cos(yw), 0.0, -sin(yw))
	TestMode.god = false
	p.hp = maxf(p.hp, 200.0)
	p.damage(30.0, p.global_position + right * 8.0 + Vector3.UP)
	TestMode.god = true
	var peak := 0.0
	var side := 0.0
	for i in 24:
		await L.f(1)
		var d := _head() - h0
		if d.length() > peak:
			peak = d.length()
			side = d.x
	TestLib.check(int(at.shots.get(&"hit", 0)) > n0, "[#3] the hit plays the hit-react clip")
	TestLib.check(peak >= 0.09, "[#3] the hit knocks the head %.1f cm (>= 9 cm) [old fails]" % (peak * 100.0))
	TestLib.check(side < -0.02, "[#3] ... away from the hit, to the hero's left (x %.1f cm)" % (side * 100.0))
	# checker: a graze must not stagger him like a heavy hit (the clip scales with the hit's strength)
	await L.f(50)
	var g0 := _head()
	TestMode.god = false
	p.damage(5.0, p.global_position + right * 8.0 + Vector3.UP)
	TestMode.god = true
	var graze := 0.0
	for i in 24:
		await L.f(1)
		graze = maxf(graze, (_head() - g0).length())
	TestLib.check(graze >= 0.02 and graze <= peak * 0.5, "[#3] a 5 hp graze knocks the head %.1f cm: seen, but under half the 30 hp hit (%.1f cm) [W144_HITSCALE_OLD=1 fails]" % [graze * 100.0, peak * 100.0])


# --- #4 ---------------------------------------------------------------------------------------------------------------------------

func _run() -> void:
	await L.f(20)
	var stand := at.torso_pitch
	L.fg.stick(Vector2(0.0, -1.0))
	var best := 0.0
	var pitch := 0.0
	var arm := 0.0
	var spd := 0.0
	for i in 90:
		await L.f(1)
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		spd = maxf(spd, v)
		var w := float(at.tree.get(&"parameters/loco/blend_position"))
		if w > best:
			best = w
		pitch = maxf(pitch, at.torso_pitch - stand)
		arm = maxf(arm, b.rig.gait_arm)
	L.fg.stick(Vector2.ZERO)
	await L.f(20)
	TestLib.check(best >= 0.8, "[#4] at a run (%.1f m/s) the run clip carries %.2f of the blend (>= 0.8) [old fails]" % [spd, best])
	TestLib.check(pitch >= 0.15, "[#4] the chest leans %.2f rad further into the run than standing (>= 0.15)" % pitch)
	TestLib.check(arm >= 0.8, "[#4] the arms pump with the stride (gait_arm %.2f >= 0.8)" % arm)


# --- #5 ---------------------------------------------------------------------------------------------------------------------------

func _aim() -> void:
	await L.f(10)
	TestLib.check(L.fg.press(5, &"fire"), "[#5] a finger holds FIRE (on the street FIRE is the aim: auto-aim, wave 119)")
	await L.f(30)
	var w := float(at.tree.get(&"parameters/aim/blend_amount"))
	var cr := at.crouch
	L.fg.up(5)
	await L.f(10)
	TestLib.check(w >= 0.99 and cr >= 0.05, "[#5] the aim clip blends in (%.2f) and braces the stance on soft knees (%.2f m) [old fails]" % [w, cr])


# --- #6 ---------------------------------------------------------------------------------------------------------------------------

func _vault() -> void:
	await L.tp(Vector3(12.5, 0.5, 80.0), 0.0)
	var fwd := Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	var wall := StaticBody3D.new()
	wall.collision_layer = Game.L_WORLD
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.9, 0.4)
	cs.shape = bx
	wall.add_child(cs)
	Game.world.add_child(wall)
	var foot := p.global_position
	wall.global_position = Vector3(foot.x, foot.y + 0.45, foot.z) + fwd * 1.3
	wall.rotation.y = p.yaw
	await L.f(4)
	var c0 := p.traversal.count
	var n0 := int(at.shots.get(&"vault", 0))
	L.fg.stick(Vector2(0.0, -0.8))
	await L.f(3)
	var pitch := 0.0
	var jumped := L.fg.press(6, &"jump")
	for i in 40:
		await L.f(1)
		pitch = maxf(pitch, at.torso_pitch)
	L.fg.up(6)
	L.fg.stick(Vector2.ZERO)
	TestLib.check(jumped, "[#6] a finger presses JUMP")
	TestLib.check(p.traversal.count > c0 and p.traversal.last_kind == Traversal.Kind.VAULT, "[#6] the hero vaults the 0.9 m wall")
	TestLib.check(int(at.shots.get(&"vault", 0)) > n0, "[#6] the vault clip plays [old fails]")
	TestLib.check(pitch >= 0.3, "[#6] the chest dives %.2f rad over the wall (>= 0.3)" % pitch)
	wall.queue_free()
