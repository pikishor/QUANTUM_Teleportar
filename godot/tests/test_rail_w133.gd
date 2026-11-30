extends RefCounted
## WAVE 133 ONE TRACK (agent w133-fixes, owner round 8 item 6: "railway tracks etc look different"). Every place track is built, measured from the meshes the game draws:
##   RailKit (every line, ground / cutting / viaduct / tunnel / station / level crossing: the bed with the shader's sleepers, rails of RAIL_HW x RAIL_TOP at GAUGE),
##   BridgeWorld (the railway's water viaducts: before, a second trestle track with brown wooden sleepers every 0.85 m and round rails was drawn ON the line's own track),
##   OutskirtsKit._mine (the OLD MINE's spur: before, a 1.5 m gauge with wooden sleepers every 2 m).
##   1. No water viaduct of the railway draws a second track (BridgeWorld builds no structure mesh for a rail bridge; its deck collider stays).
##   2. The line's own chunk over every water viaduct has its rails: rail heads at RAIL_TOP over the bed, GAUGE apart, on both tracks.
##   3. The mine's spur: the rails GAUGE apart with RailKit's rail section, sleepers of RailKit's size, pitch and colour.
##   4. The shader's sleepers are RailKit's numbers (pitch, half length, colour), so the bed of every line, tier and renderer shows the same sleepers.
## The look: tools/bot.sh res://tests/bot_rail_ships.gd (RS_VIEWS "r:mountain:1215:3.5:1.4:25" is the NORTH VIADUCT over the water; "r:mountain:650:..." a dry viaduct).
## Fail-first: W133RAIL_OLD=1 tools/test.sh tests/test_rail_w133.gd (RailKit.UNIFIED off: parts 1 and 3 fail).
## Run: tools/test.sh tests/test_rail_w133.gd

const TIMEOUT_SECONDS := 120


