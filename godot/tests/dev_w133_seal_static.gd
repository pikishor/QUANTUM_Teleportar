extends RefCounted
## w133-fixes probe (not a check): every walk-in building (TowerFloors.towers) and the interior rooms' strip against every lane / bay a car can use:
## outskirts roads (TerrainRoads samples + half width), road-traffic lanes (RoadLanes), the railway (RailNet), kerb bays (ParkedCars cells), outskirts site driveways.
const TIMEOUT_SECONDS := 140


func run(h: Node) -> void:
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	await TestLib.frames(h, 10)
	var tf := TowerFloors.instance
	tf.nearest(Game.SPAWN)
	var rects: Array = []
	for tw in tf.towers:
		var lot: CityLayout.Lot = tw["lot"]
		rects.append([lot.rect, "tower %d %s h%.0f" % [lot.index, tw["kind"], lot.h]])
	var o := InteriorGameplay.ORIGIN
	rects.append([Rect2(o.x - 17.5, o.z - 20.0, 35.0, 40.0), "interior strip"])
	print("SEALSTATIC %d towers" % tf.towers.size())
	var hits := {}
	# outskirts roads
	TerrainRoads.ensure()
	var sp: PackedVector2Array = TerrainRoads._sp
	var sr: PackedInt32Array = TerrainRoads._sr
	for i in sp.size():
		var rd: Dictionary = TerrainRoads._roads[sr[i]]
		var hw := float(rd.get("w", 8.0)) * 0.5
		for r in rects:
			if (r[0] as Rect2).grow(hw).has_point(sp[i]):
				hits["road %s in %s" % [rd["name"], r[1]]] = int(hits.get("road %s in %s" % [rd["name"], r[1]], 0)) + 1
	# road-traffic lanes
	RoadLanes.ensure()
	for rl: Dictionary in RoadLanes.roads:
		var pts: PackedVector2Array = rl["pts"]
		for q in pts:
			for r in rects:
				if (r[0] as Rect2).grow(2.0).has_point(q):
					hits["lane %s in %s" % [rl["name"], r[1]]] = int(hits.get("lane %s in %s" % [rl["name"], r[1]], 0)) + 1
	# railway
	RailNet.ensure()
	for q in RailNet._sp:
		for r in rects:
			if (r[0] as Rect2).grow(3.0).has_point(q):
				hits["rail in %s" % r[1]] = int(hits.get("rail in %s" % r[1], 0)) + 1
	# kerb bays and site driveways: generate the parked cars of every cell of the city and every site
	var amb: Object = Game.world.get("ambient") if Game.world != null else null
	var pc: ParkedCars = amb.get("parked") if amb != null else null
	if pc != null:
		for i in CityLayout.N:
			for j in CityLayout.N:
				var key := pc._cell_key(i, j)
				if pc._cells.has(key):
					continue
				pc._gen_cell(i, j)
				for k in pc.CAP:
					if pc.car_alive(k):
						var cp := pc.car_position(k)
						for r in rects:
							if (r[0] as Rect2).grow(1.0).has_point(Vector2(cp.x, cp.z)):
								hits["parked car in %s" % r[1]] = int(hits.get("parked car in %s" % r[1], 0)) + 1
				pc._free_cell(key)
		for si in OutskirtsSites.list.size():
			pc._gen_site(si)
			for k in pc.CAP:
				if pc.car_alive(k):
					var cp := pc.car_position(k)
					for r in rects:
						if (r[0] as Rect2).has_point(Vector2(cp.x, cp.z)):
							hits["site car in %s" % r[1]] = int(hits.get("site car in %s" % r[1], 0)) + 1
			pc._free_cell(900000 + si)
	else:
		print("SEALSTATIC no parked cars layer (%s)" % amb)
	for k in hits:
		print("SEALSTATIC HIT %s x%d" % [k, hits[k]])
	print("SEALSTATIC done %d hits" % hits.size())
	main.queue_free()
	await TestLib.frames(h, 2)
