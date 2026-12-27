extends RefCounted
## w149 integration: the street a new game starts in lies in building shade at every afternoon hour. With the real shadow map at full strength (MED, HIGH) it stood navy blue,
## while LOW (no shadow map) was lit. By day the shadow is now lighter; at night it is the tier's own. Frames: docs/sprint/w149_owner_test_guide.md is the owner's check.
## Run: tools/test.sh tests/test_w149_day_shade.gd
const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	for i in 30:
		await host.get_tree().process_frame
	var city := Game.world as City
	var dn := city.day_night
	var w := Game.atmosphere.get(&"weather") as Weather
	w.set_state(&"clear", true)
	for tier in [1, 2]:
		Game.set_quality(tier)
		await host.get_tree().process_frame
		var base := float(PostFx2.SHADOW[tier]["opacity"])
		dn.set_hour(FirstLight.HOUR)
		await host.get_tree().process_frame
		var day := city.sun.shadow_opacity
		TestLib.check(day < 0.7 and day > 0.4, "[old fails] tier %d at the start hour: the shadow lets light through (opacity %.2f of the tier's %.2f)" % [tier, day, base])
		dn.set_hour(0.0)
		await host.get_tree().process_frame
		TestLib.check(absf(city.sun.shadow_opacity - base) < 0.01, "tier %d at night the shadow is the tier's own (%.2f)" % [tier, city.sun.shadow_opacity])
	main.queue_free()
	await host.get_tree().process_frame
