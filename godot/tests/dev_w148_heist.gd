extends RefCounted
## w148-play, NOT a passing test: HEIST by finger. The player reaches the safe inside and stalls there (cause not found). Run by hand.
const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w148_jobs.gd")


func run(h: Node) -> void:
	await Base.play(h, ["heist"])
