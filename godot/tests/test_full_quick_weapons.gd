extends "res://tests/test_full_quick.gd"
## The second half of tests/test_full_quick.gd (w148: split, the one run took longer than the 140 s limit): the same composed game, bot, seed, limits and checks; this file runs the
## weapons group: every weapon is drawn, fired, alt-fired and reloaded, the ammo types cycle, every attachment is fitted and taken off.
## Run: tools/test.sh tests/test_full_quick_weapons.gd


func groups() -> Array[String]:
	return ["weapons"]


func ran() -> Array[String]:
	return ["weapon_rounds"]


func happened() -> Array[String]:
	return ["alt_fires", "attachments"]
