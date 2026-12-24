extends RefCounted
## w147-models-anim (score_w146.md: "the leg cycle is unchanged", feet that skate): the hero's planted feet stand still on the street. The real main scene as a phone (844x390), moved by a REAL
## left thumb (tests/w116_fingers.gd), measured on the posed skeleton in the world: a sole point (heel, ball, toe tip) that is on the floor in two consecutive frames must not have moved.
##  F1 walk      thumb a quarter out        F2 the gap     the speeds between the captured walk and jog
##  F3 run       thumb pushed out           F4 sprint      thumb at the rim (auto-sprint) or SPRINT
##  F5 start, stop and turns: the thumb goes out, round and up again: the feet hold there too, and the settle steps bring them home
## slide = the metres the carrying point travels over the ground, per metre the body travels (F1-F4), or in total per stop (F5). [old fails] = W147_OLD=1 (the lock off) fails the check.
## Run: tools/test.sh tests/test_w147_hero_feet.gd        W147_OLD=1 tools/test.sh tests/test_w147_hero_feet.gd
const TIMEOUT_SECONDS := 200
const Lib := preload("res://tests/w120_reach_lib.gd")
const ON_Y := 0.022

var L: Lib
var p: Player
var b: PlayerBody
var qa: LocoQA
var _prev: Array = []
var _low: Array[int] = [0, 0]
var slide := 0.0
var travel := 0.0
var held := 0
var frames := 0
var sp_sum := 0.0
var worst := 0.0
var lift := [0.0, 0.0]
var _last := Vector3.ZERO


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	p = L.p
	b = p.body as PlayerBody
	await L.f(10)
	qa = LocoQA.new(b.rig, b.loco)
	for k in 2:
		var fp: Array = qa.foot_points(k)
		print("  standing: ankle %.1f deg, ball over heel %.3f m, toe over heel %.3f, heel-ball %.3f" % [ankle(k), fp[1].y - fp[0].y, fp[2].y - fp[0].y, (fp[1] - fp[0]).length()])
	var from := _open_street()
	var res := {}
	# w148: one physics tick per sampled frame. A slow machine ran several ticks between two samples, so a sprinter's 2 to 3 tick contacts fell between them and F4 counted 5 to 11
	# foot-frames (score_w147: "failed once, passed on a rerun"). The game then runs slower, not coarser: every limit below is unchanged.
	var steps_was := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1
	for g: Array in [["F1 walk", 0.32, 1.0, 2.4], ["F2 brisk walk", 0.55, 2.4, 4.4], ["F3 run", 0.85, 4.4, 7.0], ["F4 sprint", 1.0, 7.0, 13.0]]:
		if g[0] == "F4 sprint":
			from = await _sprint_lane(from)
		await L.tp(from, 0.0)
		L.fg.stick(Vector2(0.0, -float(g[1])))
		if g[0] == "F4 sprint" and L.fg.button(&"sprint") != Vector2.INF:
			L.fg.press(5, &"sprint")
		await L.f(45)
		_begin()
		_on_y = 0.035 if g[0] == "F4 sprint" else ON_Y              # a sprinter lands on the ball of the foot: his contacts are 1 to 3.5 cm high on the clip
		for i in {"F3 run": 150, "F4 sprint": 95}.get(g[0], 90):
			await L.f(1)
			_sample()
		print("  at ", p.global_position, " state ", b.polish.state if b.polish != null else &"", " floor ", p.is_on_floor(), " hp ", p.health if "health" in p else -1, " col ", p.get_last_slide_collision().get_collider() if p.get_last_slide_collision() != null else null, " worst: ", _worst_at)
		L.fg.up_all()
		var v := sp_sum / maxf(frames, 1)
		var per := slide / maxf(travel, 0.01) * 100.0
		res[g[0]] = per
		_bends.sort()
		print("  ankle ", g[0], " min %.1f  2%%: %.1f  10%%: %.1f deg" % [_bends[0], _bends[_bends.size() / 50], _bends[_bends.size() / 10]])
		TestLib.check(v > float(g[2]) and v < float(g[3]) and held > (25 if g[0] != "F4 sprint" else 14), "%s: the thumb moves the hero at %.1f m/s, a foot carried him in %d foot-frames, swing height %.2f m" % [g[0], v, held, maxf(lift[0], lift[1])])
		TestLib.check(per <= 2.5, "%s: a planted sole slides %.2f cm per metre walked (<= 2.5), worst frame %.1f mm [old fails]" % [g[0], per, worst * 1000.0])
		var least: float = {"F1 walk": 86.0, "F2 brisk walk": 65.0, "F3 run": 82.0, "F4 sprint": 86.0}[g[0]]          # the wave 146 legs: 96, 70, 86, 91; the lock without its limit: 78, 67, 77, 63
		TestLib.check(_bends[_bends.size() / 50] >= least, "%s: the ankle bends to %.0f deg at the most (>= %.0f: below that the boot's shaft comes out behind the shin)" % [g[0], _bends[_bends.size() / 50], least])
		TestLib.check(minf(lift[0], lift[1]) > 0.05, "%s: both feet leave the floor (%.2f / %.2f m)" % [g[0], lift[0], lift[1]])
	# start, stop, turn
	await L.tp(from, 0.0)
	await L.f(60)                                              # out of the sprint before: he stands
	_begin()
	_on_y = ON_Y
	for leg in 3:
		L.fg.stick(Vector2(0.0, -0.6))
		for i in 25:
			await L.f(1)
			_sample()
			_trace(leg, i)
		L.fg.up_all()
		for i in 45:
			await L.f(1)
			_sample()
			_trace(leg, 100 + i)
	await L.f(50)                                              # the settle steps: one foot after the other
	print("  F5 worst: %.1f mm %s" % [worst * 1000.0, _worst_at])
	TestLib.check(slide / 3.0 <= 0.05, "F5 three starts and stops: %.1f cm of slide per start and stop (<= 5.0) [old fails]" % (slide / 3.0 * 100.0))
	if b.get("foot_lock") != null:
		var fl: HeroFootLock = b.foot_lock
		TestLib.check(fl.off[0].length() < 0.05 and fl.off[1].length() < 0.05, "F5 standing again, both feet are back on their spots (%.1f / %.1f cm), %d settle steps" % [fl.off[0].length() * 100.0, fl.off[1].length() * 100.0, fl.steps])
	print("W147 FEET slide cm/m: ", res)
	Engine.max_physics_steps_per_frame = steps_was
	await L.finish()


