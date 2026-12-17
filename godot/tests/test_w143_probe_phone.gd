extends RefCounted
## WAVE 143 (score_w142 gap 3): the wave 136 critic probe forced its window to 1200x540. Under an X screen of the phone's size (xvfb -screen 0 844x390, the wave 142 scorer's run)
## the window stayed 844x390 while the viewport was 1200x540: the HUD drew its buttons for one size and the fingers aimed by the other, so ENTER missed ("drive: not seated"), the minimap
## tap missed ("did not open") and FIRE and the view swipes hit SWING / ZIP (em:stalker 192 -> 192). Reproduced in wave 143 with the old probe under a 844x390 X screen; with the probe at
## 844x390 the same run seats the hero, opens the map and drops the stalker (docs/sprint/progress/w143-prove-fix.md).
## This suite check: the probe's phone size is 844x390 and it forces no other size; its frames carry that size (its shot() notes any other).
## Fail-first: on origin/main the probe has no PHONE size and sets root.size = Vector2i(1200, 540).
## Run: tools/test.sh tests/test_w143_probe_phone.gd


func run(_host: Node) -> void:
	var path := "res://tests/dev_w136_critic.gd"
	var src := FileAccess.get_file_as_string(path)
	TestLib.check(src != "", "the probe source is readable")
	var scr := load(path) as GDScript
	TestLib.check(scr != null, "the probe compiles")
	var consts: Dictionary = scr.get_script_constant_map() if scr != null else {}
	TestLib.check(consts.has("PHONE") and consts["PHONE"] == Vector2i(844, 390), "[old fails] the probe's phone size is 844x390 (%s)" % str(consts.get("PHONE", "none")))
	TestLib.check(not src.contains("Vector2i(1200, 540)"), "[old fails] the probe no longer forces a 1200x540 window")
	TestLib.check(src.contains("tree.root.size = PHONE"), "[old fails] the probe sets the root to the phone size")
	TestLib.check(src.contains("FRAME SIZE"), "[old fails] a frame of any other size is noted")
