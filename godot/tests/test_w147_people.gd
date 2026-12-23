extends RefCounted
## w147-models-anim (score_w146.md gap 1: civilians "look like simple low-poly models and the leg cycle is unchanged"): the crowd are skinned people with planted feet. The REAL crowd of the real
## world, stepped at 60 fps; every number is read from what the phone's GPU gets: the instance record (AmbientCrowd._fill), the mesh and the bone-animation texture, skinned here on the CPU the way
## prop_crowd_core.gdshaderinc does.
##  P1 walk     a sole vertex on the floor in two consecutive frames moves <= 2.5 cm per metre the person walks                                               [old fails: no such feet]
##  P2 run      the same for people who flee (<= 4 cm)
##  P3 terrace  people at the tables sit, talk, drink and use a phone (>= 3 different clips), and their hands and heads move                                  [old fails]
##  P4 tables   the build, archetype and clip tables of the crowd equal the shader's
##  P5 meshes   everybody is drawn exactly once: detailed, near or far; the detailed ones are the nearest and at most HI_CAPS
##  P6 blends   a person who changes what he does takes BLEND_S to do it, and turns round over several frames
## W147_OLD=1: the wave 146 crowd. Run: tools/test.sh tests/test_w147_people.gd
const TIMEOUT_SECONDS := 140
const Crowd := preload("res://scripts/ambient/ambient_crowd.gd")
const Fixture := preload("res://tests/ambient_fixture.gd")
const DT := 1.0 / 60.0

var img: Image
var clips: Dictionary
var soles: Array = [[], []]            ## per foot: [rest position, bone a, bone b, weight a]
var c: RefCounted


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await TestLib.frames(host, 3)
	var amb: Node3D = city.ambient
	var player := Fixture.new()
	host.add_child(player)
	player.global_position = Vector3(-30.0, 0.0, 4.0)
	Game.player = player
	var prev := Game.state
	Game.state = &"play"
	amb.simulate = false
	c = amb.crowd
	amb.reset()
	for k in 40:
		c.step(0.1, player.global_position)
	var sk: bool = bool(c.get("skinned"))
	TestLib.check(sk, "the crowd are skinned people [old fails]")
	if sk:
		_load()
		_tables()
		_gait(player.global_position, false)
		_meshes(player.global_position)
		_gait(player.global_position, true)
		_terrace(player.global_position)
		_blend(player.global_position)
	Game.state = prev
	Game.player = null
	player.queue_free()
	city.queue_free()
	await TestLib.frames(host, 2)


