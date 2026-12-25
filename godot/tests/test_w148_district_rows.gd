extends RefCounted
## W148 THE DISTRICT ROWS (scripts/world/city_district_rows.gd, scripts/ambient/district_life.gd): SPICE BAZAAR, FORGE ROW, WASH LANE and HALO WALK, on the real world scene, headless.
##  D1 [old fails] every district has 5 rows of its own kind, spread over the quarter (not only near the spawn), each with shop rooms, tables and talkers
##  D2 every overhead piece ends in a facade on both sides and leaves 4.6 m over the road; nothing of a row stands on the road, in a building, in a door lane or on the walkers' band
##  D3 the rows cost no node: still one mesh with one surface; three levels, each lighter than the one before; nothing beyond FAR
##  D4 [old fails] from the avenue 120 m away the gates of a row of each district are in the frame of a phone (844 x 390)
##  D5 tables and shop fronts are solid
##  D6 [old fails] people sit, stand and talk, and keep the shops in all four districts, and nobody who is pinned floats off his spot
##  D7 [old fails] the sign letters are whole (35 dots each: A, 3 and - had one too many or too few and came out cut)
##  D8 no facade piece of the street kit (a column, a roll shutter, a stoop) stands inside a shop room
##  D10 [old fails] nobody who sits, talks or keeps a shop is turned into a 3D actor (it stood there with its arms down, and only two looks: MED and HIGH)
##  D11 [old fails] a sign's strokes are drawn wider than their dots (one dot was about a pixel on LOW and dropped out)
##  D9 from the next avenue at street level only the gates of a row are built (buildings stand between), from the air and from its own avenue all of it
## Old behaviour: W148W_OLD=1 (D7: the letters are data, no switch).

const TIMEOUT_SECONDS := 140.0
const Fixture := preload("res://tests/ambient_fixture.gd")
const Rows := preload("res://scripts/world/city_district_rows.gd")


