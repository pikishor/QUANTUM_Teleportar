extends RefCounted
## WAVE 137 STABILITY row 17: the soak's per-system leak limit (Soak.SYSTEM_LIMIT, nodes 420 over two rounds) lets a leak of ONE node per round pass for many waves.
## The new probe (bot_soak.gd probe_slope) runs at least ten rounds and fails a least-squares growth of a node per round or more, and prints the per-subtree diff every run.
## Here: a clean system has no slope; the same system with a node left behind on purpose every round (bot.inject_leak = 1) is caught by the slope probe, while the old two-round
## probe passes it under SYSTEM_LIMIT (the hole this closes).
## Fail-first: on the old tree bot_soak.gd has no probe_slope / inject_leak (the leak passes the only check there is: the last check below).
## Run: tools/test.sh tests/test_soak_slope_w137.gd

const TIMEOUT_SECONDS := 140.0
const Soak := preload("res://tests/bot_soak.gd")
const SYS := "saveload"

var host: Node
var main: Node


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	for f in ["user://soak_progress.cfg", "user://soak_progress.cfg.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 30)
	TestLib.check(is_instance_valid(Game.player) and Game.state == &"play", "the composed game is running")
	var bot := Soak.new()
	bot.speed = 4
	bot.scale = 0.25
	bot.seed_value = 7
	bot.verbose = false
	var ok: bool = await bot.begin(host)
	TestLib.check(ok, "the soak bot sets itself up (%s)" % str(bot.fails))
	if not ok:
		bot.close()
		return
	TestLib.check(is_equal_approx(Soak.round_slope([10, 11, 12, 13]), 1.0) and is_equal_approx(Soak.round_slope([5, 5, 5]), 0.0), "the least-squares slope per round is right")
	var clean: Dictionary = await bot.probe_slope(SYS)
	TestLib.check((clean["fails"] as PackedStringArray).is_empty(), "%d clean %s rounds leak no subtree (%s; all nodes %+.2f / round, pools filling)" % [Soak.SLOPE_ROUNDS_MIN, SYS, str(clean["fails"]), float(clean["slope"]["nodes"])])
	bot.inject_leak = 1
	var leak: Dictionary = await bot.probe_slope(SYS)
	var named := false
	for f: String in (leak["fails"] as PackedStringArray):
		named = named or f.contains("InjectedLeaks")
	TestLib.check(named, "a 1-node-per-round leak FAILS the slope probe and is named (%s)" % str(leak["fails"]))
	TestLib.check(not (leak["census"] as PackedStringArray).is_empty(), "the per-subtree diff names where the nodes are (%s)" % str(leak["census"]))
	var old: Dictionary = await bot.probe_system(SYS, 2)
	TestLib.check(float(old["nodes"]) <= float(Soak.SYSTEM_LIMIT["nodes"]), "the same leak passes the old two-round limit (+%.0f of %.0f): the slope probe is the check that catches it" % [float(old["nodes"]), float(Soak.SYSTEM_LIMIT["nodes"])])
	bot.inject_leak = 0
	for n in bot._leaked:
		if is_instance_valid(n):
			n.queue_free()
	var box := host.get_node_or_null(^"InjectedLeaks")
	if box != null:
		box.queue_free()
	bot.close()
	for f in ["user://soak_progress.cfg", "user://soak_progress.cfg.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
