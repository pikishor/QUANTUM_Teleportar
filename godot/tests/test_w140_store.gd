extends RefCounted
## Wave 140, STORE READINESS (docs/sprint/score_w139.md section 10: "no hosted privacy URL, no store-size screenshots, the AAB base over 200 MB").
## Every line marked P fails on the code before the wave (the tools, the page and the button did not exist; PRIVACY_URL was empty); G lines are guards.
##   P1  Play Asset Delivery: tools/release/asset_packs.py patches the engine's Gradle template and sorts an exported project into install-time asset packs
##       (textures, models, audio) by the SOURCE path of each imported file; scripts stay in the engine's pack; nothing is lost, changed or dropped
##   P2  a pack that fills up opens the next one by itself (qtTextures, qtTextures2 ...), and a second pass of Gradle moves nothing twice
##   P3  a built bundle is checked against Play's limits: base module 200 MB, a pack 1.5 GB; a bundle with the game in the base module fails
##   P4  only install-time delivery is accepted (the game has no Play Core library: a fast-follow pack could not be read), and the export script runs
##       install, then the export, then the check
##   P5  the pack plan from the real import of this project is inside the limits
##   G1  no export preset excludes game content to save size (quality is not reduced): the exclude filters are the ones from before the wave
##   P6  the hosted privacy page: docs/privacy/index.html is built from docs/PRIVACY_POLICY.md (same sections, no owner notes, no script, no outside request)
##   P7  ABOUT, by a real finger at 844x390: a PRIVACY POLICY button on the first page and on the policy page, on the screen, finger sized, and a tap opens the URL
##   P8  tools/release/store_shots.sh knows the store sizes (Play phone inside Play's 2:1 rule, Apple 6.9 inch 2868x1320) and refuses an unknown set
## Run: tools/test.sh tests/test_w140_store.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const TOOL := "res://tools/release/asset_packs.py"
const SETTINGS := "pluginManagement {\n}\n\ninclude ':assetPackInstallTime'\n"
const BUILD := "android {\n    assetPacks = [\":assetPackInstallTime\"]\n}\n"
const PACK := "plugins {\n    id 'com.android.asset-pack'\n}\nassetPack {\n    packName = \"assetPackInstallTime\"\n    dynamicDelivery {\n        deliveryType = \"install-time\"\n    }\n}\n"
var a: Audit
var repo := ""
var tmp := ""
var opened: Array[String] = []


func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


func _write(path: String, text: String, bytes := 0) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if bytes > 0:
		var b := PackedByteArray()
		b.resize(bytes)
		b.fill(7)
		f.store_buffer(b)
	else:
		f.store_string(text)
	f.close()


func _run(cmd: String, args: Array) -> Array:
	var out: Array = []
	var code := OS.execute(cmd, args, out, true)
	return [code, "\n".join(PackedStringArray(out))]


func _py(script: String, args: Array) -> Array:
	return _run("python3", ["-I", script] + args)


## Every file under `dir`, relative, with its size.
func _tree(dir: String, rel := "") -> Dictionary:
	var out := {}
	var d := DirAccess.open(dir.path_join(rel))
	if d == null:
		return out
	d.include_hidden = true
	for n in d.get_files():
		out[rel.path_join(n)] = FileAccess.get_file_as_bytes(dir.path_join(rel).path_join(n)).size()
	for n in d.get_directories():
		out.merge(_tree(dir, rel.path_join(n)))
	return out


## A Gradle template as the engine installs it, with an exported project in the engine's install-time pack.
func _template(dir: String) -> String:
	_write(dir.path_join("settings.gradle"), SETTINGS)
	_write(dir.path_join("build.gradle"), BUILD)
	_write(dir.path_join("assetPackInstallTime/build.gradle"), PACK)
	var assets := dir.path_join("assetPackInstallTime/src/main/assets")
	for i in 4:
		_write(assets.path_join("assets/textures/t%d.png.import" % i), "[remap]\n\nimporter=\"texture\"\npath.astc=\"res://.godot/imported/t%d.png-aa.astc.ctex\"\n" % i)
		_write(assets.path_join(".godot/imported/t%d.png-aa.astc.ctex" % i), "", 400000)
	_write(assets.path_join("assets/audio/shot.wav.import"), "[remap]\n\npath=\"res://.godot/imported/shot.wav-bb.sample\"\n")
	_write(assets.path_join(".godot/imported/shot.wav-bb.sample"), "", 90000)
	_write(assets.path_join("assets/models/car.glb.import"), "[remap]\n\npath=\"res://.godot/imported/car.glb-cc.scn\"\n")
	_write(assets.path_join(".godot/imported/car.glb-cc.scn"), "", 120000)
	_write(assets.path_join("scripts/player.gdc"), "", 5000)
	_write(assets.path_join("scenes/main.tscn.remap"), "[remap]\npath=\"res://.godot/exported/main.scn\"\n")
	_write(assets.path_join(".godot/exported/main.scn"), "", 3000)
	_write(assets.path_join("_cl_"), "x")
	return assets


