extends RefCounted
## w144-polish STABILITY (score_w143 Stability 6: "the engine error Parameter material is null appears 44 times in the probe and the usual leaks at exit; orphans 126 after
## the veh phase"). The real main scene as a phone (tests/touch_audit_lib.gd).
##   S1 a boot leaves no orphan node. The world events' ring pool (RoamEvents, RoamMarks 2 slots) was built out of the tree and joined it only with its first ring:
##      9 orphans for the whole session (RoamMarks, Mark0, Mark1, 6 MeshInstance3D) and, never freed, 6 meshes, 6 render instances and their materials leaked at quit.
##   S2 a roster foe body leaves no orphan node. FoeHuman cached each look's prototype as a node tree out of the scene tree: 9 orphans a look, 13 looks in the critic's foes
##      phase = 117 (+ the 9 of S1 = the scorer's 126); at quit the prototypes' skeletons and meshes outlived the renderer's material cache: the 4 lines of "Parameter material is
##      null" (material_casts_shadows, material_is_animated, material_get_instance_shader_parameters, material_update_dependency) per prototype.
##   S3 the body built from the packed prototype is the same body the old node copy gave (every node's class, name, transform, visibility, mesh, skin and bone poses).
##   S4 an unused ring pool that is let go frees itself (RoamMarks.free_orphan); a pool with a host builds its slots on its first ring.
##   S5 no engine "material" error while foes are built, spawned, killed and the scene is freed (OS.add_logger).
## Fail-first: W144P_OLD=1 sets FoeHuman.pack_protos = false and RoamMarks.lazy_slots = false (the old code): S1, S2 and S4 fail.
## Run: tools/test.sh tests/test_w144_stability.gd ; W144P_OLD=1 tools/test.sh tests/test_w144_stability.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const LOOKS: Array[StringName] = [&"merc_rifle", &"merc_rocket", &"auth_heavy"]