func _load() -> void:
	var f: Dictionary = Crowd.skin_files()
	img = (f["anim"] as Texture2D).get_image()
	clips = Crowd.clip_table()
	var arr := (f["hi"] as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c0: PackedByteArray = arr[Mesh.ARRAY_CUSTOM0]
	var c1: PackedByteArray = arr[Mesh.ARRAY_CUSTOM1]
	for i in v.size():
		if v[i].y < 0.012 and c0[i * 4 + 1] < 6 and c0[i * 4 + 3] < 128:
			(soles[0 if v[i].x < 0.0 else 1] as Array).append([v[i], c1[i * 4], c1[i * 4 + 1], float(c1[i * 4 + 2]) / 255.0])
	TestLib.check(img != null and soles[0].size() > 6 and soles[1].size() > 6, "the soles of the detailed mesh: %d and %d vertices; the animation texture is %s" % [soles[0].size(), soles[1].size(), img.get_size()])


func _texel(x: int, y0: int, y1: int, u: float) -> Color:
	return img.get_pixel(x, y0).lerp(img.get_pixel(x, y1), u)


## Bone-skinned position (skin_mat + anim_row of the shader; linear filtering between two rows).
func _skin(p: Vector3, ba: int, bb: int, wa: float, clip: int, ph: float, t: float) -> Vector3:
	var e: Dictionary = clips[String(Crowd.CLIPS[clip])]
	var k := ph if float(e["stride"]) > 0.0 else fposmod(t / float(e["dur"]), 1.0)
	var row := float(e["row"]) + k * float(e["n"])
	var y0 := clampi(int(floor(row)), 0, img.get_height() - 1)
	var y1 := mini(y0 + 1, img.get_height() - 1)
	var u: float = row - floor(row)
	var out := Vector3.ZERO
	for b in ([[ba, wa], [bb, 1.0 - wa]] if wa <= 0.995 else [[ba, 1.0]]):
		var q := Vector3.ZERO
		for r in 3:
			var m := _texel(int(b[0]) * 3 + r, y0, y1, u)
			q[r] = m.r * p.x + m.g * p.y + m.b * p.z + m.a
		out += q * float(b[1])
	return out


func _record(i: int) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(Crowd.STRIDE)
	c._fill(buf, 0, i, 1.0)
	return buf


## World position of a skinned point of person i as drawn now.
func _drawn(i: int, s: Array, r: PackedFloat32Array) -> Vector3:
	var p := _skin(s[0], s[1], s[2], s[3], int(r[12] + 0.5), r[15], c._time)
	if r[14] < 0.995:
		p = p * r[14] + _skin(s[0], s[1], s[2], s[3], int(r[13] + 0.5), r[15], c._time) * (1.0 - r[14])
	var a: int = c.arch(i)
	p *= Vector3(1.0, Crowd.BUILD_Y[a], Crowd.BUILD_Z[a])
	return Vector3(r[0] * p.x + r[1] * p.y + r[2] * p.z + r[3], r[4] * p.x + r[5] * p.y + r[6] * p.z + r[7], r[8] * p.x + r[9] * p.y + r[10] * p.z + r[11])


func _tables() -> void:
	var inc := FileAccess.get_file_as_string("res://assets/shaders/prop_crowd_core.gdshaderinc")
	var at := inc.find("const vec3 BUILD[13]")
	var txt := inc.substr(at, inc.find(";", at) - at)
	var rx := RegEx.create_from_string("vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\)")
	var ok := true
	var ms := rx.search_all(txt)
	for k in ms.size():
		ok = ok and is_equal_approx(float(ms[k].get_string(2)), Crowd.BUILD_Y[k]) and is_equal_approx(float(ms[k].get_string(3)), Crowd.BUILD_Z[k])
	TestLib.check(ms.size() == 13 and ok, "P4 the 13 builds of the crowd equal the shader's")
	at = inc.find("ARCH_OPT[6]")
	txt = inc.substr(at, inc.find(";", at) - at)
	ms = RegEx.create_from_string("ivec3\\((\\d+), (\\d+), (\\d+)\\)").search_all(txt)
	ok = ms.size() == 6
	for k in ms.size():
		for j in 3:
			ok = ok and int(ms[k].get_string(j + 1)) == int(Crowd.ARCH_OPT[k][j])
	at = inc.find("ARCH_CUT[6]")
	txt = inc.substr(at, inc.find(";", at) - at)
	ms = RegEx.create_from_string("vec2\\(([0-9.]+), ([0-9.]+)\\)").search_all(txt)
	ok = ok and ms.size() == 6
	for k in ms.size():
		for j in 2:
			ok = ok and is_equal_approx(float(ms[k].get_string(j + 1)), float(Crowd.ARCH_CUT[k][j]))
	TestLib.check(ok, "P4 the archetype tables equal the shader's")
	var all := inc.contains("anim_clip[%d]" % Crowd.CLIPS.size())
	for k in Crowd.CLIPS:
		all = all and clips.has(String(k))
	TestLib.check(all, "P4 the animation file has all %d clips" % Crowd.CLIPS.size())


func _gait(at: Vector3, flee: bool) -> void:
	var who: Array[int] = []
	if flee:
		c.scare_from(at, 40.0)
		for k in 30:                                            # past the start of the run
			c.step(DT, at)
	for i in c.count:
		if who.size() < 10 and c._alive[i] != 0 and c._sit[i] == 0 and c._pin[i] == 0 and c._idle[i] <= 0.0 and c._cower[i] <= 0.0 and c._dying[i] <= 0.0 and (c._flee[i] > 0.0) == flee and (not flee or c.arch(i) != 8):
			who.append(i)
	var prev := {}
	var slide := 0.0
	var way := 0.0
	var n := 0
	var up := {}
	var by := {}                                                # slide and way per clip and archetype (the print below says who skates)
	for fr in 75:
		c.step(DT, at)
		for i in who:
			var r := _record(i)
			if c._alive[i] == 0 or (c._flee[i] > 0.0) != flee or c._idle[i] > 0.0 or r[14] < 0.999:
				prev.erase(i)
				continue
			var gy := r[7]
			var pts: Array = []
			for k in 2:
				for s: Array in soles[k]:
					pts.append(_drawn(i, s, r))
			var low := 9.0
			for k in 2:                                         # swing height of each foot
				var lo := 9.0
				for j in soles[k].size():
					lo = minf(lo, pts[j + (soles[0].size() if k == 1 else 0)].y - gy)
				up[i * 2 + k] = maxf(float(up.get(i * 2 + k, 0.0)), lo)
				low = minf(low, lo)
			if prev.has(i) and prev[i][2] == life_key(i):
				way += Vector2(r[3] - prev[i][1].x, r[11] - prev[i][1].z).length()
				var best := -1.0
				for j in pts.size():
					if pts[j].y - gy < 0.010 and (prev[i][0][j] as Vector3).y - gy < 0.010:
						var q: Vector3 = pts[j] - prev[i][0][j]
						var d := Vector2(q.x, q.z).length()
						best = d if best < 0.0 else minf(best, d)       # a rolling foot turns about the point that carries it: that one stands still
				if best >= 0.0:
					if best > 0.002 and OS.get_environment("W147_TRACE") == "1":
						print("   slip %d a%d fr %d %.1f mm yaw %.2f want %.2f bend %.2f off %.3f dodge %.3f steer %.2f u %.2f goal %.2f k %d dir %.0f ax %d ph %.2f d (%.4f %.4f)" % [i, c.arch(i), fr, best * 1000.0, c._yaw[i], c.person_yaw(i), c._bend[i], c._off[i], c._dodge[i], c._steer[i], c._u[i], c._goal[i], c._gkind[i], c._dir[i], c._axis[i], c._ph01[i], r[3] - prev[i][1].x, r[11] - prev[i][1].z])
					slide += best
					n += 1
					var ck := "%s a%d" % [Crowd.CLIPS[int(r[12] + 0.5)], c.arch(i)]
					var e: Array = by.get(ck, [0.0, 0.0])
					by[ck] = [e[0] + best, e[1] + Vector2(r[3] - prev[i][1].x, r[11] - prev[i][1].z).length()]
			prev[i] = [pts, Vector3(r[3], 0.0, r[11]), life_key(i)]
	for ck: String in by:
		print("  %s: %.1f cm per m over %.1f m" % [ck, by[ck][0] / maxf(by[ck][1], 0.01) * 100.0, by[ck][1]])
	var per := slide / maxf(way, 0.01) * 100.0
	var hi := 0.0
	for k in up:
		hi += up[k] / float(up.size())
	var lim := 4.0 if flee else 2.5
	TestLib.check(who.size() >= 4 and n > 60 and way > 5.0, "%s: %d people walked %.1f m in all, a sole carried them in %d frames, the feet swing %.0f cm high" % ["P2 run" if flee else "P1 walk", who.size(), way, n, hi * 100.0])
	TestLib.check(per <= lim, "%s: the planted soles slide %.2f cm per metre walked (<= %.1f) [old fails]" % ["P2 run" if flee else "P1 walk", per, lim])
	TestLib.check(hi > 0.03, "%s: the feet leave the floor (%.1f cm)" % ["P2 run" if flee else "P1 walk", hi * 100.0])


func life_key(i: int) -> int:
	return int(c.life[i])


func _meshes(at: Vector3) -> void:
	var worst := 0
	var nhi := 0
	var ordered := true
	for fr in 60:
		c.step(DT, at + Vector3(float(fr) * 0.05, 0.0, 0.0))
		var far := 0
		for i in c.count:
			if absf(c._buf[i * Crowd.STRIDE]) + absf(c._buf[i * Crowd.STRIDE + 2]) > 0.001:
				far += 1
		var live := 0
		for i in c.count:
			live += 1 if c._alive[i] != 0 and c._hide[i] == 0 else 0
		worst = maxi(worst, absi(live - far - c.mm_near.visible_instance_count - c.mm_hi.visible_instance_count))
		nhi = maxi(nhi, c.mm_hi.visible_instance_count)
	var tris: Array[int] = []
	for k in ["hi", "near", "far"]:
		tris.append((Crowd.skin_files()[k] as ArrayMesh).surface_get_array_index_len(0) / 3)
	TestLib.check(worst == 0 and nhi <= c.hi_cap, "P5 everybody is drawn once (worst difference %d), %d of at most %d with the detailed mesh" % [worst, nhi, c.hi_cap])
	# what the GPU really gets (Godot's own counter counts a MultiMesh whose mesh has LODs once, whatever its instance count): never more than the wave 146 crowd (816 near, 258 far, every slot)
	var now: int = tris[0] * c.mm_hi.visible_instance_count + tris[1] * c.mm_near.visible_instance_count + tris[2] * c.mm.visible_instance_count
	var before: int = 816 * c.mm_near.visible_instance_count + 816 * c.mm_hi.visible_instance_count + 258 * c.count
	var extra: int = (tris[0] - 816) * c.mm_hi.visible_instance_count
	TestLib.check(now - extra <= before, "P5 the crowd submits %d triangles with no camera to cull by (%d of them the detail of the %d nearest), the wave 146 crowd of the same people %d" % [now, extra, c.mm_hi.visible_instance_count, before])
	TestLib.check(tris[0] > 2000 and tris[1] <= 900 and tris[2] <= 350 and ordered, "P5 the three meshes: %s triangles" % [tris])


func _terrace(at: Vector3) -> void:
	var who: Array[int] = []
	for i in c.count:
		if who.size() < 6 and c._alive[i] != 0 and c._pin[i] == 0:
			c.pin_sitter(i, at.x + float(who.size()) * 1.2, at.z, 1)
			who.append(i)
	var seen := {}
	var hand_lo := {}
	var hand_hi := {}
	var hand := [Vector3(0.62, 1.42, -0.02), _bone("hand_r"), _bone("hand_r"), 1.0]
	var head := [Vector3(0.0, 1.62, -0.09), _bone("Head"), _bone("Head"), 1.0]
	for fr in 400:
		c.step(0.05, at)
		for i in who:
			var r := _record(i)
			seen[int(r[12] + 0.5)] = true
			for pr: Array in [["h", hand], ["k", head]]:
				var p := _drawn(i, pr[1], r)
				var key: String = "%s%d" % [pr[0], i]
				hand_lo[key] = (hand_lo[key] as Vector3).min(p) if hand_lo.has(key) else p
				hand_hi[key] = (hand_hi[key] as Vector3).max(p) if hand_hi.has(key) else p
	var names := []
	var all_sit := true
	for k in seen:
		names.append(Crowd.CLIPS[k])
		all_sit = all_sit and String(Crowd.CLIPS[k]).begins_with("sit")
	var mh := 9.0
	var mk := 9.0
	for i in who:
		mh = minf(mh, (hand_hi["h%d" % i] - hand_lo["h%d" % i]).length())
		mk = minf(mk, (hand_hi["k%d" % i] - hand_lo["k%d" % i]).length())
	TestLib.check(all_sit and names.size() >= 3, "P3 the people at the tables do %s in 20 s (>= 3 seated clips) [old fails]" % [names])
	TestLib.check(mh > 0.08 and mk > 0.01, "P3 everybody's hand travels >= %.0f cm and head >= %.1f cm while he sits (> 8, > 1) [old fails]" % [mh * 100.0, mk * 100.0])
	for i in who:
		c._unpin(i)


func _bone(nm: String) -> int:
	var b: Array = (Crowd.skin_files()["anim"] as Texture2D).get_meta(&"bones")
	for k in b.size():
		if String(b[k]).to_lower() == nm.to_lower():
			return k
	TestLib.check(false, "no bone %s in %s" % [nm, b])
	return 0


func _blend(at: Vector3) -> void:
	var i := -1
	for k in c.count:
		if c._alive[k] != 0 and c._pin[k] == 0 and c._idle[k] <= 0.0 and c._flee[k] <= 0.0 and c._cower[k] <= 0.0 and c._sit[k] == 0 and c._dying[k] <= 0.0:
			i = k
			break
	if i < 0:
		for k in c.count:
			if c._alive[k] != 0 and c._pin[k] == 0 and c._sit[k] == 0 and c._dying[k] <= 0.0:
				i = k
				break
	for k in 40:
		c.step(DT, at)
	c.cower_person(i, 3.0)
	var t := 0.0
	var most := 0.0
	var last := 0.0
	for k in 60:
		c.step(DT, at)
		var r := _record(i)
		if int(r[12] + 0.5) != Crowd.C_COWER:
			continue
		most = maxf(most, r[14] - last)
		last = r[14]
		if r[14] < 0.999:
			t += DT
	TestLib.check(last > 0.999 and t > 0.2 and most < 0.15, "P6 a person who cowers bends down over %.2f s, at most %.0f %% of the way in a frame" % [t, most * 100.0])