## A start with 45 m of free ground straight ahead (-Z): the hero's own body swept over the street (props differ per seed; a hero who runs into a tree is not a gait).
func _open_street() -> Vector3:
	for x: float in [12.5, 11.5, 3.0, -3.0, 5.0, -5.0, -12.5]:
		for z: float in [80.0, 60.0, 110.0, 140.0, 20.0, -40.0, -80.0]:
			var at := Vector3(x, 0.5, z)
			var clear := true
			for y: float in [0.25, 0.6]:
				clear = clear and not p.test_move(Transform3D(p.global_transform.basis, Vector3(x, y, z)), Vector3(0.0, 0.0, -45.0))
			if clear:
				print("  open street from ", at)
				return at
	TestLib.check(false, "an open street of 45 m near the spawn")
	return Vector3(12.5, 0.5, 80.0)


## The same for the sprint, swept again once the street round the start is really there: the props stream in with the player, and the first sweep missed one that stopped him after 26 m.
func _sprint_lane(first: Vector3) -> Vector3:
	for at: Vector3 in [first, Vector3(12.5, 0.5, 140.0), Vector3(3.0, 0.5, 140.0), Vector3(-3.0, 0.5, 140.0), Vector3(3.0, 0.5, 80.0), Vector3(-3.0, 0.5, 80.0), Vector3(5.0, 0.5, 110.0), Vector3(-5.0, 0.5, 110.0), Vector3(-12.5, 0.5, 80.0)]:
		await L.tp(at + Vector3(0.0, 0.0, -20.0), 0.0)
		await L.f(20)
		await L.tp(at, 0.0)
		await L.f(20)
		var clear := true
		for y: float in [0.05, 0.25, 0.6]:
			for x: float in [-0.25, 0.0, 0.25]:
				clear = clear and not p.test_move(Transform3D(p.global_transform.basis, Vector3(at.x + x, y, at.z)), Vector3(0.0, 0.0, -30.0))
		if clear:
			print("  sprint lane from ", at)
			return at
	TestLib.check(false, "a free sprint lane of 30 m")
	return first


