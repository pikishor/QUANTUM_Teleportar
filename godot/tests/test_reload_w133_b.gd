extends RefCounted
## WAVE 133 RELOAD, part 1 for the SECOND half of the roster (agent w133-fixes). Everything is in tests/test_reload_w133.gd; this file only picks the part (one file did not fit the limit).
## Fail-first: W133R_OLD=1 tools/test.sh tests/test_reload_w133_b.gd
## Run: tools/test.sh tests/test_reload_w133_b.gd

const TIMEOUT_SECONDS := 140
const Reload := preload("res://tests/test_reload_w133.gd")


func run(h: Node) -> void:
	var t = Reload.new()
	t.part_override = "1b"
	await t.run(h)
