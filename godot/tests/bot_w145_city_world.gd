extends "res://tests/bot_w144_hero_city.gd"
## w145-city-world look-dev bot: the w144 plain walk frames (HUD off, 844x390) plus views of THE SKYWAY set-piece (city_skyway.gd), so a before / after pair is the same
## picture (W145S_OLD=1 / W145M_OLD=1 give the wave 144 city). Saves W144_OUT/<tag>_<view>.png. Views (W144_VIEWS=a,b for some):
##   street_noon / street_dusk / avenue_noon / run_a   as bot_w144_hero_city.gd
##   skyway_noon / skyway_dusk   on the east sidewalk of the central avenue, looking up the street under the first sky bridge (noon, 19:00)
##   skyway_cross                down the core road x = 80 toward its bridge (18 m deck)
##   tools/w145_city_world.sh TAG QUALITY OUTDIR
const W145_VIEWS := ["street_noon", "street_dusk", "avenue_noon", "run_a", "skyway_noon", "skyway_dusk", "skyway_cross"]
const W145_HOURS := {"street_dusk": 18.7, "skyway_dusk": 19.0}


func _init() -> void:
	VIEWS.clear()
	var only := OS.get_environment("W144_VIEWS")
	for v in W145_VIEWS:
		if only == "" or only.split(",").has(v):
			VIEWS.append(v)


func _pose(v: String) -> Transform3D:
	match v:
		"skyway_noon", "skyway_dusk":
			var e := Vector3(11.5, 1.7, 22.0)                        # the same spot with or without the bridge (the old city has none)
			return Transform3D(Basis.looking_at(Vector3(-2.0, 13.0, -20.0) - e, Vector3.UP), e)
		"skyway_cross":                                             # down the core road x = 80 toward the bridge at (80, 18, 52) (fixed: the same picture before / after)
			var e2 := Vector3(87.0, 1.7, 100.0)
			return Transform3D(Basis.looking_at(Vector3(80.0, 15.0, 52.0) - e2, Vector3.UP), e2)
	return super._pose(v)


func _begin() -> void:
	super._begin()
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.set_hour(float(W145_HOURS.get(VIEWS[_i], 12.0)))
