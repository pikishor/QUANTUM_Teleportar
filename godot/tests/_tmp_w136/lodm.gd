extends RefCounted
const TIMEOUT_SECONDS := 300
const Lib := preload("res://tests/w120_reach_lib.gd")
var L: Lib

func _prims(h: Node) -> int:
	return h.get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)

func _avg(h: Node) -> float:
	var s := 0.0
	for i in 20:
		await L.f(1)
		s += _prims(h)
	return s / 20.0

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
	var rt := fwd.cross(Vector3.UP)
	var base := p.global_position
	await L.f(30)
	for case in ["stalker", "shield_bearer", "hiveling"]:
		for d in [16.0, 20.0]:
			em.clear(); w.clear_all()
			await L.f(10)
			var a: float = await _avg(h)
			var nodes: Array = []
			var at: Vector3 = base + fwd * float(d) + rt * 2.0
			if case == "stalker":
				var e := em.spawn(&"stalker", at, false)
				e.set_physics_process(false)
				nodes = [e]
			else:
				nodes = w.spawn_group(StringName(case), at, 1, &"", 0.0, false)
			await L.f(10)
			var b: float = await _avg(h)
			var res := "%s d%d: +%d" % [case, d, int(b - a)]
			for bias in [0.5, 0.3]:
				for n in nodes:
					for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
						(mi as MeshInstance3D).lod_bias = bias
				var c: float = await _avg(h)
				res += "  bias %.1f: +%d" % [bias, int(c - a)]
			print("LODM ", res)
	TestLib.check(true, "done")
	await L.finish()
