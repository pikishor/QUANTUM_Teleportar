extends RefCounted
## w137 integration: the LOW perf gate went over (total draws 104-107 of 100) when the traffic put a scooter in the staged view: a procedural body (VehicleCraftModels quad /
## scooter) drew Body + Trim + Chrome + three lamp surfaces up close AND far away, in the camera pass and the street mirror. Now (no limit raised):
##   * the three lamp strips are surfaces of the Body mesh, merged by VehicleVisual._merge_lamps into ONE "Lamps" surface (one merged mesh per kind, not per car);
##   * the shadow caster / mirror source of such a merged body is ONE surface (ShadowProxy._one_surface), wearing the body's dressed paint material;
##   * beyond LOD1_DIST a Body_LOD1 of two surfaces (paint with the trim / chrome colours as vertex colours, and the same Lamps) takes over, like the art models.
## Every check fails on the wave 136 code (the lamps were three nodes of their own; no proxy, no LOD). Run: tools/test.sh tests/test_w137_integration_draws.gd

func run(host: Node) -> void:
	for kind: StringName in [&"scooter", &"quad"]:
		var v := VehicleVisual.new()
		var root := v.build(kind, Color(0.2, 0.9, 1.0))
		host.add_child(root)
		await host.get_tree().process_frame
		TestLib.check(v.body != null and v.body.mesh != null, "%s: the visual has its Body mesh" % kind)
		if v.body == null or v.body.mesh == null:
			root.queue_free()
			continue
		var lamp_surfaces := 0
		var lamp_nodes := 0
		for s in v.body.mesh.get_surface_count():
			var m := v.body.mesh.surface_get_material(s)
			if m != null and m.resource_name == "Lamps":
				lamp_surfaces += 1
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if String(n.name) in ["Headlights", "Taillights", "Underglow"]:
				lamp_nodes += 1
		TestLib.check(lamp_surfaces == 1 and lamp_nodes == 0, "%s: ONE merged Lamps surface on the Body, no lamp nodes of their own (%d surfaces, %d nodes)" % [kind, lamp_surfaces, lamp_nodes])
		var v2 := VehicleVisual.new()
		var root2 := v2.build(kind, Color(0.9, 0.2, 0.2))
		host.add_child(root2)
		TestLib.check(v2.body != null and v2.body.mesh == v.body.mesh, "%s: two cars of the kind share one merged Body mesh" % kind)
		var proxy := v.body.get_node_or_null(NodePath(ShadowProxy.PROXY_NAME)) as MeshInstance3D
		TestLib.check(proxy != null and proxy.mesh != null and proxy.mesh.get_surface_count() == 1, "%s: the shadow caster is one surface (%s)" % [kind, proxy.mesh.get_surface_count() if proxy != null and proxy.mesh != null else -1])
		var mirror := v.body.get_node_or_null(^"MirrorSource") as MeshInstance3D
		TestLib.check(mirror != null and mirror.mesh != null and mirror.mesh.get_surface_count() == 1, "%s: the street mirror copies one surface" % kind)
		TestLib.check(proxy != null and proxy.get_surface_override_material(0) == v.body.get_surface_override_material(0), "%s: the caster wears the body's own dressed paint material" % kind)
		TestLib.check(v.body_lod1 != null and v.body_lod1.mesh != null and v.body_lod1.mesh.get_surface_count() == 2, "%s: a two-surface Body_LOD1 (paint + lamps)" % kind)
		if v.body_lod1 != null:
			TestLib.check(is_equal_approx(v.body.visibility_range_end, VehicleVisual.LOD1_DIST) and is_equal_approx(v.body_lod1.visibility_range_begin, VehicleVisual.LOD1_DIST),
				"%s: Body up to %.0f m, Body_LOD1 beyond" % [kind, VehicleVisual.LOD1_DIST])
			var paint := v.body_lod1.get_surface_override_material(0) as BaseMaterial3D
			TestLib.check(paint != null and paint == v.body.get_surface_override_material(0) and paint.vertex_color_use_as_albedo, "%s: the far paint IS the near paint material (a repaint reaches both)" % kind)
			TestLib.check(v.body_lod1.get_surface_override_material(1) is ShaderMaterial and v.body_lod1.get_surface_override_material(1) == v.body.get_surface_override_material(v.body.mesh.get_surface_count() - 1),
				"%s: the far lamps share the near lamp material (lights follow)" % kind)
			var cols: PackedColorArray = v.body_lod1.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var dark := 0
			for c in cols:
				if c.v < 0.2:
					dark += 1
			TestLib.check(dark > 0 and dark < cols.size(), "%s: the far trim stays dark (%d of %d vertices)" % [kind, dark, cols.size()])
			TestLib.check(v.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] == null, "%s: the near Body has no vertex colours (vertex colour as albedo changes nothing up close)" % kind)
		root.queue_free()
		root2.queue_free()
		await host.get_tree().process_frame
