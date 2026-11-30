class_name LifeW130
extends RefCounted
## Wave 130 (w130-life): world life density. `on` is the switch of every w130-life change (W130_OLD=1 in the checks: the wave 129 behaviour):
##   field folk    people at the airport and the army base, which were empty (0 people within 60 m, measured): ground crew at the gates, mechanics at the hangars and the cargo shed,
##                 a fire crew, travellers at the terminal's land side, soldiers in front of the army base row and at its gate. Pooled crowd slots pinned to their posts (the crowd
##                 shader idles and gestures them, they can be shot, they run when scared), exactly like the town folk (SettlementFolk): no node, no draw call, no allocation.
##   city fauna    the glowing alien flyers and street crawlers of the city (AmbientFauna) live over the city only: they were seeded around the hero wherever he was (28 within
##                 120 m on the apron, 9 to 11 in the country and at the army base). Away from the city the whole MultiMesh is off (one draw less there).
##   animals       livestock (sheep, cows, horses) only near the farms and the towns, zebras only in the open desert (never within SETTLED_R of a town, a farm or the airfield):
##                 sheep grazed by the airport, zebras walked among a town's cows.
##   buses         a bus with a stop ahead in its lane before the next junction but one does not turn off its route (NearTraffic): one bus in five turned away at the junction
##                 before its stop, the "bus-stop flake" of test_life_w123 / test_street_w124 ("stood 0.0 s ... speed now 11.0").

static var on := OS.get_environment("W130_OLD") != "1"

const CITY_MARGIN := 40.0                ## city fauna: alive within CityLayout.HALF + this (the edge sidewalks), off beyond
const SETTLED_R := 320.0                 ## no zebra this close to a town, a farm or the airport pad
const BUS_ROUTE := 150.0                 ## a bus does not turn while a stop of its lane lies this far ahead

const CAPS: Array[int] = [8, 12, 16]     ## field folk at once per tier
const EVERY := 0.5

## Roles: crowd archetype group and fraction (the same palette families as SettlementFolk.LOOKS: hi-vis worker, police-like guard, traveller with umbrella or backpack).
const LOOKS := {&"crew": [4, 0.8], &"guard": [4, 0.92], &"traveller": [2, 0.3], &"backpacker": [4, 0.2], &"fire": [5, 0.8], &"soldier": [5, 0.2]}

static var _entries: Array[Dictionary] = []

var crowd: RefCounted
var cap := 12
var served := 0                          ## people placed so far (tests)
var _slot := {}                          ## entry key -> crowd slot
var _t := 0.0


## Every post of the airfield and the army base (WORLD): {key, role, pos (ground), face (unit x, z), seed}. Built from Airport's local plan (terminal x 1104..1132, gates at x 1146,
## the taxiway from x 1199: nobody stands on it).
static func entries() -> Array[Dictionary]:
	if not _entries.is_empty():
		return _entries
	var k := 0
	var posts: Array = []                                            # [local x, local z, role, face local (x, z)]
	for gz: float in Airport.GATE_Z.slice(0, 3):
		posts.append([1139.0, gz - 5.0, &"crew", Vector2(1, 0)])          # marshaller and the tug crew in front of the nose
		posts.append([1139.0, gz + 5.5, &"crew", Vector2(1, 0)])
		posts.append([1175.0, gz + 4.5, &"crew", Vector2(0, -1)])         # the baggage crew at the aft hold (behind the wing, beside the fuselage)
		posts.append([1178.0, gz - 4.5, &"crew", Vector2(0, 1)])
	for z: float in [-700.0, -684.0, -660.0, -640.0, -618.0, -596.0, -575.0]:
		posts.append([1099.5, z, &"traveller" if int(z) % 3 != 0 else &"backpacker", Vector2(1, 0)])      # travellers at the terminal's land side doors
	for hz: float in [-940.0, -876.0]:
		posts.append([1166.0, hz - 9.0, &"crew", Vector2(-1, 0)])         # mechanics at the hangar doors
		posts.append([1166.0, hz + 8.0, &"crew", Vector2(-1, 0)])
	posts.append([1152.0, -762.0, &"crew", Vector2(-1, 0)])               # the cargo shed
	posts.append([1152.0, -781.0, &"crew", Vector2(-1, 0)])
	posts.append([1137.0, -384.0, &"fire", Vector2(-1, 0)])               # the fire station
	posts.append([1137.0, -396.0, &"fire", Vector2(-1, 0)])
	posts.append([1128.0, -492.0, &"guard", Vector2(1, 0)])               # the tower door
	var base := TankRoster.BASE_LOCAL
	for i in 6:
		posts.append([base.x - 7.0, base.z + TankRoster.BASE_DZ * (float(i) + 0.5), &"soldier", Vector2(1, 0)])     # soldiers in front of the row (the noses point west)
	posts.append([base.x - 4.0, base.z - 14.0, &"guard", Vector2(0, -1)])          # the gate
	posts.append([base.x - 8.0, base.z - 14.0, &"guard", Vector2(0, -1)])
	for p in posts:
		var w := Airport.to_world(Vector3(float(p[0]), 0.0, float(p[1])))
		var fl: Vector2 = p[3]
		var fw := Airport.to_world(Vector3(float(p[0]) + fl.x, 0.0, float(p[1]) + fl.y)) - w
		_entries.append({"key": k, "role": p[2], "pos": Vector3(w.x, TerrainHeight.height_at(w.x, w.z), w.z), "face": Vector2(fw.x, fw.z).normalized(), "seed": seed_of(p[2], k)})
		k += 1
	return _entries


