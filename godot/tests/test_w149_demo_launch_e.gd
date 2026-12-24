extends RefCounted
## w149-freedom: every entry of the demo's catalogue starts (tests/demo_launch_lib.gd): the story and the jobs of the board.
## Run: tools/test.sh tests/test_w149_demo_launch_e.gd
const TIMEOUT_SECONDS := 140.0


func run(h: Node) -> void:
	var L: RefCounted = (load("res://tests/demo_launch_lib.gd") as GDScript).new()
	if not await L.begin(h):
		return
	await L.launch_all([&"story", &"job"])
	await L.finish()