func run(host: Node) -> void:
	host.get_tree().root.size = Vector2i(844, 390)
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await TestLib.frames(host, 3)
	var sd := StreetDetail.instance
	if not sd.built:
		sd.build()
	var dr: Rows = sd.district_rows
	dr.finish_geometry()                                                 # the meshes are made when first drawn (test_w148_rows_spread.gd); the checks below read them all
	var per := [[], [], [], []]
	for it: Dictionary in dr.items:
		(per[int(it["district"])] as Array).append(it)
	# D1
	var spread := []
	var ok := true
	for d in 4:
		var far := 0.0
		var rooms := 0
		var sit := 0
		var talk := 0
		for a: Dictionary in per[d]:
			rooms += (a["rooms"] as Array).size()
			for s: Array in a["sets"]:
				talk += 1 if s[2] else 0
				sit += 0 if s[2] else 1
			for b: Dictionary in per[d]:
				far = maxf(far, (a["mid"] as Vector3).distance_to(b["mid"]))
		spread.append("%s: %d rows over %.0f m, %d rooms, %d tables, %d talking" % [Rows.GATE_NAMES[d], per[d].size(), far, rooms, sit, talk])
		ok = ok and per[d].size() == Rows.PER_DISTRICT and far > 150.0 and rooms >= 6 and sit >= 10 and talk >= 6
	TestLib.check(ok, "D1 [old fails] every district has its rows (%s)" % "; ".join(PackedStringArray(spread)))
	# D2
	var ends := true
	var low := 99.0
	var bad: Array = []
	for it: Dictionary in dr.items:
		var line: float = it["line"]
		var a: int = it["a"]
		for st: Array in it["strings"]:
			ends = ends and city.is_inside_building(dr.world(a, line, st[0], float(st[1]) - 0.3, st[3])) and city.is_inside_building(dr.world(a, line, st[0], float(st[2]) + 0.3, st[3]))
	for lvl in ["full"]:
		for it: Dictionary in dr.items:
			var g: Dictionary = it[lvl]
			var vs: PackedVector3Array = g["v"] if g.has("v") else g["verts"]
			var o: Vector3 = it["pos"]
			for v in vs:
				var w := v + o
				if CityLayout.on_road(w.x, w.z, 0.0) and w.y > 0.3:
					low = minf(low, w.y)
	for s: Vector4 in dr.seats + dr.talkers:
		var lat := minf(absf(s.x - CityLayout.road_center(roundi((s.x + CityLayout.HALF) / CityLayout.PITCH))), absf(s.y - CityLayout.road_center(roundi((s.y + CityLayout.HALF) / CityLayout.PITCH))))
		if CityLayout.on_road(s.x, s.y, 0.0) or city.layout.lot_at(s.x, s.y, 0.2) != null or StreetClutter.blocks_lane(sd.lanes, s.x, s.y, 0.3) or absf(lat - 11.3) < 1.4:
			bad.append(s)
	for s: Vector4 in dr.keepers:
		if CityLayout.on_road(s.x, s.y, 0.0) or city.is_inside_building(Vector3(s.x, 1.0, s.y)):
			bad.append(s)
	TestLib.check(ends and low >= 4.6 and bad.is_empty() and not dr.items.is_empty(), "D2 the pieces end in facades (%s), the lowest hangs %.2f m over the road, nobody stands in the way (%d bad)" % [ends, low, bad.size()])
	# D3
	city.set_quality(1)
	var n0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var lods: bool = not dr.items.is_empty()
	for it: Dictionary in dr.items:
		lods = lods and int(it["tris_full"]) > int(it["tris_near"]) and int(it["tris_near"]) > int(it["tris_far"]) and int(it["tris_far"]) > 0
	var most := 0
	for it: Dictionary in dr.items:
		var m: Vector3 = it["mid"]
		sd.update(Vector2(m.x, m.z), true)
		most = maxi(most, sd.row_tris)
	sd.update(Vector2(9000, 9000), true)
	var none := sd.row_tris
	TestLib.check(lods and none == 0 and sd.mesh.get_surface_count() <= 1 and Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == n0, "D3 one mesh, no node, three levels; at most %d triangles under a row, %d far away" % [most, none])
	# D4
	var seen := 0
	for d in 4:
		var hit := false
		for it: Dictionary in per[d]:
			for e: float in [-1.0, 1.0]:
				var u: float = (it["u0"] if e < 0.0 else it["u1"])
				var eye: Vector3 = dr.world(it["a"], it["line"], u + e * 90.0, 0.0, 4.0)
				if absf(eye.x) > 340.0 or absf(eye.z) > 340.0:
					continue
				sd.update(Vector2(eye.x, eye.z), true)
				var gate: Vector3 = dr.world(it["a"], it["line"], u, 0.0, 6.0)
				hit = hit or (sd.row_tris > 0 and gate.distance_to(eye) < Rows.FAR and not _blocked(city, eye, gate))
		seen += 1 if hit else 0
	TestLib.check(seen == 4, "D4 [old fails] 90 m up the avenue the gate of a row is in sight in %d of 4 districts" % seen)
	# D5
	var solid := 0
	var tried := 0
	for d in 4:
		if per[d].is_empty():
			continue
		var it: Dictionary = per[d][0]
		var m: Vector3 = (it["solid"][0] as Array)[0]                       # the hero stands at the first shop front
		sd.update(Vector2(m.x, m.z), true)
		await host.get_tree().physics_frame
		await host.get_tree().physics_frame
		var space := city.get_world_3d().direct_space_state
		for bx: Array in it["solid"]:
			var c: Vector3 = bx[0]
			if Vector2(c.x - m.x, c.z - m.z).length() > 12.0:
				continue
			tried += 1
			var q := PhysicsPointQueryParameters3D.new()
			q.position = c
			q.collision_mask = Game.L_WORLD
			solid += 1 if not space.intersect_point(q, 1).is_empty() else 0
	TestLib.check(tried >= 8 and solid == tried, "D5 tables and shop fronts near the hero are solid (%d of %d)" % [solid, tried])
	await _people(host, city, per)
	# D7
	var cut: Array = []
	for k: String in StreetDetail.FONT:
		if String(StreetDetail.FONT[k]).length() != 35:
			cut.append(k)
	TestLib.check(cut.is_empty(), "D7 [old fails] all %d sign letters have 5 x 7 dots (cut: %s)" % [StreetDetail.FONT.size(), str(cut)])
	# D11
	var mb := Rows.MB.new()
	StreetDetail._text(mb, "I", Vector3.ZERO, Vector3.RIGHT, 0.7, Color.WHITE)          # dots of 0.1 m, the I is 3 dots wide
	var lo := 9.0
	var hi := -9.0
	for v: Vector3 in mb.verts:
		lo = minf(lo, v.x)
		hi = maxf(hi, v.x)
	TestLib.check(hi - lo > 0.32 and hi - lo < 0.36, "D11 [old fails] an I of 3 dots of 0.1 m is drawn %.3f m wide" % (hi - lo))
	# D9
	var lv := []
	if not dr.items.is_empty():
		var it0: Dictionary = dr.items[0]
		var um: float = (float(it0["u0"]) + float(it0["u1"])) * 0.5
		var next := Rows.world(it0["a"], it0["line"], um, 95.0)
		var own := Rows.world(it0["a"], it0["line"], um + 120.0, 0.0)
		for q: Array in [[next, 2.0], [next, 60.0], [own, 2.0]]:
			Rows.eye_y = q[1]
			lv.append(Rows.row_level(it0, Vector2(q[0].x, q[0].z)))
		Rows.eye_y = 0.0
	TestLib.check(lv == [3, 1, 1], "D9 the next avenue at street level, above it, the own avenue: levels %s (3 = gates only, 1 = body)" % str(lv))
	# D8
	var kit: RefCounted = city.street_kit()
	var rooms_n := 0
	var poke: Array = []
	for it: Dictionary in dr.items:
		for r: Array in it["rooms"]:
			rooms_n += 1
			var c := Rows.world(it["a"], it["line"], r[0], float(r[1]) * float(r[2]))              # the middle of the back wall
			for pl: Dictionary in kit.placements:
				var w: Vector3 = pl["pos"]
				var depth: float = {"DrShutter": 0.26, "KcPilaster": 0.33, "KcWindow": 0.3, "DrColonnade": 0.85, "DrStoop": 1.0}.get(kit.kind_name(int(pl["kind"])), 0.0)
				var du := absf(w.x - c.x) if int(it["a"]) == 0 else absf(w.z - c.z)
				var dv := absf(w.z - c.z) if int(it["a"]) == 0 else absf(w.x - c.x)
				if depth > 0.0 and w.y < 2.2 and du < Rows.ROOM_W * 0.5 + 0.8 and dv < 1.0 and dv < depth:
					poke.append("%s %.2f m deep, wall %.2f m out" % [kit.kind_name(int(pl["kind"])), depth, dv])
	TestLib.check(rooms_n > 0 and poke.is_empty(), "D8 no facade piece of the street kit stands inside one of the %d shop rooms (%s)" % [rooms_n, str(poke.slice(0, 6))])
	city.queue_free()
	await TestLib.frames(host, 2)