static func seed_of(role: StringName, key := 0) -> float:
	var l: Array = LOOKS.get(role, LOOKS[&"crew"])
	var jitter := (fposmod(sin(float(key) * 7.31 + 0.7) * 43758.5453, 1.0) - 0.3) * 0.02
	return (float(int(l[0])) + float(l[1])) / 6.0 + jitter


func setup(crowd_ref: RefCounted) -> void:
	crowd = crowd_ref
	_slot.clear()


func set_tier(level: int) -> void:
	cap = CAPS[clampi(level, 0, 2)]


func reset() -> void:
	_slot.clear()
	_t = 0.0


func active_count() -> int:
	return _slot.size()


func step(delta: float, center: Vector3) -> void:
	_t -= delta
	if not on or _t > 0.0 or crowd == null:
		return
	_t = EVERY
	if not Airport.inside(center.x, center.z, 260.0):
		if not _slot.is_empty():
			_slot.clear()                                            # the crowd unpins them with its ring
		return
	var all := entries()
	var gone: Array = []
	for key in _slot.keys():
		var sl: int = _slot[key]
		var sp: Vector3 = all[key]["pos"]
		var p: Vector3 = crowd.person_position(sl)
		if not crowd.is_pinned(sl) or Vector2(p.x - sp.x, p.z - sp.z).length() > 3.5:
			gone.append(key)
	for key in gone:
		_slot.erase(key)
	var reach: float = float(crowd.radius) * 0.9
	var near: Array = []
	for e in all:
		if _slot.has(e["key"]):
			continue
		var sp2: Vector3 = e["pos"]
		var d := Vector2(sp2.x - center.x, sp2.z - center.z).length()
		if d <= reach:
			near.append([d, e])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for pair in near:
		if _slot.size() >= cap:
			break
		var e2: Dictionary = pair[1]
		if crowd.has_method(&"spot_seen") and crowd.spot_seen(e2["pos"]):
			continue                                     # w133-critic: nobody appears behind a stall the hero is looking at
		var slot: int = crowd.claim_slot(center)
		if slot < 0:
			break
		var sp3: Vector3 = e2["pos"]
		var fc: Vector2 = e2["face"]
		if absf(fc.y) >= absf(fc.x):
			crowd.pin_vendor(slot, 0, sp3.z, sp3.x, 0.0, 1 if fc.y > 0.0 else -1, float(e2["seed"]), sp3.y)
		else:
			crowd.pin_vendor(slot, 1, sp3.x, sp3.z, 0.0, 1 if fc.x > 0.0 else -1, float(e2["seed"]), sp3.y)
		_slot[e2["key"]] = slot
		served += 1


## City fauna: true when (x, z) is over the city (the alien flyers and crawlers live there only).
static func fauna_here(x: float, z: float) -> bool:
	return not on or (maxf(absf(x), absf(z)) < CityLayout.HALF + CITY_MARGIN and not Airport.inside(x, z, 60.0))


## Animals: the weight list of AnimalSpecies.weights filtered for the place (livestock near farms and towns only, zebras far from people).
static func filter_species(list: Array, x: float, z: float, farm: float) -> Array:
	if not on:
		return list
	var settled := -1                                                # computed on demand
	for e in list:
		match e[0]:
			&"sheep", &"cow", &"horse":
				if farm <= 0.0:
					if settled < 0:
						settled = 1 if _settled(x, z, 160.0) else 0
					e[1] = float(e[1]) * (0.6 if settled == 1 else 0.0)
			&"zebra":
				if farm > 0.0 or _settled(x, z, SETTLED_R):
					e[1] = 0.0
	return list


static func _settled(x: float, z: float, r: float) -> bool:
	if Airport.inside(x, z, r):
		return true
	for s in SettlementData.towns():
		var p: Vector3 = s["pos"]
		if Vector2(p.x - x, p.z - z).length() < r + float(s.get("r", 100.0)):
			return true
	return false
