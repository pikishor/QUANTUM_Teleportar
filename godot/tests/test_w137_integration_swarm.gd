extends RefCounted
## w137 integration: the snake swarm (QUANTUM SNAKE bombs, guards, shields) after a graphics tier change made while the game is PAUSED. SnakeSwarm._upload writes the tier's
## point count of every live body each frame, but only _step reshaped the bodies and it does not run in pause: LOW (14 points) -> HIGH (26) in the pause menu with a snake out gave
## "Out of bounds get index 14" every frame (test_soak_quick, 18 errors) and a snake drawn from half its points. Run: tools/test.sh tests/test_w137_integration_swarm.gd


## n rendered frames (SnakeSwarm uploads in _process; at start-up several physics ticks run before the first process frame).
func _drawn(host: Node, n: int) -> void:
	for i in n:
		await host.get_tree().process_frame


func run(host: Node) -> void:
	var q0 := Game.quality
	var st0: StringName = Game.state
	Game.set_quality(0)
	var root := Node3D.new()
	host.add_child(root)
	var sw := SnakeSwarm.get_swarm(root)
	await TestLib.frames(host, 2)
	Game.state = &"play"
	var b := sw.spawn(&"crawl", Vector3(3.0, 0.0, -6.0), {"life": 60.0})
	await _drawn(host, 3)
	var n_low := sw.points_per_body()
	TestLib.check(b != null and b.pts.size() == n_low, "a snake out at LOW has the tier's %d points (%d)" % [n_low, b.pts.size() if b != null else -1])
	Game.state = &"paused"                                # the pause menu: _step does not run
	for lvl: int in [2, 0, 1]:
		Game.set_quality(lvl)
		await _drawn(host, 3)
		var n := sw.points_per_body()
		var row_ok := b.pts.size() == n
		var seen := ""
		if row_ok:                                        # what the frame uploaded for the head of the snake is the body's own head point
			var k := (n - 1) * 4
			var head: Vector3 = b.pts[n - 1]
			seen = ", head %s, drawn (%.2f, %.2f, %.2f)" % [str(head), sw._buf[k], sw._buf[k + 1], sw._buf[k + 2]]
			row_ok = is_equal_approx(sw._buf[k], head.x) and is_equal_approx(sw._buf[k + 1], head.y) and is_equal_approx(sw._buf[k + 2], head.z) and head.length() > 0.5
		TestLib.check(row_ok, "quality %d set in pause: the snake has the tier's %d points and the frame drew all of them (%d points%s)" % [lvl, n, b.pts.size(), seen])
	Game.state = st0
	root.queue_free()
	Game.set_quality(q0)
	await TestLib.frames(host, 2)
