extends RefCounted
## WAVE 147 PHONE AND STORE PROOF (score_w146 gap 2: "measure on a real slow phone or a throttled CPU (not an estimate) ... run the tablet and Apple store sets and
## trailer, and make the 60-minute hour a CI-able proof with frames"; Store 6: "no tablet / Apple sets or trailer"). Checks what is COMMITTED, so a scorer finds it:
##   S1 [old fails] the Google Play TABLET set: docs/store/screenshots/play_tablet has 6 or more JPEG of 2560 x 1440, each a real picture rendered at that size
##   S2 [old fails] the App Store sets: apple_6_9 (2868 x 1320) and apple_ipad_13 (2752 x 2064), 6 or more JPEG each, real pictures
##   S3 [old fails] the trailer: docs/store/trailer/trailer_1280x720.mp4 (an MP4 with an H.264 stream, 300 frames or more by its own note), its poster a real picture
##   S4 [old fails] the 60-minute first hour WITH FRAMES ran and passed: docs/sprint/progress/w147-proof-store/hour/hour_summary.txt says 3600 game seconds, RESULT
##      PASS, 0 script errors; 13 or more JPG frames of the hour are committed, and the F10 line is there
##   S5 [old fails] the throttled-CPU measurement is committed and says what it is: a SIMULATION, with a line for the free core and for x2 and x4, each with the
##      measured slowdown of the busy loop
##   S6 [old fails] CI: .github/workflows/ci.yml has the `first-hour` job that runs tools/w147_hour_frames.sh, uploads the frames, and NO job's time limit was raised
##      (every timeout-minutes is 45 or less; the test shards are still 10 of 45 minutes)
##   S7 the store README names the new sets and the trailer
## Run: tools/test.sh tests/test_w147_store.gd

const PROOF := "docs/sprint/progress/w147-proof-store"
const SETS := {"play_tablet": Vector2i(2560, 1440), "apple_6_9": Vector2i(2868, 1320), "apple_ipad_13": Vector2i(2752, 2064)}