func _blocked(city: City, a: Vector3, b: Vector3) -> bool:
	for i in 40:
		if city.is_inside_building(a.lerp(b, float(i) / 40.0)):
			return true
	return false


func _people(host: Node, city: City, per: Array) -> void:
	var amb: Node3D = city.ambient
	var hero := Fixture.new()
	host.add_child(hero)
	var prev := Game.state
	Game.player = hero
	Game.state = &"play"
	amb.simulate = false
	var c: RefCounted = amb.crowd
	var got: Array = []
	var ok := true
	var off := 0
	for d in 4:
		if per[d].is_empty():
			ok = false
			continue
		var m: Vector3 = per[d][0]["mid"]
		hero.global_position = m
		amb.reset()
		var best := [0, 0, 0]
		for k in 80:
			c.step(0.1, m)
			for i in 3:
				var r: RefCounted = amb.rows[i]
				r.step(0.1, m)
				best[i] = maxi(best[i], r.sitting_near(m, 40.0))
				var st: Array[Vector4] = r.spots()
				if k == 79:
					for q in r._slot.size():
						if r._slot[q] >= 0 and c.is_seated(r._slot[q], r.pin_kind):
							var at: Vector3 = c.person_position(r._slot[q])
							off += 1 if Vector2(at.x - st[q].x, at.z - st[q].y).length() > 0.6 else 0
		if d == 0:
			await _actors(host, amb, c, m)
		got.append("%s %d sit, %d talk, %d keep shop" % [Rows.GATE_NAMES[d], best[0], best[1], best[2]])
		ok = ok and best[0] >= 2 and best[1] >= 2 and best[2] >= 1
	TestLib.check(ok and off == 0, "D6 [old fails] the rows are lived in: %s; %d off their spot" % ["; ".join(PackedStringArray(got)), off])
	TestLib.check(_posed > 0 and _walkers > 0 and _posed_as_actor == 0, "D10 [old fails] of %d people posed at a place %d became 3D actors (%d walkers did)" % [_posed, _posed_as_actor, _walkers])
	Game.state = prev
	Game.player = null
	hero.queue_free()


var _posed := 0
var _posed_as_actor := 0
var _walkers := 0


class Promoted extends RefCounted:                   ## the NpcLife's list, chosen by the test
	var actors: Array = []


## The people of the rows and the walkers near them are offered to the 3D actor pool as NpcLife would promote them.
func _actors(host: Node, amb: Node3D, c: RefCounted, m: Vector3) -> void:
	var pool: Node3D = amb.citizens
	var npc: RefCounted = pool.npc
	var cam: Camera3D = Game.camera
	Game.camera = null                                  # nobody counts as seen
	var list := Promoted.new()
	var posed: Array = []
	for r: RefCounted in amb.rows:
		for q in r._slot.size():
			if r._slot[q] >= 0 and c.is_seated(r._slot[q], r.pin_kind):
				posed.append(r._slot[q])
	var walkers: Array = []
	for i in c.count:
		if c.is_alive(i) and not c.is_pinned(i) and walkers.size() < 2:
			walkers.append(i)
	_posed = posed.size()
	pool.npc = list
	pool.reset()
	pool.cap = 4
	for who: int in posed:                               # each posed person in turn, from where it is
		list.actors = [who]
		pool.step(0.1, c.person_position(who))
		for s: Dictionary in pool.slots:
			_posed_as_actor += 1 if int(s["person"]) == who else 0
		pool.reset()
	for who: int in walkers:                             # the control: a walker does become one
		list.actors = [who]
		pool.step(0.1, c.person_position(who))
		_walkers += pool.active_count()
		pool.reset()
	pool.npc = npc
	Game.camera = cam
	await TestLib.frames(host, 1)
