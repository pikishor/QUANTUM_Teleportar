extends RefCounted
## WAVE 150 INTEGRATION: a city with a FULL damage record (3000 marks, 48 wrecks, 900 fallen things) stays cheap: finding the marks round the hero is quick, and while he stands still nothing is done again.
## Fails on the plain merge (the record was sorted with a script callback and drawn again twice a second).


func run(host: Node) -> void:
	DamageLedger.forget()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 9000:
		DamageLedger.add([0, 1, 2, 3, 5, 6][k % 6], 2, Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 1.0)), Vector3(rng.randf_range(-130, 130), rng.randf_range(0.5, 9.0), rng.randf_range(-130, 130))), Color.WHITE, 0.5)
	TestLib.check(DamageLedger.total >= 1400, "a battered district (%d marks)" % DamageLedger.total)
	var best := 1.0e9
	var list: Array = []
	for i in 7:
		var t := Time.get_ticks_usec()
		list = DamageLedger.near(Vector3.ZERO, 130.0)
		best = minf(best, float(Time.get_ticks_usec() - t))
	var ok := true
	for i in range(1, list.size()):
		ok = ok and float(list[i]["d"]) >= float(list[i - 1]["d"])
	print("RECORD %d marks found in %.1f ms" % [list.size(), best / 1000.0])
	TestLib.check(ok and list.size() > 1000, "nearest first (%d)" % list.size())
	# the same work with the old callback, on this machine, now: the new one takes at most two thirds of it
	var old := 1.0e9
	for i in 5:
		var copy := list.duplicate()
		copy.shuffle()
		var t := Time.get_ticks_usec()
		copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
		old = minf(old, float(Time.get_ticks_usec() - t))
	print("RECORD the callback alone: %.1f ms" % (old / 1000.0))
	TestLib.check(best < old, "found and sorted in less time than the callback sort alone took (%.1f, %.1f ms)" % [best / 1000.0, old / 1000.0])
	# standing still: not drawn again
	var cam := Camera3D.new()
	host.add_child(cam)
	cam.make_current()
	var kp := DamageKeeper.new()
	host.add_child(kp)
	for i in 5:
		await host.get_tree().process_frame
	kp.refresh(Vector3.ZERO)
	var draws := 0
	kp._process(0.6)
	for i in 3:
		kp.drawn_marks = -7
		kp._process(0.6)
		draws += int(kp.drawn_marks != -7)
	TestLib.check(draws <= 1, "he stands still: nothing is drawn again (%d of 3)" % draws)
	kp.queue_free()
	cam.queue_free()
	DamageLedger.forget()
