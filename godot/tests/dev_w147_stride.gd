extends RefCounted
## w147-models-anim: measures HeroClips.GAP_STRIDE. The posed hero of the real scene, legs only, no motion: for every walk / jog mix the travel of the point that carries the foot (heel, ball,
## toe tip) under the body while it is on the floor, per cycle; that is the distance the body has to go in one cycle for the foot to stand still.
## Run: tools/test.sh tests/dev_w147_stride.gd   (prints the table; not a check)
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")


func run(h: Node) -> void:
	var L := Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	await L.tp(Vector3(12.5, 0.5, 80.0), 0.0)
	var b := L.p.body as PlayerBody
	L.p.process_mode = Node.PROCESS_MODE_DISABLED
	var c := b.clips
	var qa := LocoQA.new(b.rig, b.loco)
	var inv := b.global_transform.affine_inverse()
	b.loco.vel = Vector2(0.0, 3.0)
	b.loco.speed = 3.0
	var rows: Array = []
	for m in 11:
		var j := float(m) / 10.0
		for key in c._w:
			c._w[key] = 0.0
		c._w[&"walk"] = 1.0 - j
		c._w[&"jog"] = j
		var pts: Array = []
		var floor_y := 9.0
		for f in 97:
			c.phase = fposmod(float(f) / 96.0, 1.0)
			c.update(0.0, b.loco, 0.0, true, 0.0, 1.0, false)
			b.rig.apply()
			var fr: Array = []
			for k in 2:
				for q: Vector3 in qa.foot_points(k):
					var v := inv * q
					fr.append(v)
					floor_y = minf(floor_y, v.y)
			pts.append(fr)
		var way := 0.0
		var n := 0
		for f in 96:
			for k in 2:
				var low := k * 3
				for x in range(k * 3, k * 3 + 3):
					if pts[f][x].y < pts[f][low].y:
						low = x
				if pts[f][low].y < floor_y + 0.03 and pts[f + 1][low].y < floor_y + 0.03:
					way += (pts[f + 1][low] as Vector3).z - (pts[f][low] as Vector3).z
					n += 1
		var st := way / maxf(n, 1) * 96.0
		var mean := (1.0 - j) * HeroClips.stride_of(&"walk") + j * HeroClips.stride_of(&"jog")
		rows.append(snappedf(st / mean, 0.001))
		print("  jog share %.1f: stride %.3f m, weighted mean %.3f, ratio %.3f, a foot is down %.0f %% of the cycle, floor %.3f" % [j, st, mean, st / mean, float(n) / 192.0 * 100.0, floor_y])
	print("GAP_STRIDE ", rows)
	TestLib.check(rows.size() == 11, "eleven mixes measured")
	L.p.process_mode = Node.PROCESS_MODE_INHERIT
	await L.finish()
