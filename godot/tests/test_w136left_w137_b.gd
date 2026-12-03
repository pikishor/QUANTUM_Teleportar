extends RefCounted
## w137-w136left: STUNT RAMP 3 on the avenue (FreedomData.RAMPS[3], low end at (0, 0, 216)) and its five sisters (review_w136: "flat untextured wedge, no collider, the
## chase camera ended inside it").
## Fix: the ramp is a painted steel ramp (tread plate, chevrons, hazard bands, side panels, a raised lit kerb: Jobs.ramp_mesh / ramp_textures), it is SOLID for the hero
## (a wedge collider on FreedomData.RAMP_LAYER: he walks up it; cars are still lifted over it by Jobs) and the lens never sits inside it (FreedomData.ramp_clear in CameraRig).
## Checks (the real main scene as a phone: Game.force_touch; the left thumb on the stick, the right thumb swipes the view, InputEventScreenTouch / Drag):
##   1. the ramp has a picture with real detail on its deck and a built shape (uv, kerbs)
##   2. a hero who walks by finger at the ramp's low end climbs it (old: walked through it at road level)
##   3. a hero who stands behind the ramp's high end and swipes the view up never has the lens inside the ramp (old: inside)
##   4. a hero who walks by finger into the ramp's side wall is stopped by it (old: walked into the wedge)
## W137L_OLD=1 = the wave 136 ramp: FAIL. Run: tools/test.sh tests/test_w136left_w137_b.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const AT := Vector3(0.0, 0.0, 216.0)            ## the ramp of the review: "stunt ramp 3 of FreedomData.RAMPS at (0, 0, 216) on the avenue"


func _jobs(n: Node) -> Jobs:
	if n is Jobs:
		return n as Jobs
	for c in n.get_children():
		var j := _jobs(c)
		if j != null:
			return j
	return null


func run(h: Node) -> void:
	var L := Lib.new()
	await L.start(h)
	var jobs := _jobs(L.main)
	var ri := 0
	for i in FreedomData.RAMPS.size():
		if (FreedomData.ramp(i)["pos"] as Vector3).distance_to(AT) < (FreedomData.ramp(ri)["pos"] as Vector3).distance_to(AT):
			ri = i
	var r := FreedomData.ramp(ri)
	var pos: Vector3 = r["pos"]
	var dir: Vector3 = r["dir"]
	var side := Vector3(-dir.z, 0.0, dir.x)
	TestLib.check(jobs != null and pos.distance_to(Vector3(0.0, pos.y, 216.0)) < 1.0, "stunt ramp 3 stands on the avenue at (0, 216) (found at %.0f, %.0f)" % [pos.x, pos.z])
	if jobs == null:
		await L.finish()
		return
	# 1. the look
	var mmi := jobs.get_node_or_null("StuntRamps") as MultiMeshInstance3D
	var mesh: Mesh = mmi.multimesh.mesh if mmi != null else null
	var mat := mesh.surface_get_material(0) as StandardMaterial3D if mesh != null else null
	var tex: Texture2D = mat.albedo_texture if mat != null else null
	var spread := 0.0
	var hues := {}
	if tex != null:
		var img := tex.get_image()
		img.decompress()
		var lo := 1.0
		var hi := 0.0
		for y in range(8, img.get_height() - 8, 3):
			for x in range(4, img.get_width() / 2 - 4, 3):
				var c := img.get_pixel(x, y)
				lo = minf(lo, c.get_luminance())
				hi = maxf(hi, c.get_luminance())
				hues[int(c.h * 12.0) if c.s > 0.3 else -1] = true
		spread = hi - lo
	var arrays: Array = mesh.surface_get_arrays(0) if mesh != null else []
	var has_uv := arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] != null and (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0
	var tris := 0
	var top := 0.0
	if arrays.size() > 0:
		var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		tris = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arrays[Mesh.ARRAY_INDEX] != null else vs.size() / 3
		for v in vs:
			top = maxf(top, v.y)
	TestLib.check(tex != null and has_uv and spread > 0.35 and hues.size() >= 2, "the ramp wears a picture with real detail (texture %s, uv %s, deck light range %.2f, %d colour families: steel and hazard paint)" % [tex != null, has_uv, spread, hues.size()])
	TestLib.check(top > FreedomData.RAMP_H + 0.12 and tris >= 18 and tris <= 40, "the ramp is a built shape with raised kerbs, still cheap: top %.2f m over a %.1f m deck, %d triangles (18..40)" % [top, FreedomData.RAMP_H, tris])
	# 2. the hero climbs it
	var start := pos - dir * 3.0
	await L.tp(start + Vector3(0.0, 0.3, 0.0), Lib.yaw_to(start, pos + dir * 8.0))
	var road_y := L.p.global_position.y
	var up := 0.0
	var t := 0.0
	L.fg.stick(Vector2(0.0, -0.55))                       # a walk (a sprint off the end is the stunt launch)
	while t < 6.0:
		await L.f(2)
		t += 2.0 / 60.0
		var rel := L.p.global_position - pos
		var along := rel.dot(dir)
		if along > 0.5 and along < FreedomData.RAMP_LEN - 0.3:
			up = maxf(up, L.p.global_position.y - road_y)
		if along > FreedomData.RAMP_LEN - 1.0:
			break
	L.fg.stick(Vector2.ZERO)
	TestLib.check(up > 1.1, "a hero who walks by finger at the low end climbs the ramp: %.2f m over the road (deck top %.1f m)" % [up, FreedomData.RAMP_H])
	# 3. the lens stays out of the ramp
	await L.secs(1.5)
	var behind := pos + dir * (FreedomData.RAMP_LEN + 1.3)
	await L.tp(behind + Vector3(0.0, 0.3, 0.0), Lib.yaw_to(behind, behind + dir * 10.0))
	var inside := 0
	var frames := 0
	var cam := L.p.camera_rig.camera
	for pass_i in 6:
		L.fg.look(0.0, -70.0 if pass_i < 4 else 60.0, 6)          # swipe the view up (the lens sinks behind him, towards the deck), then back down
		for k in 10:
			await L.f(1)
			frames += 1
			if FreedomData.in_ramp(cam.global_position, 0.02):
				inside += 1
	TestLib.check(frames >= 60 and inside == 0, "the lens never sits inside the ramp while he stands behind its high end and swipes the view up: %d of %d frames inside" % [inside, frames])
	# 4. its side is a wall
	var mid := pos + dir * (FreedomData.RAMP_LEN * 0.8)
	var from := mid + side * (FreedomData.RAMP_WID * 0.5 + 2.5)
	await L.tp(from + Vector3(0.0, 0.3, 0.0), Lib.yaw_to(from, mid))
	L.fg.stick(Vector2(0.0, -0.55))
	var deep := 99.0
	t = 0.0
	while t < 2.5:
		await L.f(2)
		t += 2.0 / 60.0
		var rel2 := L.p.global_position - mid
		if L.p.global_position.y - road_y < 0.6:
			deep = minf(deep, absf(rel2.dot(side)))
	L.fg.stick(Vector2.ZERO)
	TestLib.check(deep > FreedomData.RAMP_WID * 0.5 - 0.1, "a hero who walks by finger into the ramp's side is stopped by it: he came within %.2f m of its centre line at road level (the wall is at %.1f m)" % [deep, FreedomData.RAMP_WID * 0.5])
	await L.finish()
