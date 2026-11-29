extends RefCounted
## w130-critic: the events part of tests/test_w130_critic.gd (see there for what it checks; the runner gives one file 140 s). W130C_OLD=1 = before the review's fixes.
## Run: tools/test.sh tests/test_w130_critic_b.gd
const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w130_critic.gd")


func run(h: Node) -> void:
	var b = Base.new()
	b.parts_here = ["events"]
	await b.run(h)