func _where(build: String, file: String) -> String:
	var d := DirAccess.open(build)
	for m in d.get_directories():
		if FileAccess.file_exists(build.path_join(m).path_join("src/main/assets").path_join(file)):
			return m
	return ""


## A bundle: {path in the zip: bytes}.
func _aab(path: String, files: Dictionary) -> void:
	var z := ZIPPacker.new()
	z.open(path)
	for f: String in files:
		z.start_file(f)
		var b := PackedByteArray()
		if files[f] is String:
			b = (files[f] as String).to_utf8_buffer()
		else:
			b.resize(int(files[f]))
		z.write_file(b)
		z.close_file()
	z.close()


func _tap_id(id: String) -> bool:
	var c := a.find(a.controls(), id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	return true


func run(h: Node) -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	tmp = OS.get_temp_dir().path_join("w140_store_%d" % OS.get_process_id())
	_run("rm", ["-rf", tmp])
	var tool := ProjectSettings.globalize_path(TOOL)
	TestLib.check(FileAccess.file_exists(tool), "P1 tools/release/asset_packs.py is there")

	# --- P1: install into the template, then sort an exported project ---------------------------------------------------------------
	var build := tmp.path_join("build")
	_template(build)
	var before := _tree(build.path_join("assetPackInstallTime/src/main/assets"))
	var r := _py(tool, ["install", build])
	TestLib.check(r[0] == 0, "P1 install patches the Gradle template (%s)" % str(r[1]).strip_edges().right(160))
	var settings := _read(build.path_join("settings.gradle"))
	var gradle := _read(build.path_join("build.gradle"))
	TestLib.check(settings.contains("include ':assetPackInstallTime'") and settings.contains("asset_packs.py") and settings.contains("gradle.ext.qtAssetPacks"), "P1 settings.gradle keeps the engine's pack and gains the sorting step")
	TestLib.check(gradle.contains("assetPacks = [\":assetPackInstallTime\"] + gradle.ext.qtAssetPacks"), "P1 build.gradle hands the extra packs to the bundle")
	r = _py(tool, ["install", build])
	TestLib.check(r[0] == 0 and _read(build.path_join("settings.gradle")) == settings and _read(build.path_join("build.gradle")) == gradle, "P1 a second install changes nothing (no doubled block)")
	var inner := build.path_join("qt_asset_packs/asset_packs.py")
	TestLib.check(FileAccess.file_exists(inner), "P1 the Gradle project carries its own copy of the tool")
	r = _py(inner, ["split", build])
	TestLib.check(r[0] == 0, "P1 split sorts the export (%s)" % str(r[1]).strip_edges().right(200))
	TestLib.check(_where(build, ".godot/imported/t0.png-aa.astc.ctex") == "qtTextures", "P1 an imported texture goes to qtTextures, by the path of its SOURCE (it is in '%s')" % _where(build, ".godot/imported/t0.png-aa.astc.ctex"))
	TestLib.check(_where(build, ".godot/imported/shot.wav-bb.sample") == "qtAudio", "P1 a sound goes to qtAudio")
	TestLib.check(_where(build, ".godot/imported/car.glb-cc.scn") == "qtModels", "P1 a model goes to qtModels")
	for keep in ["scripts/player.gdc", "assets/textures/t0.png.import", ".godot/exported/main.scn", "_cl_"]:
		TestLib.check(_where(build, keep) == "assetPackInstallTime", "P1 %s stays in the engine's pack" % keep)
	var after := {}
	var d := DirAccess.open(build)
	for m in d.get_directories():
		var part := _tree(build.path_join(m).path_join("src/main/assets"))
		for f: String in part:
			if after.has(f):
				TestLib.check(false, "P1 %s is in one pack only" % f)
			after[f] = part[f]
	TestLib.check(after == before, "P1 every exported file is still there with its size: nothing dropped, nothing changed (%d of %d files)" % [after.size(), before.size()])
	for m in ["qtTextures", "qtAudio", "qtModels"]:
		var g := _read(build.path_join(m).path_join("build.gradle"))
		TestLib.check(g.contains("com.android.asset-pack") and g.contains("packName = \"%s\"" % m) and g.contains("deliveryType = \"install-time\""), "P1 %s is an install-time asset pack module" % m)
	TestLib.check(not DirAccess.dir_exists_absolute(build.path_join("qtWorld")), "P1 a rule with no files makes no empty pack")

	# --- P2: a full pack opens the next one; a second pass moves nothing ------------------------------------------------------------------
	var b2 := tmp.path_join("build2")
	_template(b2)
	_py(tool, ["install", b2])
	var cfg_path := b2.path_join("qt_asset_packs/asset_packs.json")
	var cfg: Dictionary = JSON.parse_string(_read(cfg_path))
	cfg["fill_mb"] = 1                                                  # four textures of 0.4 MB: two fit in a 1 MB pack
	_write(cfg_path, JSON.stringify(cfg))
	r = _py(b2.path_join("qt_asset_packs/asset_packs.py"), ["split", b2])
	var t1 := _tree(b2.path_join("qtTextures/src/main/assets"))
	var t2 := _tree(b2.path_join("qtTextures2/src/main/assets"))
	TestLib.check(r[0] == 0 and t1.size() == 2 and t2.size() == 2, "P2 a pack that is full opens the next one: qtTextures %d files, qtTextures2 %d files" % [t1.size(), t2.size()])
	var whole := _tree(b2)
	r = _py(b2.path_join("qt_asset_packs/asset_packs.py"), ["split", b2])
	TestLib.check(r[0] == 0 and _tree(b2) == whole, "P2 a second pass (Gradle reads its settings more than once) leaves every file where it is")
	cfg["limits_mb"]["asset_pack"] = 0.2
	cfg["fill_mb"] = 0.2
	_write(cfg_path, JSON.stringify(cfg))
	var b3 := tmp.path_join("build3")
	_template(b3)
	_py(tool, ["install", b3])
	_write(b3.path_join("qt_asset_packs/asset_packs.json"), JSON.stringify(cfg))
	r = _py(b3.path_join("qt_asset_packs/asset_packs.py"), ["split", b3])
	TestLib.check(r[0] != 0 and str(r[1]).contains("FAIL"), "P2 a file larger than a whole pack stops the build with a message, it is not cut or left out (%s)" % str(r[1]).strip_edges().right(120))
	_py(tool, ["install", build])
	TestLib.check(not DirAccess.dir_exists_absolute(build.path_join("qtTextures")), "P2 install clears the packs of the export before (a file deleted from the project must not ship)")

	# --- P3: a built bundle against Play's limits ----------------------------------------------------------------------------------
	var manifest := "xx install-time xx"
	var good := tmp.path_join("good.aab")
	_aab(good, {"base/lib/arm64-v8a/libgodot_android.so": 3000000, "base/manifest/AndroidManifest.xml": "base", "assetPackInstallTime/assets/scripts/a.gdc": 1000, "assetPackInstallTime/manifest/AndroidManifest.xml": manifest,
		"qtTextures/assets/.godot/imported/t.ctex": 5000000, "qtTextures/manifest/AndroidManifest.xml": manifest, "BundleConfig.pb": "x"})
	r = _py(tool, ["check", good])
	TestLib.check(r[0] == 0 and str(r[1]).contains("base module") and str(r[1]).contains("qtTextures"), "P3 a bundle with the engine in the base and the game in packs passes (%s)" % str(r[1]).strip_edges().right(90))
	var fat := tmp.path_join("fat.aab")
	_aab(fat, {"base/lib/arm64-v8a/libgodot_android.so": 3000000, "base/assets/.godot/imported/t.ctex": 5000000, "base/manifest/AndroidManifest.xml": "base", "BundleConfig.pb": "x"})
	r = _py(tool, ["check", fat])
	TestLib.check(r[0] != 0 and str(r[1]).contains("no asset pack"), "P3 a bundle with the whole game in the base module fails")
	var mixed := tmp.path_join("mixed.aab")                             # checker: packs are there, but part of the game was left in the base as well
	_aab(mixed, {"base/lib/arm64-v8a/libgodot_android.so": 3000000, "base/assets/.godot/imported/t.ctex": 5000000, "base/manifest/AndroidManifest.xml": "base",
		"qtTextures/assets/.godot/imported/u.ctex": 5000000, "qtTextures/manifest/AndroidManifest.xml": manifest})
	r = _py(tool, ["check", mixed])
	TestLib.check(r[0] != 0 and str(r[1]).contains("sit in the base module"), "P3 a bundle with packs AND game files in the base module fails (%s)" % str(r[1]).strip_edges().right(120))
	var small_cfg: Dictionary = JSON.parse_string(_read(ProjectSettings.globalize_path("res://tools/release/asset_packs.json")))
	TestLib.check(int(small_cfg["limits_mb"]["base_module"]) == 200 and int(small_cfg["limits_mb"]["asset_pack"]) == 1500 and int(small_cfg["limits_mb"]["install_time_total"]) == 4000 and float(small_cfg["fill_mb"]) <= 1500.0,
		"P3 the limits in asset_packs.json are Play's: base 200 MB, a pack 1.5 GB, install-time packs 4 GB together")
	small_cfg["limits_mb"]["base_module"] = 2                           # the same check with a 2 MB base limit: the 3 MB engine is over it
	var lim := tmp.path_join("lim")
	_write(lim.path_join("asset_packs.json"), JSON.stringify(small_cfg))
	_write(lim.path_join("asset_packs.py"), _read(tool))
	r = _py(lim.path_join("asset_packs.py"), ["check", good])
	TestLib.check(r[0] != 0 and str(r[1]).contains("base module is"), "P3 a base module over the limit fails the check (%s)" % str(r[1]).strip_edges().right(110))
	small_cfg["limits_mb"]["base_module"] = 200
	small_cfg["limits_mb"]["asset_pack"] = 4
	small_cfg["fill_mb"] = 4
	_write(lim.path_join("asset_packs.json"), JSON.stringify(small_cfg))
	r = _py(lim.path_join("asset_packs.py"), ["check", good])
	TestLib.check(r[0] != 0 and str(r[1]).contains("qtTextures is"), "P3 a pack over the limit fails the check")
	var ff := tmp.path_join("ff.aab")
	_aab(ff, {"base/manifest/AndroidManifest.xml": "base", "qtWorld/assets/w.bin": 1000, "qtWorld/manifest/AndroidManifest.xml": "xx fast-follow xx"})
	r = _py(tool, ["check", ff])
	TestLib.check(r[0] != 0 and str(r[1]).contains("not install-time"), "P3 a bundle with a fast-follow pack fails: the game could not read it")

	# --- P4: delivery types and the export script ------------------------------------------------------------------------------------
	for p: Dictionary in small_cfg["packs"]:
		TestLib.check(str(p["delivery"]) == "install-time", "P4 pack %s is install-time (it arrives with the app, no download screen, no INTERNET permission)" % str(p["name"]))
	small_cfg["packs"][0]["delivery"] = "fast-follow"
	small_cfg["limits_mb"]["asset_pack"] = 1500
	small_cfg["fill_mb"] = 1400
	_write(lim.path_join("asset_packs.json"), JSON.stringify(small_cfg))
	r = _py(lim.path_join("asset_packs.py"), ["check", good])
	TestLib.check(r[0] != 0 and str(r[1]).contains("Play Core"), "P4 a fast-follow pack in the plan is refused with the reason")
	var export := _read("res://tools/export_android.sh")
	var i_tpl := export.find("tools/install_android_template.sh")
	var i_inst := export.find("asset_packs.py install android/build")
	var i_exp := export.find("--export-release \"Android AAB\"")
	var i_chk := export.find("asset_packs.py check \"$OUT\"")
	TestLib.check(i_tpl >= 0 and i_inst > i_tpl and i_exp > i_inst and i_chk > i_exp, "P4 export_android.sh aab: template, pack install, export, bundle check, in that order")
	TestLib.check(_read("res://tools/release/check_release_ready.sh").contains("asset_packs.py\" check"), "P4 the release check reads the bundle's modules")
	TestLib.check(not _read("res://export_presets.cfg").contains("permissions/internet=true"), "G1 INTERNET stays off")

	# --- P5: this project's own plan ------------------------------------------------------------------------------------------
	r = _py(tool, ["plan", "--json"])
	var plan = JSON.parse_string(str(r[1]).strip_edges().get_slice("\n", 0)) if r[0] == 0 else null
	TestLib.check(r[0] == 0 and plan is Dictionary, "P5 the pack plan of the real import is inside Play's limits (%s)" % str(r[1]).strip_edges().right(200))
	if plan is Dictionary:
		var mb: Dictionary = plan["packs_mb"]
		TestLib.check(float(mb.get("qtTextures", 0.0)) > 20.0 and float(mb.get("qtModels", 0.0)) > 1.0 and float(mb.get("qtAudio", 0.0)) > 1.0, "P5 textures, models and audio each have their pack %s" % str(mb))
		for n: String in mb:
			TestLib.check(float(mb[n]) <= 1500.0, "P5 %s is %.1f MB (limit 1500)" % [n, float(mb[n])])

	# --- G1: nothing is excluded to save size --------------------------------------------------------------------------------------
	var cf := ConfigFile.new()
	cf.load("res://export_presets.cfg")
	for s in ["preset.0", "preset.1", "preset.2"]:
		TestLib.check(str(cf.get_value(s, "exclude_filter", "")) == "tests/*, tools/*, ARCHITECTURE.md, assets/generated/*" and str(cf.get_value(s, "export_filter", "")) == "all_resources",
			"G1 %s exports every resource; only tests, tools and build intermediates are left out, as before the wave" % str(cf.get_value(s, "name", s)))
	_run("rm", ["-rf", tmp])

	# --- P6: the hosted privacy page ------------------------------------------------------------------------------------------
	var about := load("res://scripts/ui/about_screen.gd") as GDScript
	var url := str(about.get_script_constant_map().get("PRIVACY_URL", ""))
	TestLib.check(url.begins_with("https://") and url.ends_with("/privacy/"), "P6 AboutScreen.PRIVACY_URL is an https address of the hosted page ('%s')" % url)
	var page := _read(repo.path_join("docs/privacy/index.html"))
	var policy := _read(repo.path_join("docs/PRIVACY_POLICY.md"))
	TestLib.check(page.contains("<!doctype html>") and page.contains("<h1>Privacy Policy</h1>"), "P6 docs/privacy/index.html is there (GitHub Pages serves /docs: %s)" % url)
	var heads := 0
	var missing: Array[String] = []
	for ln in policy.get_slice("\n## Notes for the owner", 0).split("\n"):
		if ln.begins_with("## "):
			heads += 1
			if not page.contains("<h2>%s</h2>" % ln.substr(3).strip_edges()):
				missing.append(ln)
	TestLib.check(heads >= 8 and missing.is_empty(), "P6 the page has every section of the policy file (%d) %s" % [heads, str(missing)])
	TestLib.check(page.contains("does not collect, send, share or sell any personal information") and page.contains("children under 13"), "P6 and its statements, word for word")
	TestLib.check(not page.contains("Notes for the owner") and not page.contains("lawyer"), "P6 the owner's notes are not published")
	var low := page.to_lower()
	TestLib.check(not low.contains("<script") and not low.contains("src=") and not low.contains("href=") and not low.contains("@import") and not low.contains("url("), "P6 the page runs no script and asks no other host for anything: it collects nothing itself")
	r = _py(ProjectSettings.globalize_path("res://tools/release/make_privacy_page.py"), ["--check"])
	TestLib.check(r[0] == 0, "P6 the page is exactly what make_privacy_page.py builds from the policy file (%s)" % str(r[1]).strip_edges())
	TestLib.check(FileAccess.file_exists(repo.path_join("docs/.nojekyll")), "P6 docs/.nojekyll: Pages serves the folder as it is")
	TestLib.check(_read(repo.path_join("docs/store/README.md")).contains(url) and _read(repo.path_join("docs/store/LISTING.md")).contains(url), "P6 the store kit names the same URL for the consoles")
	var host := url.trim_prefix("https://").get_slice("/", 0)
	var origin := _run("git", ["-C", repo, "config", "--get", "remote.origin.url"])
	if origin[0] == 0 and str(origin[1]).contains("github.com"):
		var parts := str(origin[1]).strip_edges().trim_suffix(".git").split("/")
		var owner := parts[parts.size() - 2].get_slice(":", 1) if parts[parts.size() - 2].contains(":") else parts[parts.size() - 2]
		TestLib.check(host == "%s.github.io" % owner.to_lower() and url.contains("/%s/" % parts[parts.size() - 1]), "P6 the URL is this repository's GitHub Pages address (%s)" % url)

	# --- P8: store screenshot sizes ----------------------------------------------------------------------------------------------
	var shots := ProjectSettings.globalize_path("res://tools/release/store_shots.sh")
	r = _run("bash", [shots, "--list"])
	var sets := {}
	for ln in str(r[1]).split("\n", false):
		var wh := ln.get_slice(" ", 1).split("x")
		if wh.size() == 2:
			sets[ln.get_slice(" ", 0)] = Vector2i(int(wh[0]), int(wh[1]))
	TestLib.check(r[0] == 0 and sets.size() >= 4, "P8 store_shots.sh lists its sets %s" % str(sets))
	var pp: Vector2i = sets.get("play_phone", Vector2i.ZERO)
	TestLib.check(pp.x >= 1920 and pp.y >= 1080 and pp.x <= 3840 and pp.x <= pp.y * 2, "P8 the Play phone set is at least 1080p and inside Play's 2:1 rule (%s; the 844x390 test size is not)" % str(pp))
	TestLib.check(sets.get("apple_6_9", Vector2i.ZERO) == Vector2i(2868, 1320), "P8 the App Store 6.9 inch set is 2868x1320")
	TestLib.check(sets.get("apple_ipad_13", Vector2i.ZERO) == Vector2i(2752, 2064), "P8 the iPad 13 inch set is 2752x2064 (the iOS preset supports iPad)")
	for n: String in sets:
		var v: Vector2i = sets[n]
		TestLib.check(v.x > v.y and v.y >= 1080, "P8 %s is landscape and at least 1080 high" % n)
	r = _run("bash", [shots, "no_such_set"])
	TestLib.check(r[0] == 2, "P8 an unknown set is refused before anything is rendered")
	var sh := _read("res://tools/release/store_shots.sh")
	TestLib.check(sh.contains("BOT_USER_ARGS=\"--touch\""), "P8 the shots show the phone's touch HUD, not the desktop key hints")
	TestLib.check(sh.contains("bot_visual_qa.gd") and sh.contains("convert(\"RGB\")") and not sh.contains("resize") and not sh.contains("JPEG"), "P8 the shots are rendered at the store size by the game itself and kept lossless, RGB (no scaling, no JPEG)")

	# --- P7: the button, by finger ------------------------------------------------------------------------------------------------
	a = Audit.new()
	var ok := await a.boot(h, "w140store")
	TestLib.check(ok, "the game boots at 844x390 with the touch controls")
	if not ok:
		return
	about.set(&"opener", func(u: String) -> void: opened.append(u))
	TestLib.check(await a.goto(&"menu", ["menu_gear", "about"]) and a.hud.get(&"_about_open") == true, "EXTRAS > ABOUT opens under the finger")
	var vp := a.vp()
	for pass_i in 2:
		var where := "first page" if pass_i == 0 else "policy page"
		if pass_i == 1:
			var shown: Array = about.call(&"pages", UiUtil.font(), vp, UiUtil.menu_scale(vp))
			for _k in 6:
				if str(shown[int(about.get(&"page"))][0]) == "PRIVACY POLICY":
					break
				await _tap_id("about_next")
			TestLib.check(str(shown[int(about.get(&"page"))][0]) == "PRIVACY POLICY", "NEXT reaches the PRIVACY POLICY page")
		var list := a.controls()
		var c := a.find(list, "about_privacy")
		TestLib.check(not c.is_empty(), "P7 %s: a PRIVACY POLICY button is on the ABOUT screen" % where)
		if c.is_empty():
			continue
		var rect := a.hud_target(c)
		TestLib.check(a.px(rect.size.y) >= 43.5 and rect.position.x >= -0.5 and rect.end.x <= vp.x + 0.5 and rect.end.y <= vp.y + 0.5, "P7 %s: it is on the 844x390 screen and finger sized (%s)" % [where, str(rect)])
		for o: Dictionary in list:
			if String(o["id"]).begins_with("about_") and o["id"] != "about_privacy":
				TestLib.check(not a.hud_target(o).intersects(rect), "P7 %s: it does not lie over %s" % [where, o["id"]])
		var n := opened.size()
		var pg := int(about.get(&"page"))
		await _tap_id("about_privacy")
		TestLib.check(opened.size() == n + 1 and opened[opened.size() - 1] == url, "P7 %s: a tap opens the hosted policy (%s)" % [where, str(opened.slice(n))])
		TestLib.check(a.hud.get(&"_about_open") == true and int(about.get(&"page")) == pg, "P7 %s: ABOUT stays as it was behind the browser" % where)
	about.set(&"opener", Callable())
	await _tap_id("about_back")
	TestLib.check(a.hud.get(&"_about_open") != true, "BACK closes ABOUT")
	await a.to_root(&"menu")
	await a.shutdown()
