extends RefCounted
## WAVE 136 (w136-leftovers, wave 135 "found, not fixed"): the classic EnemyManager monsters (brute, stalker, walker, pouncer, mender, phasewright) wore a third-party CARTOON pack
## (googly eyes, horns, halo + pitchfork devil), the overseer and the verb bosses smelter / bulwark / hound / skimmer were ONE model (the operative trooper, tinted and scaled), the roster
## shield bearer held a flat hex card, the mountain titan was smooth blobs. In the REAL main scene (phone mode, cards on), each type is spawned by the real EnemyManager / AlienWorld:
##   every monster and boss wears its own skinned Blender body (EmLookW136): not the cartoon import, not the trooper; triangles >= BAR_TRIS, mesh LODs, clips idle walk run attack hit dead,
##   the wave 135 materials (metallic / roughness per piece in UV2, the two detail normal maps), a Muzzle on the body
##   the six bosses are SIX different meshes and silhouettes: pair by pair their front silhouettes (0.15 m cells the vertices cover, at game scale) overlap by IoU < 0.75
##   the body plays its clips by what the AI does: walk / run while it comes at the hero, the dead clip when a FINGER on FIRE kills it (real InputEventScreenTouch)
##   the shield bearer's shield is its own skinned node, a curved slab (depth >= 0.18 m, >= 800 triangles), the mountain titan the faceted second pass (r136)
## Run: tools/test.sh tests/test_enemy_look_w136.gd     Old code: W136E_OLD=1 tools/test.sh tests/test_enemy_look_w136.gd (fails)

