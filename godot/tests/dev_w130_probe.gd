extends RefCounted
## w130-life: density probe (not a check). The real main scene with every life system on (traffic, encounters, wildlife); the hero is put in five places and the life
## around him is counted every 2 s for PROBE_S game seconds. Run: tools/test.sh tests/dev_w130_probe.gd   (W130_Q=0|1|2 tier; W130_AREAS=city,outskirts,... to pick)

const TIMEOUT_SECONDS := 600
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	if OS.get_environment("W130_Q") != "":
		Game.set_quality(int(OS.get_environment("W130_Q"))) if Game.has_method(&"set_quality") else null
	# every life system back on (Lib.start switches traffic and encounters off)
	NearTraffic.instance.enabled = true
	NearTraffic.instance.set_tier(NearTraffic.instance.quality, 1.0)
	RoadTraffic.instance.enabled = true
	if Encounters.current != null and OS.get_environment("W130_ENC") == "1":
		Encounters.current.enabled = true
	L.fast(true)
	var areas := {
		"city": Game.SPAWN,
		"outskirts": _town(),
		"airport": Vector3(920.0, 0.0, 1144.0),
		"armybase": Vector3(965.0, 0.0, 1369.0),
		"country": Vector3(-1250.0, 0.0, 250.0),
	}
	var pick := OS.get_environment("W130_AREAS")
	for k in areas:
		if pick != "" and not pick.split(",").has(k):
			continue
		var at: Vector3 = areas[k]
		at.y = TerrainHeight.height_at(at.x, at.z) + 0.3
		await L.tp(at, 0.0)
		await _count(k)
	await L.finish()


func _town() -> Vector3:
	var e: Array[Dictionary] = SettlementFolk.entries()
	return e[0]["pos"] if not e.is_empty() else Vector3(-1470.0, 0.0, -510.0)


func _count(area: String) -> void:
	var probe_s := float(OS.get_environment("W130_S")) if OS.get_environment("W130_S") != "" else 16.0
	var best := {}
	var t := 0.0
	var species := {}
	while t < probe_s:
		await L.secs(2.0)
		t += 2.0
		var gp := L.p.global_position
		var c := LifeCensus.take(gp, 60.0)
		var w := Game.world as City
		c["parked"] = 0
		c["road_cars"] = 0
		var rt := RoadTraffic.instance
		for i in rt.count if "count" in rt else 0:
			if rt.car_alive(i) and Lib.flat(rt.car_position(i), gp) < 150.0:
				c["road_cars"] += 1
		var amb = w.ambient
		c["sit"] = amb.life.sitting_near(gp, 60.0)
		c["wait"] = amb.life.waiting_near(gp, 60.0)
		c["city_fauna120"] = 0
		var f = amb.fauna
		for i in f.count:
			if f.active[i] != 0 and Lib.flat(f.pos[i], gp) < 120.0:
				c["city_fauna120"] += 1
		c["wild120"] = 0
		if WildlifeWorld.instance != null:
			for cr in WildlifeWorld.instance.census(gp, 120.0):
				c["wild120"] += 1
				species[String(cr.id)] = true
		c["foes150"] = 0
		var mgr := Game.enemies as EnemyManager
		if mgr != null:
			for d in mgr.list:
				if is_instance_valid(d) and Lib.flat(d.global_position, gp) < 150.0:
					c["foes150"] += 1
		c["vehicles"] = Game.vehicles.list.size() if Game.vehicles != null else 0
		for key in c:
			best[key] = maxi(int(best.get(key, 0)), int(c[key]))
	print("W130 DENSITY %s q=%d at %s max over %ds: %s species=%s" % [area, Game.quality, L.p.global_position.snapped(Vector3.ONE), int(probe_s), best, species.keys()])
