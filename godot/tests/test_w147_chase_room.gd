extends RefCounted
## WAVE 147 integration: a CHASE job on a street with no free car slot. On LOW+ two cars live; with the hero's own ride and one more held car there is nothing to free,
## spawn_traffic returned null on every try and the job failed with AREA CROWDED again and again (seen in tests/test_w147_jobs_drive.gd after HIJACK). The mission's
## target now stands outside the cap. The job is started by real fingers (PAUSE, MISSIONS, its card).
##   R1 the card starts it   R2 [old fails] the target car is on the road, no step failed   W147A_OLD=1: the old rule.
## Run: tools/test.sh tests/test_w147_chase_room.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "room")
	TestLib.check(w != null, "R0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var vm := Game.vehicles as VehicleManager
	var ms := Game.missions as Missions
	var at := Vector3(11.0, 0.5, 120.0)
	await L.tp(at, 0.0)
	for i in 8:                                                    # every slot taken by a held car (stands for the hero's ride and a held one)
		if vm.list.size() >= vm.cap():
			break
		vm.spawn_parked(&"sedan", at + Vector3(12.0, 0.0, 14.0 + 9.0 * i), 0.0)
	for v: Vehicle in vm.list:
		v.set_meta(&"hold", true)
	TestLib.check(vm.list.size() >= vm.cap(), "setup: the live cars fill the cap (%d of %d), all held" % [vm.list.size(), vm.cap()])
	var ok: bool = await w.start(&"chase", at, "chase")
	TestLib.check(ok, "R1 PAUSE, MISSIONS and the CHASE card by finger start the job")
	await L.f(240)
	var c := ms.campaign
	TestLib.check(c.car != null and is_instance_valid(c.car) and c.fails == 0, "R2 [old fails] the chase target is on the road (car %s, step fails %d)" % [c.car != null, c.fails])
	w.close()
