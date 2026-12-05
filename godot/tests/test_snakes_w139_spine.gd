extends RefCounted
## w139-snakes (docs/sprint/snakes_spec.md rows 1, 3, 4 and 3.7): THE FREE SNAKE'S BODY, render free (a floor, a kerb and the hero's SnakeSwarm; no main scene is needed for the
## numbers checked here; the finger checks are in test_snakes_w139_kit.gd and test_snakes_w139_gate.gd).
##   rows     at MED (28 bodies) and HIGH (44) every body decodes, with the shader's own divisor, as row == its index and strand 0 (before: body 17 was strand 1 of row 1: a green or
##            violet rope strand plaited 1 m off ANOTHER snake's path); a rope strand of the tendril pool still decodes as its row and its strand
##   mesh     a body costs no more triangles than before, and fewer on MED and HIGH
##   slither  a body crawls an L-shaped path over a 0.15 m kerb: every point stays within 0.25 m of the head's own track (before: the stick body cut the corner by over 1 m), every point
##            is on the ground (within 0.10 m of a ray, the 0.3 m at the kerb edge aside: the body drapes it), and on flat ground the body does not hop (before: abs(sin) bob)
##   gaits    a SHOCK snake sidewinds: its body lies more than 45 degrees off its heading
##   jaw      a strike opens the mouth (> 0.5), the CPU mirror of the head opens the jaw (> 0) and the value reaches the shader (texel 5 alpha of its row)
##   cpu      the full MED pool of crawling snakes costs SNAKECPU per tick (printed; the old body is measured in the same run for comparison)
##   drawn    a new snake is drawn out of its portal over 0.25 s (before: popped in whole), and unthreads with its own voice at the end of its life
## W139_OLD=1 = the old body (slither, gaits, jaw and drawn fail: 9 checks). The rows and the mesh have no switch: they fail with the stride 16 / the old TIERS put back
## (checked by hand, see docs/sprint/progress/w139-snakes.md). Run: tools/test.sh tests/test_snakes_w139_spine.gd
const TIMEOUT_SECONDS := 120
const KERB_Z := -4.0
const KERB_H := 0.15
var host: Node
var sw: SnakeSwarm
var _rq := PhysicsRayQueryParameters3D.new()


func _f(n: int) -> void:
	for i in n:
		await host.get_tree().physics_frame
		await host.get_tree().process_frame


func _box(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	host.add_child(sb)
	sb.global_position = pos


func _ground(p: Vector3) -> float:
	_rq.from = Vector3(p.x, p.y + 2.0, p.z)
	_rq.to = Vector3(p.x, p.y - 4.0, p.z)
	_rq.collision_mask = 1
	var r := sw.get_world_3d().direct_space_state.intersect_ray(_rq)
	return float((r["position"] as Vector3).y) if not r.is_empty() else -INF


## The divisor the shader uses to split INSTANCE_CUSTOM.x into row and strand (read from its source, so the check follows the real decode).
func _shader_stride() -> int:
	var src := FileAccess.get_file_as_string("res://assets/shaders/snake_tendril.gdshader")
	var re := RegEx.create_from_string("int strand = rowx / (\\d+);")
	var m := re.search(src)
	return int(m.get_string(1)) if m != null else -1


static func _decode(x: float, stride: int) -> Vector2i:
	var rx := int(x + 0.5)
	var st := rx / stride
	return Vector2i(rx - st * stride, st)


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 1e-8 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


func _track_dist(p: Vector3, trail: PackedVector3Array) -> float:
	var best := INF
	for i in range(1, trail.size()):
		best = minf(best, _seg_dist(p, trail[i - 1], trail[i]))
	return best


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	var old := OS.get_environment("W139_OLD") == "1"
	_box(Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0))                                       # the street (top at 0)
	_box(Vector3(0.0, KERB_H * 0.5, KERB_Z - 20.0), Vector3(80.0, KERB_H, 40.0))                   # a kerb from z = -4 on (top at 0.15)
	sw = SnakeSwarm.get_swarm(host)
	TestLib.check(sw != null, "the swarm exists")
	if sw == null:
		return
	Game.state = &"play"
	await _f(3)
	await _rows()
	await _slither(old)
	await _sidewind()
	await _jaw()
	await _drawn()
	_slow_frames()
	await _cpu()
	sw.clear()
	Game.quality = 1
	Game.quality_changed.emit(1)
	await _f(2)


