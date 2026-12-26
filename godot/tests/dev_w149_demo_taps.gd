extends "res://tests/test_demo_god_w124.gd"
## w149-freedom: which cell of the armoury needs how many frames and drags in test_demo_god_w124. Only prints.
var _k := 0
var _drags := 0


func _drag(a: Vector2, b: Vector2) -> void:
	_drags += 1
	await super._drag(a, b)


func _tap_item(it: Dictionary) -> void:
	var f0 := Engine.get_process_frames()
	var t0 := Time.get_ticks_msec()
	var s0 := dp.scroll
	_drags = 0
	await super._tap_item(it)
	_k += 1
	if _k % 6 == 0 or _drags > 2:
		print("TAP %d %s frames %d ms %d drags %d scroll %.0f -> %.0f rect %s top %.0f canvas %s max %.0f" % [_k, it.get("label", "?"), Engine.get_process_frames() - f0, Time.get_ticks_msec() - t0, _drags, s0, dp.scroll, it.get("rect"), float(dp.call(&"_top")), dp._canvas.size, float(dp.call(&"_max_scroll"))])
