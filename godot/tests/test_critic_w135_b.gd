extends RefCounted
## w135-critic (independent review of wave 135): blast marks on walls (broken windows, wall breaches, scars, cracks, soot, fluid) must lie ON a wall.
## In the review frames 2-4 m black "broken windows" with a white jagged rim hung in the air beside the hero after a fight: the wall rays of a blast (BlastMarks.blast_marks and
## StructureDamage.apply) hit a pooled street-prop collider (a lamp pole 0.3 m wide, a kiosk) or the very edge of a facade and put the whole quad there. A dump of the live marks
## after the fights: 6 wall marks, all 6 hanging off their wall.
## The real main scene at the phone's aspect (1200x540), Game.force_touch, reward cards on (CrateReveal._quiet = 0), REAL fingers only (tests/w116_fingers.gd via
## tests/w120_reach_lib.gd): the hero holds the rocket launcher at the review's street corner, the right thumb swipes the view round (and down at the street a few metres off),
## FIRE by finger, eight rockets round the compass. Then every live wall mark is tested: its centre and corners (0.4 of its size) must touch a world surface within a few cm of
## its plane (a mark counts as hanging when the centre or two corners touch nothing). Marks must still be made on the real facades (some wall marks).
## W135CR_OLD=1 = the code before the review (it fails).   Run: tools/test.sh tests/test_critic_w135_b.gd
const TIMEOUT_SECONDS := 145
const Lib := preload("res://tests/w120_reach_lib.gd")
const SPOT := Vector3(12.0, 0.5, 40.0)
const WALL_KINDS := [2, 3, 5, 7, 8, 10, 0]           ## scorch, crack, wall fluid, window, breach, chip, splat (splat only when on a wall)

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	print("marks mode: ", "NEW (w135-critic)" if BlastMarks.FIT_W135 else "OLD (W135CR_OLD=1)")
	var m: BlastMarks = FX.marks
	TestLib.check(m != null, "the blast marks are in the main scene")
	if m == null:
		await L.finish()
		return
	WeaponDefs.hero_mode = true
	var placed := 0
	for spot: Vector3 in [SPOT, SPOT + Vector3(-14.0, 0.0, -6.0)]:
		await L.tp(spot, 0.0)
		L.p.weapon.switch_to(&"rocket", true)
		await L.secs(0.6)
		L.fg.look(0.0, 70.0, 4)                 # the right thumb tips the view down at the street a few metres ahead
		await L.f(4)
		for k in 8:
			L.p.weapon.ammo = int(WeaponDefs.def(&"rocket").get("mag", 2))
			L.p.weapon.fire_t = 0.0
			var t0 := m.total_added
			var fired := L.fg.press(6, &"fire")
			await L.f(4)
			L.fg.up(6)
			await L.secs(1.6)
			if fired and m.total_added > t0:
				placed += 1
			L.fg.look(160.0 * TAU / 8.0, 0.0, 4)     # the right thumb turns the view an eighth round
			await L.f(4)
	TestLib.check(placed >= 8, "the finger's rockets left blast marks (%d of 16 shots)" % placed)
	var space := L.p.get_world_3d().direct_space_state
	var walls := 0
	var hanging: Array[String] = []
	for i in m.MAX:
		if m._on[i] != 1 or not (m._kind[i] in WALL_KINDS):
			continue
		var xf: Transform3D = m.placed_xf[i]
		var nrm := xf.basis.z.normalized()
		if absf(nrm.y) > 0.5:
			continue
		walls += 1
		var miss := 0
		var centre_miss := false
		for c: Vector2 in [Vector2.ZERO, Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
			var p: Vector3 = xf.origin + xf.basis.x * c.x + xf.basis.y * c.y
			p.y = maxf(p.y, 0.15)                 # the part of a mark under the street (y 0 here) is hidden by it
			var q := PhysicsRayQueryParameters3D.create(p + nrm * 0.4, p - nrm * 0.35, Game.L_WORLD)
			if space.intersect_ray(q).is_empty():
				if c == Vector2.ZERO:
					centre_miss = true
				else:
					miss += 1
		if centre_miss or miss >= 2:
			hanging.append("kind %d at %s (%.1f x %.1f m, %d corners off%s)" % [m._kind[i], xf.origin.snapped(Vector3.ONE * 0.1), xf.basis.x.length(), xf.basis.y.length(), miss, ", centre off" if centre_miss else ""])
	print("wall marks %d, hanging %d" % [walls, hanging.size()])
	for s in hanging:
		print("  HANGING ", s)
	TestLib.check(walls >= 3, "the blasts marked the facades round the corner (%d wall marks)" % walls)
	TestLib.check(hanging.is_empty(), "no wall mark hangs off its wall (%d of %d: %s)" % [hanging.size(), walls, "; ".join(hanging.slice(0, 4))])
	await L.finish()
