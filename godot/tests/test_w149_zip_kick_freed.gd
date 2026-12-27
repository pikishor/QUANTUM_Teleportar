extends RefCounted
## w149 integration: SNAKE PULL zips the hero to a heavy target and kicks it on landing. A target that was freed on the way raised "Trying to cast a freed object",
## the function aborted before it forgot the kick, and the error came again every physics frame. (Found in the demo, where targets come and go.)
## Run: tools/test.sh tests/test_w149_zip_kick_freed.gd
const TIMEOUT_SECONDS := 30


func run(_host: Node) -> void:
	var verbs := SnakeVerbs.new(null)
	var target := Node3D.new()
	verbs.set(&"_kick", {"node": target, "left": 2.0, "kind": &"car"})
	target.free()
	verbs.call(&"_on_zip_landed")
	TestLib.check((verbs.get(&"_kick") as Dictionary).is_empty(), "[old fails] a zip that lands on a target that is gone forgets the kick (old: a script error on every frame)")