class ErrLog extends Logger:
	var lines: Array[String] = []
	func _log_error(function: String, _file: String, _line: int, _code: String, rationale: String, _editor_notify: bool, _error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		if rationale.contains("\"material\"") or function.begins_with("material_"):
			lines.append("%s: %s" % [function, rationale])
	func _log_message(_message: String, _error: bool) -> void:
		pass


func _orphans() -> int:
	return Node.get_orphan_node_ids().size()


func _orphan_names() -> String:
	var out: Array[String] = []
	for id in Node.get_orphan_node_ids():
		var o := instance_from_id(id) as Node
		if o != null and out.size() < 12:
			out.append("%s:%s" % [o.get_class(), o.name])
	return ", ".join(out)


## Every node of a body: path, class, transform, visibility, mesh / skin identity and the skeleton's bone poses.
var _auto_name := RegEx.create_from_string("@(\\w+)@\\d+")


func _body_sig(root: Node) -> Array[String]:
	var out: Array[String] = []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for n in nodes:
		var s := "%s %s" % [_auto_name.sub(str(root.get_path_to(n)), "@$1@", true), n.get_class()]      # an auto name (@Node@1953) differs by its counter only
		if n is Node3D:
			s += " xf %s vis %s" % [str((n as Node3D).transform), (n as Node3D).visible]
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			s += " mesh %d skin %d skel %s" % [mi.mesh.get_instance_id() if mi.mesh else 0, mi.skin.get_instance_id() if mi.skin else 0, mi.skeleton]
		if n is Skeleton3D:
			var sk := n as Skeleton3D
			s += " bones %d" % sk.get_bone_count()
			for b in sk.get_bone_count():
				s += " %s|%s" % [sk.get_bone_name(b), str(sk.get_bone_pose(b))]
		out.append(s)
	return out


func run(h: Node) -> void:
	var old := OS.get_environment("W144P_OLD") == "1"
	var lg := ErrLog.new()
	OS.add_logger(lg)
	if old:
		FoeHuman.pack_protos = false
		RoamMarks.lazy_slots = false
	var a = Audit.new()
	var ok: bool = await a.boot(h, "w144stab")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		await a.shutdown()
		return
	await a.frames(30)
	# S1
	var o0 := _orphans()
	TestLib.check(o0 == 0, "S1 a boot leaves no orphan node (%d: %s) [old fails: 9, the world events' ring pool]" % [o0, _orphan_names()])
	# S2 + S3
	TestLib.check(FoeHuman.available(), "the roster foe bodies are available")
	var held: Array[Node] = []
	for look in LOOKS:
		var before := _orphans()
		var body: Dictionary = FoeHuman.build(look, 0)
		TestLib.check(not body.is_empty(), "S2 %s: a body is built" % look)
		if body.is_empty():
			continue
		var root := body["root"] as Node3D
		h.add_child(root)                                   # in the tree, as the roster puts it
		held.append(root)
		await a.frames(2)
		var after := _orphans()
		TestLib.check(after == before, "S2 %s: building the body leaves no orphan behind (%d -> %d: %s) [old fails: +9 a look]" % [look, before, after, _orphan_names()])
		# a second body of the same look comes from the cache (no rebuild) and leaves nothing either
		var b0 := FoeHuman.builds
		var body2: Dictionary = FoeHuman.build(look, 1)
		TestLib.check(FoeHuman.builds == b0 and not body2.is_empty(), "S2 %s: the second body is made from the cached prototype (no rebuild)" % look)
		if not body2.is_empty():
			var s1: Skin = (body["body"] as MeshInstance3D).skin
			var s2: Skin = (body2["body"] as MeshInstance3D).skin
			TestLib.check(s1 == s2 and (body["body"] as MeshInstance3D).mesh == (body2["body"] as MeshInstance3D).mesh, "S3 %s: two bodies share one mesh and one skin (no copy per enemy)" % look)
			(body2["root"] as Node).free()
		TestLib.check(_orphans() == after, "S2 %s: the second body leaves no orphan either" % look)
	TestLib.check(FoeHuman.cached_node_count() == 0 or old, "S2 the prototype cache holds no node out of the tree (%d) [old fails]" % FoeHuman.cached_node_count())
	# S3: the packed prototype gives the same body as the old node copy
	var was_pack := FoeHuman.pack_protos
	var key_look := &"merc_shotgun"
	FoeHuman.pack_protos = false
	var b_old: Dictionary = FoeHuman.build(key_look, 2)
	var sig_old: Array[String] = _body_sig(b_old["root"]) if not b_old.is_empty() else []
	var mesh_old: Mesh = (b_old["body"] as MeshInstance3D).mesh if not b_old.is_empty() else null
	var skin_old: Skin = (b_old["body"] as MeshInstance3D).skin if not b_old.is_empty() else null
	if not b_old.is_empty():
		(b_old["root"] as Node).free()
	var k_old := FoeHuman._key(key_look, FoeLooks.weapon_of(key_look) if FoeArms.has_weapon(FoeLooks.weapon_of(key_look)) else &"carbine")
	var proto_old: Variant = (FoeHuman._protos.get(k_old, {}) as Dictionary).get("root")
	if proto_old is Node and is_instance_valid(proto_old):
		(proto_old as Node).free()                          # the old-path prototype this check made (an orphan by design of the old cache)
	FoeHuman._protos.erase(k_old)
	FoeHuman.pack_protos = true
	var b_new: Dictionary = FoeHuman.build(key_look, 2)
	var sig_new: Array[String] = _body_sig(b_new["root"]) if not b_new.is_empty() else []
	TestLib.check(not sig_old.is_empty() and sig_old.size() == sig_new.size(), "S3 the packed prototype gives as many nodes as the node copy (%d / %d)" % [sig_new.size(), sig_old.size()])
	var diff := 0
	var first_diff := ""
	for i in mini(sig_old.size(), sig_new.size()):
		var so := sig_old[i]
		var sn := sig_new[i]
		if mesh_old != null and not b_new.is_empty():                 # the two builds made their own near mesh and skin: compare everything but those identities
			so = so.replace("mesh %d" % mesh_old.get_instance_id(), "mesh M")
			sn = sn.replace("mesh %d" % (b_new["body"] as MeshInstance3D).mesh.get_instance_id(), "mesh M")
			var sk_new: Skin = (b_new["body"] as MeshInstance3D).skin
			if skin_old != null and sk_new != null:
				so = so.replace("skin %d" % skin_old.get_instance_id(), "skin K")
				sn = sn.replace("skin %d" % sk_new.get_instance_id(), "skin K")
		if so != sn:
			diff += 1
			if first_diff == "":
				first_diff = "%s  ||  %s" % [so.left(200), sn.left(200)]
	TestLib.check(diff == 0, "S3 every node of the packed body matches the node copy (%d differ: %s)" % [diff, first_diff])
	if not b_new.is_empty():
		(b_new["root"] as Node).free()
	FoeHuman.pack_protos = was_pack
	TestLib.check(_orphans() == 0 or old, "S2 after building %d looks the session holds no orphan node (%d: %s) [old fails]" % [LOOKS.size() + 1, _orphans(), _orphan_names()])
	# S4: ring pools
	var host := Node3D.new()
	h.add_child(host)
	var pool := RoamMarks.new(3)
	pool.host = host
	TestLib.check(pool.get_child_count() == 0 or old, "S4 a ring pool with a host builds no slot before its first ring (%d children) [old fails]" % pool.get_child_count())
	pool.show_at(1, Vector3(0, 0, 0), 2.0, Color.CYAN)
	TestLib.check(pool.is_inside_tree() and pool.get_child_count() == 3 and pool.is_shown(1), "S4 its first ring builds the slots and puts the pool in the tree")
	var idle := RoamMarks.new(2)
	idle.host = host
	var o_idle := _orphans()
	TestLib.check(o_idle == 0, "S4 an idle pool with a host is no orphan (%d: %s) [old fails]" % [o_idle, _orphan_names()])
	TestLib.check(idle.is_inside_tree() and idle.get_child_count() == 0, "S4 ... it waits in its host, empty (%d children): no mesh, no draw" % idle.get_child_count())
	var loose := RoamMarks.new(2)
	TestLib.check(RoamMarks.free_orphan(loose) and not is_instance_valid(loose), "S4 a pool that never joined a host is freed by RoamMarks.free_orphan")
	host.free()
	await a.frames(2)
	# S5: foes spawned and killed in the real world, then the scene goes
	if AlienWorld.instance != null:
		AlienWorld.instance.force_active = true
		var p: Vector3 = Game.player.global_position
		for sid in [&"merc_rifle", &"auth_heavy"]:
			var made: Array[AlienCreature] = AlienWorld.instance.spawn_group(sid, p + Vector3(0, 0, -14), 1, &"", 0.0, false)
			await a.frames(10)
			for c in made:
				if is_instance_valid(c):
					c.damage(1.0e6)
			await a.frames(20)
		AlienWorld.instance.clear_all()
		await a.frames(10)
	for n in held:
		if is_instance_valid(n):
			n.free()
	await a.frames(4)
	TestLib.check(_orphans() == 0 or old, "S2 after the foes fought and went the session holds no orphan node (%d: %s) [old fails]" % [_orphans(), _orphan_names()])
	await a.shutdown()
	await a.frames(6)
	TestLib.check(lg.lines.is_empty(), "S5 no engine material error while bodies were built, foes fought and the scene was freed (%s)" % str(lg.lines.slice(0, 4)))
	FoeHuman.pack_protos = true
	RoamMarks.lazy_slots = true
