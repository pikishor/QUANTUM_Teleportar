extends RefCounted
## w142 CI round 1: the world's fire must not light the machine the hero sits in below HARD (a fire field's ignite, a wreck's chain reaction): the touch audit's FIRE hold, ENTER by finger and
## the traffic tests failed at random when a fuse on the hero's own ride blew it up under him. On HARD and QUANTUM it still burns; a car he is not in still burns on every mode.
## Run: tools/test.sh tests/test_w142_fire_spares_ride.gd


func run(host: Node) -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 6)
	var vm := Game.vehicles as VehicleManager
	var p := Game.player as Player
	TestLib.check(vm != null and p != null and DamageWorld.current != null, "the world, the hero and the damage world are there")
	if vm == null or p == null or DamageWorld.current == null:
		return
	var at := p.global_position + Vector3(0.0, 0.0, 6.0)
	var own := vm.spawn_parked(&"sedan", at, 0.0)
	var other := vm.spawn_parked(&"sedan", at + Vector3(6.0, 0.0, 0.0), 0.0)
	TestLib.check(own != null and other != null, "two sedans stand side by side")
	if own == null or other == null:
		return
	vm.enter(own)
	await TestLib.frames(host, 3)
	TestLib.check(p.vehicle == own and own.driver_is_player, "the hero sits in one")
	var saved := Difficulty.current
	for mode: int in [Difficulty.EASY, Difficulty.NORMAL, 2, 3]:
		Difficulty.current = mode
		var spared := mode < 2
		own.fuse = -1.0
		other.fuse = -1.0
		DamageWorld.current._fire_area(own.global_position, 6.0, host.get_tree())
		TestLib.check((own.fuse < 0.0) == spared, "mode %d: a fire field on his car %s it (fuse %.1f) [old fails below HARD]" % [mode, "spares" if spared else "lights", own.fuse])
		TestLib.check(other.fuse >= 0.0, "mode %d: the same fire lights the car he is not in (fuse %.1f)" % [mode, other.fuse])
		own.fuse = -1.0
		other.fuse = -1.0
		other._chain_ignite(other.global_position)                          # a wreck beside him blows: the chain reaction
		TestLib.check((own.fuse < 0.0) == spared, "mode %d: a wreck's chain reaction %s his car (fuse %.1f) [old fails below HARD]" % [mode, "spares" if spared else "lights", own.fuse])
	Difficulty.current = saved
	own.fuse = -1.0
	other.fuse = -1.0
	await TestLib.frames(host, 20)
	TestLib.check(p.vehicle == own and not own.dead, "he is still in his car 20 frames later (dead %s)" % own.dead)
