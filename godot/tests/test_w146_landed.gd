extends RefCounted
## WAVE 146 A HELICOPTER SET DOWN ON A LEDGE IS LANDED (found by tests/test_w146_more_jobs.gd J5: HELI RESCUE by finger set the h_medic down 3 m from the climbers' ring, at rest on a
## floor (VehicleCraft: airborne false, speed 0), but its AGL ray (the world layer only) read 8 m to the terrain under the ledge, so WorldSteps.landed() said no, the HUD said
## LAND IN THE RING / LAND IT and the step timed out after 4 minutes with the craft sitting still).
##   L1 [old fails] a craft at rest on a floor (not airborne, speed 0) is landed even when the AGL ray reads 8 m
##   L2 a craft still in the air (airborne) is not landed, whatever its AGL
##   L3 a craft rolling on a floor at LAND_SPEED or more is not landed (a plane on its take-off run, a heli skidding)
##   L4 the old rule still holds on the street: at rest, AGL 0 -> landed
## W146L_OLD=1 (WorldSteps.land_on_any_floor = false): L1 fails.
## Run: tools/test.sh tests/test_w146_landed.gd
const TIMEOUT_SECONDS := 30


func run(_h: Node) -> void:
	if OS.get_environment("W146L_OLD") == "1":
		WorldSteps.land_on_any_floor = false
	var v := Vehicle.new()
	v.craft = VehicleCraft.State.new()
	v.cls = &"heli"
	v.craft.airborne = false
	v.craft.agl = 8.0
	v.speed = 0.0
	TestLib.check(WorldSteps.landed(v), "L1 [old fails] at rest on a ledge (AGL ray 8 m, not airborne, 0 m/s) is landed")
	v.craft.airborne = true
	TestLib.check(not WorldSteps.landed(v), "L2 airborne at AGL 8 m is not landed")
	v.craft.agl = 0.5
	TestLib.check(not WorldSteps.landed(v), "L2 airborne at AGL 0.5 m is not landed")
	v.craft.airborne = false
	v.speed = WorldSteps.LAND_SPEED + 1.0
	TestLib.check(not WorldSteps.landed(v), "L3 rolling at %.0f m/s is not landed" % v.speed)
	v.speed = 0.0
	v.craft.agl = 0.0
	TestLib.check(WorldSteps.landed(v), "L4 at rest on the street (AGL 0) is landed")
	v.free()
	WorldSteps.land_on_any_floor = true
