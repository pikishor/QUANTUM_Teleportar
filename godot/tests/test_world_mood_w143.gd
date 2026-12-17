extends RefCounted
## w143-visuals-world: the city's air (WorldMoodW143). Pure rules, plus the real DayNight writing them into the real world Environment.
## W143W_OLD=1: the wave 142 air [every "old fails" check]. Run: tools/test.sh tests/test_world_mood_w143.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")


func run(h: Node) -> void:
	# rules
	TestLib.check(WorldMoodW143.scatter(0.0, 0.0, 0.0) > 0.05, "[#1] a clear noon haze glows toward the sun (%.2f) [old fails: 0]" % WorldMoodW143.scatter(0.0, 0.0, 0.0))
	TestLib.check(WorldMoodW143.scatter(0.1, 1.0, 0.0) > WorldMoodW143.scatter(0.0, 0.0, 0.0) + 0.1, "[#1] strongest at a low sun")
	TestLib.check(WorldMoodW143.scatter(1.0, 0.0, 0.0) < 0.001, "[#1] none at night (the moon scatters nothing)")
	TestLib.check(WorldMoodW143.scatter(0.0, 0.0, 1.0) < WorldMoodW143.scatter(0.0, 0.0, 0.0) * 0.4, "[#1] overcast kills the sun glow")
	TestLib.check(WorldMoodW143.mist(1.0, 0.0) > 1.5 and WorldMoodW143.mist(0.0, 0.0) == 1.0, "[#2] twilight thickens the street mist, noon leaves it")
	TestLib.check(WorldMoodW143.aerial(0.0) > 0.3 and WorldMoodW143.aerial(1.0) < 0.21, "[#3] day depth separation, night as before")
	# the real world
	var L := Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(1)
	await L.f(4)
	var city := Game.world as City
	TestLib.check(city != null and city.day_night != null, "the city and its clock are up")
	if city != null and city.day_night != null:
		var dn := city.day_night
		dn.frozen = true
		var e: Environment = dn.env_owner.get("env")
		dn.set_hour(12.0)
		dn.apply()
		TestLib.check(e.fog_sun_scatter > 0.015, "[#1] the world Environment at noon scatters the sun (%.3f) [old fails: 0]" % e.fog_sun_scatter)
		TestLib.check(e.fog_aerial_perspective > 0.3, "[#3] noon aerial perspective %.2f [old fails: 0.2]" % e.fog_aerial_perspective)
		dn.set_hour(0.5)
		dn.apply()
		TestLib.check(e.fog_sun_scatter < 0.01 and e.fog_aerial_perspective < 0.22, "night: no scatter (%.3f), old depth (%.2f)" % [e.fog_sun_scatter, e.fog_aerial_perspective])
	await L.finish()
