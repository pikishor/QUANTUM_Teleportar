extends "res://tests/bot_w144_hero_city.gd"
## w148-world look-dev bot: the DISTRICT ROWS (city_district_rows.gd) at phone size (844x390, HUD off). For each district d (0 market, 1 foundry, 2 slums, 3 towers):
##   d<d>_avenue   from the middle of the road 45 m outside the row's gate, eye height 2.2 m: what one sees driving up the avenue (a plain avenue frame)
##   d<d>_walk     from the sidewalk inside the row, along it
##   d<d>_dusk     the avenue view at 19:00
##   d<d>_room     3.5 m in front of a shop room of the row
##   d<d>_life     a table or talk set of the row from 5 m (the camera looks away first: nobody may sit down in view)
## W148W_OLD=1 takes the same pictures of the older city (the places are the constants below, so both runs stand on the same spots).
##   tools/w148_rows.sh TAG QUALITY OUTDIR     W144_VIEWS=d1_avenue,d1_room = only these
const DistrictRows := preload("res://scripts/world/city_district_rows.gd")
const KINDS := ["avenue", "dusk", "walk", "room", "life"]
const PLACES := "res://tests/w148_rows_places.json"

var _places := {}


func _init() -> void:
	VIEWS.clear()
	var only := OS.get_environment("W144_VIEWS")
	for d in 4:
		for k: String in KINDS:
			var v := "d%d_%s" % [d, k]
			if only == "" or only.split(",").has(v):
				VIEWS.append(v)


## The first row of the district with a room and talkers; written to PLACES by a run with W148_PLACES=1, read by the old city.
func _find() -> void:
	if not _places.is_empty():
		return
	var sd := StreetDetail.instance
	if sd != null and not sd.district_rows.items.is_empty():
		for d in 4:
			var best := -1
			for it: Dictionary in sd.district_rows.items:
				if int(it["district"]) != d:
					continue
				var sc: int = mini((it["rooms"] as Array).size(), 2) * 10 + (it["sets"] as Array).size()
				if sc <= best:
					continue
				best = sc
				var a: int = it["a"]
				var line: float = it["line"]
				var p := {"a": a, "line": line, "u0": it["u0"], "u1": it["u1"]}
				if not (it["rooms"] as Array).is_empty():
					var r: Array = it["rooms"][0]
					p["room"] = [r[0], r[1], r[2]]
				for s: Array in it["sets"]:
					p["life"] = [s[0], s[1]]
					if bool(s[2]):
						break
				_places[str(d)] = p
		if OS.get_environment("W148_PLACES") == "1":
			FileAccess.open(PLACES, FileAccess.WRITE).store_string(JSON.stringify(_places, "\t"))
	else:
		_places = JSON.parse_string(FileAccess.get_file_as_string(PLACES))


func _pose(v: String) -> Transform3D:
	_find()
	var p: Dictionary = _places[v.substr(1, 1)]
	var a := int(p["a"])
	var line := float(p["line"])
	var u0 := float(p["u0"])
	var u1 := float(p["u1"])
	var out := 1.0 if absf(u1) < absf(u0) else -1.0                    # from the middle of the city outwards
	var near := u1 if out > 0.0 else u0
	var e := Vector3.ZERO
	var t := Vector3.ZERO
	match v.substr(3):
		"avenue", "dusk":
			e = DistrictRows.world(a, line, near + out * 42.0, 1.5, 2.2)
			t = DistrictRows.world(a, line, near - out * 20.0, 0.0, 4.6)
		"walk":
			e = DistrictRows.world(a, line, near - out * 3.0, 10.2, 1.75)
			t = DistrictRows.world(a, line, near - out * 40.0, 11.5, 2.6)
		"room":
			var r: Array = p.get("room", [near, 1.0, 16.0])
			e = DistrictRows.world(a, line, float(r[0]) - 1.6, float(r[1]) * (float(r[2]) - 5.0), 1.7)
			t = DistrictRows.world(a, line, float(r[0]) + 0.1, float(r[1]) * float(r[2]), 1.45)
		"life":
			var l: Array = p.get("life", [near, 1.0])
			e = DistrictRows.world(a, line, float(l[0]) - 3.4, float(l[1]) * 9.4, 1.7)
			t = DistrictRows.world(a, line, float(l[0]), float(l[1]) * 13.0, 1.1)
	if _f < 45 and (v.ends_with("life") or v.ends_with("room") or v.ends_with("walk")):
		return Transform3D(Basis.looking_at(e - t + Vector3(0.0, 0.2, 0.0), Vector3.UP), e)
	return Transform3D(Basis.looking_at(t - e, Vector3.UP), e)


func _begin() -> void:
	super._begin()
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(19.0 if String(VIEWS[_i]).ends_with("dusk") else 12.0)
	var e := _pose(VIEWS[_i]).origin
	(Game.player as Player).teleport_to(Vector3(e.x, 0.5, e.z) + (Vector3(0.0, 0.0, 0.0)))
	(Game.player as Player).visible = false


func step(t: float, d: float) -> bool:
	if _i >= 0 and _i < VIEWS.size() and Game.player != null:
		(Game.player as Player).visible = false
	return super.step(t, d)
