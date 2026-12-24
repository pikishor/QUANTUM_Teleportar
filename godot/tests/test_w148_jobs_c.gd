extends RefCounted
## w148-play: DEMOLITION by finger (see tests/test_w148_jobs.gd). W147M_OLD=1: the J check fails.
const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w148_jobs.gd")


func run(h: Node) -> void:
	await Base.play(h, ["demolition"])
