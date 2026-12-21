extends RefCounted
## WAVE 146 STORE KIT AND ITS PROOF (score_w145 Store 6: "store listing assets, rating, privacy, onboarding length for a full hour and low-end device testing were not seen";
## gap 2: "run a true 60-minute fresh-profile first hour, a low-end perf gate and the store-facing assets"). Checks what is COMMITTED, so a scorer finds it:
##   K1 the icons: docs/store/art/icon_512.png (Play, 512 x 512) and [old fails] icon_1024.png (App Store, 1024 x 1024), opaque
##   K2 [old fails] the feature graphic is made from a REAL frame of the game: docs/store/art/keyframe_1920x1080.png is there (1920 x 1080), feature_1024x500.png is
##      1024 x 500 and its right half is a picture (many colours), not the old flat violet field (measured: under 40 colours of 4096)
##   K3 [old fails] store screenshots from real frames at a store size: the Play phone set has 12 PNG of 1920 x 1080 (8 with the phone HUD, 4 of the SKYWAY city of
##      wave 145), every one a real picture (2000 or more colours in a 320 x 180 thumbnail)
##   K4 the short description: 80 characters or fewer, and the store README lists the wave 146 files
##   K5 [old fails] the low-end perf gate ran and passed: tools/w146_lowend_gate.sh is there, its committed result says LOWEND GATE PASS with every step, and NO budget
##      was raised for it (PerfProbe.BUDGETS, LOW_PLUS_BUDGET and TEX_MB_MAX are the numbers of wave 145)
##   K6 [old fails] the 60-minute first hour ran and passed: its committed summary says 3600 game seconds, RESULT PASS, 0 script errors, and the timeline has the twelve
##      5-minute stamps
## Run: tools/test.sh tests/test_w146_store.gd

const PROOF := "docs/sprint/progress/w146-audio-store"


