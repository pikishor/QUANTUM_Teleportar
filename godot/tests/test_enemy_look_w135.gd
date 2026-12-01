extends RefCounted
## OWNER ROUND 9 item 5 (wave 135, w135-enemies): "the enemies ... are not up to mark ... some of them looks like lego based". The fourteen roster enemies whose bodies were procedural
## primitives (RosterKit: 4-6 sided tubes, boxes, ellipsoids, no material: hiveling, shield bearer, jet elite, veil stalker, plate brute, beam sniper, strider, crawler, wasp drone, auto
## turret and the four titans) wear Blender bodies (RosterLookW135, assets/models/foes/r135_*.glb). In the REAL main scene (phone mode, cards on), each is spawned by the real AlienWorld
## and its body is checked against the bar:
##   a skinned model (no RosterKit primitive mesh), triangles >= BAR_TRIS (by size), mesh LODs present and smaller, the clips idle walk run attack hit dead (walk moves the bones),
##   real materials (the w135 shader with metallic / roughness per piece in UV2 and the two detail normal maps), the weak points and hit spheres unchanged from the old body.
## Plus: every roster species that has neither a human look nor a Blender body is listed (none may be left), and the plate brute's plates are the body's own skinned nodes.
## Not covered (still OPEN, printed): the classic EnemyManager monster bodies (Quaternius cartoon packs) and the AlienKit procedural bodies (worms, sentry, heart, relay, kraken).
## Run: tools/test.sh tests/test_enemy_look_w135.gd     Old code: W135_OLD=1 tools/test.sh tests/test_enemy_look_w135.gd (fails)

const TIMEOUT_SECONDS := 140
const REBUILT: Array[StringName] = [&"hiveling", &"shield_bearer", &"jet_elite", &"veil_stalker", &"plate_brute", &"beam_sniper", &"strider", &"crawler", &"wasp_drone", &"auto_turret",
	&"mountain_titan", &"mech_colossus", &"sea_leviathan", &"air_gunship"]
const CLIPS: Array[StringName] = [&"idle", &"walk", &"run", &"attack", &"hit", &"dead"]
const BAR_TRIS := 1800          ## the old bodies had 300-1500 triangles
const SHADER_PATH := "res://assets/shaders/foe_creature_w135.gdshader"


