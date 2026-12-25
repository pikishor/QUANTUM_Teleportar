extends RefCounted
## W148 CI: the district rows are built one a frame, not all twenty in the start-up frame that builds the street detail (that frame was about 0.4 s longer, CI run 51787597943:
## test_map_no_freeze measured 1690 ms for the first opening of the map, limit 1500). The same rows as all at once.
## Run: tools/test.sh tests/test_w148_rows_spread.gd


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	var sd: StreetDetail = null
	var first := -1
	for i in 60:
		await host.get_tree().process_frame
		sd = StreetDetail.instance
		if sd != null and sd.built:
			first = sd.district_rows.items.size()
			break
	TestLib.check(first >= 0 and first <= 2, "R1 [old fails] the frame that builds the street detail builds no street's worth of rows (%d there a frame later)" % first)
	for i in 60:
		await host.get_tree().process_frame
	var spread := _mids(sd)
	var seats := sd.district_rows.seats.duplicate()
	TestLib.check(spread.size() == 20 and sd.row_levels.size() == 3, "R2 sixty frames later all twenty rows stand (%d)" % spread.size())
	sd.build()
	sd.show_all()
	TestLib.check(_mids(sd) == spread and sd.district_rows.seats == seats and sd.row_tris > 0, "R3 built at once: the same rows and seats (%d rows, %d row triangles)" % [sd.district_rows.items.size(), sd.row_tris])
	city.queue_free()
	await TestLib.frames(host, 2)


func _mids(sd: StreetDetail) -> Array:
	return sd.district_rows.items.map(func(it: Dictionary) -> Vector3: return it["mid"])
