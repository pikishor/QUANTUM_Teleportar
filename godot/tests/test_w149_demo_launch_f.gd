extends RefCounted
## w149-freedom: the pages of the demo that are not in the catalogue: EVERY vehicle and aircraft (it stands there and he can get in), every enemy, vehicle and garage car of SPAWN, every tool of
## TOOLS, pressed through the page's own entries.
## Run: tools/test.sh tests/test_w149_demo_launch_f.gd
const TIMEOUT_SECONDS := 140.0


func run(h: Node) -> void:
	var lib := load("res://tests/demo_launch_lib.gd") as GDScript
	TestLib.check(lib != null and lib.can_instantiate(), "the demo catalogue's test library loads")          # (without it the test had no check at all and passed)
	if lib == null or not lib.can_instantiate():
		return
	var L: RefCounted = lib.new()
	if not await L.begin(h):
		return
	var dp := h.get_tree().get_first_node_in_group(&"demo_panel") as DemoPanel
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	# w149 checker: a street full of cars near the hero must not make a page entry say NO ROOM HERE: the search goes further out
	var tight := Crowded.new()
	tight.centre = p.global_position
	var spot := ArmourSites.drop_point(tight, &"skiff", p.global_position, 0.0)
	TestLib.check(spot != Vector3.INF and spot.distance_to(p.global_position) > 22.0, "with 22 m round the hero taken, a machine still finds a place (%s) [INF before]" % str(spot))
	tight.free()
	for tab in ["VEHICLES", "AIRCRAFT", "SPAWN", "TOOLS"]:
		dp.open()
		dp.set_page(DemoPanel.TABS.find(tab))
		var entries := dp._page_items()
		var n := 0
		var good := 0
		for it: Dictionary in entries:
			if it.get("head", false) or it.get("quit", false) or not it.has("fn"):
				continue
			n += 1
			dp.close()
			Game.state = &"play"
			(Game.enemies as EnemyManager).clear()
			if is_instance_valid(p.vehicle):
				vm.exit_vehicle()
			if tab == "SPAWN":
				DemoMode._prepare(true, true)                  # back on the street
				p.camera_rig.reset_view(p.yaw, -0.35)
			await L.frames(2)
			dp.status = ""
			(it["fn"] as Callable).call()
			await L.frames(3)
			var ok := dp.status != "" or it.get("on") != null
			for word in ["COULD NOT", "NO ROOM", "LOCKED", "FAILED", "NO SPACE"]:
				ok = ok and not dp.status.replace("UNLOCKED", "").contains(word)
			if it.get("kind") == &"vehicle":
				var v: Vehicle = null
				for k: Vehicle in vm.list:
					if is_instance_valid(k) and k.has_meta(&"demo_v"):
						v = k
				ok = ok and v != null and v.kind == StringName(it["id"])
				if ok:
					vm.enter(v)
					await L.frames(2)
					ok = p.vehicle == v
			if ok:
				good += 1
			else:
				print("  DEAD  %s / %s (%s)" % [tab, it["label"], dp.status])
		TestLib.check(good == n and n > 0, "%s: %d of %d entries work" % [tab, good, n])
	await L.finish()


class Crowded extends VehicleManager:
	var centre := Vector3.ZERO

	func _spot_free(at: Vector3, _d: float) -> bool:
		return at.distance_to(centre) > 22.0

	func _hull_ok(_kind: StringName, _at: Vector3, _yaw: float, _parked: bool, _strict := true) -> bool:
		return true
