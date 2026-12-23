extends "res://tests/test_critic_w133.gd"
## The MED half of tests/test_critic_w133.gd (w148: split by tier, both walks in one file took 128 s of the 140 s limit on CI). The same walk, thresholds and checks.
## Run: tools/test.sh tests/test_critic_w133_med.gd


func tiers() -> Array:
	return [1]
