extends RefCounted
## w148-play: the second half of tests/test_w148_jobs.gd (see its header), split so that each file stays under the runner's limit. W147M_OLD=1: every J check fails.
const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w148_jobs.gd")


func run(h: Node) -> void:
	await Base.play(h, ["escort", "stealth"])
