extends RefCounted
## w145-city-world: the day street light (scripts/world/world_mood_w145.gd), headless on the world scene. By day the sun is a little more the key and the sky a little
## less the fill, the day air carries more height haze and colour; at night and under overcast nothing changes (the ambient is the light there).
##   M1 at a clear noon the ambient is AMB_DAY of DayNight's own value and the sun SUN_DAY of it [old fails]
##   M2 the height haze is FOG_DAY of WorldMoodW143's own value by day [old fails]
##   M3 at midnight the grade is off (amount 0): ambient and sun are DayNight's own values
##   M4 under overcast the grade is at most 30 % (amount <= 0.3)
## Run: tools/test.sh tests/test_w145_street_mood.gd        Fail-first: W145M_OLD=1


func run(host: Node) -> void:
	var city := (load("res://scenes/world.tscn") as PackedScene).instantiate() as City
	host.add_child(city)
	await host.get_tree().process_frame
	var dn := city.day_night
	var ce: Variant = city.get(&"_env")
	var e: Environment = ce.env if ce != null else null
	var sun := city.sun
	TestLib.check(dn != null and e != null and sun != null, "the world has its day / night, environment and sun")
	if dn == null or e == null or sun == null:
		city.queue_free()
		return
	for w in city.get_tree().root.find_children("*", "Weather", true, false):
		(w as Weather).set_state(&"clear", true)
	var wx_was := Weather.current
	Weather.current = &"clear"                  # the game starts in rain (Weather.current); headless the world may hold no Weather node, so the state is set itself
	dn.frozen = true
	dn.set_hour(12.0)
	var n := DayNight.night_amount(12.0)
	var amb_own := lerpf(float(dn.get(&"_amb_night")) * 0.85, float(dn.get(&"_amb_night")), n)
	var k := WorldMoodW145.amount(n, 0.0)
	TestLib.check(k > 0.95 and is_equal_approx(e.ambient_light_energy, amb_own * lerpf(1.0, WorldMoodW145.AMB_DAY, k)) and e.ambient_light_energy < amb_own - 0.1,
		"M1 noon: ambient %.2f (DayNight's own %.2f x %.2f) [old fails]" % [e.ambient_light_energy, amb_own, WorldMoodW145.AMB_DAY])
	var sun_own := lerpf(1.35, 0.9, n) * (1.0 - 0.35 * DayNight.twilight(12.0) * (1.0 - n))
	TestLib.check(absf(sun.light_energy - sun_own * WorldMoodW145.SUN_DAY) < 0.01, "M1 noon: the sun's key %.2f (own %.2f x %.2f) [old fails]" % [sun.light_energy, sun_own, WorldMoodW145.SUN_DAY])
	var haze_own := 0.03 * WorldMoodW143.mist(DayNight.twilight(12.0), 0.0)
	TestLib.check(LowPlus.on() or absf(e.fog_height_density - haze_own * WorldMoodW145.FOG_DAY) < 0.0005, "M2 noon: height haze %.4f (own %.4f x %.2f) [old fails]" % [e.fog_height_density, haze_own, WorldMoodW145.FOG_DAY])
	dn.set_hour(0.0)
	var n0 := DayNight.night_amount(0.0)
	var amb0 := lerpf(float(dn.get(&"_amb_night")) * 0.85, float(dn.get(&"_amb_night")), n0)
	TestLib.check(WorldMoodW145.amount(n0, 0.0) == 0.0 and is_equal_approx(e.ambient_light_energy, amb0), "M3 midnight: the grade is off (ambient %.2f = own %.2f)" % [e.ambient_light_energy, amb0])
	TestLib.check(WorldMoodW145.amount(0.0, 1.0) <= 0.3 + 1e-6, "M4 overcast: at most 30 %% of the grade (%.2f)" % WorldMoodW145.amount(0.0, 1.0))
	Weather.current = wx_was
	city.queue_free()