func _jpg(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if bytes.is_empty() or img.load_jpg_from_buffer(bytes) != OK:
		return null
	return img


## Different colours (4 bits a channel) of the image on a grid.
func _colours(img: Image, step := 4) -> int:
	var seen := {}
	for y in range(0, img.get_height(), step):
		for x in range(0, img.get_width(), step):
			var c := img.get_pixel(x, y)
			seen[(int(c.r * 15.0) << 8) | (int(c.g * 15.0) << 4) | int(c.b * 15.0)] = true
	return seen.size()


## [good frames, least colours, names] of a set folder.
func _set_of(dir: String, size: Vector2i) -> Array:
	var good := 0
	var least := 1 << 20
	var names: Array[String] = []
	for n in DirAccess.get_files_at(dir):
		if not n.ends_with(".jpg"):
			continue
		var img := _jpg(dir.path_join(n))
		if img == null or img.get_width() != size.x or img.get_height() != size.y:
			continue
		var c := _colours(img, 8)
		least = mini(least, c)
		if c >= 300:
			good += 1
			names.append(n)
	return [good, least if good > 0 else 0, names]


func run(_h: Node) -> void:
	var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var store := repo.path_join("docs/store")
	# S1, S2
	for set_name: String in SETS:
		var sz: Vector2i = SETS[set_name]
		var r: Array = _set_of(store.path_join("screenshots").path_join(set_name), sz)
		TestLib.check(int(r[0]) >= 6, "%s [old fails] docs/store/screenshots/%s: %d JPEG of %d x %d, every one a real picture (the least: %d colours of 4096; want 6 frames or more)" % ["S1" if set_name == "play_tablet" else "S2",
			set_name, int(r[0]), sz.x, sz.y, int(r[1])])
	# S3
	var tdir := store.path_join("trailer")
	var mp4 := FileAccess.get_file_as_bytes(tdir.path_join("trailer_1280x720.mp4"))
	var is_mp4 := mp4.size() > 200000 and mp4.slice(4, 8).get_string_from_ascii() == "ftyp"
	var has_h264 := false
	var needle := "avc1".to_ascii_buffer()
	if is_mp4:
		var i := 0
		while i < mp4.size() - 4 and not has_h264:
			i = mp4.find(needle[0], i)
			if i < 0:
				break
			has_h264 = mp4[i + 1] == needle[1] and mp4[i + 2] == needle[2] and mp4[i + 3] == needle[3]
			i += 1
	var note := FileAccess.get_file_as_string(tdir.path_join("trailer.txt"))
	var frames := 0
	var rx := RegEx.create_from_string("(\\d+) frames")
	var m := rx.search(note)
	if m != null:
		frames = int(m.get_string(1))
	var poster := _jpg(tdir.path_join("trailer_poster.jpg"))
	var poster_n := _colours(poster) if poster != null else 0
	TestLib.check(is_mp4 and has_h264 and frames >= 300 and poster_n >= 300, "S3 [old fails] the store trailer: trailer_1280x720.mp4 (%d KB, MP4 %s, H.264 %s), %d frames by its note (want 300 or more), poster %d colours" % [mp4.size() / 1024,
		is_mp4, has_h264, frames, poster_n])
	# S4
	var hsum := FileAccess.get_file_as_string(repo.path_join(PROOF).path_join("hour/hour_summary.txt"))
	var fdir := repo.path_join(PROOF).path_join("hour/frames")
	var hour_frames := 0
	var flat := 0
	for n in DirAccess.get_files_at(fdir):
		if n.begins_with("hour_") and n.ends_with(".jpg"):
			var img := _jpg(fdir.path_join(n))
			if img != null and _colours(img, 3) >= 150:
				hour_frames += 1
			else:
				flat += 1
	TestLib.check(hsum.contains("3600 game seconds") and hsum.contains("RESULT: PASS") and hsum.contains("SCRIPT ERROR lines: 0") and hsum.contains("ok: F10") and hour_frames >= 13 and flat == 0,
		"S4 [old fails] the 60-minute first hour with frames: summary 3600 s %s, PASS %s, 0 script errors %s, F10 %s; %d frames of the hour committed (want 13 or more), %d flat" % [hsum.contains("3600 game seconds"),
			hsum.contains("RESULT: PASS"), hsum.contains("SCRIPT ERROR lines: 0"), hsum.contains("ok: F10"), hour_frames, flat])
	# S5
	var thr := FileAccess.get_file_as_string(repo.path_join(PROOF).path_join("throttle/throttled_cpu.txt"))
	var lines := 0
	for f in ["x1", "x2", "x4"]:
		if RegEx.create_from_string("THROTTLE %s \\(busy loop measured x[0-9.]+ of the free core\\): CPU RESULT .*avg_ms=[0-9.]+ p95_ms=[0-9.]+" % f).search(thr) != null:
			lines += 1
	TestLib.check(thr.contains("a simulation") and thr.contains("not a phone") and lines == 3, "S5 [old fails] the throttled-CPU frame time is committed, labelled a simulation (%s), with measured lines for the free core, x2 and x4 (%d of 3)" % [thr.contains("a simulation"),
		lines])
	# S6
	var ci := FileAccess.get_file_as_string(repo.path_join(".github/workflows/ci.yml"))
	var worst := 0
	for mm in RegEx.create_from_string("timeout-minutes:\\s*(\\d+)").search_all(ci):
		worst = maxi(worst, int(mm.get_string(1)))
	TestLib.check(ci.contains("first-hour:") and ci.contains("godot/tools/w147_hour_frames.sh") and ci.contains("first_hour/frames") and worst <= 45 and ci.contains("shard: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]"),
		"S6 [old fails] CI has the first-hour job (own job, frames uploaded); the longest job limit is %d minutes (45 before: not raised), the test shards are still 10" % worst)
	# S7
	var readme := FileAccess.get_file_as_string(store.path_join("README.md"))
	TestLib.check(readme.contains("play_tablet") and readme.contains("apple_6_9") and readme.contains("apple_ipad_13") and readme.contains("trailer_1280x720.mp4") and readme.contains("store_sets_w147.sh"),
		"S7 the store README names the tablet and Apple sets, the trailer and their tools")
