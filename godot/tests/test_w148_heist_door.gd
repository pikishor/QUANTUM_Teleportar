extends RefCounted
## w148-play: a HEIST must never be sent to a door that offers no ENTER (a street shop's walk-in door, wave 122). Real city: from spots all over it the runner's own door choice is
## asked; every answer must be one InteriorGameplay.nearest_door offers. W148D_OLD=1: fails.
const TIMEOUT_SECONDS := 140


func run(h: Node) -> void:
	var L = load("res://tests/w120_reach_lib.gd").new()
	await L.start(h)
	Game.start_new_game()
	await L.f(20)
	var ig := InteriorGameplay.instance
	var k: CampaignRunner = (Game.missions as Missions).campaign
	var asked := 0
	var bad := 0
	var walk_ins := 0
	for d: Dictionary in ig.doors():
		walk_ins += 1 if d.get("walk_in", false) else 0
	for x in range(-240, 241, 60):
		for z in range(-240, 241, 60):
			var door: Dictionary = k._find_door({"door": -1, "interior": ""}, Vector3(x, 0.0, z))
			if door.is_empty():
				continue
			asked += 1
			if ig.nearest_door(door["pos"]).is_empty():
				bad += 1
	TestLib.check(walk_ins > 0 and asked > 20, "D0 the city has %d walk-in doors and the runner chose a door from %d spots" % [walk_ins, asked])
	TestLib.check(bad == 0, "D1 [old fails] every chosen door offers ENTER: %d of %d do not" % [bad, asked])
