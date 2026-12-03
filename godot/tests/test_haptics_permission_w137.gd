extends RefCounted
## WAVE 137 STABILITY row 4: the haptics can work on a phone. Input.vibrate_handheld does nothing on Android without the VIBRATE permission, and both Android presets had
## permissions/vibrate=false while tools/release/check_release_ready.sh FAILED a release that turned it on: Options' VIBRATION toggle and HAPTICS LIGHT / NORMAL / STRONG were dead.
## Checks: while Options offers VIBRATION, both Android presets ask for VIBRATE, the release check passes them and fails a preset without it.
## Fail-first: the old presets / script (git show HEAD~1:godot/export_presets.cfg) fail the first checks.
## Run: tools/test.sh tests/test_haptics_permission_w137.gd

const PRESETS := "res://export_presets.cfg"
const CHECK := "res://tools/release/check_release_ready.sh"


func run(_h: Node) -> void:
	TestLib.check(OptionsScreen.TOGGLES.has(&"opt_vib"), "Options offers the VIBRATION toggle")
	var cf := ConfigFile.new()
	TestLib.check(cf.load(PRESETS) == OK, "export_presets.cfg reads")
	var android := 0
	for sec in cf.get_sections():
		if not sec.ends_with(".options") and str(cf.get_value(sec, "platform", "")) == "Android":
			android += 1
			var opts := sec + ".options"
			TestLib.check(cf.get_value(opts, "permissions/vibrate", false) == true, "preset %s asks for VIBRATE (haptics need it)" % str(cf.get_value(sec, "name", sec)))
	TestLib.check(android == 2, "two Android presets (APK and AAB): %d" % android)
	var script := FileAccess.get_file_as_string(CHECK)
	var forbidden_line := ""
	for l in script.split("\n"):
		if l.strip_edges().begins_with("for perm in"):
			forbidden_line = l
	TestLib.check(forbidden_line != "" and not forbidden_line.contains("vibrate"), "the release check does not forbid VIBRATE (%s)" % forbidden_line.strip_edges())
	TestLib.check(script.contains("permissions/vibrate)\" = \"true\" ] || fail"), "the release check fails a preset WITHOUT VIBRATE")
	var out: Array = []
	var code := OS.execute("bash", [ProjectSettings.globalize_path(CHECK)], out, true)
	var txt := "\n".join(PackedStringArray(out))
	TestLib.check(code == 0 and not txt.contains("vibrate is on"), "check_release_ready.sh passes the presets (exit %d)" % code)
