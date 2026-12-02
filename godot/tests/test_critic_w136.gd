extends RefCounted
## w136-critic fix 1: RIVER WATER IN THE AIR. The bowl round HIGH TARN (WaterLayout.carve: "a lake only digs") dug up to 24 m under the head of the HIGHLINE RIVER, so its water strip
## hung in the air over the slope (frames docs/sprint/review_w136/critic_tarn_*.jpg) and the river said "water" 21 m above the ground: a hero who walked in was lifted up into the air by the
## swim spring. The w136-world bank widening then made it worse: where no wet bank was found within the cap (a perched stretch, the head of a fall) the strip still widened to the cap
## (2.6 x half width + 2 m) and hung over the falling ground.
## Fix: the lake bowl never digs under a river's own bed and banks (outside the lake's water); a strip side with no bank found keeps the old 1.12 x half width (WorldLookW136.bank_widths).
## Checks (the real main scene as a phone: Game.force_touch, reward cards on; the hero moves only by the left thumb on the stick, InputEventScreenTouch / Drag):
##   1. along every river the ground under the middle of the water is at most depth + 3.5 m below the surface (old: HIGHLINE points up to 23.7 m; the 3.5 m allow the stepped
##      pools under a waterfall and a road bench beside the HIGHLINE that dig 3-4 m: an open item of the review, not this fix)
##   2. every side of the river strip that is WIDER than the old 1.12 x half width ends on its wet bank (the ground there at most 1 m under the water)
##   3. a hero who walks by finger into the HIGHLINE RIVER below its head stays within depth + 1.5 m of the ground (old: carried up into the air by the swim)
## W136CR_OLD=1 = the old carve and widths: FAIL. Run: tools/test.sh tests/test_critic_w136.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")


func run(h: Node) -> void:
	var L := Lib.new()
	await L.start(h)
	WaterLayout.ensure()
	# 1. the water's middle over its own bed
	var hang := 0
	var worst := 0.0
	var where := ""
	for rp: Dictionary in WaterLayout.paths:
		var pos: PackedVector2Array = rp["pos"]
		for i in pos.size():
			var gap: float = float(rp["surface"][i]) - TerrainHeight.height_at(pos[i].x, pos[i].y)
			if gap > float(rp["depth"][i]) + 3.5:
				hang += 1
				print("  hang %s %d at %.0f,%.0f gap %.1f pre %.1f" % [rp["name"], i, pos[i].x, pos[i].y, gap, float(rp["surface"][i]) - TerrainHeight.height_pre(pos[i].x, pos[i].y)])
				if gap > worst:
					worst = gap
					where = "%s point %d" % [rp["name"], i]
	TestLib.check(hang == 0, "every river runs on its own bed: %d path points float more than depth + 3.5 m over the ground (worst %.1f m at %s)" % [hang, worst, where])
	# 2. the widened strip ends on a bank
	var wide := 0
	var bad := 0
	var bworst := 0.0
	for rp: Dictionary in WaterLayout.paths:
		var pos: PackedVector2Array = rp["pos"]
		var dir: PackedVector2Array = rp["dir"]
		var hw: PackedFloat32Array = rp["hw"]
		var surf: PackedFloat32Array = rp["surface"]
		for i in pos.size():
			var nrm := Vector2(-dir[i].y, dir[i].x)
			var bw := WorldLookW136.bank_widths(pos[i], nrm, surf[i], hw[i])
			for k in 2:
				var w := bw.x if k == 0 else bw.y
				if w <= hw[i] * 1.12 + 0.01:
					continue
				wide += 1
				var q := pos[i] + nrm * (-1.0 if k == 0 else 1.0) * w
				var drop := surf[i] - TerrainHeight.height_at(q.x, q.y)
				if drop > 1.0:
					bad += 1
					print("  edge %s %d side %d at %.0f,%.0f drop %.1f w %.1f hw %.1f" % [rp["name"], i, k, q.x, q.y, drop, w, hw[i]])
					bworst = maxf(bworst, drop)
	TestLib.check(wide > 100 and bad == 0, "the widened river strip ends on its wet bank: %d of %d widened sides hang more than 1 m over the ground (worst %.1f m)" % [bad, wide, bworst])
	# 3. a hero walks by finger into the river below its head
	var rp0: Dictionary = WaterLayout.paths[0]
	var pts: PackedVector2Array = rp0["pos"]
	var ci := 5
	var c := pts[ci]
	var d: Vector2 = rp0["dir"][ci]
	var side := Vector2(-d.y, d.x)
	var hwc: float = rp0["hw"][ci]
	var start2 := c + side * (hwc + 5.0)
	var start := Vector3(start2.x, TerrainHeight.height_at(start2.x, start2.y) + 0.5, start2.y)
	var tgt := Vector3(c.x, 0.0, c.y)
	await L.tp(start, Lib.yaw_to(start, tgt))
	var up := 0.0
	var swam := false
	L.fg.stick(Vector2(0.0, -0.7))
	var t := 0.0
	while t < 5.0:
		await L.secs(0.1)
		t += 0.1
		var gp := L.p.global_position
		if Lib.flat(gp, tgt) < 1.0:
			L.fg.stick(Vector2.ZERO)
		swam = swam or L.p.swim.active
		up = maxf(up, gp.y - TerrainHeight.height_at(gp.x, gp.z))
	L.fg.stick(Vector2.ZERO)
	var lim: float = float(rp0["depth"][ci]) + 1.5
	TestLib.check(up <= lim, "a hero who walks by finger into the HIGHLINE RIVER below its head stays by the ground: up to %.1f m over it (limit %.1f, swam %s)" % [up, lim, swam])
	await L.finish()