func _rows() -> void:
	var stride := _shader_stride()
	TestLib.check(stride > 0 and stride == SnakeSwarm.STRAND_STRIDE, "the shader and the swarm split row and strand by the same number (%d / %d)" % [stride, SnakeSwarm.STRAND_STRIDE])
	var tris_old := [216, 480, 672]
	for tier in [0, 1, 2]:
		Game.quality = tier
		Game.quality_changed.emit(tier)
		await _f(2)
		sw.clear()
		var cap := sw.cap()
		for i in cap:
			sw.spawn(&"crawl", Vector3(float(i % 8) * 1.5 - 6.0, 0.1, float(i / 8) * 2.0), {"life": 30.0, "prio": 1, "len": 1.2})
		await _f(3)
		var bad := 0
		var first_bad := ""
		for r in cap:
			var c: Color = sw.last_custom[r]
			var d := _decode(c.r, stride)
			if d.x != r or d.y != 0:
				bad += 1
				if first_bad == "":
					first_bad = "body %d -> row %d strand %d" % [r, d.x, d.y]
		TestLib.check(cap == [16, 28, 44][tier] and sw.drawn == cap, "tier %d: the full pool of %d bodies is written (%d drawn)" % [tier, cap, sw.drawn])
		TestLib.check(bad == 0, "tier %d: every one of the %d bodies decodes as its own row, strand 0 (%d wrong: %s) [old fails on MED and HIGH]" % [tier, cap, bad, first_bad])
		var tris := int(sw._mm.mesh.get_faces().size() / 3)
		TestLib.check(tris <= int(tris_old[tier]) and (tier == 0 or tris < int(tris_old[tier])), "tier %d: a body is %d triangles (was %d) [old fails on MED and HIGH]" % [tier, tris, tris_old[tier]])
	sw.clear()
	var rs := _decode(float(7 + SnakeSwarm.STRAND_STRIDE * 3), stride)
	TestLib.check(rs == Vector2i(7, 3), "a rope strand (row 7, strand 3, as the tendril pool writes it) decodes as row 7 strand 3 (%s)" % str(rs))
	Game.quality = 1
	Game.quality_changed.emit(1)
	await _f(2)


func _slither(old: bool) -> void:
	sw.clear()
	var speed := 3.0
	var wps: Array[Vector3] = [Vector3(0.0, 0.0, -9.0), Vector3(30.0, 0.0, -9.0)]
	var st := {"w": 0}
	var b := sw.spawn(&"crawl", Vector3(0.0, 0.09, 4.0), {"life": 30.0, "prio": 3, "len": 2.4, "thick": 0.07, "heading": Vector3(0.0, 0.0, -1.0),
		"tick": func(bb: SnakeSwarm.Body, dt: float) -> bool:
			var w: Vector3 = wps[int(st["w"])]
			var rest := sw.crawl_to(bb, w, dt, speed)
			if rest < 4.5 and int(st["w"]) == 0:
				st["w"] = 1
			bb.lift = 0.0
			return true})
	TestLib.check(b != null, "a crawling snake spawns")
	if b == null:
		return
	var trail := PackedVector3Array()
	var worst_track := 0.0
	var worst_ground := 0.0
	var worst_ground_at := ""
	var flat_min := {}
	var flat_max := {}
	var frames := 0
	var t0 := Time.get_ticks_msec()
	while b.pos.x < 6.0 and frames < 900 and not b.dead:
		await _f(1)
		frames += 1
		trail.append(b.pos)
		if b.age < 1.0:
			continue
		var n := b.pts.size()
		for i in n - 1:
			var pt: Vector3 = b.pts[i]
			var dtr := _track_dist(pt, trail)
			if trail.size() > 4 and (b.age > 1.2):
				worst_track = maxf(worst_track, dtr)
			var gy := _ground(pt)
			if absf(pt.z - KERB_Z) > 0.3:
				var e := absf(pt.y - (gy + b.thick * 1.3))
				if e > worst_ground:
					worst_ground = e
					worst_ground_at = "pt %d at z %.2f y %.3f ground %.3f" % [i, pt.z, pt.y, gy]
			if b.pos.z > KERB_Z + 0.8 and pt.z > KERB_Z + 0.5:              # the flat stretch before the kerb
				flat_min[i] = minf(float(flat_min.get(i, INF)), pt.y - gy)
				flat_max[i] = maxf(float(flat_max.get(i, -INF)), pt.y - gy)
	var bob := 0.0
	for i: int in flat_min.keys():
		bob = maxf(bob, float(flat_max[i]) - float(flat_min[i]))
	print("SLITHER frames %d in %d ms, head at %s, track %.3f m, ground %.3f m (%s), bob %.3f m" % [frames, Time.get_ticks_msec() - t0, str(b.pos), worst_track, worst_ground, worst_ground_at, bob])
	TestLib.check(b.pos.x >= 6.0, "the snake crawled the L: down the street, over the kerb, round the corner (head at %s)" % str(b.pos))
	TestLib.check(worst_track <= 0.25, "every point of the body stays within 0.25 m of the head's own track, the corner too (worst %.2f m) [old fails]" % worst_track)
	TestLib.check(worst_ground <= 0.10, "every point lies on the ground, before and after the kerb (worst %.3f m: %s) [old fails]" % [worst_ground, worst_ground_at])
	TestLib.check(not flat_min.is_empty() and bob <= 0.02, "on flat ground the body does not hop (vertical play %.3f m) [old fails]" % bob)
	b.kill()
	await _f(2)


