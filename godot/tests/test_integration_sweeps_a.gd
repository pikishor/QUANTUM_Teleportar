extends "res://tests/integration_base.gd"
## Part 1 of the sweeps over the whole city of tests/integration_base.gd: every 10th building crown from lot 0 and every 4th junction, the player dropped on each must land at the height the world reports.
## Run: tools/test.sh tests/test_integration_sweeps_a.gd

const TIMEOUT_SECONDS := 120.0


func _init() -> void:
	sweep_part = 1
