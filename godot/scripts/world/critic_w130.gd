class_name CriticW130
extends RefCounted
## Wave 130 independent review (w130-critic): the fixes of the review, one switch. W130C_OLD=1 in the checks = the builders' wave 130 behaviour (`on` false).
##   aliens off the airfield   the open-world alien fauna (AlienWorld._ring_point) was seeded round the hero wherever he was outside the city skirt and the outskirts sites: on the
##                             airport pad and at the army base a DUNE MAW rose under the hero every ~10 s (30 hp a bite), the hero died standing at the terminal in normal play.
##                             No alien fauna (AlienWorld) and no alien roster encounter or boss (RosterDirector) is seeded within ALIEN_KEEP_OUT of the airport pad; the
##                             outskirts' random events (RoamEvents: ALIEN RAID, SUPPLY CRASH, SMUGGLER STASH) are not placed there or within ROAM_TOWN_R of a site either
##                             (a hive raid of 10 hivelings was put in the middle of the army base's soldiers).
##   city events off-stage     a street event (CityEvents) was scheduled while the hero was out of the city: clamped to the city's edge 300+ m away (CONVOY AMBUSH told at the
##                             airport), and an ambush whose strikers went back to the pool far from the hero ended as a SUCCESS: +1.0 heat with nothing done; since wave 130
##                             level 1 sends hunters that find him: hunted and killed standing at the army base. Now no event is scheduled out of the city (beyond
##                             EVENT_CITY_MARGIN), and an ambush ends as a success only with the hero within EVENT_PART_R of it.
##   helicopter over towers    the wanted level 3+ police helicopter (Hunters) held 34 m over the ground: in the downtown core it flew through 44-88 m towers on its circle
##                             and on its way in (21 of 120 samples inside a building, 28 m under a roof). It now keeps HELI_ROOF_GAP over every roof within HELI_ROOF_R and
##                             24 m ahead, climbing on the spot first when a tower is in its way (Hunters._tick_heli, roof_clear).
##   striker blasts            a STRIKER (kamikaze drone) that blew itself up on the hero added its kill heat to the HERO (Drone.die): two strikers made him wanted with
##                             nothing done, and since wave 130 level 1 sends hunters. Its own blast adds no heat now (Drone._self_blast).
##   bodies in the lens        at wanted level 5 a hunter (drone, trooper, stalker) was drawn inside 2 m of the camera 22% of the time (closest 0.17 m): on the phone a
##                             body there covers the screen. A body whose centre is inside CAM_HIDE of the camera is not drawn (scripts/enemies/lens_guard.gd, a child of
##                             EnemyManager that runs after the camera rig; Drone.set_cam_near).

static var on := OS.get_environment("W130C_OLD") != "1"
static var skip: PackedStringArray = OS.get_environment("W130C_SKIP").split(",", false)     ## development: switch single fixes off (aliens, events, heli, striker, lens)


## True when the fix `name` is on.
static func fix(name: String) -> bool:
	return on and not skip.has(name)

const ALIEN_KEEP_OUT := 90.0            ## m round the airport pad (Airport.inside margin): no alien fauna seeded there
const EVENT_CITY_MARGIN := 40.0        ## m beyond the city square (CityLayout.HALF): no city event is scheduled
const EVENT_PART_R := 160.0             ## m: the hero took part in an ambush when he is this close as it ends (events are put 45-140 m from him)
const HELI_ROOF_R := 12.0               ## m round the helicopter (and the point 24 m ahead) whose roofs it must clear
const HELI_ROOF_GAP := 9.0              ## m over the highest of those roofs
const CAM_HIDE := 2.2                   ## m from the camera to a body's centre: closer, the body is not drawn
const CAM_HIDE_GAP := 0.4               ## hysteresis: it shows again beyond CAM_HIDE + this
const ROAM_TOWN_R := 60.0               ## m round an outskirts site (town, farm, camp): no random roam event placed there


## True when the open-world alien fauna may be seeded at (x, z).
static func alien_may_seed(x: float, z: float) -> bool:
	return (not fix("aliens") or not Airport.inside(x, z, ALIEN_KEEP_OUT)) and not TestAreaData.near(x, z, 150.0)       # w131-testarea: no alien fauna or roster foes on the test grounds


## True when an outskirts random event (RoamEvents._place) may be placed at (x, z).
static func roam_event_may_go(x: float, z: float) -> bool:
	return not fix("aliens") or (alien_may_seed(x, z) and OutskirtsSites.inside(x, z, ROAM_TOWN_R) < 0)


## True when the street-event scheduler (CityEvents) may place an event for a hero at `hero`.
static func city_event_may_spawn(hero: Vector3) -> bool:
	return not fix("events") or maxf(absf(hero.x), absf(hero.z)) < CityLayout.HALF + EVENT_CITY_MARGIN


## True when a city event at `at` that ends now counts for the hero at `hero` (pays and heats only then).
static func event_hero_took_part(at: Vector3, hero: Vector3) -> bool:
	return not fix("events") or (hero != Vector3.INF and Vector2(at.x - hero.x, at.z - hero.z).length() <= EVENT_PART_R)


## The lowest height (WORLD y) a helicopter at (x, z) may fly: HELI_ROOF_GAP over the highest city roof within HELI_ROOF_R (0 + gap over open ground in the city, 0 outside it).
static func roof_clear(x: float, z: float) -> float:
	var w := Game.world as City
	if w == null or not is_instance_valid(w) or w.layout == null:
		return 0.0
	var top := -1.0
	for o: Vector2 in [Vector2.ZERO, Vector2(HELI_ROOF_R, 0.0), Vector2(-HELI_ROOF_R, 0.0), Vector2(0.0, HELI_ROOF_R), Vector2(0.0, -HELI_ROOF_R)]:
		top = maxf(top, w.layout.height_at(x + o.x, z + o.y))
	return top + HELI_ROOF_GAP if top > 0.0 else 0.0
