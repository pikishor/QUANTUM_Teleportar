extends RefCounted
## WAVE 133 RELOAD, parts 2 and 3 (agent w133-fixes): the situations (sprinting, FIRE held, WEAPON mid-reload, a car mid-reload, save and CONTINUE) and EVERY weapon in the DEMO
## (god mode, infinite ammo). Everything is in tests/test_reload_w133.gd; this file only picks the parts (one file did not fit the time limit).
## Fail-first: W133R_OLD=1 tools/test.sh tests/test_reload_w133_c.gd
## Run: tools/test.sh tests/test_reload_w133_c.gd

const TIMEOUT_SECONDS := 140
const Reload := preload("res://tests/test_reload_w133.gd")


func run(h: Node) -> void:
	var t = Reload.new()
	t.part_override = "23"
	await t.run(h)
