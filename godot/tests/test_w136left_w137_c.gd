extends RefCounted
## w137-w136left: the BULWARK boss "still carries the flat hex shield card (Specialist._build_shield QuadMesh, scaled 2x)" (review_w136, grade C).
## Fix: the ward of the shield bearer and of the BULWARK is a curved shell that wraps the front arc it blocks (Specialist.shield_shell: 55 degrees to each side, the top and
## bottom edge drawn in), with the same hex picture; it still flashes, breaks and reforms as before.
## W137L_OLD=1 = the flat quad: FAIL. Run: tools/test.sh tests/test_w136left_w137_c.gd

const Env := preload("res://tests/player_env.gd")
const Fixture := preload("res://tests/player_fixture.gd")

var e := Env.new()


func _shape(node: MeshInstance3D) -> Dictionary:
	var out := {"depth": 0.0, "width": 0.0, "height": 0.0, "tris": 0, "side": 0.0, "uv": false}
	if node == null or node.mesh == null:
		return out
	var a := node.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for v in vs:
		lo = lo.min(v)
		hi = hi.max(v)
	out["width"] = hi.x - lo.x
	out["height"] = hi.y - lo.y
	out["depth"] = hi.z - lo.z
	out["tris"] = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else vs.size() / 3
	out["uv"] = a[Mesh.ARRAY_TEX_UV] != null and (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == vs.size()
	# how far round the body the shell reaches: the widest angle of a vertex seen from the body's axis (the node sits 0.95 m in front of it)
	for v in vs:
		out["side"] = maxf(float(out["side"]), absf(rad_to_deg(atan2(v.x, 0.95 - v.z))))
	return out


func run(host: Node) -> void:
	seed(9)
	await e.setup(host)
	var root := e.root
	Fixture.add_floor(root, 600.0)
	e.p.max_hp = 1.0e6
	e.p.hp = e.p.max_hp
	var em := (load("res://scenes/enemy_manager.tscn") as PackedScene).instantiate() as EnemyManager
	root.add_child(em)
	em.patrol_groups().clear()
	await e.frames(4)
	await e.prep(Vector3.ZERO)
	var b := em.spawn(&"bulwark", Vector3(30.0, 0.0, 0.0), true) as VerbBoss
	await e.frames(2)
	b.set_physics_process(false)
	var s := _shape(b.shield_node)
	TestLib.check(b.shield_node != null and b.shield_node.visible and b.shield_is_up, "BULWARK starts with its shield up")
	TestLib.check(float(s["depth"]) > 0.3 and absf(float(s["width"]) - 1.5) < 0.1 and absf(float(s["height"]) - 1.8) < 0.05, "BULWARK's shield is a curved shell, not a flat card: %.2f m deep, %.2f m wide, %.2f m tall (a card is 0 deep)" % [s["depth"], s["width"], s["height"]])
	TestLib.check(float(s["side"]) > 45.0 and float(s["side"]) < 62.0, "the shell wraps the arc that blocks shots: it reaches %.0f degrees to each side of the body (the block arc is 60)" % float(s["side"]))
	TestLib.check(bool(s["uv"]) and int(s["tris"]) >= 24 and int(s["tris"]) <= 64, "the shell carries the hex picture and stays cheap: uv %s, %d triangles (24..64)" % [s["uv"], s["tris"]])
	var mat := b.shield_node.get_active_material(0) as StandardMaterial3D
	TestLib.check(mat != null and mat.albedo_texture != null and mat.cull_mode == BaseMaterial3D.CULL_DISABLED, "the shell is drawn from both sides with the shield picture")
	# it still behaves as the shield did: a hit flashes it, enough damage breaks it
	var h0 := b.hp
	b.damage(500.0)
	TestLib.check(is_equal_approx(b.hp, h0), "the shell still stops every shot")
	em.clear()
	var t := em.spawn(&"shield", Vector3(20.0, 0.0, 8.0), true) as Specialist
	await e.frames(2)
	if t != null:
		t.set_physics_process(false)
		var s2 := _shape(t.shield_node)
		TestLib.check(float(s2["depth"]) > 0.3, "the shield trooper's ward is the same curved shell (%.2f m deep)" % float(s2["depth"]))
		var hp0 := t.shield_hp
		t.shield_hit(hp0 + 1.0, t.global_position)
		TestLib.check(t.shield_hp <= 0.0 and not t.shield_node.visible, "and it still breaks and goes out when its strength is spent")
	else:
		TestLib.check(false, "a shield trooper can be spawned")
	Sfx.boss_active = false
	await e.teardown()
