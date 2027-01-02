extends RefCounted
## w149-speed: the windows of the city's prop families follow the LENS, not only the camera's place (scripts/world/city_stream.gd `view_on`, city.gd `view_of`).
## The budget freed for the other parts of the wave comes from here, so the test holds both sides: fewer triangles, and never a hole in the picture.
##   V1 [old fails] at the spawn, looking along the avenue, the windowed families submit at most 66 % of the triangles of the whole disc
##   V2 whatever way the lens points (24 headings x 4 pitches, 3 places): every instance within its family's fade distance that stands inside the lens's wedge, or
##      within the reach of its mesh of it, is in the window of the SAME frame (the lens is turned after the city's _process, as the camera rig does). Roof clutter
##      behind its own parapet (w149-look) may be left out only when a line from the camera's own eye proves that it cannot be seen
##   V3 a spin of 47 degrees a frame for 40 frames, and a cut to the opposite heading: complete in every frame
##   V4 looking straight down, and an orthogonal camera: the whole disc
##   V5 City.update_streaming (tests, cut cameras) gives the whole disc for every family, also right after a wedge
##   V6 a walk of 240 m with a swinging lens: complete in every frame; the windows were rebuilt for the turn a few at a time
##   V9 a jump of 90 m without a turn after the city's own update (teleport, warp, cut): complete in that same frame
##   V8 the reach the windows allow for an instance's mesh covers the mesh's real box
##   V7 the buildings, the far towers and the lamps keep the whole disc (shadow casters, big footprints, light)
## Run: tools/test.sh tests/test_w149_view_window.gd        Fail-first: W149V_OLD=1 tools/test.sh tests/test_w149_view_window.gd

const TIMEOUT_SECONDS := 120
const Stream := preload("res://scripts/world/city_stream.gd")

var city: City
var cam: Camera3D
var worst := ""


func _tris() -> int:
	var t := 0
	for f: Stream.Family in city.stream_families():
		if f.wedge:
			t += f.tris * (f.total if f.shown < 0 else f.shown)
	return t


## Instances of the wedge families that the lens can see (inside the wedge of half angle `half` around `dir`, or within `pad` metres of it) and that are within
## the family's fade distance, but are NOT in the drawn window. half < 0: the whole disc.
func _missing(at: Vector2, dir: Vector2, half: float, pad_unused: float, only_wedge := true) -> int:
	var miss := 0
	var c := cos(maxf(half, 0.0))
	var s := sin(maxf(half, 0.0))
	for f: Stream.Family in city.stream_families():
		if only_wedge and not f.wedge:
			continue
		if f.shown < 0 or not f.drawn:                                  # (w150: a family whose node is hidden on this tier has no window)
			continue                                                    # not windowed: everything is drawn
		var buf := f.mm.buffer
		var drawn := {}
		for i in f.shown:
			var o := i * f.stride
			drawn[Vector3i(roundi(buf[o + 3] * 8.0), roundi(buf[o + 7] * 8.0), roundi(buf[o + 11] * 8.0))] = true
		var reach := f.fade_end()
		var pad := f.reach
		var fam_miss := 0
		for ci in f.cells.size():
			var arr: PackedFloat32Array = f.cells[ci]
			for k in arr.size() / f.stride:
				var o := k * f.stride
				if f.rank_off >= 0 and f.keep < 1.0 and arr[o + f.rank_off] >= f.keep:
					continue
				var px := arr[o + 3] - at.x
				var pz := arr[o + 11] - at.y
				if px * px + pz * pz >= reach * reach:
					continue
				if half >= 0.0:
					var u := px * dir.x + pz * dir.y
					var sd := absf(px * dir.y - pz * dir.x)
					var perp := sd * c - u * s
					if perp > 0.0:
						var d := perp if u * c + sd * s >= 0.0 else sqrt(px * px + pz * pz)
						if d > pad:
							continue
				if not drawn.has(Vector3i(roundi(arr[o + 3] * 8.0), roundi(arr[o + 7] * 8.0), roundi(arr[o + 11] * 8.0))):
					if not f.roof.is_empty() and _behind_its_roof(Vector3(arr[o + 3], arr[o + 7] + (f.roof[ci] as PackedFloat32Array)[k * Stream.ROOF_N], arr[o + 11])):
						continue                                         # w149-look leaves it out: proved unseeable from THIS camera by a line of its own
					fam_miss += 1
		if fam_miss > 0 and worst == "":
			worst = "%s misses %d at %s dir %s" % [f.name, fam_miss, at, dir]
		miss += fam_miss
	return miss


