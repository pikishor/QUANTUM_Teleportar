extends RefCounted
## w149-freedom: every entry of the demo's catalogue starts (tests/demo_launch_lib.gd): events, interiors, stealth, heists, arenas.
## Run: tools/test.sh tests/test_w149_demo_launch_c.gd
const TIMEOUT_SECONDS := 140.0


func run(h: Node) -> void:
	var lib := load("res://tests/demo_launch_lib.gd") as GDScript
	TestLib.check(lib != null and lib.can_instantiate(), "the demo catalogue's test library loads")          # (without it the test had no check at all and passed)
	if lib == null or not lib.can_instantiate():
		return
	var L: RefCounted = lib.new()
	if not await L.begin(h):
		return
	await L.launch_all([&"event", &"stealth", &"heist", &"arena", &"companion", &"crafting"])
	await L.finish()
