extends RefCounted
## w142-vehicle-fire: small checks shared by tests/test_w142_vehicle_fire.gd (ground), tests/test_w142_air_fire.gd (air) and tests/test_w142_water_shot.gd.


## True when the latest blast of the table went off with the quantum amp of wave 141 on its radius (RADIUS_AMP x the entry's radius; `hint` = the radius the weapon asked for
## when the blast is an ad-hoc one that has no entry of its own).
static func amped(hint := 0.0) -> bool:
	var r: Dictionary = BlastTable.last
	if r.is_empty():
		return false
	var e: Dictionary = BlastTable.entry(StringName(r["id"])) if BlastTable.has_entry(StringName(r["id"])) else {}
	var base := float(e.get("radius", 0.0)) if not e.is_empty() else hint
	if base <= 0.0:
		return false
	var amp := BlastTable.radius_amp(e) if not e.is_empty() else BlastTable.RADIUS_AMP
	return float(r["radius"]) >= base * amp - 0.02 and amp > 1.0


static func line(b0: int) -> String:
	var r: Dictionary = BlastTable.last
	return "%d blasts, last %s r %.1f" % [BlastTable.blasts - b0, str(r.get("id", "")), float(r.get("radius", 0.0))]


## The table entry `id` is amped: the radius a blast of it reaches is RADIUS_AMP x the entry's (the chain blasts of a wreck overwrite BlastTable.last within a frame, so a bomb is read here).
static func entry_amped(id: StringName) -> bool:
	if not BlastTable.has_entry(id):
		return false
	var e: Dictionary = BlastTable.entry(id)
	return float(e.get("radius", 0.0)) > 0.0 and BlastTable.radius_amp(e) > 1.0
