extends RefCounted
## w149-look: the roof clutter that the building it stands on hides from the street is not drawn, and nothing that can be seen is left out.
##  #1 a good part of the roof clutter round the spawn is left out for a street camera                                        [old fails: all of it is drawn]
##  #2 for every instance left out, lines from cameras all over the window's reach to the top of the instance pass through its building
##  #3 a camera that climbs, or stands on a roof, gets them back at once
##  (test_world still checks that every instance is in the window when the height of the eye is not given; this file checks what the live camera leaves out)
## W149R_OLD=1: everything is drawn. Run: tools/test.sh tests/test_w149_roofs.gd
const TIMEOUT_SECONDS := 140


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


func run(h: Node) -> void:
	seed(20260101)
	var city := City.new()
	h.add_child(city)
	for i in 3:
		await h.get_tree().process_frame
	city.set_quality(1)
	var st: Object = city._stream
	var cam := Vector2(Game.SPAWN.x, Game.SPAWN.z)
	st.cam_y = 2.6
	st.eye_known = true
	st.update(cam, true)
	var out := 0
	var tris := 0
	var seen := 0
	var lines := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for f in city.stream_families():
		if f.roof.is_empty():
			continue
		out += f.roof_out
		tris += f.roof_out * f.tris
		var drawn := {}
		var buf: PackedFloat32Array = f.mm.buffer
		for i in f.shown:
			drawn[Vector2i(roundi(buf[i * f.stride + 3] * 50.0), roundi(buf[i * f.stride + 11] * 50.0))] = true
		for idx in f.cells.size():
			var c: PackedFloat32Array = f.cells[idx]
			var k := 0
			for o in range(0, c.size(), f.stride):
				var at := Vector3(c[o + 3], c[o + 7], c[o + 11])
				var info: PackedFloat32Array = f.roof[idx]
				var tall := info[k]
				k += 5
				if Vector2(at.x, at.z).distance_to(cam) > f.fade_end() * 0.95 or drawn.has(Vector2i(roundi(at.x * 50.0), roundi(at.z * 50.0))):
					continue
				for q in 4:
					var a := rng.randf() * TAU
					var r := 13.0 * sqrt(rng.randf())
					var eye := Vector3(cam.x + cos(a) * r, rng.randf_range(1.0, 10.5), cam.y + sin(a) * r)
					if city.is_inside_building(eye):
						continue
					lines += 1
					var top := at + Vector3(0, tall, 0)
					var hit := false
					var d := eye.distance_to(top)
					for s in 80:                                     # the last 40 metres before the instance: its own roof is there
						if city.is_inside_building(top.move_toward(eye, minf(0.25 + 0.5 * float(s), d))):
							hit = true
							break
					if not hit:
						seen += 1
	ok(out > 40 and tris > 2500, "#1 from the street %d pieces of roof clutter (%d triangles) behind their own roof edge are not drawn" % [out, tris])
	ok(lines > 100 and seen == 0, "#2 none of them could be seen (%d of %d lines of sight reach one)" % [seen, lines])
	st.cam_y = 90.0
	city._stream.update(cam)
	var left := 0
	for f in city.stream_families():
		left += 0 if f.roof.is_empty() else f.roof_out
	ok(left == 0, "#3 a camera that has climbed over the roofs gets all of them in the same frame (%d left out)" % left)
	city.queue_free()
