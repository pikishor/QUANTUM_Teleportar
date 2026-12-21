extends "res://tests/bot_w145_city_world.gd"
## w146-world-hero look-dev bot: the w145 plain city frames (HUD off, 844x390) plus views of the LANTERN ROW set-piece (city_lantern_row.gd), the cafe terraces with their
## sitters (StreetDetail TERRACE, TerraceLife) and the hero's aim stance, so a before / after pair is the same picture (W146L_OLD=1 W146T_OLD=1 W146G_OLD=1 W146D_OLD=1: the wave 145
## city and hero). Saves W144_OUT/<tag>_<view>.png. Views (W144_VIEWS=a,b for some):
##   street_noon / street_dusk / avenue_noon / run_a / aim_fire   as bot_w144_hero_city.gd (the avenue x = 0: a lantern row overhead)
##   market_noon / market_dusk   on the south sidewalk of the market street next to the spawn (z = 0, x -80..0), looking west under its lantern row (noon, 19:00)
##   terrace_noon                the cafe terrace nearest the spawn from 5 m along its sidewalk (the camera looks away while the sitters take their chairs)
##   tools/w146_world_hero.sh TAG QUALITY OUTDIR
const W146_VIEWS := ["street_noon", "street_dusk", "avenue_noon", "market_noon", "market_dusk", "terrace_noon", "run_a", "aim_fire"]
const W146_HOURS := {"street_dusk": 18.7, "market_dusk": 19.0}
var _terrace := Vector3.INF
var _terrace_n := Vector3.FORWARD


func _init() -> void:
	VIEWS.clear()
	var only := OS.get_environment("W144_VIEWS")
	for v in W146_VIEWS:
		if only == "" or only.split(",").has(v):
			VIEWS.append(v)


func _find_terrace() -> void:
	_terrace = Vector3(-35.05, 0.0, 14.0)                        # the old sidewalk (no terraces): the spot of the terrace nearest the spawn in the new city (same picture)
	_terrace_n = Vector3(0.0, 0.0, -1.0)
	var sd := StreetDetail.instance
	if sd == null or not sd.built:
		return
	var best := 1.0e9
	for pl: Dictionary in sd.placements:
		if int(pl["kind"]) != StreetDetail.TERRACE:
			continue
		var d := (pl["pos"] as Vector3).distance_to(Game.SPAWN)
		if d < best:
			best = d
			_terrace = pl["pos"]
			var yw: float = pl["yaw"]
			_terrace_n = Vector3(sin(yw), 0.0, cos(yw))
	print("W146TERRACE ", _terrace, " ", _terrace_n)


func _pose(v: String) -> Transform3D:
	match v:
		"market_noon", "market_dusk":
			var e := Vector3(-6.0, 1.8, 12.6)
			return Transform3D(Basis.looking_at(Vector3(-70.0, 5.0, 1.0) - e, Vector3.UP), e)
		"terrace_noon":
			if _terrace == Vector3.INF:
				_find_terrace()
			var t := Vector3(-_terrace_n.z, 0.0, _terrace_n.x)            # along the sidewalk
			var e2 := _terrace + t * 7.0 + _terrace_n * 1.6 + Vector3(0.0, 2.3, 0.0)
			if _f < 45:                                                   # the camera looks away first: nobody may sit down in view (AmbientCrowd.spot_seen)
				return Transform3D(Basis.looking_at(-t * 1.0 + Vector3(0.0, -0.1, 0.0), Vector3.UP), e2 + t * 6.0)
			return Transform3D(Basis.looking_at(_terrace + Vector3(0.0, 1.0, 0.0) - e2, Vector3.UP), e2)
	return super._pose(v)


func _begin() -> void:
	super._begin()
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(float(W146_HOURS.get(VIEWS[_i], 12.0)))
	var v: String = VIEWS[_i]
	var p := Game.player as Player
	if v.begins_with("market"):
		p.teleport_to(Vector3(-12.0, 0.5, 12.6))
	elif v == "terrace_noon":
		_find_terrace()
		p.teleport_to(_terrace + Vector3(-_terrace_n.z, 0.0, _terrace_n.x) * 8.0 + _terrace_n * 1.0 + Vector3(0.0, 0.5, 0.0))
