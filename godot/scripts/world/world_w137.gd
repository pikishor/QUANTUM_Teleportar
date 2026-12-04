class_name WorldW137
extends RefCounted
## Wave 137 world audit (docs/sprint/audit_w137/world.md): shared helpers of the fixes, one switch. W137W_OLD=1 in the checks = the wave 136 behaviour (`on` false).
##   objective_active   a story step, contract, board mission, heist, stealth job, chase or roam run is on: the street-event scheduler waits (CityEvents)
##   sheltered          the lens is under a roof (walk-in tower floor, street shop, USE room): no lightning flash, no storm haze, no rain (Weather, Atmosphere)

static var on := OS.get_environment("W137W_OLD") != "1"
static var skip: PackedStringArray = OS.get_environment("W137W_SKIP").split(",", false)     ## development: single fixes off


static func fix(name: String) -> bool:
	return on and not skip.has(name)


## True while the hero has a running objective (the mission line of the HUD belongs to it: a street event must not start on top of it).
static func objective_active() -> bool:
	var m := Game.missions as Missions
	if m != null and is_instance_valid(m):
		if m.board != null and m.board.state != &"idle":
			return true
		if m.contracts != null and m.contracts.is_active():
			return true
		if m.campaign != null and m.campaign.is_active():
			return true
		if m.sides != null and m.sides.active:
			return true
		if (m.heists != null and m.heists.is_running()) or (m.stealth != null and m.stealth.is_running()) or (m.chases != null and m.chases.is_running()):
			return true
	var wr := WorldRoam.instance
	return wr != null and is_instance_valid(wr) and wr.active != &""


## True when a point (the camera) is under a roof the player walked under: a tower floor, a street shop, a USE room.
static func sheltered(p: Vector3) -> bool:
	return InteriorGameplay.active or TowerFloors.inside(p) or ShopFronts.inside(p)
