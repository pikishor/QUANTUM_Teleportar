class_name QuantumJobs
extends RefCounted
## THE QUANTUM JOBS of the Mission Board (wave 145, w145-missions; score_w144 gap 2: "same job types for 9 waves ... one more kind of job"). A new kind of board job on top of the
## sixteen city types, the world, air, tank and snake missions, built on the owner pillar "everything is amped" (docs/design/quantum_amped.md): blasts that set fires which spread.
##   FIRESTORM   reach the Vael fuel dump, TORCH its fuel trucks (a truck counts the moment it burns: shoot it until it catches, or let the fire of the one beside it take it),
##               then GET CLEAR: the moment the hero is out of the ring the whole dump goes up in one quantum blast (the payoff he watches from the street).
## A chapter of campaign steps like every board mission (checkpoint at every step, instant retry, objective line, beacon, MissionGuide): `reach`, then `smash` with the new flag
## `burn` (FirestormSteps, scripts/missions/firestorm_steps.gd: the trucks and their guards instead of street props), then `reach` with the new flag `detonate`.
## Offered by the live board (MissionBoard.generate under world_offers): for sure in the offers after the FIRST finished job of a session (the first hour sees it), then now and
## then (INJECT_CHANCE). It takes the place of the last ordinary city card (see inject for the board that has none). Pure data, no nodes.
## W145J_OLD=1 (or QuantumJobs.on = false): the wave 144 board (no quantum job).

const TYPES: Array[StringName] = [&"firestorm"]
const INJECT_CHANCE := 0.3
const DEFS := {
	&"firestorm": {"title": "FIRESTORM", "brief": "Torch the fuel trucks, then get clear and watch the dump blow.", "base": 300, "glyph": &"blast"},
}
const HOOKS := {&"firestorm": "Vael fuels its armour from a street dump. Burn it to the ground."}
const OUTCOMES := {&"firestorm": "THE FUEL DUMP IS A CRATER. VAEL ARMOUR RUNS DRY."}
const TRUCK_RANGE := [45.0, 80.0]
const CLEAR_RANGE := [48.0, 70.0]
const AT_SITE := 350.0                 ## metres: closer than this to an airport / world site the hero is AT it (its card is never replaced)

static var on := OS.get_environment("W145J_OLD") != "1"


static func _s(kind: String, text: String, extra := {}) -> Dictionary:
	var d := {"kind": kind, "text": text, "quiet": true}
	d.merge(extra, true)
	return d


static func eligible(t: StringName) -> bool:
	return on and DEFS.has(t) and is_instance_valid(Game.vehicles) and Game.vehicles.has_method(&"spawn_parked")


## The steps of quantum job `t` at difficulty tier `tier` (goals are placed by the board like a city job's: street points near the hero).
static func steps(t: StringName, tier: int) -> Array[Dictionary]:
	var g := clampi(tier, 0, 3)
	var out: Array[Dictionary] = []
	match t:
		&"firestorm":
			out = [
				_s("reach", "REACH THE VAEL FUEL DUMP", {"range": TRUCK_RANGE, "radius": 16.0}),
				_s("smash", "TORCH THE FUEL TRUCKS", {"burn": true, "n": 3 + g / 2, "guards": 3 + g, "truck": "truck", "hp": 650.0 * (1.0 + 0.15 * float(g))}),      # at the dump: the board gives it the first step's place
				_s("reach", "GET CLEAR OF THE DUMP", {"detonate": true, "range": CLEAR_RANGE, "radius": 9.0}),      # FirestormSteps places it back down the street; the range is the fallback
			]
	return out


## The board's picks with a quantum job worked in. `fresh` (the session finished a job and has not played this one yet): for sure. Else INJECT_CHANCE.
## It takes the place of the last ordinary city card. When `fresh` and no ordinary card is left, a world, air or tank card that came up by CHANCE (the hero is not at its site, where
## that card is promised) gives way; a card promised by its place and a snake card never do (the job then waits for the next offers).
static func inject(picks: Array[StringName], rng: RandomNumberGenerator, fresh: bool, recent: Array = [], origin := Vector3.INF) -> Array[StringName]:
	if not on or picks.is_empty():
		return picks
	for p in picks:
		if DEFS.has(p):
			return picks
	var t: StringName = TYPES[0]
	if not eligible(t):
		return picks
	if not fresh and (recent.has(t) or rng.randf() > INJECT_CHANCE):
		return picks
	var out: Array[StringName] = picks.duplicate()
	for i in range(out.size() - 1, -1, -1):
		if MissionBoard.DEFS.has(out[i]):                    # an ordinary city card gives way
			out[i] = t
			return out
	if fresh and origin.is_finite():
		for i in range(out.size() - 1, -1, -1):
			if _by_chance(out[i], origin):
				out[i] = t
				return out
		for i in out.size():                                  # every card is promised by a place: the one whose place the hero is not AT (AT_SITE) waits one board
			if _away_from_site(out[i], origin):
				out[i] = t
				return out
	return picks


## True for a world, air or tank card the hero is NOT standing at the site of (there the card is promised; anywhere else it was a roll of the dice).
static func _by_chance(p: StringName, origin: Vector3) -> bool:
	if TankMissions.DEFS.has(p):
		return TankMissions._h(origin, ArmourSites.YARD) > TankMissions.NEAR
	if AirMissions.DEFS.has(p):
		var ap := WorldSites.airport()
		return not bool(ap["real"]) or AirMissions._h(origin, ap["strip"]) > AirMissions.NEAR
	if WorldMissions.DEFS.has(p):
		return WorldMissions._h(origin, WorldMissions.site_of(p, origin)) > WorldMissions.NEAR_BOOST
	return false


## True for a world card whose site is more than AT_SITE metres away: the hero is in its (wide) offer range, not at the place itself. An air card is never given up here: the hero
## within AirMissions.NEAR of the airport is promised one in turn (tests/test_air_w126_b.gd: with the firestorm waiting for its first job it took the escort card off the board of a
## hero 400 m from the strip, ten boards in a row); an air card from farther away is already a roll of the dice (_by_chance).
static func _away_from_site(p: StringName, origin: Vector3) -> bool:
	if WorldMissions.DEFS.has(p):
		return WorldMissions._h(origin, WorldMissions.site_of(p, origin)) > AT_SITE
	return false