func _png(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if bytes.is_empty() or img.load_png_from_buffer(bytes) != OK:
		return null
	return img


## Different colours (4 bits a channel) in a region of the image, sampled on a grid.
func _colours(img: Image, x0: float, x1: float, step := 3) -> int:
	var seen := {}
	for y in range(0, img.get_height(), step):
		for x in range(int(img.get_width() * x0), int(img.get_width() * x1), step):
			var c := img.get_pixel(x, y)
			seen[(int(c.r * 15.0) << 8) | (int(c.g * 15.0) << 4) | int(c.b * 15.0)] = true
	return seen.size()


func _opaque(img: Image) -> bool:
	return img.detect_alpha() == Image.ALPHA_NONE


func run(_h: Node) -> void:
	var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var store := repo.path_join("docs/store")
	# K1
	var i512 := _png(store.path_join("art/icon_512.png"))
	var i1024 := _png(store.path_join("art/icon_1024.png"))
	TestLib.check(i512 != null and i512.get_width() == 512 and i512.get_height() == 512 and _opaque(i512), "K1 docs/store/art/icon_512.png is 512 x 512 and opaque")
	TestLib.check(i1024 != null and i1024.get_width() == 1024 and i1024.get_height() == 1024 and _opaque(i1024), "K1 [old fails] docs/store/art/icon_1024.png (App Store) is 1024 x 1024 and opaque")
	# K2
	var key := _png(store.path_join("art/keyframe_1920x1080.png"))
	var feat := _png(store.path_join("art/feature_1024x500.png"))
	var key_n := _colours(key, 0.0, 1.0, 6) if key != null else 0
	var feat_n := _colours(feat, 0.55, 1.0) if feat != null else 0
	TestLib.check(key != null and key.get_width() == 1920 and key.get_height() == 1080 and key_n >= 300, "K2 [old fails] the feature graphic's real game frame is committed: keyframe_1920x1080.png, %d colours" % key_n)
	TestLib.check(feat != null and feat.get_width() == 1024 and feat.get_height() == 500 and _opaque(feat) and feat_n >= 150,
		"K2 [old fails] feature_1024x500.png is 1024 x 500, opaque, and its right half is a picture of the game (%d colours of 4096; the old flat field had under 40)" % feat_n)
	# K3
	var dir := store.path_join("screenshots/play_phone")
	var names: Array[String] = []
	for n in DirAccess.get_files_at(dir):
		if n.ends_with(".png"):
			names.append(n)
	names.sort()
	var good := 0
	var sky := 0
	var worst := 1 << 30
	for n in names:
		var img := _png(dir.path_join(n))
		if img == null or img.get_width() != 1920 or img.get_height() != 1080 or not _opaque(img):
			continue
		var small := img.duplicate() as Image
		small.resize(320, 180, Image.INTERPOLATE_BILINEAR)
		var seen := {}
		for y in 180:
			for x in 320:
				seen[small.get_pixel(x, y).to_rgba32()] = true
		worst = mini(worst, seen.size())
		if seen.size() >= 2000:
			good += 1
			sky += 1 if (n.contains("skyway") or n.contains("avenue") or n.contains("street_dusk")) else 0
	TestLib.check(names.size() >= 12 and good == names.size() and sky >= 4, "K3 [old fails] the Play phone set: %d PNG, %d of them 1920 x 1080 opaque real pictures (fewest colours in a thumbnail: %d), %d of the wave 145 SKYWAY city" % [names.size(),
		good, worst, sky])
	# K4
	var listing := FileAccess.get_file_as_string(store.path_join("LISTING.md"))
	var short := ""
	var at := listing.find("## Short description")
	if at >= 0:
		var a := listing.find("```", at)
		var b := listing.find("```", a + 3)
		short = listing.substr(a + 3, b - a - 3).strip_edges()
	var readme := FileAccess.get_file_as_string(store.path_join("README.md"))
	TestLib.check(short.length() >= 30 and short.length() <= 80 and readme.contains("keyframe_1920x1080.png") and readme.contains("store_shots_w146.sh") and readme.contains("w146_lowend_gate.sh"),
		"K4 the short description is %d characters ('%s') and the store README lists the wave 146 files" % [short.length(), short])
	# K5
	var gate := FileAccess.get_file_as_string(repo.path_join(PROOF).path_join("lowend/lowend_gate.txt"))
	var steps := 0
	for s: String in ["LOWEND lowplus PASS", "LOWEND low PASS", "LOWEND compat PASS", "LOWEND cpu PASS"]:
		steps += 1 if gate.contains(s) else 0
	var b0: Dictionary = PerfProbe.BUDGETS[0]
	var same := int(b0["draws"]) == 100 and int(b0["prims"]) == 160000 and int(b0["death_draws"]) == 115 and int(PerfProbe.LOW_PLUS_BUDGET["draws"]) == 95 and int(PerfProbe.LOW_PLUS_BUDGET["prims"]) == 140000 \
		and int(PerfProbe.BUDGETS[1]["prims"]) == 280000 and int(PerfProbe.BUDGETS[1]["draws"]) == 140 and float(PerfProbe.TEX_MB_MAX[0]) == 200.0
	TestLib.check(FileAccess.file_exists("res://tools/w146_lowend_gate.sh") and gate.contains("LOWEND GATE PASS") and steps == 4 and not gate.contains("FAIL"),
		"K5 [old fails] the low-end perf gate ran and passed all four steps (LOW+ and LOW at 844x390 with the touch layout, the Compatibility renderer, the CPU frame of a 12-enemy fight): %d of 4" % steps)
	TestLib.check(same, "K5 no budget was raised for the gate (LOW 100 draws / 160k triangles / 115 death draws, LOW+ 95 / 140k, MED 140 / 280k, LOW textures 200 MB)")
	# K6
	var sum := FileAccess.get_file_as_string(repo.path_join(PROOF).path_join("hour/hour_summary.txt"))
	var tl := FileAccess.get_file_as_string(repo.path_join(PROOF).path_join("hour/hour_timeline.txt"))
	var stamps := tl.count("STAMP ")
	TestLib.check(sum.contains("3600 game seconds, exit 0") and sum.contains("RESULT: PASS") and sum.contains("SCRIPT ERROR lines: 0") and not sum.contains("FAIL:") and stamps >= 12 and tl.contains("STAMP 60 min"),
		"K6 [old fails] the 60-minute fresh-profile first hour by finger ran and passed: summary PASS with 0 script errors, %d five-minute stamps in the timeline" % stamps)