func run(h: Node) -> void:
	RailNet.ensure()
	Bridges.ensure()
	# 1. no second track on the water viaducts
	var rail_bridges := Bridges.of_kind(&"rail")
	TestLib.check(rail_bridges.size() >= 1, "the railway crosses water on %d viaducts" % rail_bridges.size())
	var bw := BridgeWorld.new()
	h.add_child(bw)
	await TestLib.frames(h, 2)
	var drawn: Array[String] = []
	var decks := 0
	for b in rail_bridges:
		var holder := bw.get_node_or_null(NodePath(String(b["id"])))
		if holder == null:
			drawn.append("%s: not built" % b["id"])
			continue
		if holder.get_node_or_null("Structure") != null:
			drawn.append("%s: own trestle track" % b["id"])
		if bw.bodies.has(b["id"]):
			decks += 1
	TestLib.check(drawn.is_empty(), "[old fails] no water viaduct of the railway draws a second track over the line's own (%s)" % ", ".join(drawn))
	TestLib.check(decks == rail_bridges.size(), "every water viaduct keeps its deck collider (%d of %d)" % [decks, rail_bridges.size()])
	bw.queue_free()
	# 2. the line's own chunk over each water viaduct has its rails
	var missing: Array[String] = []
	for b in rail_bridges:
		var r := RailNet.route(StringName(b["route"]))
		var i_mid := (int(b["i0"]) + int(b["i1"])) / 2
		for rg: Vector2i in RailKit.chunk_ranges(r):
			if i_mid < rg.x or i_mid >= rg.y:
				continue
			var ch := RailKit.build_chunk(r, rg.x, rg.y)
			var org: Vector3 = ch["origin"]
			var F := RailKit.frames(r)
			var f: Dictionary = F[i_mid]
			var k := float((r["k"] as PackedFloat32Array)[i_mid])
			var found := 0
			for lane in [-1.0, 1.0]:
				for side in [-1.0, 1.0]:
					var lat: float = float(lane) * RailNet.HALF_SEP * k + float(side) * RailNet.GAUGE * 0.5
					var want := RailKit.fp(F, i_mid, lat, RailNet.RAIL_TOP) - org
					if _has_vertex_near(ch["mesh"], want, 0.12):
						found += 1
			if found < 4:
				missing.append("%s: %d of 4 rails at %s" % [b["id"], found, f["p"]])
	TestLib.check(missing.is_empty(), "the line's own track runs over every water viaduct: 4 rail heads at RAIL_TOP, GAUGE apart (%s)" % ", ".join(missing))
	# 3. the mine's spur
	OutskirtsSites.ensure()
	var mine: Dictionary = {}
	for st: Dictionary in OutskirtsSites.list:
		if StringName(st["kind"]) == &"mine":
			mine = st
	TestLib.check(not mine.is_empty(), "the OLD MINE site exists")
	if not mine.is_empty():
		var out := OutskirtsKit.build(mine)
		var mesh: ArrayMesh = out["mesh"]
		var arr := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var sleeper_v := 0
		var rail_x := {}
		for i in verts.size():
			var c := cols[i]
			if absf(c.r - RailKit.SLEEPER_COL.r) < 0.01 and absf(c.g - RailKit.SLEEPER_COL.g) < 0.01 and absf(c.b - RailKit.SLEEPER_COL.b) < 0.01 and absf(absf(verts[i].x) - RailKit.SLEEPER_HALF) < 0.01:
				sleeper_v += 1
			if absf(c.r - RailKit.RAIL.r) < 0.01 and absf(c.g - RailKit.RAIL.g) < 0.01 and absf(c.b - RailKit.RAIL.b) < 0.01 and verts[i].y > 0.2 and verts[i].y < 0.4:
				rail_x[snappedf(absf(verts[i].x), 0.001)] = true
		var want_n := int(32.0 / RailKit.SLEEPER_PITCH)
		var inner := false
		var outer := false
		for x: float in rail_x.keys():
			inner = inner or absf(x - (RailNet.GAUGE * 0.5 - RailKit.RAIL_HW)) < 0.003
			outer = outer or absf(x - (RailNet.GAUGE * 0.5 + RailKit.RAIL_HW)) < 0.003
		var gauge_ok := inner and outer
		TestLib.check(gauge_ok, "[old fails] the mine's rails are the railway's: GAUGE %.3f m apart, rail head %.2f m wide (rail faces at %s)" % [RailNet.GAUGE, RailKit.RAIL_HW * 2.0, str(rail_x.keys())])
		TestLib.check(sleeper_v >= want_n * 8, "[old fails] the mine's sleepers are the railway's: %.2f m long, every %.2f m, the same colour (%d sleeper ends, want %d sleepers)" % [RailKit.SLEEPER_HALF * 2.0, RailKit.SLEEPER_PITCH, sleeper_v / 8, want_n])
	# 4. the shader's sleepers are RailKit's
	var src := (load("res://assets/shaders/rail_kit.gdshader") as Shader).code
	var col := "vec3(%s, %s, %s)" % [_g(RailKit.SLEEPER_COL.r), _g(RailKit.SLEEPER_COL.g), _g(RailKit.SLEEPER_COL.b)]
	TestLib.check(src.contains("UV.y / %s" % _g(RailKit.SLEEPER_PITCH)) and src.contains("dl < %s" % _g(RailKit.SLEEPER_HALF)) and src.contains("< %s" % _g(RailKit.SLEEPER_FILL)) and src.contains(col),
			"the bed shader draws RailKit's sleepers (pitch %s, half length %s, fill %s, colour %s)" % [_g(RailKit.SLEEPER_PITCH), _g(RailKit.SLEEPER_HALF), _g(RailKit.SLEEPER_FILL), col])


static func _g(v: float) -> String:
	return String.num(v, 2)


static func _has_vertex_near(m: ArrayMesh, p: Vector3, tol: float) -> bool:
	for s in m.get_surface_count():
		var verts: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.distance_to(p) < tol:
				return true
	return false
