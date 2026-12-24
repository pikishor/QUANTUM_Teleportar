extends RefCounted
## w149-freedom: every entry of the demo's catalogue starts (tests/demo_launch_lib.gd): interiors, safehouses, weapons.
## Run: tools/test.sh tests/test_w149_demo_launch_d.gd
const TIMEOUT_SECONDS := 140.0


func run(h: Node) -> void:
	var L: RefCounted = (load("res://tests/demo_launch_lib.gd") as GDScript).new()
	if not await L.begin(h):
		return
	await L.launch_all([&"weapon", &"interior", &"safehouse"])
	await L.finish()