const TIMEOUT_SECONDS := 200
const Lib := preload("res://tests/w120_reach_lib.gd")
const W135 := preload("res://tests/test_enemy_look_w135.gd")
const MONSTERS: Array[StringName] = [&"brute", &"stalker", &"walker", &"pouncer", &"mender"]
const BOSSES: Array[StringName] = [&"overseer", &"smelter", &"bulwark", &"hound", &"skimmer", &"phasewright"]
const CLIPS: Array[StringName] = [&"idle", &"walk", &"run", &"attack", &"hit", &"dead"]
const BAR_TRIS := 3000
const SHADER_PATH := "res://assets/shaders/foe_creature_w135.gdshader"

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(1200, 540)
	L = Lib.new()
	await L.start(h)
	var em := Game.enemies as EnemyManager
	var p := L.p
	TestLib.check(em != null and p != null, "the main scene has the enemy manager and the hero")
	if em == null:
		return
	print("W136 mode: ", "OLD (W136E_OLD=1)" if not EmLookW136.on else "wave 136 bodies")
	var base := p.global_position
	var boxes := {}
	var meshes_of := {}
	for t: StringName in MONSTERS + BOSSES:
		em.clear()
		await L.f(2)
		var d := em.spawn(t, base + Vector3(0.0, 0.0, -12.0), false)
		if d == null:
			TestLib.check(false, "%s: the enemy manager spawns one" % t)
			continue
		await L.f(4)
		var model := d.model
		var mis: Array[MeshInstance3D] = []
		if model != null:
			for n in model.find_children("*", "MeshInstance3D", true, false):
				if (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh != null and not String(n.name).begins_with("Tell"):      # the role tell (EnemyTells) is a mark, not the body
					mis.append(n as MeshInstance3D)
		var tris := 0
		var skinned := false
		var lods_ok := mis.size() > 0
		var uv2 := mis.size() > 0
		var pbr := true
		var aabb := AABB()
		var first := true
		var cells := {}
		var ids: Array[String] = []
		for mi in mis:
			tris += W135.tris(mi.mesh)
			skinned = skinned or mi.skin != null or mi.get_parent() is Skeleton3D
			ids.append(mi.mesh.resource_path if mi.mesh.resource_path != "" else str(mi.mesh.get_rid().get_id()))
			var sd := RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0)
			var lods: Array = sd.get("lods", [])
			lods_ok = lods_ok and lods.size() >= 2
			uv2 = uv2 and (mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0
			var mat := mi.material_override as ShaderMaterial
			pbr = pbr and mat != null and mat.shader != null and mat.shader.resource_path == SHADER_PATH and mat.get_shader_parameter(&"detail_hard") is Texture2D
			var bb := mi.get_aabb()
			aabb = bb if first else aabb.merge(bb)
			first = false
			var to_body := d.global_transform.affine_inverse() * mi.global_transform
			var vs: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for v in vs:
				var q := to_body * v
				cells[Vector2i(floori(q.x / 0.15), floori(q.y / 0.15))] = true
		var own := model != null and model.has_meta(&"em136")
		var src := String(model.scene_file_path) if model != null else ""
		TestLib.check(own and skinned and not src.contains("assets_incoming"), "%s: its own skinned Blender body (not the cartoon import, not the trooper; scene %s)" % [t, src if src != "" else model.name])
		TestLib.check(tris >= BAR_TRIS, "%s: %d triangles >= %d" % [t, tris, BAR_TRIS])
		TestLib.check(lods_ok, "%s: every body mesh has at least two smaller LODs" % t)
		TestLib.check(pbr and uv2, "%s: the wave 135 materials (metallic / roughness per piece, detail normal maps)" % t)
		var ap := (d as Operative).em_ap if d is Operative else null
		var have: Array[String] = []
		for k in CLIPS:
			if ap != null and ap.has_animation(k):
				have.append(String(k))
		TestLib.check(have.size() == CLIPS.size(), "%s: clips idle walk run attack hit dead (has %s)" % [t, ",".join(have)])
		var mz := d.muzzle
		TestLib.check(mz != null and model != null and model.is_ancestor_of(mz), "%s: the muzzle is on its own body" % t)
		boxes[t] = cells
		meshes_of[t] = ids
		print("W136 %-12s tris %5d meshes %d lods %s pbr %s size %s src %s" % [t, tris, mis.size(), lods_ok, pbr, aabb.size.snapped(Vector3.ONE * 0.01), src])

	# --- six bosses, six bodies
	var same: Array[String] = []
	for i in BOSSES.size():
		for j in range(i + 1, BOSSES.size()):
			var a: StringName = BOSSES[i]
			var b: StringName = BOSSES[j]
			if not boxes.has(a) or not boxes.has(b):
				same.append("%s/%s missing" % [a, b])
				continue
			var ca: Dictionary = boxes[a]
			var cb: Dictionary = boxes[b]
			var inter := 0
			for k in ca:
				if cb.has(k):
					inter += 1
			var iou := float(inter) / float(maxi(1, ca.size() + cb.size() - inter))
			var shared := false
			for id: String in meshes_of[a]:
				shared = shared or (meshes_of[b] as Array).has(id)
			if shared or iou >= 0.75:
				same.append("%s=%s (IoU %.2f%s)" % [a, b, iou, ", same mesh" if shared else ""])
			elif OS.get_environment("EL_DEBUG") == "1":
				print("   %s / %s silhouette IoU %.2f" % [a, b, iou])
	TestLib.check(same.is_empty(), "the six bosses are six different bodies (own mesh, front silhouettes IoU < 0.75 pair by pair): %s" % ", ".join(same))

	# --- the clips follow the AI: an awake stalker comes at the hero (walk / run), a finger on FIRE kills it (dead clip)
	em.clear()
	await L.f(2)
	var yaw := p.camera_rig.yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var foe := em.spawn(&"stalker", base + fwd * 14.0, true)
	var walked := false
	var died := false
	if foe is Operative:
		var op := foe as Operative
		for i in 90:
			await L.f(1)
			if op.em_ap != null and op.em_ap.current_animation in [&"walk", &"run"]:
				walked = true
		foe.hp = minf(foe.hp, 30.0)
		var fire := L.fg.button(&"fire")
		for i in 6:
			await _aim(foe)
			L.fg.down(4, fire)
			await L.f(20)
			L.fg.up(4)
			await L.f(4)
			if foe.dead:
				break
		await L.f(10)
		died = foe.dead and op.em_ap != null and op.em_ap.current_animation == &"dead"
		print("W136 stalker clips: walked %s, dead %s, clip %s" % [walked, foe.dead, op.em_ap.current_animation if op.em_ap != null else "-"])
	TestLib.check(walked, "an awake stalker plays walk / run while it comes at the hero")
	TestLib.check(died, "a finger on FIRE kills it and its body plays the dead clip")
	em.clear()

	# --- the roster: the shield bearer's real shield, the mountain titan's second pass
	var w := AlienWorld.instance
	if w != null:
		w.force_active = true
		w.ambient_enabled = false
		w.clear_all()
		await L.f(2)
		var made: Array[AlienCreature] = w.spawn_group(&"shield_bearer", base + Vector3(0.0, 0.0, -14.0), 1, &"", 0.0, false)
		var sh: MeshInstance3D = null
		if not made.is_empty() and made[0].model != null:
			sh = made[0].model.find_child("Shield*", true, false) as MeshInstance3D
		var depth := 0.0
		var st := 0
		if sh != null and sh.mesh != null:
			var bb := sh.mesh.get_aabb()
			depth = minf(bb.size.x, minf(bb.size.y, bb.size.z))
			st = W135.tris(sh.mesh)
		TestLib.check(sh != null and (sh.skin != null or sh.get_parent() is Skeleton3D) and depth >= 0.18 and st >= 800,
				"shield bearer: the shield is its own skinned node, a curved slab (thinnest extent %.2f m >= 0.18, %d triangles >= 800), not a flat card" % [depth, st])
		w.clear_all()
		await L.f(2)
		made = w.spawn_group(&"mountain_titan", base + Vector3(0.0, 0.0, -30.0), 1, &"", 0.0, false)
		var gid := ""
		var tt := 0
		if not made.is_empty() and made[0].model != null:
			gid = String(made[0].model.scene_file_path)
			for n in made[0].model.find_children("*", "MeshInstance3D", true, false):
				tt += W135.tris((n as MeshInstance3D).mesh)
		TestLib.check(gid.contains("r136_mountain_titan") and tt >= 8000, "mountain titan: the faceted second pass (%s, %d triangles)" % [gid.get_file(), tt])
		w.clear_all()
	await L.finish()


## The right thumb swipes the view onto the foe (real drag events; as tests/test_buildings_w134.gd _face).
func _aim(foe: Drone) -> void:
	for i in 12:
		var rig := L.p.camera_rig
		var err := wrapf(Lib.yaw_to(rig.camera.global_position, foe.center()) - rig.yaw, -PI, PI)
		var to := foe.center() - rig.camera.global_position
		var perr := atan2(to.y, Vector2(to.x, to.z).length()) - rig.pitch
		if absf(err) < 0.03 and absf(perr) < 0.05:
			return
		L.fg.look(-err * 160.0, -perr * 160.0, 4)
		await L.f(2)
