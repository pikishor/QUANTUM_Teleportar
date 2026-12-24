extends "res://tests/test_full_quick.gd"
## The second half of tests/test_full_quick.gd (w148: split, the one run took longer than the 140 s limit): the same composed game, bot, seed, limits and checks; this file runs the
## weapons group: every weapon is drawn, fired, alt-fired and reloaded, the ammo types cycle, every attachment is fitted and taken off.
## Run: tools/test.sh tests/test_full_quick_weapons.gd

const INHERITS_TIMEOUT := true            ## the first half's TIMEOUT_SECONDS (tests/runner.gd)


func groups() -> Array[String]:
	return ["weapons"]


## The interior visits, the tier changes and the death run in the first half; here only the walk (done twice, this half ran past 140 s here).
func parts() -> Array[String]:
	return ["walk"]


func ran() -> Array[String]:
	return ["weapon_rounds"]


func happened() -> Array[String]:
	return ["alt_fires", "attachments"]
