extends RefCounted
## CONVOY and DESTROY VEHICLE of tests/test_w147_jobs_drive.gd, in a file of its own so that each file ends inside the runner's 140 s on a shared machine. Same checks, same finger.
## Run: tools/test.sh tests/test_w147_jobs_drive_c.gd


const TIMEOUT_SECONDS := 140
const Base := preload("res://tests/test_w147_jobs_drive.gd")


func run(h: Node) -> void:
	if OS.get_environment("JOBS") == "":
		OS.set_environment("JOBS", "convoy,vehicle")
	await Base.new().run(h)
