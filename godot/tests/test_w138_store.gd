extends RefCounted
## Wave 138, STORE READINESS (docs/sprint/score_w137.md section 10, score_w136.md section 10). S1, S2, S3, S5, S6 and S7 each fail on the code before the wave;
## S4 and the icon-layer line of S5 are guards (wave 137 already set the permission and the backup flag, the layers were already there).
##   S1  the version: project.godot carries config/version 1.0.0 or later, the three export presets carry the same name and one version code of 10000 or more,
##       tools/release/version.sh keeps them together, no workflow still names 0.1.0 (it was 0.1.0 / code 1, and project.godot had no version at all)
##   S2  ABOUT, opened by a real finger on the 844x390 phone, shows the version NUMBER (it showed "VERSION" and nothing: an unset application/config/version reads as "")
##   S3  the privacy policy is finished: docs/PRIVACY_POLICY.md (not a draft), and ABOUT has a PRIVACY POLICY page with the same sections in English, Spanish and Hindi,
##       reached with the NEXT button by a real finger
##   S4  what the policy says holds in the build: VIBRATE is the one permission, INTERNET is off, Android backup is off
##   S5  the boot splash is the game's own (it was the engine's logo), and the launcher icon layers of both Android presets exist
##   S6  the store kit: docs/store/ has the listing text inside the stores' length limits, the data safety and rating answers, a 512 px icon and a 1024x500 feature graphic
##   S7  the release check knows all of this (and fails a project without a version)
## Not new, kept as a guard (passes on the old code too): the VIBRATION toggle in OPTIONS, pressed by a real finger, silences the haptics.
## Run: tools/test.sh tests/test_w138_store.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const PRESETS := "res://export_presets.cfg"
var a: Audit
var repo := ""


func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


## The text of the first fenced block under `## heading` of a markdown file ("" when there is none).
func _block(md: String, heading: String) -> String:
	var at := md.find("\n## %s\n" % heading)
	if at < 0:
		return ""
	var open := md.find("```\n", at)
	var next := md.find("\n## ", at + 4)
	if open < 0 or (next >= 0 and open > next):
		return ""
	var close := md.find("\n```", open + 4)
	return md.substr(open + 4, close - open - 4).strip_edges() if close > open else ""


func _tap_id(id: String) -> bool:
	var c := a.find(a.controls(), id)
	if c.is_empty():
		return false
	await a.tap(a.centre_of(c))
	return true


func _semver(v: String) -> Array[int]:
	var m := RegEx.create_from_string("^(\\d+)\\.(\\d+)\\.(\\d+)$").search(v)
	var out: Array[int] = []
	if m != null:
		for i in [1, 2, 3]:
			out.append(int(m.get_string(i)))
	return out


func _sh(args: Array) -> Array:
	var out: Array = []
	var code := OS.execute("bash", args, out, true)
	return [code, "\n".join(PackedStringArray(out))]


