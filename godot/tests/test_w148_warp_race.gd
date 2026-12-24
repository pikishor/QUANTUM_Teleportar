extends "res://tests/test_w148_warp.gd"
## V1 of tests/test_w148_warp.gd on its own (a whole AIR RACE flown by finger with the WARP disc), so that neither file comes near its time limit.


func play(h: Node, w) -> void:
	await _race(h, w)