func _sidewind() -> void:
	sw.clear()
	var b := sw.spawn(&"crawl", Vector3(-10.0, 0.09, 10.0), {"life": 30.0, "prio": 3, "len": 2.0, "thick": 0.08, "pattern": 3, "heading": Vector3(1.0, 0.0, 0.0),
		"tick": func(bb: SnakeSwarm.Body, dt: float) -> bool:
			sw.crawl_to(bb, Vector3(30.0, 0.0, 10.0), dt, 3.0)
			bb.lift = 0.0
			return true})
	await _f(60)
	var n := b.pts.size()
	var axis: Vector3 = b.pts[0] - b.pts[n - 1]
	axis.y = 0.0
	var ang := rad_to_deg(axis.normalized().angle_to(-Vector3(b.heading.x, 0.0, b.heading.z).normalized())) if axis.length() > 0.1 else 0.0
	TestLib.check(b.gait == &"sidewind" and ang > 45.0, "a SHOCK snake sidewinds: its body lies %.0f degrees off its heading (gait %s) [old fails]" % [ang, b.gait])
	b.kill()
	await _f(2)


func _jaw() -> void:
	sw.clear()
	var b := sw.spawn(&"crawl", Vector3(-4.0, 0.09, 12.0), {"life": 30.0, "prio": 3, "len": 1.6, "heading": Vector3(1.0, 0.0, 0.0),
		"tick": func(bb: SnakeSwarm.Body, _dt: float) -> bool:
			bb.lift = 0.4                                                     # the strike: reared and lunging
			return true})
	await _f(20)
	var row := sw.bodies.find(b)
	var tex_mouth := sw._buf[row * SnakeSwarm.TEX_W * 4 + 23] if row >= 0 else -1.0
	var gap := SnakeSwarm.jaw_gap(b.mouth, b.thick)
	TestLib.check(b.mouth > 0.5, "the strike opens the mouth (%.2f) [old fails]" % b.mouth)
	TestLib.check(gap > 0.0, "the head's jaw is apart by %.3f m (the CPU mirror of the shader's head) [old fails]" % gap)
	TestLib.check(absf(tex_mouth - b.mouth) < 0.001, "the mouth reaches the shader (texel 5 alpha %.2f = %.2f)" % [tex_mouth, b.mouth])
	b.lift = 0.0
	b.tick = Callable()
	var flick := 0.0
	for i in 240:
		await _f(1)
		flick = maxf(flick, b.tongue)
	TestLib.check(b.mouth < 0.1 and flick > 0.5, "the mouth shuts after the strike and the forked tongue flicks at rest (peak %.2f) [old fails]" % flick)
	b.kill()
	await _f(2)


func _poly(b: SnakeSwarm.Body) -> float:
	var t := 0.0
	for i in range(1, b.pts.size()):
		t += (b.pts[i] as Vector3).distance_to(b.pts[i - 1])
	return t


