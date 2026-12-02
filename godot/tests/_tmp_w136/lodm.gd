extends RefCounted
const TIMEOUT_SECONDS := 400
const Lib := preload("res://tests/w120_reach_lib.gd")
var L: Lib

func _prims(h: Node) -> int:
	return h.get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)

func _delta(h: Node, nodes: Array) -> float:
	var s := 0.0
	for i in 8:
		for n in nodes: (n as Node3D).visible = true
		await L.f(3)
		var a := _prims(h)
		for n in nodes: (n as Node3D).visible = false
		await L.f(3)
		s += a - _prims(h)
	for n in nodes: (n as Node3D).visible = true
	return s / 8.0

func run(h: Node) -> void:
	L = Lib.new()
	await L.start(h)
	var p := L.p
	var em := Game.enemies as EnemyManager
	var w := AlienWorld.instance
	w.force_active = true
	w.ambient_enabled = false
	var yaw := p.camera_rig.yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var base := p.global_position
	await L.f(30)
	for c in ["stalker", "shield_bearer", "hiveling"]:
		for d in [12.0, 18.0, 24.0]:
			em.clear(); w.clear_all()
			await L.f(6)
			var at: Vector3 = base + fwd * float(d)
			var nodes: Array = []
			if c == "stalker":
				var e := em.spawn(&"stalker", at, false)
				e.set_physics_process(false)
				nodes = [e.model]
			else:
				for a in w.spawn_group(StringName(c), at, 1, &"", 0.0, false):
					nodes.append((a as AlienCreature).model)
			await L.f(6)
			var res := "%s d%d:" % [c, d]
			for bias in [1.0, 0.5, 0.3, 0.2]:
				for n in nodes:
					for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
						(mi as MeshInstance3D).lod_bias = bias
				var v: float = await _delta(h, nodes)
				res += "  b%.1f %d" % [bias, int(v)]
			print("LODM ", res)
	TestLib.check(true, "done")
	await L.finish()