## The line from the camera's eye to the top of a roof instance passes through a building (the instance's own parapet): it cannot be seen. Only when the city
## knows the eye (City.update_streaming gives none: then nothing may be left out).
func _behind_its_roof(top: Vector3) -> bool:
	if not bool(city._stream.eye_known):
		return false
	var eye := cam.global_position
	var d := eye.distance_to(top)
	for s in 80:
		if city.is_inside_building(top.move_toward(eye, minf(0.25 + 0.5 * float(s), d))):
			return true
	return false


func end_at() -> Vector2:
	return Vector2(cam.global_position.x, cam.global_position.z)


func _look(pos: Vector3, yaw: float, pitch: float) -> void:
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), pos)


## The frame as the game runs it: the city's _process has run with the lens of the frame before; the rig then turns the lens; the engine's pre-draw hook follows.
func _frame_then(pos: Vector3, yaw: float, pitch: float) -> int:
	await city.get_tree().process_frame
	_look(pos, yaw, pitch)
	city.call(&"_late_view")
	var v: Array = City.view_of(cam)
	return _missing(Vector2(pos.x, pos.z), v[0], v[1], Stream.VIEW_PAD)


func run(host: Node) -> void:
	city = (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 92.0
	host.add_child(cam)
	cam.make_current()
	await host.get_tree().physics_frame
	await host.get_tree().physics_frame
	city.set_quality(1)
	var spawn := Vector3(Game.SPAWN.x, 1.7, Game.SPAWN.z)
	var s2 := Vector2(spawn.x, spawn.z)

	# V1
	city.update_streaming(s2, true)
	var full := _tris()
	_look(spawn, 0.0, -0.08)
	for i in 14:
		await host.get_tree().process_frame
	city.call(&"_late_view")
	var lens := _tris()
	var v0: Array = City.view_of(cam)
	TestLib.check(float(v0[1]) > 0.6 and float(v0[1]) < 1.0, "the lens's flat wedge at the spawn is %.1f degrees to each side (92 degrees wide lens)" % rad_to_deg(float(v0[1])))
	TestLib.check(full > 20000 and lens <= int(0.66 * float(full)),
			"V1 [old fails] looking along the avenue the windowed prop families submit %d triangles, the whole disc %d (%.0f %%, at most 66 %%)" % [lens, full, 100.0 * float(lens) / float(maxi(full, 1))])
	TestLib.check(_missing(s2, v0[0], v0[1], Stream.VIEW_PAD) == 0, "V1 and nothing the lens can see is missing (%s)" % worst)

	# V2
	var miss := 0
	var looks := 0
	for place: Vector3 in [spawn, Vector3(214.0, 1.7, -188.0), Vector3(-96.0, 31.0, 140.0)]:
		_look(place, 0.0, 0.0)                                           # the windows follow a jump of the camera's PLACE in the city's own update (not what is tested here)
		for i in 3:
			await host.get_tree().process_frame
		for h in 24:
			for pitch: float in [0.0, -0.35, 0.3, -0.8]:
				miss += await _frame_then(place, TAU * float((h * 7) % 24) / 24.0, pitch)
				looks += 1
	TestLib.check(miss == 0, "V2 %d looks (24 headings x 4 pitches at 3 places, the lens turned after the city's own update): %d instances in the lens's view were missing (%s)" % [looks, miss, worst])

	# V3
	miss = 0
	var yaw := 0.3
	_look(spawn, yaw, -0.1)
	for i in 3:
		await host.get_tree().process_frame
	for i in 40:
		yaw += deg_to_rad(47.0)
		miss += await _frame_then(spawn, yaw, -0.1)
	miss += await _frame_then(spawn, yaw + PI, -0.1)
	TestLib.check(miss == 0, "V3 a spin of 47 degrees a frame for 40 frames and a cut to the opposite heading: %d missing (%s)" % [miss, worst])

	# V4
	_look(spawn + Vector3(0.0, 40.0, 0.0), 1.0, -1.45)
	for i in 3:
		await host.get_tree().process_frame
	await _frame_then(spawn + Vector3(0.0, 40.0, 0.0), 1.0, -1.45)
	var vd: Array = City.view_of(cam)
	var down_miss := _missing(s2, Vector2.ZERO, -1.0, 0.0)
	TestLib.check(float(vd[1]) < 0.0 and down_miss == 0, "V4 looking straight down there is no wedge: the whole disc is drawn (%d missing)" % down_miss)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_look(spawn, 1.0, 0.0)
	for i in 3:
		await host.get_tree().process_frame
	await _frame_then(spawn, 1.0, 0.0)
	var vo: Array = City.view_of(cam)
	TestLib.check(float(vo[1]) < 0.0 and _missing(s2, Vector2.ZERO, -1.0, 0.0) == 0, "V4 an orthogonal camera: the whole disc")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE

	# V5
	await _frame_then(spawn, 2.0, 0.0)
	city.update_streaming(s2, false)
	var api_miss := _missing(s2, Vector2.ZERO, -1.0, 0.0, false)
	TestLib.check(api_miss == 0, "V5 City.update_streaming right after a wedge (not forced, the camera has not moved): every family has its whole disc again (%d missing)" % api_miss)

	# V6
	miss = 0
	var st: Object = city.call(&"stream_object") if city.has_method(&"stream_object") else null
	var r0: int = int(st.get("view_rebuilds")) if st != null else 0
	var frames := 160
	for i in frames:
		var p := spawn + Vector3(0.0, 0.0, -1.5 * float(i))
		miss += await _frame_then(p, 0.9 * sin(float(i) * 0.11), -0.1)
	var r1: int = int(st.get("view_rebuilds")) if st != null else 0
	TestLib.check(miss == 0, "V6 a walk of %d m with a swinging lens: %d missing in %d frames (%s)" % [int(1.5 * float(frames)), miss, frames, worst])
	if Stream.view_on:
		TestLib.check(st != null and r1 - r0 > 0 and float(r1 - r0) / float(frames) < 12.0, "V6 the turn rebuilt %.1f windows a frame on average (of %d families)" % [float(r1 - r0) / float(frames), city.stream_families().size()])

	# V9: a jump of 90 m backwards without a turn, after the city's own update (a teleport, a warp, a cut): the wedge of the old place has nothing behind it
	for i in 3:
		await _frame_then(spawn, 0.0, -0.1)
	await host.get_tree().process_frame
	var jumped := spawn + Vector3(0.0, 0.0, 90.0)
	_look(jumped, 0.0, -0.1)
	city.call(&"_late_view")
	var v9: Array = City.view_of(cam)
	worst = ""
	miss = _missing(Vector2(jumped.x, jumped.z), v9[0], v9[1], Stream.VIEW_PAD)
	TestLib.check(miss == 0, "V9 a jump of 90 m backwards with the lens unturned, after the city's own update: %d missing in that frame (%s)" % [miss, worst])
	for i in 3:                                                          # the lamps and buildings (never wedged) follow in the city's own update, as before
		await host.get_tree().process_frame

	# cost of a window (reported; the limit is generous: the machine is shared)
	if st != null and Stream.view_on:
		var t0 := Time.get_ticks_usec()
		var n := 0
		for k in 12:
			st.set("view_dir", Vector2.from_angle(float(k) * 0.9))
			for f: Stream.Family in city.stream_families():
				if f.wedge:
					f.sig = -1
					st.call(&"rebuild", f, end_at(), true)
					n += 1
		var us := float(Time.get_ticks_usec() - t0) / float(maxi(n, 1))
		TestLib.check(us < 1500.0, "a family's window is built for a new heading in %.0f microseconds on average (%d windows; headless, no upload to a GPU)" % [us, n])

	# V8
	var reach_ok := true
	var reach_txt := ""
	for f: Stream.Family in city.stream_families():
		if not f.wedge or f.name == "Glow" or f.name == "Steam":
			continue
		var bb := f.mm.mesh.get_aabb()
		var far := 0.0
		var seen := 0
		for ci in f.cells.size():
			var arr: PackedFloat32Array = f.cells[ci]
			if arr.is_empty() or seen >= 60:
				continue
			seen += 1
			for corner in 8:
				var lp := bb.position + Vector3(bb.size.x if corner & 1 else 0.0, bb.size.y if corner & 2 else 0.0, bb.size.z if corner & 4 else 0.0)
				var wx := arr[0] * lp.x + arr[1] * lp.y + arr[2] * lp.z
				var wz := arr[8] * lp.x + arr[9] * lp.y + arr[10] * lp.z
				far = maxf(far, sqrt(wx * wx + wz * wz))
		if far > f.reach:
			reach_ok = false
			reach_txt += " %s %.1f > %.1f" % [f.name, far, f.reach]
	TestLib.check(reach_ok, "V8 no instance's mesh reaches farther from its origin than the reach its window allows for (measured on the meshes' boxes)%s" % reach_txt)

	# V7
	var whole := true
	var n_whole := 0
	for f: Stream.Family in city.stream_families():
		if f.name == "Lamps" or f.name.begins_with("Buildings_") or f.name.begins_with("Skyline_"):
			n_whole += 1
			whole = whole and not f.wedge and f.built_half < 0.0
	TestLib.check(whole and n_whole >= 5, "V7 the buildings, the far towers and the lamps (%d families) keep the whole disc" % n_whole)
	var end := Vector2(cam.global_position.x, cam.global_position.z)
	TestLib.check(_missing(end, Vector2.ZERO, -1.0, 0.0, false) - _missing(end, Vector2.ZERO, -1.0, 0.0, true) == 0, "V7 and their windows are complete")