## w139 checker (spec 3.1): a new snake is DRAWN OUT of its portal over SnakeSwarm.DRAW_OUT seconds (before: the whole body popped in on its first frame), and a snake that
## lived unthreads with its own voice (sn_unthread) when it goes.
func _drawn() -> void:
	sw.clear()
	var b := sw.spawn(&"crawl", Vector3(-4.0, 0.09, 14.0), {"life": 0.9, "prio": 3, "len": 2.0, "heading": Vector3(1.0, 0.0, 0.0)})
	for i in 6:                                                           # its first update (one tick: at most 0.1 s old)
		if b.age > 0.0:
			break
		await _f(1)
	var k0 := b.fade_k
	var l0 := _poly(b)
	TestLib.check(k0 < 0.6 and l0 < 2.0 * 0.6, "a new snake is drawn out of its portal, not popped in: one tick old it is %.0f %% out, %.2f m of its 2.0 m [old fails]" % [k0 * 100.0, l0])
	await _f(24)
	TestLib.check(b.fade_k >= 0.99 and _poly(b) > 2.0 * 0.8, "0.4 s later the whole body is out (%.0f %%, %.2f m)" % [b.fade_k * 100.0, _poly(b)])
	Sfx.muted = false
	var u0 := int(Sfx._started.get(&"sn_unthread", 0))
	for i in 90:
		if b.dead:
			break
		await _f(1)
	await _f(2)
	Sfx.muted = true
	var u1 := int(Sfx._started.get(&"sn_unthread", 0))
	TestLib.check(b.dead and u1 > u0, "at the end of its life it unthreads with its own voice (sn_unthread played %d) [old fails]" % (u1 - u0))


## w139 checker: the ground on SLOW FRAMES. Twelve snakes cross the kerb with the swarm stepped by hand at 0.1 s a tick (10 frames a second: the longest tick the swarm takes), the random
## numbers fixed. Before the fix the ground ray was on a timer only, so on slow frames it came every 0.6 m: a head ran up to 0.3 m past the kerb edge at the street's height and the body
## after it sank into the kerb for another 0.3 m (seen as a failure of the slither check on a loaded machine); now the ray is counted in metres crawled.
func _slow_frames() -> void:
	sw.clear()
	sw._rng.seed = 139
	var list: Array = []
	for i in 12:
		list.append(sw.spawn(&"crawl", Vector3(-11.0 + 2.0 * float(i), 0.09, 2.0 + 0.05 * float(i)), {"life": 30.0, "prio": 3, "len": 2.4, "thick": 0.07, "heading": Vector3(0.0, 0.0, -1.0),
			"tick": func(bb: SnakeSwarm.Body, dt: float) -> bool:
				sw.crawl_to(bb, Vector3(bb.pos.x, 0.0, -14.0), dt, 3.0)
				bb.lift = 0.0
				return true}))
	var worst := 0.0
	var at := ""
	for k in 50:
		sw._step(0.1)
		if k < 5:
			continue                                                    # drawn out of the portal first
		for b: SnakeSwarm.Body in list:
			if b == null or b.dead:
				continue
			for i in b.pts.size():
				var pt: Vector3 = b.pts[i]
				if absf(pt.z - KERB_Z) <= 0.3:
					continue
				var e := absf(pt.y - (_ground(pt) + b.thick * 1.3))
				if e > worst:
					worst = e
					at = "tick %d pt %d at z %.2f y %.3f" % [k, i, pt.z, pt.y]
	TestLib.check(worst <= 0.10, "on slow frames (0.1 s a tick) every point of 12 snakes over the kerb lies on the ground (worst %.3f m: %s) [the timer-only ground ray fails]" % [worst, at])
	sw._rng.randomize()
	sw.clear()


func _cpu() -> void:
	sw.clear()
	Game.quality = 1
	Game.quality_changed.emit(1)
	await _f(2)
	var res := {}
	for mode in [true, false]:
		SnakeSwarm.w139 = mode
		sw.clear()
		for i in sw.cap():
			var x := float(i % 7) * 3.0 - 9.0
			var z := float(i / 7) * 3.0 - 6.0
			sw.spawn(&"crawl", Vector3(x, 0.09, z), {"life": 30.0, "prio": 1, "len": 1.6, "heading": Vector3(1.0, 0.0, 0.0),
				"tick": func(bb: SnakeSwarm.Body, dt: float) -> bool:
					sw.crawl_to(bb, bb.pos + Vector3(6.0, 0.0, 1.0), dt, 4.0)
					return true})
		await _f(30)
		var t0 := Time.get_ticks_usec()
		for k in 60:
			sw._step(1.0 / 60.0)
		res[mode] = float(Time.get_ticks_usec() - t0) / 60.0
	SnakeSwarm.w139 = OS.get_environment("W139_OLD") != "1"
	sw.clear()
	print("SNAKECPU MED pool %d bodies: spine %.0f us a tick, old stick body %.0f us a tick" % [sw.cap(), res[true], res[false]])
	TestLib.check(res[true] > 0.0, "SNAKECPU measured: %.0f us a tick for the full MED pool (old body %.0f us)" % [res[true], res[false]])