func _begin() -> void:
	_prev = []
	_bends = []
	slide = 0.0
	travel = 0.0
	held = 0
	frames = 0
	sp_sum = 0.0
	worst = 0.0
	lift = [0.0, 0.0]
	_last = b.global_position


## The angle between shin and foot of leg `k` (deg): small = the shin leans far over the foot.
func ankle(k: int) -> float:
	var sk := b.rig.skeleton
	var f := sk.get_bone_global_pose(b.rig._idx[CharacterRig.FOOT_L if k == 0 else CharacterRig.FOOT_R]).origin
	var knee := sk.get_bone_global_pose(b.rig._idx[CharacterRig.SHIN_L if k == 0 else CharacterRig.SHIN_R]).origin
	return rad_to_deg((sk.get_bone_global_pose(sk.find_bone("ball_l" if k == 0 else "ball_r")).origin - f).angle_to(knee - f))


func _sample() -> void:
	for k in 2:
		_bends.append(ankle(k))
	var fy := b.global_position.y
	var now := [qa.foot_points(0), qa.foot_points(1)]
	var step := Vector2(b.global_position.x - _last.x, b.global_position.z - _last.z).length()
	_last = b.global_position
	frames += 1
	sp_sum += Vector2(p.velocity.x, p.velocity.z).length()
	travel += step
	for k in 2:
		var pts: Array = now[k]
		var low := 0
		for j in 3:
			if pts[j].y < pts[low].y:
				low = j
		lift[k] = maxf(lift[k], pts[low].y - fy)
		if not _prev.is_empty():
			var was: Array = _prev[k]
			if pts[low].y - fy < _on_y and was[low].y - _py < _on_y:
				var d := Vector2(pts[low].x - was[low].x, pts[low].z - was[low].z).length()
				slide += d
				if d > 0.012 and OS.get_environment("W147_TRACE") == "3":
					print("  D frame %d foot %d low %d %.1f mm v %.2f held %s off %s step %s ankle %.0f y %.3f" % [frames, k, low, d * 1000.0, loco_v(), b.foot_lock.held, b.foot_lock.off, b.foot_lock._step, ankle(k), pts[low].y - fy])
				if d > worst:
					_worst_at = "frame %d foot %d %s -> %s body %s v %.2f held %s off %s" % [frames, k, was[low], pts[low], b.global_position, loco_v(), b.foot_lock.held if b.foot_lock != null else [], b.foot_lock.off if b.foot_lock != null else []]
				worst = maxf(worst, d)
				held += 1
	if OS.get_environment("W147_TRACE") == "2":
		print("  S v %.1f low %.3f %.3f held %.2f %.2f dt %.4f" % [loco_v(), minf(minf(now[0][0].y, now[0][1].y), now[0][2].y) - fy, minf(minf(now[1][0].y, now[1][1].y), now[1][2].y) - fy, b.foot_lock.held[0], b.foot_lock.held[1], step])
	_prev = now
	_py = fy


var _py := 0.0
var _bends: Array[float] = []
var _on_y := ON_Y
var _worst_at := ""


## W147_TRACE=1: every frame of the first start and stop.
func _trace(leg: int, i: int) -> void:
	if leg < 0 or OS.get_environment("W147_TRACE") != "1":
		return
	var fl: HeroFootLock = b.foot_lock
	print("  T%d v %.2f slide %.3f held %.2f %.2f off %.3f %.3f y %.3f %.3f step %.2f %.2f w idle %.2f walk %.2f jog %.2f" % [i, b.loco.speed, slide, fl.held[0], fl.held[1], fl.off[0].length(), fl.off[1].length(),
			minf(qa.foot_points(0)[0].y, qa.foot_points(0)[2].y), minf(qa.foot_points(1)[0].y, qa.foot_points(1)[2].y), fl._step[0], fl._step[1], b.clips._w[&"idle"] + b.clips._w[&"ready"], b.clips._w[&"walk"], b.clips._w[&"jog"]])


func loco_v() -> float:
	return b.loco.speed