static func tris(m: Mesh) -> int:
	var n := 0
	if m == null:
		return 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += (idx.size() if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


func run(host: Node) -> void:
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 10)
	Game.state = &"play"
	var w := AlienWorld.instance
	var p := Game.player as Player
	TestLib.check(w != null and p != null, "the main scene has the alien world (the roster) and the hero")
	if w == null or p == null:
		return
	w.force_active = true
	w.ambient_enabled = false
	TestMode.god = true
	var old := not RosterLookW135.on
	print("W135 mode: ", "OLD (W135_OLD=1: the procedural bodies)" if old else "wave 135 bodies")

	# --- every roster species has a real body: a human look (FoeHuman kit), a wave 113 Blender body or a wave 135 one
	var bare: Array[String] = []
	for sid: StringName in RosterSpecies.TABLE:
		var spec: Dictionary = RosterSpecies.TABLE[sid]
		if not spec.has("proc"):
			continue
		if StringName(spec.get("look", &"")) == &"" and StringName(spec.get("gltf", &"")) == &"" and RosterLookW135.gltf_for(sid) == &"":
			bare.append(String(sid))
	TestLib.check(bare.is_empty(), "no roster species is left on a procedural primitive body (left: %s)" % ", ".join(bare))

	var spot := p.global_position + Vector3(0.0, 0.0, -14.0)
	for sid in REBUILT:
		w.clear_all()
		await TestLib.frames(host, 2)
		var made: Array[AlienCreature] = w.spawn_group(sid, spot, 1, &"", 0.0, false)
		if made.is_empty():
			TestLib.check(false, "%s: the alien world spawns one" % sid)
			continue
		var c := made[0]
		await TestLib.frames(host, 4)
		var model := c.model
		var meshes: Array[MeshInstance3D] = []
		if model is MeshInstance3D:
			meshes.append(model as MeshInstance3D)                   # the old procedural body is the model itself
		if model != null:
			for n in model.find_children("*", "MeshInstance3D", true, false):
				meshes.append(n as MeshInstance3D)
		var skinned := false
		var t := 0
		var lods_ok := true
		var uv2 := true
		for mi in meshes:
			skinned = skinned or (mi.skin != null or mi.get_parent() is Skeleton3D)
			t += tris(mi.mesh)
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				var sd := RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0)
				var lods: Array = sd.get("lods", [])
				var base_n := tris(mi.mesh) * 3
				lods_ok = lods_ok and lods.size() >= 2 and (lods[lods.size() - 1]["index_data"] as PackedByteArray).size() / 4 < base_n
				uv2 = uv2 and (mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0
		var big: bool = float(c.spec.get("r", 1.0)) >= 2.0
		var bar := BAR_TRIS * (2 if big else 1)
		TestLib.check(c.mesh == null and skinned and meshes.size() >= 1, "%s: a skinned Blender body, not the RosterKit primitive mesh (meshes %d, skinned %s)" % [sid, meshes.size(), skinned])
		TestLib.check(t >= bar, "%s: %d triangles >= %d (the old primitive body: 300-1500)" % [sid, t, bar])
		TestLib.check(skinned and lods_ok, "%s: every body mesh has at least two smaller LODs" % sid)
		var ap := c.ap
		var have: Array[String] = []
		for k in CLIPS:
			if ap != null and ap.has_animation(k):
				have.append(String(k))
		TestLib.check(have.size() == CLIPS.size(), "%s: clips idle walk run attack hit dead (has %s)" % [sid, ",".join(have)])
		var moved := 0.0
		var sk: Skeleton3D = null
		if model != null:
			var sks := model.find_children("*", "Skeleton3D", true, false)
			sk = sks[0] as Skeleton3D if not sks.is_empty() else null
		if ap != null and sk != null and ap.has_animation(&"walk"):
			ap.play(&"walk")
			ap.seek(0.0, true)
			sk.force_update_all_bone_transforms()
			var a0: Array[Transform3D] = []
			for b in sk.get_bone_count():
				a0.append(sk.get_bone_global_pose(b))
			ap.seek(ap.get_animation(&"walk").length * 0.25, true)
			sk.force_update_all_bone_transforms()
			for b in sk.get_bone_count():                         # a bone that moves, or turns (a rotor: 0.5 m per radian)
				var g := sk.get_bone_global_pose(b)
				moved = maxf(moved, a0[b].origin.distance_to(g.origin) + 0.5 * a0[b].basis.get_rotation_quaternion().angle_to(g.basis.get_rotation_quaternion()))
		TestLib.check(moved > 0.02, "%s: the walk clip moves the body (a bone moves %.3f m in a quarter cycle)" % [sid, moved])
		var mat := c.mat
		var pbr := mat != null and mat.shader != null and mat.shader.resource_path == SHADER_PATH and mat.get_shader_parameter(&"detail_hard") is Texture2D \
				and mat.get_shader_parameter(&"detail_skin") is Texture2D
		TestLib.check(pbr and uv2, "%s: real materials: metallic / roughness per piece (UV2) and the detail normal maps" % sid)
		var nweak := (c.spec.get("weak", []) as Array).size()
		TestLib.check(c.shapes.size() == 1 + (1 if float(c.spec["hr"]) > 0.0 else 0) + nweak, "%s: hit spheres and weak points unchanged (%d)" % [sid, c.shapes.size()])
		if sid == &"plate_brute":
			var rf := c as RosterFoe
			var own := rf != null and rf.plates.size() == 3
			for pl in (rf.plates if rf != null else []):
				var n := pl["node"] as Node
				own = own and n != null and model != null and model.is_ancestor_of(n) and n.get_parent() is Skeleton3D
			TestLib.check(own, "plate_brute: its three breakable plates are skinned nodes of the body (they move with the chest and arms)")
		print("W135 %-15s tris %5d meshes %d lods %s clips %d moved %.2f pbr %s" % [sid, t, meshes.size(), lods_ok, have.size(), moved, pbr])
	w.clear_all()

	# --- still open (not this test's bar): printed so the gap stays visible
	var open: Array[String] = []
	for t2: StringName in EnemyTypes.TYPES:
		if EnemyTypes.TYPES[t2].has("body"):
			open.append("em:%s(%s)" % [t2, EnemyTypes.TYPES[t2]["body"]])
	for a: StringName in AlienSpecies.TABLE:
		if StringName(AlienSpecies.TABLE[a].get("proc", &"")) != &"" and StringName(AlienSpecies.TABLE[a].get("model", "")) == &"":
			open.append("alien:%s" % a)
	print("W135 OPEN (not rebuilt in wave 135): ", ", ".join(open))