func run(h: Node) -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var about := load("res://scripts/ui/about_screen.gd") as GDScript
	var pages_const: Array = about.get_script_constant_map()["PAGES"]

	# --- S1: one version, everywhere -------------------------------------------------------------------------------------
	var pv := str(ProjectSettings.get_setting("application/config/version", ""))
	var sv := _semver(pv)
	TestLib.check(sv.size() == 3 and sv[0] >= 1, "S1 project.godot carries a release version, MAJOR.MINOR.PATCH from 1.0.0 up ('%s')" % pv)
	var cf := ConfigFile.new()
	TestLib.check(cf.load(PRESETS) == OK, "export_presets.cfg reads")
	var codes := {}
	var android := 0
	for sec in cf.get_sections():
		if sec.ends_with(".options"):
			continue
		var opts := sec + ".options"
		var pname := str(cf.get_value(sec, "name", sec))
		if str(cf.get_value(sec, "platform", "")) == "Android":
			android += 1
			TestLib.check(str(cf.get_value(opts, "version/name", "")) == pv, "S1 preset %s carries the project's version (%s)" % [pname, str(cf.get_value(opts, "version/name", ""))])
			codes[int(cf.get_value(opts, "version/code", 0))] = true
			# S4
			var on: Array[String] = []
			for key in cf.get_section_keys(opts):
				if key.begins_with("permissions/") and cf.get_value(opts, key) is bool and cf.get_value(opts, key) == true:
					on.append(key.trim_prefix("permissions/"))
			TestLib.check(on == (["vibrate"] as Array[String]), "S4 preset %s asks for VIBRATE and for nothing else %s" % [pname, str(on)])
			TestLib.check(cf.get_value(opts, "user_data_backup/allow", true) == false, "S4 preset %s keeps the save out of cloud backup, as the policy says" % pname)
			# S5
			var missing: Array[String] = []
			for layer in ["main_192x192", "adaptive_foreground_432x432", "adaptive_background_432x432", "adaptive_monochrome_432x432"]:
				var path := str(cf.get_value(opts, "launcher_icons/" + layer, ""))
				if path == "" or not FileAccess.file_exists(path):
					missing.append(layer)
			TestLib.check(missing.is_empty(), "S5 preset %s has the launcher icon and the three adaptive layers %s" % [pname, str(missing)])
		else:
			TestLib.check(str(cf.get_value(opts, "application/short_version", "")) == pv, "S1 the iOS preset carries the project's version (%s)" % str(cf.get_value(opts, "application/short_version", "")))
			codes[int(str(cf.get_value(opts, "application/version", "0")))] = true
	TestLib.check(android == 2, "two Android presets (APK and AAB): %d" % android)
	TestLib.check(codes.size() == 1 and int(codes.keys()[0]) >= 10000, "S1 the three presets carry one version code, 10000 or more %s" % str(codes.keys()))
	var vs := ProjectSettings.globalize_path("res://tools/release/version.sh")
	var r := _sh([vs, "check"])
	TestLib.check(r[0] == 0, "S1 tools/release/version.sh check passes (exit %d: %s)" % [r[0], str(r[1]).strip_edges()])
	r = _sh([vs, "code", "57"])
	TestLib.check(r[0] == 0 and str(r[1]).strip_edges() == "10057", "S1 a CI build's version code is 10000 + the run number (run 57: %s)" % str(r[1]).strip_edges())
	r = _sh([vs, "name", "dev.57"])
	TestLib.check(r[0] == 0 and str(r[1]).strip_edges() == pv + "-dev.57", "S1 a CI build that is not a tag is named after the project's version (%s)" % str(r[1]).strip_edges())
	for wf in ["android.yml", "ios.yml"]:
		var text := _read(repo.path_join(".github/workflows").path_join(wf))
		TestLib.check(text != "" and not text.contains("0.1.0") and text.contains("tools/release/version.sh"), "S1 %s takes its version from tools/release/version.sh, not from a 0.1.0 written into it" % wf)
	TestLib.check(str(about.call(&"version")) == pv, "S1 ABOUT reads the same version (%s)" % str(about.call(&"version")))

	# --- S5: the boot splash -------------------------------------------------------------------------------------------------
	var splash := str(ProjectSettings.get_setting("application/boot_splash/image", ""))
	TestLib.check(splash != "" and FileAccess.file_exists(splash), "S5 the boot splash is an image of the game, not the engine's logo ('%s')" % splash)
	var bg: Variant = ProjectSettings.get_setting("application/boot_splash/bg_color")
	TestLib.check(_read("res://project.godot").contains("boot_splash/bg_color=") and bg is Color and (bg as Color).get_luminance() < 0.1, "S5 the splash stands on the game's dark background (%s)" % str(bg))
	TestLib.check(int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) == 4, "the game is sensor landscape")

	# --- S3: the privacy policy, as a document --------------------------------------------------------------------------------
	var policy := _read(repo.path_join("docs/PRIVACY_POLICY.md"))
	TestLib.check(policy != "" and not FileAccess.file_exists(repo.path_join("docs/PRIVACY_POLICY_DRAFT.md")), "S3 docs/PRIVACY_POLICY.md is there and the draft file is gone")
	TestLib.check(policy != "" and not policy.to_lower().contains("draft"), "S3 the policy is not a draft any more")
	var public_part := policy.substr(0, policy.find("## Notes for the owner")) if policy.contains("## Notes for the owner") else policy
	var fields := RegEx.create_from_string("\\[[A-Z][A-Z ]+\\]").search_all(public_part)
	TestLib.check(policy != "" and fields.size() <= 3 and public_part.find("[") >= public_part.find("## Publisher details") and (fields.is_empty() or public_part.rfind("]") < public_part.find("## 1.")),
		"S3 the only open fields are the publisher's own details, in one block at the top (%d)" % fields.size())
	var policy_page: Array = []
	for pg: Array in pages_const:
		if str(pg[0]) == "PRIVACY POLICY":
			policy_page = pg[1]
	TestLib.check(policy_page.size() >= 12, "S3 ABOUT has a PRIVACY POLICY page with the whole policy (%d lines)" % policy_page.size())
	var heads_missing: Array[String] = []
	var body := ""
	for line: String in policy_page:
		if line == line.to_upper():
			if not policy.to_upper().contains(". " + line + "\n"):
				heads_missing.append(line)
		else:
			body += line + "\n"
	TestLib.check(not policy_page.is_empty() and heads_missing.is_empty(), "S3 every section of the page in the game is a section of the document %s" % str(heads_missing))
	for fact in ["does not collect, send, share or sell any personal information", "no accounts, no adverts, no analytics, no crash reporting and no online features",
			"uninstalling the game removes them", "left out of cloud backup", "no third-party advertising, analytics or tracking software", "not directed at children under 13",
			"nothing to access, correct or delete"]:
		TestLib.check(body.contains(fact) and policy.contains(fact), "S3 the game and the document both say: %s" % fact)
	TestLib.check(body.to_lower().contains("vibration") and policy.to_lower().contains("vibration") and policy.contains("OPTIONS, CONTROLS, VIBRATION") and body.contains("OPTIONS, CONTROLS, VIBRATION"),
		"S3 both name the one permission and where to turn it off")
	TestLib.check(OptionsScreen.TOGGLES.has(&"opt_vib") and str(OptionsScreen.TABS[OptionsScreen.tab_of(&"opt_vib")][0]) == "CONTROLS", "S3 and that is where the VIBRATION toggle is")
	for l in ["es", "hi"]:
		var miss: Array[String] = []
		for line: String in policy_page:
			if not Tr.has_tr(l, line) or Tr.table(l)[line] == line:
				miss.append(line.left(30))
		TestLib.check(not policy_page.is_empty() and miss.is_empty(), "S3 %s: every line of the policy page is translated %s" % [l, str(miss)])

	# --- S6: the store kit ---------------------------------------------------------------------------------------------------
	var store := repo.path_join("docs/store")
	var listing := _read(store.path_join("LISTING.md"))
	TestLib.check(listing != "", "S6 docs/store/LISTING.md is there")
	var limits := {"Title": 30, "Short description": 80, "Full description": 4000, "Apple: subtitle": 30, "Apple: promotional text": 170, "Apple: keywords": 100,
		"Spanish (es): short description": 80, "Hindi (hi): short description": 80}
	for head: String in limits:
		var t := _block(listing, head)
		TestLib.check(t.length() > 0 and t.length() <= int(limits[head]), "S6 listing '%s' is written and fits the store's limit (%d of %d)" % [head, t.length(), int(limits[head])])
	TestLib.check(_block(listing, "Title") == str(ProjectSettings.get_setting("application/config/name")), "S6 the listing's title is the game's name")
	var full := _block(listing, "Full description")
	TestLib.check(full.length() >= 600 and full.contains("No adverts") and full.contains("collects no data"), "S6 the full description is a real text and says what the build is: no adverts, no data (%d chars)" % full.length())
	for doc in ["README.md", "DATA_SAFETY.md", "CONTENT_RATING.md"]:
		TestLib.check(_read(store.path_join(doc)).length() > 800, "S6 docs/store/%s is written" % doc)
	for art: Array in [["art/icon_512.png", 512, 512], ["art/feature_1024x500.png", 1024, 500]]:
		var img := Image.new()
		var bytes := FileAccess.get_file_as_bytes(store.path_join(str(art[0])))
		var ok_img := not bytes.is_empty() and img.load_png_from_buffer(bytes) == OK
		TestLib.check(ok_img and img.get_width() == int(art[1]) and img.get_height() == int(art[2]), "S6 docs/store/%s is %d x %d" % [art[0], art[1], art[2]])
		if ok_img:
			TestLib.check(img.detect_alpha() == Image.ALPHA_NONE and bytes.size() < 1024 * 1024, "S6 %s is opaque and under 1 MB, as Play asks (%d KB)" % [art[0], bytes.size() / 1024])

	# --- S7: the release check -----------------------------------------------------------------------------------------------
	var check := ProjectSettings.globalize_path("res://tools/release/check_release_ready.sh")
	r = _sh([check])
	TestLib.check(r[0] == 0, "S7 check_release_ready.sh passes this project (exit %d)" % r[0])
	for line in ["config/version", "release version", "boot splash", "docs/PRIVACY_POLICY.md", "docs/store/LISTING.md", "docs/store/art/icon_512.png", "cloud backup off"]:
		TestLib.check(str(r[1]).contains(line), "S7 the release check looks at: %s" % line)
	TestLib.check(not str(r[1]).contains("[FAIL]"), "S7 and reports no failure")
	# a copy of the project files without a version and with the old numbers must fail the check
	var tmp := OS.get_user_data_dir().path_join("w138_store_tmp")
	_sh(["-c", "rm -rf '%s' && mkdir -p '%s/godot/tools/release' '%s/godot/scripts/ui' && cp -r '%s/docs' '%s/docs' && cp -r '%s/godot/assets/icon' '%s/godot/assets_icon_tmp'" % [tmp, tmp, tmp, repo, tmp, repo, tmp]])
	_sh(["-c", "mkdir -p '%s/godot/assets' && mv '%s/godot/assets_icon_tmp' '%s/godot/assets/icon' && cp '%s/godot/tools/release/check_release_ready.sh' '%s/godot/tools/release/' && cp '%s/godot/scripts/ui/about_screen.gd' '%s/godot/scripts/ui/'" % [tmp, tmp, tmp, repo, tmp, repo, tmp]])
	_sh(["-c", "grep -v '^config/version=' '%s/godot/project.godot' > '%s/godot/project.godot' && sed 's|^version/name=.*|version/name=\"0.1.0\"|; s|^version/code=.*|version/code=1|' '%s/godot/export_presets.cfg' > '%s/godot/export_presets.cfg'" % [repo, tmp, repo, tmp]])
	r = _sh([tmp.path_join("godot/tools/release/check_release_ready.sh")])
	TestLib.check(r[0] != 0 and str(r[1]).contains("has no config/version") and str(r[1]).contains("pre-release number"), "S7 it FAILS a project with no version and 0.1.0 in the presets (exit %d)" % r[0])
	_sh(["-c", "rm -rf '%s'" % tmp])

	# --- the phone: ABOUT and OPTIONS under a real finger ------------------------------------------------------------------------
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w138store")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		return
	TestLib.check(await a.goto(&"menu", ["menu_gear", "about"]) and a.hud.get(&"_about_open") == true, "EXTRAS > ABOUT opens under the finger")
	var vp := a.vp()
	var shown: Array = about.call(&"pages", UiUtil.font(), vp, UiUtil.menu_scale(vp))
	var first := "\n".join(shown[0][1] as PackedStringArray)
	var digits := RegEx.create_from_string("(?m)^VERSION (\\d+\\.\\d+\\.\\d+\\S*)$").search(first)
	TestLib.check(digits != null and digits.get_string(1) == pv, "S2 the first ABOUT page, as laid out at 844x390, shows the version number (%s)" % (digits.get_string(1) if digits != null else "the line is: '%s'" % first.get_slice("\n", 1)))
	# NEXT, by the finger, until the policy page: it comes before the licence pages
	var found := -1
	for i in 6:
		var cur: Array = shown[int(about.get(&"page"))]
		if str(cur[0]) == "PRIVACY POLICY":
			found = int(about.get(&"page"))
			break
		if not await _tap_id("about_next"):
			break
	TestLib.check(found >= 2 and found <= 4, "S3 NEXT reaches the PRIVACY POLICY page within a few taps (page %d)" % (found + 1))
	var on_screen := ""
	var policy_pages := 0
	for pg: Array in shown:
		if str(pg[0]) == "PRIVACY POLICY":
			policy_pages += 1
			on_screen += " ".join(pg[1] as PackedStringArray) + " "
	TestLib.check(policy_pages >= 1 and on_screen.contains("WHAT WE COLLECT") and on_screen.contains("CHANGES") and on_screen.contains("children under 13"), "S3 the laid-out pages carry the policy from its first section to its last (%d pages)" % policy_pages)
	var small: Array[String] = []
	a.hud._ensure_layout()
	for b: Dictionary in a.hud.buttons:
		var rect: Rect2 = b["rect"]
		if String(b["id"]).begins_with("about_") and (a.px(rect.size.y) < 43.5 or rect.end.y > vp.y + 0.5 or rect.end.x > vp.x + 0.5 or rect.position.x < -0.5):
			small.append(String(b["id"]))
	TestLib.check(small.is_empty(), "S3 on the policy page PREV, BACK and NEXT are on the screen and finger sized %s" % str(small))
	await _tap_id("about_back")
	TestLib.check(a.hud.get(&"_about_open") != true, "BACK closes ABOUT")

	# guard: the VIBRATION toggle, by the finger
	var st := a.hud.settings
	var was := st.vibration
	st.vibration = true
	st.publish(false)
	TestLib.check(not UiSettings.haptic_plan(30).is_empty(), "guard: with VIBRATION on a 30 ms buzz is planned")
	TestLib.check(await a.goto(&"menu", ["options", "opt_tab_%d" % OptionsScreen.tab_of(&"opt_vib"), "opt_vib"]), "guard: OPTIONS > CONTROLS > VIBRATION is there to tap")
	TestLib.check(not st.vibration and UiSettings.haptic_plan(30).is_empty(), "guard: one tap turns the haptics off (no buzz is planned)")
	var before := UiSettings.buzzed
	UiSettings.buzz(30)
	TestLib.check(UiSettings.buzzed == before, "guard: and nothing buzzes")
	await _tap_id("opt_vib")
	TestLib.check(st.vibration and not UiSettings.haptic_plan(30).is_empty(), "guard: a second tap turns them on again")
	st.vibration = was
	st.publish(false)
	await a.to_root(&"menu")
	await a.shutdown()
