extends RefCounted
## w149 CI round 3 (test_superhero_hero: "the female body stands on the floor too"): the hero keeps his pose behind a menu. A pause only sets Game.state, the body is still posed every frame; the
## crouch of a landing roll / a snake pose was ADDED to the hips each time and nothing set them back, so the hero sank through the street 1.4 m a second for as long as the menu was open.
##   [old fails] paused in the middle of a landing roll, the lowest point of the body and the hips stay where they are for 60 frames
## W149C_OLD=1: the old code. Run: tools/test.sh tests/test_w149_pause_pose.gd
const TIMEOUT_SECONDS := 90


func run(host: Node) -> void:
	Sfx.muted = true
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	var p := Game.player as Player
	await TestLib.frames(host, 30)
	var b := p.body
	TestLib.check(b.rig != null and p.snake != null, "the hero has a rig and the snake pose")
	p.snake.pose.blend = 0.8                                              # set-up: the middle of a landing roll
	p.snake.pose.crouch = 0.14
	Game.state = &"paused"
	await TestLib.frames(host, 3)
	var hips: Vector3 = b.rig.pose_hips
	var low := b._lowest_point()
	await TestLib.frames(host, 60)
	TestLib.check(b.rig.pose_hips.is_equal_approx(hips) and absf(b._lowest_point() - low) < 0.01,
		"[old fails] 60 frames of a pause do not move him: the hips moved %.2f m, his lowest point %.2f m" % [b.rig.pose_hips.y - hips.y, b._lowest_point() - low])
	Game.state = &"play"
	await TestLib.frames(host, 60)
	TestLib.check(absf(b._lowest_point() - p.global_position.y) < 0.12, "and after it he stands on the street (%.3f m)" % (b._lowest_point() - p.global_position.y))
	main.queue_free()
	await TestLib.frames(host, 2)
