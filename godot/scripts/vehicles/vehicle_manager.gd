class_name VehicleManager
extends Node
## Cars and traffic (Game.vehicles). Port of src/vehicles.js with the mobile budget rules of ARCHITECTURE.md ("Vehicles as implemented").
##
## Live cars (nodes) are capped per graphics tier, LOW 3 / MED 5 / HIGH 8, the starter car and a driven car included, and only cars within about 110 m of
## the player exist: every STREAM_EVERY seconds far cars go back to the pool and one new car is placed 40-105 m away (parked on a bay or driving in a
## right-hand lane) through Game.world.road_point_near. Cars are pooled per kind (no node creation while playing), the starter sport car near the spawn
## always exists. Detail by distance: wheels hidden beyond 50 m, MirrorProxy and shadows only for near cars.
## While playing the manager polls `interact` (the Player does not forward it) and calls toggle_enter_exit(); it also runs sim(dt) of every live car,
## the car-to-car bump and the running over of drones / operatives by the driven car. Lifecycle signals reset everything.
## API: list · nearest(pos, r = 4.2) · toggle_enter_exit() · enter(car) · exit_vehicle() · driven · starter · cap() · spawn_parked / spawn_traffic · stats().

var list: Array[Vehicle] = []        ## live cars (active, in play)
var driven: Vehicle                  ## the car the player drives, or null
var starter: Vehicle                 ## the starter sport car near the spawn (null while destroyed)
var respawn_time := VehicleSpecs.RESPAWN_TIME
var stream_every := VehicleSpecs.STREAM_EVERY   ## seconds between streaming passes (tests shorten it)

var radio: CarRadio                  ## the car radio (3 synthesised stations), a child node
var cops_spawned := 0                ## police interceptors sent after the hero so far (tests, stats)
var spikes: SpikeStrips              ## the spike strips the police lay at heat 3+
var _cop_t := 0.0
const LENS_CLEAR := 4.6              ## metres: a STANDING or crawling (under 2.5 m/s) traffic car this close to the camera (XZ) goes (3.4 left a taxi filling the left third of the frame beside the hero)
var _lens_t := 0.0
var _near_t := 0.0                   ## re-check timer of the near cars around the driven car
var _parked_t := 0.0                 ## re-check timer of the kerb cars around the other moving cars
var _spike_t := 6.0
var patrols_spawned := 0             ## Vael patrol vehicles sent after the player so far (tests, stats)

var signal_clock := 0.0              ## s: the junction lights (VehicleSpecs.signal_state); tests may set it and freeze it
var signal_frozen := false
var lights_on := true                ## false: traffic ignores the junction lights (tests of plain lane driving)

var _patrol_t := 0.0
var _spawned := {}                   ## VehicleSpawns point id -> the Vehicle standing there (or the one that was driven away)
var _spawn_ready := {}               ## point id -> clock from which it may spawn again (after its vehicle was destroyed)
var _spawn_t := 0.0
static var W126C_OLD := OS.get_environment("W126C_OLD") == "1"     ## w126-critic fixes off (the wave 126 state as built)
var _key_yaw := 0.0                  ## the cars' key light follows the camera yaw, smoothed
var _pool := {}                      ## kind -> Array[Vehicle] (inactive)
var _stream_t := 0.0
var _clock := 0.0
var _respawns: Array[Dictionary] = []  ## {t: due time, starter: bool, pos: where it stood, h: heading}
var _wrecks: Array[Dictionary] = []    ## {car: Vehicle, t: clock when the husk is cleared}: exploded cars standing as dark husks until their replacement is due
var _ram_cd := {}                    ## enemy instance id -> clock when it can be hit again
var _ram_t := 0.0


## Driving inputs the manager registers when missing (like the radio's): VIEW (B) cycles the driving camera, BACK (N, held) looks behind, HORN (H).
const EXTRA_ACTIONS := {&"veh_view": KEY_B, &"look_back": KEY_N, &"horn": KEY_H}


static func ensure_actions() -> void:
	for a: StringName in EXTRA_ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = EXTRA_ACTIONS[a]
			InputMap.action_add_event(a, ev)


func _ready() -> void:
	ensure_actions()
	Game.vehicles = self
	DynamicFill.ensure_light(self)
	VehicleVisual.ensure_key_light(self)
	DynamicFill.set_quality(Game.quality)
	Game.new_game.connect(_reset_all)
	Game.respawn.connect(_reset_all)
	Game.next_sector.connect(_reset_all)
	Game.quality_changed.connect(_on_quality)
	spikes = SpikeStrips.new()
	spikes.name = "SpikeStrips"
	add_child(spikes)
	radio = CarRadio.new()
	radio.name = "Radio"
	add_child(radio)
	TankPlaces.attach(self)                                # w129-tankmis: booths, booms and fences at the ARMY BASE and the road CHECKPOINTS
	ArmourSites.attach(self)                               # wave 118: the fixed places of the armour and the aircraft (their paint and signs exist only near the hero)
	Helipads.attach(self)                                  # wave 125 (w125-pads): the new helipads (built near the hero) and the parking on a pad
	TankCrews.attach(self)                                 # w127-arms: the enemy tank crews (army base, 4-5 stars, tank missions)
	_spawn_starter()


func _exit_tree() -> void:
	if Game.vehicles == self:
		Game.vehicles = null


# --- API ----------------------------------------------------------------------------------------------------------------

func cap() -> int:
	return VehicleSpecs.cap_for(Game.quality) + _fixed_n + _enter_extra       # wave 118: the vehicles of the fixed places (ArmourSites) and a called-in one stand outside the cap


var _fixed_n := 0                    ## live vehicles that wear the `fixed` meta (waiting on a fixed place, or called in and not yet driven)

## w137-vehicles (docs/sprint/audit_w137/vehicles.md, the verified vehicle audit): the hero's own ride is never streamed away, ENTER is one decision (UseRouter) that prefers his own
## car and never promotes a street car from the HUD's poll, CALL CAR works on the hills, hunters spawn on the highways, aircraft hit what they fly into. W137V_OLD=1 = the wave 136 code
## (the fail-first runs of tests/test_w137_vehicles_*.gd).
static var W137 := OS.get_environment("W137V_OLD") != "1"
const RIDE_KEEP := 600.0             ## m: the hero's last ride stays in the world while he is closer than this (it is streamed away like any car beyond it)
var ride: Vehicle                    ## the vehicle the hero drove last (w137: never streamed away, recycled for a slot or trimmed while he is within RIDE_KEEP)


## w137 #1: the hero's last ride and his garage car are his: no streaming pass, slot hunt or trim takes them while he is within RIDE_KEEP.
func is_ride(v: Vehicle) -> bool:
	if not W137 or not is_instance_valid(v) or not (v == ride or v.garage_car):
		return false
	var ppos := _player_pos()
	return not ppos.is_finite() or _dist(v, ppos) < RIDE_KEEP


## w138-vehicles (score_w137 vehicles: "the third or later vehicle spawned in one session is deactivated before the hero reaches it ... ENTER then took a passing police car"):
## the slot hunts (_free_slot for a patrol, a cop, a spawn point or a promoted street car; _trim_to_cap; _release_farthest; a mission's _free_a_car) took the farthest car that was not
## protected, and with the cap held by protected cars (the starter, a contract's or a roam event's held car, a chasing patrol) that was the very car the hero was walking up to: it went
## back to the pool under his nose and the police car that took its slot drove past him into ENTER's reach. The standing car nearest the hero on foot (within APPROACH_KEEP) is now
## kept like his ride: a hunt takes another car or none (a patrol or a cop waits, the cap overruns by that one car while he stands next to it). W138V_OLD=1: the wave 137 hunts.
static var W138 := OS.get_environment("W138V_OLD") != "1"
const APPROACH_KEEP := 25.0          ## m: the standing car the hero on foot is nearest to within this is his to take
var approach_kept := 0               ## times a slot hunt passed over the car the hero was walking to (tests)
var _approach: Vehicle
var _approach_frame := -1


## w139-vehicles (score_w138 vehicles: after a helicopter flight raised the heat "the 7th (van) was pooled before the hero reached it. On the 8th (quad), ENTER took a passing
## vael_patrol while the quad stood 17 m away"). The wave 138 rule kept the NEAREST STANDING car, so the car he walked to lost its keep (a) the moment a police car shoved it
## (over 1.5 m/s it was no longer "standing"), and (b) whenever another standing car (his starter, his last ride, a kerb car, a stood-down patrol) was nearer to him than it.
## Now the kept car is the one he AIMS FOR: nearest along his walk / view direction (AIM_BONUS), it stays his target while he keeps coming (APPROACH_STICK, a shoved target is
## still his target out to APPROACH_LOSE), and a car that is protected anyway (the starter, his ride, a held car) never shadows it. ENTER (reach_query) never offers a moving
## police car while he aims for a standing car ahead of him, and a moving police car in reach loses to any other car in reach. W139V_OLD=1: the wave 138 rules.
static var W139 := OS.get_environment("W139V_OLD") != "1"
const AIM_BONUS := 12.0              ## m taken off the distance of the car straight along the hero's walk / view direction
const APPROACH_STICK := 6.0          ## m taken off the car that is his target already (no flip-flop between two cars)
const APPROACH_LOSE := 40.0          ## m: the target is given up beyond this (a shoved car is followed out to here)
const POLICE_LAST := 100.0           ## m added to a moving police car in reach: it is taken only when no other car is
var police_refused := 0              ## times reach_query passed over a moving police car because the hero aims for a standing car (tests)
## w140-controls (score_w139 vehicles: "ENTER put him in Car_interceptor while the skiff stood 3.2 m away", a stopped roadblock car in his path; "ENTER did not seat the hero in
## 2 of 12 rides" at 4 to 5 stars). A probe at 5 stars (18 rides by finger) showed three ways a ride is lost there, all of them police cars at the hero's side:
##  (a) a police car that has STOPPED beside him (a roadblock, a patrol that boxed him in) was offered like any car and stood nearer than the car he walked to;
##  (b) a ram shoved the car he walked to out of the 1.9 m reach just as he arrived: no ENTER at all;
##  (c) the slot said ENTER for a stopped police car, the car pulled away (over 1.5 m/s) before the finger landed, and the press was refused: ENTER shown, pressed, nothing.
## Now: (a) a police car with a driver, stopped or not, is not offered while the car he aims for stands ahead of him within AIM_NEAR; (b) with the police on him (a police car
## in his reach, or a star of heat) the car he aims for is his from AIM_REACH; (c) a police car the slot has offered for a third of a second stays his for OFFER_TICKS when it starts to roll.
## W140C_OLD=1: the wave 139 rules (the fail-first run of tests/test_w140_enter.gd).
static var W140C := OS.get_environment("W140C_OLD") != "1"
const AIM_NEAR := 8.0                ## m (hull edge): the car he aims for this close switches a stopped police car's ENTER off
const AIM_REACH := 4.5               ## m (hull edge): ENTER takes the car he aims for from here while the police are on him (VehicleSpecs.ENTER_REACH otherwise)
const OFFER_TICKS := 45              ## physics ticks a police car that ENTER offered stays offered after it started to move
var aim_reached := 0                 ## times reach_query offered the car he aims for beyond the normal reach (tests)
var _pol_offer: Vehicle
var _pol_offer_tick := -1000
var _pol_offer_from := -1000
const OFFER_MIN := 20                ## physics ticks it must have stood there on offer first (the slot shows a new ENTER after 0.25 s: a car that stopped for a tick was never drawn)
const OFFER_GAP := 20                ## physics ticks without a query that end an offer
var _aim: Vehicle
var _aim_frame := -1


## The hero's walk direction (his view direction while he stands), flat.
func _hero_aim() -> Vector2:
	var p := Game.player
	if not is_instance_valid(p):
		return Vector2.ZERO
	var vel: Variant = p.get(&"velocity")
	if vel is Vector3 and Vector2(vel.x, vel.z).length() > 1.0:
		return Vector2(vel.x, vel.z).normalized()
	var yaw := float(p.get(&"yaw")) if p.get(&"yaw") != null else 0.0
	return Vector2(-sin(yaw), -cos(yaw))


func _is_police(v: Vehicle) -> bool:
	return v.patrol or v.cop or VehicleSpecs.is_siren(v.kind)


## A police car with its driver in it (a patrol on the chase, a cop on his round, a car holding a roadblock), moving or stopped.
func _has_police_driver(v: Vehicle) -> bool:
	return _is_police(v) and (v.chasing or v.ai or v.path_road >= 0)


## w139: the driverless car the hero on foot aims for, or null. `was`: the target of the last frame (it sticks, and it may have been shoved). `skip_kept`: pass over the cars
## no slot hunt takes anyway (the hunts' keep must fall on a car that needs it).
func _pick_target(was: Vehicle, skip_kept: bool) -> Vehicle:
	var p := Game.player
	if not is_instance_valid(p) or is_instance_valid(driven) or p.get(&"vehicle") != null:
		return null
	var ppos := _player_pos()
	if not ppos.is_finite():
		return null
	var aim := _hero_aim()
	var best: Vehicle = null
	var bs := INF
	for v in list:
		if not v.active or v.dead or v.wreck or v.sunk or v.driver_is_player or v.ai or v.chasing or v.path_road >= 0:
			continue
		var stick := v == was
		if not stick and absf(v.speed) > 1.5:
			continue
		if skip_kept and (v == starter or v.has_meta(&"hold") or is_ride(v) or outside_cap(v)):
			continue
		var d := _dist(v, ppos)
		if d >= (APPROACH_LOSE if stick else APPROACH_KEEP):
			continue
		var to := Vector2(v.global_position.x - ppos.x, v.global_position.z - ppos.z)
		var s := d - (APPROACH_STICK if stick else 0.0)
		if d > 0.5:
			s -= AIM_BONUS * clampf(to.normalized().dot(aim), 0.0, 1.0)
		if s < bs:
			bs = s
			best = v
	return best


## The car the hero on foot aims for, protected or not (ENTER's police rule), or null. Cached per physics frame.
func aim_car() -> Vehicle:
	if not W139:
		return null
	var fr := Engine.get_physics_frames()
	if fr != _aim_frame:
		_aim_frame = fr
		_aim = _pick_target(_aim if is_instance_valid(_aim) and list.has(_aim) else null, false)
	return _aim if is_instance_valid(_aim) else null


## w139 (checker): true when the car he aims for lies AHEAD of him (within 60 degrees of his walk / view direction). A car that merely stands behind or beside him (his starter
## at the kerb) does not switch the hijack of a moving police car off.
func _aims_ahead() -> bool:
	var a := aim_car()
	if a == null:
		return false
	var ppos := _player_pos()
	var to := Vector2(a.global_position.x - ppos.x, a.global_position.z - ppos.z)
	return to.length() < 0.5 or to.normalized().dot(_hero_aim()) >= 0.5


## The car the hero on foot is walking up to (w139: the one he aims for, see above; w138: the standing car nearest him within APPROACH_KEEP), or null (he drives, or none is
## near). Cached per physics frame.
func approach_car() -> Vehicle:
	if not W138:
		return null
	var fr := Engine.get_physics_frames()
	if fr == _approach_frame:
		return _approach if is_instance_valid(_approach) else null
	_approach_frame = fr
	if W139:
		_approach = _pick_target(_approach if is_instance_valid(_approach) and list.has(_approach) else null, true)
		return _approach
	_approach = null
	var p := Game.player
	if not is_instance_valid(p) or is_instance_valid(driven) or p.get(&"vehicle") != null:
		return null
	var ppos := _player_pos()
	if not ppos.is_finite():
		return null
	var bd := APPROACH_KEEP
	for v in list:
		if not v.active or v.dead or v.wreck or v.driver_is_player or v.ai or v.chasing or v.path_road >= 0 or absf(v.speed) > 1.5:
			continue
		var d := _dist(v, ppos)
		if d < bd:
			bd = d
			_approach = v
	return _approach


## w138: the hero's ride (is_ride) or the car he is walking up to (approach_car): no slot hunt takes it.
func keeps(v: Vehicle) -> bool:
	if is_ride(v):
		return true
	if W138 and v == approach_car():
		approach_kept += 1
		return true
	return false


## A fixed or called-in vehicle becomes an ordinary one (the hero took it, or it is released): inside the cap and streamed like any car from now on.
func _unfix(v: Vehicle) -> void:
	if v.has_meta(&"fixed") or v.has_meta(&"called"):
		if v.has_meta(&"hold"):
			v.remove_meta(&"hold")
		if v.has_meta(&"fixed"):
			v.remove_meta(&"fixed")
		if v.has_meta(&"called"):
			v.remove_meta(&"called")
	_count_fixed()


func _count_fixed() -> void:
	var n := 0
	for v in list:
		if outside_cap(v):
			n += 1
	_fixed_n = n


## True for a vehicle that stands outside the cap (_count_fixed counts it in _fixed_n).
static func outside_cap(v: Vehicle) -> bool:
	return (v.has_meta(&"hold") and (v.has_meta(&"fixed") or v.has_meta(&"called"))) or v.has_meta(&"air_puppet") or v.has_meta(&"air_target") or v.has_meta(&"enemy_tank") or v.has_meta(&"tank_puppet") or v.has_meta(&"tank_target") or v.has_meta(&"fuel_truck")       # w145-missions: the FIRESTORM job's fuel trucks (FirestormSteps)       # w127-arms: enemy tank crews, convoy trucks, artillery targets       # w126-air: the bandits, the airliner and the bomb targets of an air mission stand outside the cap too


## w130-ci-apk: _release_farthest skips the vehicles outside the cap and the held ones (a mission's ride or target, never streamed away; W130CI_OLD=1: it took them too). Freeing one of those frees no slot (the cap shrinks with
## _fixed_n), and it took the wave 130 hunters' police helicopter out from under Hunters (test_energy_destructive_scene: the farthest car was h_police, cap 6 -> 5, no slot).
static var release_in_cap := OS.get_environment("W130CI_OLD") != "1"


## The nearest live car within `r` metres (horizontal), or null. The driven car counts.
func nearest(pos: Vector3, r := 4.2) -> Vehicle:
	var best: Vehicle = null
	var best_d := r
	for c in list:
		if c.dead or not c.active:
			continue
		var d := Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = c
	return best


static var husk_burns_out := OS.get_environment("W129C_OLD") != "1"            ## w129-critic (W129C_OLD=1 = old): a husk's fire is out before the husk is cleared
const HUSK_SMOULDER := 6.0                  ## s a husk smoulders after its flames died before it is cleared (with the replacement car at respawn_time)


## The car the hero can take from `pos`: the nearest within the old 4.2 m (middle to middle) or whose hull edge is within VehicleSpecs.ENTER_REACH (a long bus or truck is
## taken at its flank), a moving car adds ENTER_MOVING per m/s so a hijack on the run works. Null when none.
## w137 #1 / #5 / #11: the ACTION of ENTER (a tap): the car reach_query picks, a street car of the near / highway / kerb layers promoted to a real one only now (the HUD's poll used to promote the
## passing cars, which took free slots and streamed the hero's own parked aircraft away). W137V_OLD=1: the wave 136 search (promotes everything in reach, no preference for his own car).
func reach_car(pos: Vector3) -> Vehicle:
	if not W137:
		return _reach_car_old(pos)
	var q := reach_query(pos)
	if q.is_empty():
		return null
	if q["car"] != null:
		return q["car"] as Vehicle
	_ride_gives_way()
	if W146 and list.size() >= cap() and not _enter_makes_room() and _near_count(pos, ENTER_OVER_R) < VehicleSpecs.cap_for(Game.quality):
		_enter_extra = 1                           # every slot is a held car that stands far off: the car he takes goes one over the cap (see _enter_makes_room)
		enter_over_cap += 1
	var got: Vehicle = null
	match StringName(q["src"]):
		&"near":
			got = NearTraffic.instance.promote(int(q["i"])) if NearTraffic.instance != null else null
		&"road":
			got = RoadTraffic.instance.promote(int(q["i"])) if RoadTraffic.instance != null else null
		&"parked":
			got = ParkedCars.instance.promote(int(q["i"])) if ParkedCars.instance != null else null
	_enter_extra = 0
	return got


## w146 (found by the 60-minute first hour, tests/test_w146_first_hour.gd): WANTED on a weak phone, every slot of the car cap (LOW: a handful) is a police car. _free_slot never
## takes a patrol, so the kerb car under a button that says ENTER could not become real and the press did nothing: the hero could not take a getaway car exactly when he needed
## one. The press now wins: with no ordinary car to recycle, the police car farthest from him (one that is not chasing first) gives its slot. W146E_OLD=1 = the old refusal.
## Second case, same hour (minute 40, LOW, cap 3): the slots were the starter and two cars HELD by a street event 270 m away (and three fixed-place tanks, which stand
## outside the cap). Nothing may recycle a held car, so again ENTER did nothing. A held car is somebody's set-piece; the hero's car is one more vehicle: it is let in ONE
## over the cap, and only while fewer vehicles than the tier's cap stand within ENTER_OVER_R of him, so what is drawn around him never passes the cap the perf budget
## was measured with (the held cars are far off and culled). When he leaves it, it is an ordinary car again and the cap trims as before.
static var W146 := OS.get_environment("W146E_OLD") != "1"
const ENTER_OVER_R := 120.0
var enter_made_room := 0             ## times a police car gave its slot to the car the hero pressed ENTER at (tests)
var enter_over_cap := 0              ## times the car he pressed ENTER at went one over the cap because every slot was held (tests)
var _enter_extra := 0                ## 1 only inside reach_car's promote call


## Vehicles of the cap's own count within `r` metres of `pos`.
func _near_count(pos: Vector3, r: float) -> int:
	var n := 0
	for v in list:
		if v.active and not v.has_meta(&"fixed") and Vector2(v.global_position.x - pos.x, v.global_position.z - pos.z).length() <= r:
			n += 1                                   # (a fixed-place vehicle of ArmourSites stands outside the cap already: cap() adds _fixed_n)
	return n


func _enter_makes_room() -> bool:
	if _free_slot():
		return true
	var ppos := _player_pos()
	var far: Vehicle = null
	var far_s := -1.0
	for v in list:
		if not v.patrol or v == starter or v.driver_is_player or v.has_meta(&"hold") or keeps(v):
			continue
		var d := (_dist(v, ppos) if ppos.is_finite() else 0.0) + (0.0 if v.chasing else 10000.0)      # a patrol that is not on him goes before any that is
		if d > far_s:
			far_s = d
			far = v
	if far == null:
		return false
	_release(far)
	enter_made_room += 1
	return true


var ride_gave_way := 0               ## times the hero's parked ride or garage car gave its slot to the street car he pressed ENTER at (tests)


## w137 #1 / #11 (checker): the hero pressed ENTER at a street car and every slot of the car cap is held by vehicles no slot hunt may take (the starter, his parked ride, his garage
## car, a mission's car: on LOW+ the cap is 2, the starter and the ride fill it). The press must not do nothing under a button that says ENTER: the farthest of his own parked
## vehicles gives its slot to the car he is taking, which becomes his ride (as in wave 136, where any car could go). Police spawns and the streaming still never take the ride.
func _ride_gives_way() -> void:
	if list.size() < cap():
		return
	var far: Vehicle = null
	var far_d := -1.0
	var ppos := _player_pos()
	for v in list:
		if v == starter or v.driver_is_player or v.patrol or v.has_meta(&"hold"):
			continue
		if not (is_ride(v) or (W138 and v == approach_car())):
			return                                   # an ordinary car is there for _free_slot to take (w138: the car he walks to is kept by _free_slot too: it may give way here)
		var d := _dist(v, ppos) if ppos.is_finite() else 0.0
		if d > far_d:
			far_d = d
			far = v
	if far != null:
		_release(far)
		ride_gave_way += 1


var reach_blocked := false           ## (reach_query) a car is in reach but the hero stands 2 m or more over it (a bus roof, a ledge): ENTER is not offered, the hint says GET DOWN TO ENTER
const OWN_BONUS := 3.0               ## m taken off the score of the hero's own ride, the starter, his garage car, a called-in or fixed vehicle and a mission's ride
const MOVING_PENALTY := 1.0          ## m added for a car that rolls by (a parked one wins over a passing one at the same distance: no accidental HIJACK star)
const FACING_BONUS := 0.4            ## m taken off for the car straight in front of the hero


## w137 #5 / #11: the car ENTER would take from `pos`, decided WITHOUT promoting anything (the HUD asks it several times a second): {} when none, else
## {"car": the real Vehicle or null, "src": &"real" / &"near" / &"road" / &"parked", "i": the layer's index, "kind", "ai": a driver sits in it, "edge": m to its hull, "score"}.
## The hero's own car wins (OWN_BONUS), a standing car wins over a passing one (MOVING_PENALTY), then the one he faces; a car 2 m or more under his feet (he stands on a roof over it) is
## never offered (toggle_enter_exit refused it while the button said ENTER) and sets reach_blocked.
func reach_query(pos: Vector3) -> Dictionary:
	reach_blocked = false
	if Vehicle.SEAL_ON and InteriorGameplay.active:
		return {}
	if TowerLift.instance != null and not is_instance_valid(driven) and TowerLift.instance.use_prompt() != "":
		return {}
	var p := Game.player
	var yaw := float(p.get(&"yaw")) if is_instance_valid(p) and p.get(&"yaw") != null else 0.0
	if W141E and is_instance_valid(p) and p.get(&"camera_rig") != null:
		yaw = float((p.get(&"camera_rig") as Object).get(&"yaw"))          # w141: ENTER takes the car in front of the CAMERA (the body yaw lags it while he stands)
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var best := {}
	var best_s := INF
	var aim: Vehicle = aim_car() if W140C and W139 and not is_instance_valid(driven) and _aims_ahead() else null       # w140: the car he aims for, ahead of him
	var aim_edge := aim.edge_distance(pos) if aim != null else INF
	var pressed := false                             # w140 (b): the police are on him
	if aim != null:
		pressed = Game.heat >= 1.0
		for c in list:
			if not pressed and c != aim and c.active and not c.dead and _has_police_driver(c) and c.edge_distance(pos) <= VehicleSpecs.ENTER_REACH + VehicleSpecs.ENTER_MOVING_MAX:
				pressed = true
	var tick := Engine.get_physics_frames()
	for c in list:
		if c.dead or not c.active or c.wreck or c.sunk or c.driver_is_player:
			continue
		var dy := pos.y - c.global_position.y
		if absf(dy) > 6.0:
			continue
		var flat := Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length()
		var edge := c.edge_distance(pos)
		var reach := VehicleSpecs.ENTER_REACH + minf(absf(c.speed) * VehicleSpecs.ENTER_MOVING, VehicleSpecs.ENTER_MOVING_MAX)
		var far_aim := false
		if not (edge <= reach or flat <= 4.2):
			if not (c == aim and pressed and edge <= AIM_REACH):
				continue
			far_aim = true                           # w140 (b): the car he aims for, a step out of reach, with the police on him
		if dy >= 2.0 and c.craft == null:
			reach_blocked = true
			continue
		var police_run := W139 and _has_police_driver(c) and absf(c.speed) > 1.5
		if W140C and W139:
			var offered := c == _pol_offer and tick - _pol_offer_tick <= OFFER_TICKS and _pol_offer_tick - _pol_offer_from >= OFFER_MIN
			if _has_police_driver(c) and aim != null and c != aim and c != ride and (aim_edge <= AIM_NEAR or (police_run and not offered)):
				police_refused += 1                  # w140 (a): stopped or not, it is not the car he aims for
				continue
			if offered:
				police_run = false                   # w140 (c): the slot said ENTER for it: it is scored as it was
		elif police_run and _aims_ahead():
			police_refused += 1                      # w139: he aims for a standing car: the police car that drives through his reach is not his ENTER
			continue
		if far_aim:
			aim_reached += 1
		var score := minf(edge, flat - 2.0) + (POLICE_LAST if police_run else 0.0)
		var own := c == ride or c == starter or c.garage_car
		if own or (ArmourSites.pick_on and (c.has_meta(&"called") or c.has_meta(&"fixed") or c.has_meta(&"spawned") or c.has_meta(&"mission_ride"))):
			score -= OWN_BONUS
		score += _reach_bias(Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z), c.speed, fwd)
		if score < best_s:
			best_s = score
			best = {"car": c, "src": &"real", "i": -1, "kind": c.kind, "ai": c.ai or c.chasing or c.path_road >= 0, "edge": edge, "score": score}
	if W140C and not best.is_empty():                 # (c) remember the police car this query offers; the stamp is not renewed once it rolls, so it stays his for OFFER_TICKS more
		var bc := best["car"] as Vehicle
		if _has_police_driver(bc) and absf(bc.speed) <= 1.5:
			if bc != _pol_offer or tick - _pol_offer_tick > OFFER_GAP:
				_pol_offer_from = tick               # a new offer (the HUD asks several times a second: a longer silence means it was not offered in between)
			_pol_offer = bc
			_pol_offer_tick = tick
	if not is_instance_valid(driven):
		var r := VehicleSpecs.ENTER_REACH + 0.6
		var nt := NearTraffic.instance
		if nt != null:
			var i := nt.car_near(pos, r)
			if i >= 0:
				var q := nt.car_position(i)
				best_s = _reach_layer(best, best_s, &"near", i, NearTraffic.KINDS[nt._kind[i]], nt.near_d, q, nt._spd[i], pos, fwd, true)
		var rt := RoadTraffic.instance
		if rt != null:
			var i := rt.car_near(pos, r)
			if i >= 0:
				best_s = _reach_layer(best, best_s, &"road", i, NearTraffic.KINDS[rt._kind[i]], rt.near_d, Vector3(rt._pos[i].x, rt._y[i], rt._pos[i].y), rt._spd[i], pos, fwd, true)
		var pc := ParkedCars.instance
		if pc != null:
			var i := pc.car_near(pos, r)
			if i >= 0:
				best_s = _reach_layer(best, best_s, &"parked", i, NearTraffic.KINDS[pc._kind[i]], pc.near_d, Vector3(pc._x[i], float(pc._y_site.get(i, 0.0)), pc._z[i]), 0.0, pos, fwd, false)
	return best


## The score terms every candidate shares: a car that rolls by loses to a standing one, the car in front of the hero wins a tie.
## w141-vehicle-arms (score_w140: "ENTER beside clustered traffic took a neighbour, the sedan 2.6 m ahead skipped, 3 of 3"): a car inside the hero's forward cone (cos >= 0.7)
## gets FRONT_BONUS off its score, so the car in front of the camera beats a neighbour that stands a little nearer at his side. W141E_OLD=1: the old 0.4 m facing bonus only.
static var W141E := OS.get_environment("W141E_OLD") != "1"
const FRONT_BONUS := 2.6
static func _reach_bias(to: Vector2, speed: float, fwd: Vector2) -> float:
	var s := MOVING_PENALTY if absf(speed) > 1.5 else 0.0
	if to.length_squared() > 1e-4:
		var d := to.normalized().dot(fwd)
		s -= FACING_BONUS * clampf(d, 0.0, 1.0)
		if W141E and d >= 0.7:
			s -= FRONT_BONUS * (d - 0.7) / 0.3
	return s


## One candidate of a street layer (near / highway / kerb car) for reach_query; writes `best` in place when it wins and returns the best score.
func _reach_layer(best: Dictionary, best_s: float, src: StringName, i: int, kind: StringName, edge: float, at: Vector3, spd: float, pos: Vector3, fwd: Vector2, driver: bool) -> float:
	var dy := pos.y - at.y
	if absf(dy) > 6.0:
		return best_s
	if dy >= 2.0:
		reach_blocked = true
		return best_s
	var score := edge + _reach_bias(Vector2(at.x - pos.x, at.z - pos.z), spd, fwd)
	if score >= best_s:
		return best_s
	best.clear()
	best.merge({"car": null, "src": src, "i": i, "kind": kind, "ai": driver, "edge": edge, "score": score})
	return score


## The wave 136 search (W137V_OLD=1): promotes every street car in reach, then takes the nearest real car.
func _reach_car_old(pos: Vector3) -> Vehicle:
	var best: Vehicle = null
	var best_d := INF
	if Vehicle.SEAL_ON and InteriorGameplay.active:
		return null                          # w133-fixes: in a USE-door room no street car is in reach (the HUD's ENTER test promoted a passing near car into a real car INSIDE the room)
	if TowerLift.instance != null and not is_instance_valid(driven) and TowerLift.instance.use_prompt() != "":
		return null                          # wave 121 (w121-lifts): at a lift call spot or in the cabin the context slot is LIFT, never the kerb car beside it
	if NearTraffic.instance != null and not is_instance_valid(driven):          # a near (MultiMesh) car in reach becomes a real one: any car can be taken
		NearTraffic.instance.promote_near(pos, VehicleSpecs.ENTER_REACH + 0.6)
	if RoadTraffic.instance != null and not is_instance_valid(driven):          # the same for the cars of the highways
		RoadTraffic.instance.promote_near(pos, VehicleSpecs.ENTER_REACH + 0.6)
	if ParkedCars.instance != null and not is_instance_valid(driven):           # and for the parked decor cars
		ParkedCars.instance.promote_near(pos, VehicleSpecs.ENTER_REACH + 0.6)
	for c in list:
		if c.dead or not c.active or c.wreck or c.sunk:            # w120-critic: a car sunk in deep water is dead (ENTER put the swimmer back in it under water, and it threw him out again)
			continue
		if absf(c.global_position.y - pos.y) > 6.0:               # another storey or an aircraft up in the air
			continue
		var flat := Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length()
		var edge := c.edge_distance(pos)
		var reach := VehicleSpecs.ENTER_REACH + minf(absf(c.speed) * VehicleSpecs.ENTER_MOVING, VehicleSpecs.ENTER_MOVING_MAX)
		if edge <= reach or flat <= 4.2:
			var score := minf(edge, flat - 2.0)
			if ArmourSites.pick_on and (c.has_meta(&"called") or c.has_meta(&"fixed") or c.has_meta(&"spawned") or c.has_meta(&"mission_ride")):       # w126-air: and the aircraft a mission left waiting (a parked plane beside it took the ENTER)      # wave 118 (w119-hud5: and one from the demo SPAWN list: ENTER beside a spawned plane boarded a passing compact): the tank the hero called or walked to wins over a passing car in reach
				score -= 3.0
			if score < best_d:
				best_d = score
				best = c
	return best


## Enter the nearest car within reach, or leave the one being driven. Called when `interact` is pressed. Returns true when something happened.
func toggle_enter_exit() -> bool:
	var p := Game.player
	if not is_instance_valid(p) or not Game.is_playing():
		return false
	if driven != null or p.get(&"vehicle") != null:
		if driven != null and not VehicleCraft.can_exit(driven):
			if W137 and VehicleCraft.can_bail(driven):
				bail_out()                       # w137 #19: EXIT in the air is a bail-out (the hero drops clear and can FLY / glide)
				return true
			Game.say("LAND TO GET OUT", 1.4)
			return true
		exit_vehicle()
		return true
	if p.has_method(&"is_dead") and p.call(&"is_dead"):
		return false
	if W137:                                 # w137 #4 / #11 / #12: ONE decision per press (UseRouter): a door, a ride, a lift or this car, never two of them
		if UseRouter.target() != &"car":
			if reach_blocked and UseRouter.target() == &"":
				Game.say("GET DOWN TO ENTER", 1.2)
			return false
		var rc := reach_car(p.global_position)
		if rc == null:
			return false
		enter(rc)
		return true
	if not InteriorGameplay.active and InteriorGameplay.prompt.begins_with("ENTER"):
		return false                         # a door's ENTER prompt is up (no real car is near it, or the prompt would be empty): USE takes the door, not the kerb car beside it (the interior test bot boarded the parked van next to a shop door and every door after it said LEAVE THE VEHICLE)
	var car := reach_car(p.global_position)
	if car == null:
		return false
	if p.global_position.y - (car.global_position.y if PlayerSwim.reach_on else 0.0) >= 2.0 and car.craft == null:
		return false                         # on a roof over the car (w120-reach: measured from the car, not from y 0: outside the city the land is higher than 2 m everywhere and ENTER showed but did nothing beside any car in the hills)
	enter(car)
	return true


## The player takes the wheel. Taking a traffic car is a carjacking (heat +0.2).
func enter(car: Vehicle) -> void:
	var p := Game.player
	if not is_instance_valid(p) or car == null or car.dead or not car.active:
		return
	var had_driver := car.ai or car.chasing or car.path_road >= 0
	if had_driver:
		car.ai = false
		car.chasing = false
		car.path_road = -1
		Game.add_heat(VehicleSpecs.CARJACK_HEAT)
		Game.say("HIJACKED  " + Hijack.vehicle_name(car.kind), 1.4)
	if Hijack.current != null:                             # open world freedom: the entry ghost and the driver thrown out on the kerb side
		Hijack.current.on_enter(car, p.global_position, had_driver)
	car.driver_is_player = true
	driven = car
	_unfix(car)
	if W137:
		ride = car                                       # w137 #1: his ride from now on (kept while he is within RIDE_KEEP, see is_ride)
	var side_in := 1.0 if (p.global_position - car.global_position).dot(car.right()) >= 0.0 else -1.0
	p.set(&"vehicle", car)
	car.on_enter()
	AirDraws.own(car.visual, true)                       # w129-airdraws: the hero's own machine keeps its full model at any camera distance
	car.visual.door_cycle(side_in)                       # the door the hero comes through swings open and shuts
	Sfx.play(&"pickup")
	if radio != null:
		radio.auto_tune(car.kind)
	if car.craft != null:                                    # the roster craft say how to drive them (plain words, the HUD readout then keeps the next step)
		Game.say(VehicleSpecs.name_of(car.kind) + "  " + String(CRAFT_HINTS.get(car.kind, "")), 2.6)


const CRAFT_HINTS := {&"heli": "HOLD UP TO LIFT OFF", &"plane": "STICK UP FOR THROTTLE, THEN UP", &"boat": "STICK TO STEER, FIRE TO SHOOT", &"jetski": "STICK TO STEER, HOLD FORWARD FOR SPEED", &"patrol": "STICK TO STEER, FIRE THE CANNON", &"tank": "STICK TO DRIVE, FIRE TO SHOOT"}


## The player gets out beside the car (right side first, then left, behind, ahead; never inside a building) and the car rolls to a stop.
func exit_vehicle() -> void:
	var p := Game.player
	var car := driven
	if car == null and is_instance_valid(p):
		car = p.get(&"vehicle") as Vehicle
	if car == null:
		return
	driven = null
	var exit_speed := absf(car.speed)
	car.driver_is_player = false
	car.steer_in = 0.0
	car.braking = false
	car.on_exit()
	AirDraws.own(car.visual, false)
	if is_instance_valid(p):
		var pos := _exit_point(car)
		var side_out := 1.0 if (pos - car.global_position).dot(car.right()) >= 0.0 else -1.0
		car.visual.door_cycle(side_out, 0.6)             # the door opens, the hero steps out through it (a ghost slides from the seat to the kerb) and it shuts
		if Hijack.current != null:
			Hijack.current.on_exit(car, pos, side_out)
		p.call(&"teleport_to", pos)
		p.set(&"vehicle", null)
		if exit_speed > 4.0 and p is CharacterBody3D:                  # bailing out on the move: the hero keeps part of the car's speed (a roll off the car)
			(p as CharacterBody3D).velocity = car.forward() * signf(car.speed) * minf(exit_speed * 0.5, 9.0)
		if not car.dead and exit_speed > VehicleSpecs.EXIT_SAFE_SPEED and p.has_method(&"damage"):
			p.call(&"damage", (exit_speed - VehicleSpecs.EXIT_SAFE_SPEED) * VehicleSpecs.EXIT_HURT)      # bailing out of a fast car hurts


var bailouts := 0                    ## w137 #19: bail-outs from a flying aircraft so far (tests)


## w137 #19: the hero jumps out of the aircraft he flies (EXIT in the air, or the machine is about to blow up): he drops clear below and beside it with its speed, falling (the FLY button
## shows in the air: the snake glide), and the machine flies on unmanned and comes down. A car that blows up throws him clear the same way (Vehicle.explode).
func bail_out() -> void:
	var p := Game.player as CharacterBody3D
	var car := driven
	if car == null and is_instance_valid(p):
		car = p.get(&"vehicle") as Vehicle
	if car == null or not is_instance_valid(p):
		return
	driven = null
	car.driver_is_player = false
	car.steer_in = 0.0
	car.braking = false
	car.on_exit()
	AirDraws.own(car.visual, false)
	var side := car.right() * (float(car.spec.get("wid", 2.0)) * 0.5 + 2.4)
	var at := car.global_position + side + Vector3(0.0, -1.0, 0.0)
	var gy := AircraftFlight.ground_y_at(at.x, at.z, 0.0) if car.craft != null else TerrainHeight.drive_height_at(at.x, at.z, at.y)
	at.y = maxf(at.y, gy + 0.3)
	p.set(&"vehicle", null)
	p.global_position = at                                 # not teleport_to: that snaps him to the ground
	var cv := car.vel
	if car.craft != null:
		cv.y = car.craft.vy
	p.velocity = Vector3(cv.x * 0.6, minf(cv.y, 0.0) * 0.5 - 1.0, cv.z * 0.6) + side.normalized() * 3.0
	if p.get(&"camera_rig") != null:
		(p.get(&"camera_rig") as Object).call(&"snap")
	bailouts += 1
	Sfx.play(&"pickup")
	Game.say("BAILED OUT  FLY TO GLIDE" if car.is_aloft() else "BAILED OUT", 1.8)


## A horn (`&"horn"`), gunshot (`&"gun"`) or crash (`&"crash"`) at `pos`: traffic reacts (Vehicle.hear). Returns how many cars reacted.
var heard := {}                         ## what -> times hear() was called with it (tests: one horn blast = one call)


func hear(pos: Vector3, what: StringName) -> int:
	var n := 0
	heard[what] = int(heard.get(what, 0)) + 1
	if NearTraffic.instance != null:
		NearTraffic.instance.hear(pos, what)                  # the near cars flee too; the count stays that of the real cars
	if RoadTraffic.instance != null:
		RoadTraffic.instance.hear(pos, what)
	for v in list:
		var before := v.reactions
		v.hear(pos, what)
		if v.reactions != before:
			n += 1
	return n


func spawn_parked(kind: StringName, pos: Vector3, heading: float) -> Vehicle:
	if list.size() >= cap():
		return null
	pos = free_pos(kind, pos, heading)
	var v := _acquire(kind)
	v.activate(pos, heading)
	list.append(v)
	v.publish_hull(true)
	return v


## The nearest free place for a hull of `kind` at `pos` facing `heading`: where it is asked for when nothing stands there, else the closest spot along its own length (3 m steps, up to 24 m each way).
## A mission car, a roster vehicle or a respawn is never placed inside another vehicle (the TrafficField holds every car, near, road, bridge and parked car, and the wrecks). Ships and aircraft are not checked.
func free_pos(kind: StringName, pos: Vector3, heading: float, margin := 0.5) -> Vector3:
	if not VehicleSpecs.SPECS.has(kind) or VehicleSpecs.cls_of(kind) in [&"heli", &"plane", &"boat"]:
		return pos
	var spec: Dictionary = VehicleSpecs.SPECS[kind]
	var hl := float(spec["len"]) * 0.5
	var hw := float(spec["wid"]) * 0.5
	if hl > TrafficField.MAX_R:
		return pos
	var f := Vector2(-sin(heading), -cos(heading))
	if TrafficField.clear(pos.x, pos.z, f.x, f.y, hl, hw, margin):
		return pos
	for k in range(1, 9):
		for sgn: float in [1.0, -1.0]:
			var q := Vector2(pos.x, pos.z) + f * sgn * 3.0 * float(k)
			if TrafficField.clear(q.x, q.y, f.x, f.y, hl, hw, margin):
				return Vector3(q.x, pos.y, q.y)
	return pos


## A traffic car whose body is at the camera lens (the hero on foot, a car queued behind him or a hop onto the road) is taken out: its roof would fill a third of the screen (life bot frames).
func _clear_lens(delta: float) -> void:
	_lens_t -= delta
	if _lens_t > 0.0 or not is_instance_valid(Game.camera):
		return
	_lens_t = 0.2
	var cam := Game.camera.global_position
	var i := list.size() - 1
	while i >= 0:
		var v := list[i]
		if v.ai and not v.patrol and not v.is_starter and not v.driver_is_player and not v.has_meta(&"hold") and not v.garage_car and not v.wreck and absf(v.speed) < 2.5 and v.ai_speed < 2.5:
			var d := v.global_position - cam
			if d.x * d.x + d.z * d.z < LENS_CLEAR * LENS_CLEAR:
				_release(v)
		i -= 1


## A near-traffic car handed over (NearTraffic.promote): a real traffic car at the same place, heading, lane and speed, in the same paint. Null when no slot can be freed.
func spawn_promoted(kind: StringName, pos: Vector3, heading: float, axis: int, dir: int, line: float, speed: float, cruise: float, paint: int) -> Vehicle:
	if list.size() >= cap() and not _free_slot():
		return null
	var v := _acquire(kind)
	v.activate(Vector3(pos.x, 0.1, pos.z), heading)
	v.set_traffic(axis, dir, line, cruise)
	v.ai_speed = speed
	v.speed = speed
	if VehicleSpecs.wear_near_look(v, kind, paint):
		pass                                                  # w133-identity: the near car's exact colour, no random stripes
	elif paint >= 0 and paint < VehicleSpecs.COLORS.size() and v.visual != null:
		v.visual.set_paint(VehicleSpecs.COLORS[paint])
		v.paint_i = paint
	list.append(v)
	v.publish_hull()
	return v


## A road traffic car (RoadTraffic.promote) handed over: a real vehicle at the same place, heading and speed that keeps driving road `road` by itself (PathDriver). Null when no slot can be freed.
func spawn_promoted_path(kind: StringName, pos: Vector3, heading: float, road: int, s: float, dir: int, speed: float, cruise: float, paint: int) -> Vehicle:
	if list.size() >= cap() and not _free_slot():
		return null
	var v := _acquire(kind)
	v.activate(pos, heading)
	v.path_road = road
	v.path_s = s
	v.path_dir = dir
	v.path_cruise = cruise
	v.speed = speed
	v.vel = v.forward() * speed
	if VehicleSpecs.wear_near_look(v, kind, paint):
		pass                                                  # w133-identity: the near car's exact colour, no random stripes
	elif paint >= 0 and paint < VehicleSpecs.COLORS.size() and v.visual != null:
		v.visual.set_paint(VehicleSpecs.COLORS[paint])
		v.paint_i = paint
	list.append(v)
	v.publish_hull()
	return v


## A traffic car on road `road_i` (0..N) along `axis` (0 = X, 1 = Z) heading `dir` (+1 / -1), at coordinate `along` of that road.
## w147: `over` = a mission target that found no room even after a car was freed (every live car is the hero's own or held): it stands outside the cap, and the
## streaming rules trim the pool again once the step lets its hold go. Without it the chase failed with AREA CROWDED over and over. W147A_OLD=1: no.
static var mission_room := OS.get_environment("W147A_OLD") != "1"


func spawn_traffic(kind: StringName, axis: int, road_i: int, dir: int, along: float, over := false) -> Vehicle:
	if list.size() >= cap() and not (over and mission_room):
		return null
	var line := VehicleSpecs.road_center(road_i) + VehicleSpecs.lane_offset(axis, dir, Game.LANE)
	var pos := Vector3(along, 0.0, line) if axis == 0 else Vector3(line, 0.0, along)
	var h := VehicleSpecs.heading_for(axis, dir)
	var fp := free_pos(kind, pos, h, 2.0)
	pos = Vector3(fp.x if axis == 0 else line, 0.0, line if axis == 0 else fp.z)           # a traffic car slides along its own lane only
	var v := _acquire(kind)
	v.activate(pos, h)
	v.set_traffic(axis, dir, line, randf_range(VehicleSpecs.AI_CRUISE_MIN, VehicleSpecs.AI_CRUISE_MAX))
	list.append(v)
	v.publish_hull()
	return v


func traffic_count() -> int:
	var n := 0
	for v in list:
		if v.ai:
			n += 1
	return n


func parked_count() -> int:
	var n := 0
	for v in list:
		if not v.ai and not v.driver_is_player and v != starter:
			n += 1
	return n


func pending_respawns() -> int:
	return _respawns.size()


## Husks standing right now (exploded cars that have not been replaced yet).
func wreck_count() -> int:
	return _wrecks.size()


## Cars created so far (live and pooled), for the node-count tests.
func total_nodes() -> int:
	var n := list.size() + _wrecks.size()
	for k: StringName in _pool:
		n += (_pool[k] as Array).size()
	return n


# --- lifecycle ------------------------------------------------------------------------------------------------------------

func _reset_all() -> void:
	var p := Game.player
	if is_instance_valid(p) and p.get(&"vehicle") is Vehicle:
		p.set(&"vehicle", null)
	driven = null
	ride = null
	for v in list.duplicate():
		_release(v)
	_clear_wrecks()
	if spikes != null:
		spikes.clear()
	_cop_t = 0.0
	_spike_t = 6.0
	_respawns.clear()
	_spawned.clear()
	_points.clear()
	_spawn_ready.clear()
	_spawn_t = 0.0
	_ram_cd.clear()
	_clock = 0.0
	_summon_ready = 0.0
	_stream_t = 0.0
	_patrol_t = 0.0
	starter = null
	_spawn_starter()


func _on_quality(_level: int) -> void:
	DynamicFill.set_quality(Game.quality)
	_trim_to_cap()
	_lod_pass(_player_pos())


func _spawn_starter() -> void:
	var v := _acquire(&"sport")
	v.activate(VehicleSpecs.starter_pos(), VehicleSpecs.STARTER_HEADING)
	v.visual.set_paint(VehicleSpecs.COLORS[VehicleSpecs.STARTER_COLOR])
	v.paint_i = VehicleSpecs.STARTER_COLOR
	v.is_starter = true
	starter = v
	list.append(v)
	v.update_lod(0.0)


## A car that blew up: out of play at once, back as a parked car after `respawn_time` (the starter car back at its place).
func on_destroyed(v: Vehicle) -> void:
	var was_starter := v.is_starter
	var where := v.global_position
	var h := v.heading
	if v == driven:
		driven = null
	if v == starter:
		starter = null
	if v == ride:
		ride = null
	list.erase(v)
	v.is_starter = false
	if v.has_meta(&"spawn_id"):                              # a roster vehicle of a fixed point: that point is empty for a while
		_spawn_ready[v.get_meta(&"spawn_id")] = _clock + VehicleSpawns.RESPAWN_AFTER
	v.become_wreck()
	if v.cls != &"boat":
		DamageLedger.add_wreck(Vector3(where.x, v.global_position.y, where.z), h, v.kind, [v])          # w150-fire: the husk stays for good (DamageKeeper draws it once this one is cleared)
	hear(where, &"crash")
	if husk_burns_out and v.has_meta(&"burn"):               # w129-critic: the fire dies HUSK_SMOULDER s before the husk is cleared (it was cleared at 25 s in full flame: the fire burnt 28 s, 42 s on armour)
		v.set_meta(&"burn", clampf(float(v.get_meta(&"burn")), 0.0, maxf(respawn_time - HUSK_SMOULDER, 0.0)))
	_wrecks.append({"car": v, "t": _clock + respawn_time})
	while _wrecks.size() > VehicleSpecs.MAX_WRECKS:
		_release_wreck(0)
	_respawns.append({"t": _clock + respawn_time, "starter": was_starter, "pos": where, "h": h})


func _release_wreck(i: int) -> void:
	var raw: Variant = _wrecks[i]["car"]                      # a freed wreck must not be cast (`as` on a freed object is a script error that aborts this function and the entry would stay)
	_wrecks.remove_at(i)
	if is_instance_valid(raw):
		_release(raw as Vehicle)


func _clear_wrecks() -> void:
	while not _wrecks.is_empty():
		_release_wreck(_wrecks.size() - 1)


func _tick_wrecks(ppos: Vector3, far_only: bool) -> void:
	var i := _wrecks.size() - 1
	while i >= 0:
		var raw: Variant = _wrecks[i]["car"]
		var gone := not is_instance_valid(raw) or (not far_only and _clock >= float(_wrecks[i]["t"]))
		if not gone and far_only and ppos.is_finite() and _dist(raw as Vehicle, ppos) > VehicleSpecs.DESPAWN_RADIUS:
			gone = true
		if gone:
			_release_wreck(i)
		i -= 1


## A car that left the map, or whose position broke (NaN), is put back inside the borders; the driven one keeps its camera and the player is never stranded.
func _sanity() -> void:
	var lim := CityLayout.PLAY_HALF                              # the playable world is the whole terrain square, not only the city
	for v in list:
		var p := v.global_position
		if not p.is_finite():
			p = VehicleSpecs.starter_pos()
		var gy := TerrainHeight.drive_height_at(p.x, p.z, p.y) if (absf(p.x) <= lim and absf(p.z) <= lim and (absf(p.x) > TerrainHeight.CITY_HALF or absf(p.z) > TerrainHeight.CITY_HALF)) else 0.0
		if v.cls == &"boat" and gy != 0.0:                       # a boat rides the water surface, not the sea floor under it (and not on a bridge deck)
			var wy := WaterWorld.surface_y(p.x, p.z)
			if wy != TerrainHeight.NO_WATER:
				gy = wy
		var ylim := 5.0 if v.craft == null else AircraftFlight.ceil_of(v) + 30.0
		if absf(p.x) > lim or absf(p.z) > lim or absf(p.y - gy) > ylim:
			var qx := clampf(p.x, -lim + 5.0, lim - 5.0)
			var qz := clampf(p.z, -lim + 5.0, lim - 5.0)
			var out := absf(qx) > TerrainHeight.CITY_HALF or absf(qz) > TerrainHeight.CITY_HALF
			p = Vector3(qx, (v.base_y + (TerrainHeight.height_at(qx, qz) if out else 0.0)) if absf(p.y - gy) > ylim or not p.is_finite() else p.y, qz)
		else:
			continue
		v.global_position = p
		v.vel = Vector3.ZERO
		v.speed = 0.0


func _release(v: Vehicle) -> void:
	if v == ride:
		ride = null
	if v.has_meta(&"spawn_id"):
		v.remove_meta(&"spawn_id")
	list.erase(v)
	_unfix(v)
	v.deactivate()
	v.is_starter = false
	var arr: Array = _pool.get(v.kind, [])
	if not arr.has(v):
		arr.append(v)
	_pool[v.kind] = arr


## Pre-warm (ShaderWarmup, under the loading overlay): one parked car of every kind at `at` (loads the models and their textures, draws their materials once).
## Hand the returned cars back with warm_end().
func warm_begin(at: Vector3) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	for k: StringName in [&"vael_patrol", &"hover", &"bike", &"sedan", &"suv"]:
		var v := spawn_parked(k, at, 0.0)
		if v != null:
			out.append(v)
	return out


func warm_end(cars: Array[Vehicle]) -> void:
	for v in cars:
		if is_instance_valid(v) and v != starter and not v.driver_is_player:
			_release(v)


func _acquire(kind: StringName) -> Vehicle:
	var arr: Array = _pool.get(kind, [])
	if not arr.is_empty():
		return arr.pop_back() as Vehicle
	if total_nodes() > VehicleSpecs.CAPS[2]:             # bound the node count: a car of another kind makes room
		for k: StringName in _pool:
			var other: Array = _pool[k]
			if not other.is_empty():
				(other.pop_back() as Vehicle).queue_free()
				break
	var v := Vehicle.new()
	add_child(v)
	v.setup(kind, self)
	return v


# --- garage (E3 / E6) ---------------------------------------------------------------------------------------------------

var _garage_local: Garage             ## used when there is no Progress node (tests)
var _summon_ready := 0.0              ## clock when CALL CAR works again
var _bike_ready := 0.0                ## clock when CALL CAR may bring a hover-bike again
const HOVERBIKE_COOLDOWN := 8.0


## The garage of the player's save (Progress), or a local one without it.
func get_garage() -> Garage:
	if Game.progress != null and Game.progress.get(&"garage") is Garage:
		return Game.progress.get(&"garage") as Garage
	if _garage_local == null:
		_garage_local = Garage.new()
	return _garage_local


## The live garage car, or null.
func garage_car() -> Vehicle:
	for v in list:
		if v.garage_car:
			return v
	return null


## Keeps the car being driven in the garage (the phone GARAGE button). Returns true when it was kept.
func save_driven() -> bool:
	var g := get_garage()
	if driven == null or not g.save_car(driven):
		return false
	var old := garage_car()
	if old != null and old != driven:
		_release(old)
	driven.apply_garage(g)                                # the saved car wears the garage tuning from now on
	Sfx.play(&"garage_door", -4.0)                         # the garage shutter runs down on it
	Game.say("CAR SAVED TO GARAGE", 1.6)
	Cinematics.first_time(&"garage_reveal")
	return true


## Phone button CALL CAR: the garage car arrives beside the player. Only outdoors, on foot, while playing, and not more often than SUMMON_COOLDOWN.
## Returns the car, or null (a message says why).
func summon_garage() -> Vehicle:
	var p := Game.player
	var g := get_garage()
	if not is_instance_valid(p) or not Game.is_playing() or not g.has_car() or driven != null or p.get(&"vehicle") != null:
		return null
	if InteriorGameplay.active or _above_ground(p.global_position) >= 2.0:
		Game.say("CALL CAR NEEDS OPEN STREET", 1.4)
		return null
	if _clock < _summon_ready:
		Game.say("GARAGE CAR RECHARGING", 1.2)
		return null
	var yaw := float(p.get(&"yaw")) if p.get(&"yaw") != null else 0.0
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var pos := p.global_position + fwd * 7.0
	if is_instance_valid(Game.world) and Game.world.has_method(&"is_inside_building") and Game.world.call(&"is_inside_building", Vector3(pos.x, 1.0, pos.z)):
		if Game.world.has_method(&"road_point_near"):
			pos = Game.world.call(&"road_point_near", p.global_position, 6.0, 30.0)
	var car := garage_car()
	if car == null:
		if list.size() >= cap():
			_release_farthest(p.global_position)
		car = _acquire(g.kind)
		car.activate(Vector3(pos.x, p.global_position.y, pos.z) if W137 else pos, yaw)
		car.apply_garage(g)
		list.append(car)
	else:
		car.global_position = Vector3(pos.x, _summon_y(car, pos, p.global_position.y), pos.z)
		car.rotation = Vector3(0.0, yaw, 0.0)
		car.heading = yaw
		car._heading_set = yaw
		car.vel = Vector3.ZERO
		car.speed = 0.0
		car.yaw_rate = 0.0
		car.repair()                                          # the garage sends it back in good shape
	car.update_lod(0.0)
	_summon_ready = _clock + Garage.SUMMON_COOLDOWN
	Game.say("GARAGE CAR INBOUND", 1.4)
	return car


## CALL CAR: the garage car when there is one, else a free quantum HOVER-BIKE (own cooldown). The hover-bike stays in the world until it is streamed away.
func summon_any() -> Vehicle:
	if get_garage().has_car():
		return summon_garage()
	return summon_hoverbike()


func summon_hoverbike() -> Vehicle:
	var p := Game.player
	if not is_instance_valid(p) or not Game.is_playing() or driven != null or p.get(&"vehicle") != null:
		return null
	if InteriorGameplay.active or _above_ground(p.global_position) >= 2.0:
		Game.say("HOVER-BIKE NEEDS OPEN STREET", 1.4)
		return null
	if _clock < _bike_ready:
		Game.say("HOVER-BIKE RECHARGING", 1.2)
		return null
	var yaw := float(p.get(&"yaw")) if p.get(&"yaw") != null else 0.0
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var pos := p.global_position + fwd * 4.5
	if is_instance_valid(Game.world) and Game.world.has_method(&"is_inside_building") and Game.world.call(&"is_inside_building", Vector3(pos.x, 1.0, pos.z)):
		var alt: Variant = Game.world.call(&"road_point_near", p.global_position, 4.0, 30.0) if Game.world.has_method(&"road_point_near") else Vector3.INF
		if alt is Vector3 and alt != Vector3.INF:
			pos = alt
	var car: Vehicle = null
	for v in list:
		if v.kind == &"hoverbike" and not v.driver_is_player:
			car = v
			break
	if car == null:
		if list.size() >= cap():
			_release_farthest(p.global_position)
		car = _acquire(&"hoverbike")
		car.activate(Vector3(pos.x, p.global_position.y if W137 else 0.0, pos.z), yaw)
		list.append(car)
	else:
		car.global_position = Vector3(pos.x, _summon_y(car, pos, p.global_position.y), pos.z)
		car.rotation = Vector3(0.0, yaw, 0.0)
		car.heading = yaw
		car._heading_set = yaw
		car.vel = Vector3.ZERO
		car.speed = 0.0
		car.ai = false
	car.update_lod(0.0)
	FX.burst(Vector3(pos.x, car.global_position.y + 0.8, pos.z), Color(0.35, 0.95, 1.0), 14, 4.0, 0.5, 0.0)
	Sfx.play_at(&"blink", pos, -6.0)
	_bike_ready = _clock + HOVERBIKE_COOLDOWN
	Game.say("HOVER-BIKE INBOUND", 1.4)
	return car


## w137 #2: how high `pos` stands over the ground under it (the city plateau, the terrain or a bridge deck outside it). CALL CAR used to test the absolute height
## (y >= 2): outside the city the land is higher than 2 m almost everywhere and the call was refused on every hill ("NEEDS OPEN STREET").
static func _above_ground(pos: Vector3) -> float:
	if not W137:
		return pos.y
	return pos.y - Vehicle._spawn_y(pos)


## w137 #2: the height a summoned vehicle that is already in the world is put at (it was y 0: under the terrain outside the city).
static func _summon_y(car: Vehicle, pos: Vector3, hint_y: float) -> float:
	if not W137:
		return 0.0
	return car.base_y + Vehicle._spawn_y(Vector3(pos.x, hint_y, pos.z))


func _release_farthest(from: Vector3) -> void:
	var far: Vehicle = null
	var best := -1.0
	for v in list:
		if v == driven or v.driver_is_player or v.garage_car or keeps(v) or (release_in_cap and (outside_cap(v) or v.has_meta(&"hold"))):
			continue
		var d := _dist(v, from)
		if d > best:
			best = d
			far = v
	if far != null:
		_release(far)


# --- simulation -----------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_physics_process_body(delta)
	PerfTimers.stop(PerfTimers.VEHICLES, t0)


func _physics_process_body(delta: float) -> void:
	if not Game.is_playing():
		return
	MachAnim.wrecks(_wrecks, delta)                         # w129-machanim: burning husks near the camera
	_clock += delta
	if not signal_frozen:
		signal_clock += delta
	if Input.is_action_just_pressed(&"interact"):
		toggle_enter_exit()
	if radio != null:
		radio.poll_input()
	_sync_driver()
	if is_instance_valid(Game.camera):
		_key_yaw = lerp_angle(_key_yaw, Game.camera.global_rotation.y, 1.0 - exp(-3.0 * delta))
		VehicleVisual.aim_key(_key_yaw)
	if W139:
		approach_car()                           # w139: the hero's target is followed every tick (it sticks: a car a police ram shoved is still the one he walks to)
	var i := 0
	while i < list.size():
		var v := list[i]
		v.sim(delta)
		if i < list.size() and list[i] == v:
			i += 1
	if driven != null and not is_instance_valid(driven):
		driven = null
	if driven == null:
		_clear_lens(delta)
	if driven != null and NearTraffic.instance != null and not driven.is_aloft():
		_near_t -= delta
		if _near_t <= 0.0:
			_near_t = 0.1
			NearTraffic.instance.promote_around(driven.global_position, 7.0 + minf(absf(driven.speed) * 0.45, 9.0))       # a crash with a near car is a real crash
		if RoadTraffic.instance != null:
			RoadTraffic.instance.promote_around(driven.global_position, 8.0 + minf(absf(driven.speed) * 0.5, 14.0))
		if ParkedCars.instance != null and absf(driven.speed) > 2.5:
			ParkedCars.instance.promote_around(driven.global_position, 5.0 + minf(absf(driven.speed) * 0.45, 9.0))
	_parked_t -= delta
	var parked_pass := _parked_t <= 0.0
	if parked_pass:
		_parked_t = 0.1
	if NearTraffic.instance != null:                         # the near cars that could not be promoted are solid too
		for c in list.duplicate():
			if is_instance_valid(c) and c.active and not c.dead and not c.is_aloft() and c.craft == null and (c.driver_is_player or absf(c.speed) > (1.0 if (c.chasing or c.ai or c.path_road >= 0) else 3.0)):
				NearTraffic.instance.collide_vehicle(c)
				if RoadTraffic.instance != null:
					RoadTraffic.instance.collide_vehicle(c)
				if parked_pass and c != driven and absf(c.speed) > 2.0 and (c.chasing or c.ai or c.path_road >= 0) and ParkedCars.instance != null:        # a police car in a chase, a car that swerved or slid onto the kerb: the kerb car it reaches becomes a real one (and a real crash)
					ParkedCars.instance.promote_around(c.global_position, 3.5 + minf(absf(c.speed) * 0.4, 8.0), 1)
	if parked_pass and ParkedCars.instance != null:           # a real car whose hull touches a kerb car, at any speed (it creeps, it stands, it turns on the spot): the kerb car becomes a real one at once
		for c in list.duplicate():
			if is_instance_valid(c) and c.active and not c.dead and not c.is_aloft() and c.craft == null and c.cls == &"car" and (c.driver_is_player or c.ai or c.chasing or c.patrol or c.cop or c.path_road >= 0 or absf(c.speed) > 0.2):
				var half := float(c.spec["len"]) * 0.5
				var hw := float(c.spec["wid"]) * 0.5 - 0.1
				if ParkedCars.instance.promote_touching(c.global_position, Vector2(c.forward().x, c.forward().z), half, hw) == 0:
					ParkedCars.instance.push_out_vehicle(c)                  # the swap failed (no slot, no room) or there was nothing to swap: a kerb car is a wall
			elif is_instance_valid(c) and c.active and not c.dead and c.cls == &"tank" and (c.driver_is_player or absf(c.speed) > 0.2):
				ParkedCars.instance.crush_touching(c)                    # w127-critic: a tank shoves or crushes the kerb car it touches (it never stops at one as at a wall)
	_collide_all()                                          # a hard bump can wreck the driven car, and the wreck ejects the driver: `driven` is null again after this call
	if driven != null:
		_ram_t -= delta
		if _ram_t <= 0.0:
			_ram_t = 0.05
			if driven != null:                              # (found by the 20 minute soak: _ram(null) read `speed` of Nil)
				_ram(driven)
	_sanity()
	_stream_t -= delta
	if _stream_t <= 0.0:
		_stream_t = stream_every
		_stream()
		_tick_wrecks(_player_pos(), true)
	_tick_wrecks(Vector3.INF, false)
	_tick_respawns()
	_tick_patrols(delta)
	_tick_cops(delta)
	_tick_spawn_points(delta)


## The player's own state is the truth: a car he sits in (set from outside too) is the driven one, and one he left is not.
func _sync_driver() -> void:
	var p := Game.player
	var pv: Object = p.get(&"vehicle") if is_instance_valid(p) else null
	if driven != null and pv != driven:
		driven.driver_is_player = false
		driven.steer_in = 0.0
		driven = null
	if driven == null and pv is Vehicle and (pv as Vehicle).active:
		var v := pv as Vehicle
		if v.ai:
			v.ai = false
			Game.add_heat(VehicleSpecs.CARJACK_HEAT)
		v.driver_is_player = true
		driven = v
		if W137:
			ride = v


## Hull-to-hull contacts between the live cars (oriented boxes of the real sizes, separating-axis test) wherever at least one car is not following its lane: the driven car, a knocked
## or parked car, a patrol. Rigid impulses with the masses and the points of contact (a hit off the centre line spins both cars), positions pushed apart, damage by the closing speed
## and the mass ratio (Vehicle.crash). Lane traffic keeps clear of each other by braking (Vehicle._blocked) and is not tested against itself.
func _collide_all() -> void:
	var ppos := _player_pos()
	var cars := list.duplicate()
	for c: Vehicle in cars:
		if is_instance_valid(c):
			c.lane_ovl = maxf(c.lane_ovl - get_physics_process_delta_time() * 2.0, 0.0)               # decays while the car is clear
	for i in cars.size():
		var a: Vehicle = cars[i]
		if not is_instance_valid(a) or a.dead or not a.active:
			continue
		if ppos.is_finite() and _dist(a, ppos) > 90.0 and not a.driver_is_player:
			continue
		for j in range(i + 1, cars.size()):
			var b: Vehicle = cars[j]
			if not is_instance_valid(b) or b.dead or not b.active or b.dead or a.dead or not a.active:
				continue
			if a.is_aloft() or b.is_aloft():                    # an aircraft overhead touches nothing on the street
				if not W137 or a.has_meta(&"air_puppet") or b.has_meta(&"air_puppet") or not hulls_meet_y(a, b):
					continue                                    # w137 #17: a low aircraft hits the bus it flies into (its hull's height span meets the other's); only a mission's puppet passes
				if (a.cls == &"heli" or a.cls == &"plane") and (b.cls == &"heli" or b.cls == &"plane"):
					continue                                    # (checker) ... but not another AIRCRAFT: a plane's box is its wing span by its tail height, mostly air (a helicopter lifting off the HELI LINE beside a parked airliner hung in that box 11 m up: tests/test_helis_w125.gd); two aircraft meet on the ground only, as before
			var reach := (float(a.spec["len"]) + float(b.spec["len"])) * 0.5 + 0.4
			var dx := a.global_position.x - b.global_position.x
			var dz := a.global_position.z - b.global_position.z
			if dx * dx + dz * dz > reach * reach:
				continue
			if hull_height_on and not hulls_meet_y(a, b):                  # w128-open: one car on a bridge deck, the other on the road under it: they never touch
				continue
			if a.ai and b.ai and a.ai_panic <= 1.0 and b.ai_panic <= 1.0:        # lane traffic brakes for each other (they never meet); if two ever do, they are pulled apart; cars in flight after gunfire really hit
				_separate_lane_cars(a, b)
				continue
			collide_cars(a, b)


## w128-open: hull contacts respect height. The cars' origins stand on their floor; two hulls meet only when their height spans overlap (spec "hgt" each, 0.3 m slack).
## It used to be x / z only: a van on the road under a bridge shoved the tank crossing the deck above it into the parapet (w127 CI). W128O_OLD=1: the old flat rule.
static var hull_height_on := OS.get_environment("W128O_OLD") != "1"

static func hulls_meet_y(a: Vehicle, b: Vehicle) -> bool:
	var ya := a.global_position.y
	var yb := b.global_position.y
	return ya < yb + float(b.spec["hgt"]) + 0.3 and yb < ya + float(a.spec["hgt"]) + 0.3


## Two lane cars whose hulls overlap (they never should: the safe-distance rule keeps them apart): the one behind stops, both are pushed out of each other, and a pair that does not clear within
## LANE_OVERLAP_KILL seconds loses the car farther from the player (a car that is not the hero's, a mission's or the starter).
const LANE_OVERLAP_KILL := 0.7
var lane_overlaps := 0                   ## overlaps of two lane cars resolved so far (tests)

func _separate_lane_cars(a: Vehicle, b: Vehicle) -> void:
	var fa := a.forward()
	var fb := b.forward()
	var depth := TrafficField.obb_depth(a.global_position.x, a.global_position.z, fa.x, fa.z, float(a.spec["len"]) * 0.5, float(a.spec["wid"]) * 0.5,
			b.global_position.x, b.global_position.z, fb.x, fb.z, float(b.spec["len"]) * 0.5, float(b.spec["wid"]) * 0.5)
	if depth <= 0.04:
		return
	lane_overlaps += 1
	var d := Vector3(a.global_position.x - b.global_position.x, 0.0, a.global_position.z - b.global_position.z)
	var rear := a if d.dot(fa) < 0.0 else b                              # the one whose centre is behind along the lane
	rear.ai_speed = 0.0
	rear.ai_stun = maxf(rear.ai_stun, 0.35)
	if d.length_squared() < 1e-6:
		d = fa
	var n := d.normalized()
	a.global_position += n * (depth * 0.55)
	b.global_position -= n * (depth * 0.55)
	a.lane_ovl += get_physics_process_delta_time()
	b.lane_ovl += get_physics_process_delta_time()
	if a.lane_ovl > LANE_OVERLAP_KILL or b.lane_ovl > LANE_OVERLAP_KILL:
		var ppos := _player_pos()
		var out := a if (not ppos.is_finite() or _dist(a, ppos) >= _dist(b, ppos)) else b
		if out == starter or out.driver_is_player or out.has_meta(&"hold") or out.garage_car or is_ride(out):
			out = b if out == a else a
		if out != starter and not out.driver_is_player and not out.has_meta(&"hold") and not is_ride(out):
			_release(out)
		a.lane_ovl = 0.0
		b.lane_ovl = 0.0


## One pair: SAT on the four hull axes. Returns the closing speed (m/s) when the cars hit, 0 when they only touch or are apart.
func collide_cars(a: Vehicle, b: Vehicle) -> float:
	if a.has_meta(&"flat") or b.has_meta(&"flat"):               # w149: a car a tank pressed flat is no obstacle
		return 0.0
	var pa := a.global_position
	var pb := b.global_position
	var axes: Array[Vector3] = [a.right(), a.forward(), b.right(), b.forward()]
	var ha := Vector2(float(a.spec["wid"]) * 0.5, float(a.spec["len"]) * 0.5)
	var hb := Vector2(float(b.spec["wid"]) * 0.5, float(b.spec["len"]) * 0.5)
	var best := INF
	var n := Vector3.ZERO
	var dvec := Vector3(pa.x - pb.x, 0.0, pa.z - pb.z)
	for ax in axes:
		var ra := absf(ha.x * ax.dot(a.right())) + absf(ha.y * ax.dot(a.forward()))
		var rb := absf(hb.x * ax.dot(b.right())) + absf(hb.y * ax.dot(b.forward()))
		var dist := dvec.dot(ax)
		var overlap := ra + rb - absf(dist)
		if overlap <= 0.0:
			return 0.0
		if overlap < best:
			best = overlap
			n = ax if dist >= 0.0 else -ax                       # from b towards a: pointing into a
	n.y = 0.0
	if n.length_squared() < 1e-6:
		return 0.0
	n = n.normalized()
	a._hull_touch = 0.0                                          # w140-animation: a bike held against a car's hull backs out after a longer hold (Vehicle.BIKE_HULL_SECS)
	b._hull_touch = 0.0
	var p := _contact_point(a, b)
	var ma := VehicleSpecs.mass_of(a.kind)
	var mb := VehicleSpecs.mass_of(b.kind)
	a.global_position += n * (best * mb / (ma + mb) * 1.03)      # the lighter car is pushed out further
	b.global_position -= n * (best * ma / (ma + mb) * 1.03)
	var vrel := (a.point_velocity(p) - b.point_velocity(p)).dot(n)
	if vrel >= 0.0:
		return 0.0
	var inv := a.inverse_mass_at(n, p) + b.inverse_mass_at(-n, p)
	var j := -(1.0 + VehicleSpecs.RESTITUTION) * vrel / inv
	a.apply_impulse(n * j, p)
	b.apply_impulse(-n * j, p)
	var closing := -vrel
	a.lane_lost(closing)                                                  # a bumped traffic car stops following its lane; a minor bump lets the driver hoot and rejoin (Vehicle._try_resume)
	b.lane_lost(closing)
	if closing > VehicleSpecs.CAR_HIT_SPEED:
		hear(pb, &"crash")
		for c: Vehicle in [a, b]:
			if not c.driver_is_player and c.horns < 3 and c.cls == &"car":              # the driver of a hit car sounds the horn
				c.horns += 1
				Sfx.play_at(&"horn", c.global_position, -5.0)
		if a.driver_is_player or b.driver_is_player:
			FX.shake(clampf(closing / 22.0, 0.15, 0.9))
		FX.burst(Vector3(p.x, 0.7, p.z), Color(1.0, 0.75, 0.38), 6, 4.0, 0.3, 7.0, 0.3)
		if not (a.driver_is_player or b.driver_is_player):              # the hero's own crash is heard through Sfx._step_vehicle (the crash() calls below)
			Sfx.crash_at(p, (closing - 4.0) / 20.0)
		a.crash(closing, p, n, mb)
		b.crash(closing, p, -n, ma)
	return closing


## The point where two hulls meet: the middle of the two nearest points (each hull's box clamped to the other's centre).
func _contact_point(a: Vehicle, b: Vehicle) -> Vector3:
	var qa := _clamp_to_hull(a, b.global_position)
	var qb := _clamp_to_hull(b, a.global_position)
	return (qa + qb) * 0.5


static func _clamp_to_hull(c: Vehicle, pt: Vector3) -> Vector3:
	var d := pt - c.global_position
	var lx := clampf(d.dot(c.right()), -float(c.spec["wid"]) * 0.5, float(c.spec["wid"]) * 0.5)
	var lz := clampf(d.dot(c.forward()), -float(c.spec["len"]) * 0.5, float(c.spec["len"]) * 0.5)
	var q := c.global_position + c.right() * lx + c.forward() * lz
	return Vector3(q.x, 0.0, q.z)


## w149: THE CAR'S WEAPON MOMENT. Hit a Vael with the NITRO burning and the car's quantum charge lets go: a shock ring that hurts and throws every Vael within SHOCK_R (the driver spared).
const SHOCK_R := 9.0
const SHOCK_DMG := 160.0
const SHOCK_GAP := 1.5
var nitro_shocks := 0                  ## (tests)
var _shock_at := -10.0


func _nitro_shock(car: Vehicle, at: Vector3) -> void:
	if not Spectacle.on or not car.boosting or not car.driver_is_player or _clock < _shock_at + SHOCK_GAP:
		return
	_shock_at = _clock
	nitro_shocks += 1
	Game.explode(at + Vector3(0.0, 1.0, 0.0), SHOCK_R, {"enemy_dmg": SHOCK_DMG, "car_dmg": 0.0, "player_dmg": 0.0, "spare_hero": true, "color": Color(0.45, 0.9, 1.0)})
	Spectacle.ring(Vector3(at.x, car.global_position.y + 0.15, at.z), SHOCK_R * 1.4, Color(0.45, 0.9, 1.0), 0.6)
	Spectacle.shatter(at + Vector3(0.0, 1.0, 0.0), car.forward(), Color(0.5, 0.95, 1.0), true, car.global_position.y)
	FX.shake(0.8)
	GameFeel.fire(&"slam")
	Game.say("NITRO SHOCK!", 1.2)


## Running over drones and operatives: above 8 m/s everything within 2.4 m takes speed x 3.5 (a crit), once per 0.6 s per enemy.
func _ram(car: Vehicle) -> void:
	if absf(car.speed) <= VehicleSpecs.RAM_SPEED or car.dead or car.is_aloft():
		return
	var em := Game.enemies
	var cp := car.global_position
	if is_instance_valid(em) and em.get(&"list") != null:
		for e: Object in em.get(&"list"):
			_ram_one(car, cp, e)
	else:
		for e: Object in get_tree().get_nodes_in_group(&"enemy"):
			_ram_one(car, cp, e)


func _ram_one(car: Vehicle, cp: Vector3, e: Object) -> void:
	if not is_instance_valid(e) or not (e is Node3D):
		return
	var n := e as Node3D
	if n.get(&"dead") == true or n.get(&"active") == false:
		return
	var id := n.get_instance_id()
	if float(_ram_cd.get(id, -1.0)) > _clock:
		return
	var d := Vector2(n.global_position.x - cp.x, n.global_position.z - cp.z).length()
	if d >= VehicleSpecs.RAM_RADIUS:
		return
	_ram_cd[id] = _clock + VehicleSpecs.RAM_COOLDOWN
	n.call(&"damage", absf(car.speed) * VehicleSpecs.RAM_FACTOR, true)
	BlastCredit.dealt(n, absf(car.speed) * VehicleSpecs.RAM_FACTOR)                  # a person run over is a hit (marker, number) and, when he dies, a kill for the side jobs and the stats
	_nitro_shock(car, n.global_position)
	Game.add_heat(0.05)


func _tick_respawns() -> void:
	var i := _respawns.size() - 1
	while i >= 0:
		var r := _respawns[i]
		if _clock >= float(r["t"]):
			if bool(r["starter"]):
				if starter == null:
					_spawn_starter()
				_respawns.remove_at(i)
			elif list.size() >= cap():
				r["t"] = _clock + 2.0                           # no room: wait for a free slot
			else:
				var ppos := _player_pos()
				var spot: Vector3 = r["pos"]
				if _spawn_streamed(true) != null:
					_respawns.remove_at(i)
				elif not is_instance_valid(Game.world) and ppos.is_finite() and _spot_free(spot, 7.0) \
						and Vector2(spot.x - ppos.x, spot.z - ppos.z).length() > 25.0:
					spawn_parked(VehicleSpecs.pick_kind(randf()), spot, float(r["h"]))        # no world to stream from: back where it stood
					_respawns.remove_at(i)
				else:
					r["t"] = _clock + 2.0
		i -= 1


# --- streaming ------------------------------------------------------------------------------------------------------------

func _player_pos() -> Vector3:
	var p := Game.player
	return InteriorGameplay.stream_pos(p.global_position) if is_instance_valid(p) else Vector3.INF     # w137-stability: the street door while in a room


## One pass: release far cars, trim to the tier cap, set the detail of the rest, then place at most one new car.
func _stream() -> void:
	var ppos := _player_pos()
	if not ppos.is_finite():
		return
	var i := list.size() - 1
	while i >= 0:
		var v := list[i]
		if v != starter and not v.driver_is_player and not v.has_meta(&"hold") and not (v.patrol and v.chasing) and not is_ride(v) and _dist(v, ppos) > VehicleSpecs.DESPAWN_RADIUS:
			_release(v)
		i -= 1
	_trim_to_cap()
	_lod_pass(ppos)
	if list.size() < cap():
		var parked_now := parked_count()
		var total := parked_now + traffic_count()
		_spawn_streamed(float(parked_now) < VehicleSpecs.PARKED_SHARE * float(total + 1))


const POINTS_KEEP := 12.0
static var cache_points := true      ## (a test switches it off to show the old cost)
static var point_builds := 0         ## times the spawn point table was built (tests)
var _points: Array[Dictionary] = []
var _points_at := -1000.0
var _points_key := -1


## The fixed spawn points of the roster (VehicleSpawns): once a second, a point with nobody on it and the player within SPAWN_AT metres gets its vehicle.
func _tick_spawn_points(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t > 0.0:
		return
	_spawn_t = 1.0
	var ppos := _player_pos()
	if not ppos.is_finite():
		return
	# wave 116: the table of fixed spawn points was rebuilt every second (seven lists glued together, each made of fresh dictionaries with terrain lookups: 1 to 1.9 ms on a desktop,
	# about 8 ms on a phone, once a second for ever). It is kept for POINTS_KEEP seconds, and rebuilt at once when the discovery counter hands out a new ride.
	if not cache_points or _points.is_empty() or _clock - _points_at > POINTS_KEEP or _points_key != RoamWorld.rides_unlocked:
		_points = VehicleSpawns.all_points()
		_points_at = _clock
		_points_key = RoamWorld.rides_unlocked
		point_builds += 1
	# wave 118: a fixed or called-in vehicle nobody took is released only when the hero is KEEP metres away (never while he is near: owner round 7 "where are tanks and helicopters")
	for fv: Vehicle in list.duplicate():
		if fv.has_meta(&"hold") and (fv.has_meta(&"fixed") or fv.has_meta(&"called")) and _dist(fv, ppos) > ArmourSites.KEEP:
			_release(fv)
	_count_fixed()
	# w126-critic: the FIXED point nearest the hero goes first (the PLANE LINE comes before the HELI LINE in the table: the helicopter in front of the hero stood only after
	# the ten planes behind him, 8 to 9 s). W126C_OLD=1: the table order of wave 125.
	var best_pt := {}
	var best_d := INF
	for pt in _points:
		var id: StringName = pt["id"]
		var fixed := ArmourSites.is_fixed(id)
		var live: Variant = _spawned.get(id)
		if is_instance_valid(live) and (live as Vehicle).active and not (live as Vehicle).dead and not (live as Vehicle).wreck:
			continue
		if _clock < float(_spawn_ready.get(id, 0.0)):
			continue
		var pos: Vector3 = pt["pos"]
		if Vector2(pos.x - ppos.x, pos.z - ppos.z).length() > (ArmourSites.SPAWN_AT if fixed else VehicleSpawns.SPAWN_AT):
			continue
		if not _spot_free(pos, 7.0):
			continue
		if not _hull_ok(pt["kind"], pos, float(pt["h"]), true):
			continue
		if not fixed and list.size() >= cap() and not _free_slot():
			continue
		if fixed and not W126C_OLD:
			var dpt := Vector2(pos.x - ppos.x, pos.z - ppos.z).length()
			if dpt < best_d:
				best_d = dpt
				best_pt = pt
			continue
		if _spawn_point(pt, ppos, fixed):
			break
	if not best_pt.is_empty():
		_spawn_point(best_pt, ppos, true)


## Stand the vehicle of spawn point `pt`; true when it was a fixed one that stood (one fixed vehicle a second).
func _spawn_point(pt: Dictionary, ppos: Vector3, fixed: bool) -> bool:
	var id: StringName = pt["id"]
	var pos: Vector3 = pt["pos"]
	if fixed:
		_fixed_n += 1                                            # room for it above the cap (counted again below)
	var v := spawn_parked(pt["kind"], pos, float(pt["h"]))
	if v != null:
		if v.craft != null and pos.y > v.global_position.y + 0.5:      # a pad in the air (the roof of a tower): the aircraft stands on it, not on the street below
			v.global_position.y = pos.y + 0.05
		v.set_meta(&"spawn_id", id)
		if VehicleSpecs.identity_on and v.visual != null:
			var ci := absi(hash(String(id))) % VehicleSpecs.COLORS.size()      # w133-identity: a spawn point's vehicle wears the same paint every time it streams in (was random)
			v.visual.set_paint(VehicleSpecs.COLORS[ci])
			v.paint_i = ci
			var lr := RandomNumberGenerator.new()
			lr.seed = hash(String(id))
			v.visual.randomize_look(lr)
		if fixed:
			v.set_meta(&"fixed", true)
			v.set_meta(&"hold", true)
		_spawned[id] = v
		v.update_lod(_dist(v, ppos))
	if fixed:
		_count_fixed()
		if v != null:
			return true                                              # one fixed vehicle a second: the yard's three models do not load in the same frame
	return false


# --- Vael patrols ----------------------------------------------------------------------------------------------------------

func patrol_cap() -> int:
	return VehicleSpecs.PATROL_CAPS[clampi(Game.quality, 0, 2)]


func patrol_count(chasing_only := false) -> int:
	var n := 0
	for v in list:
		if v.patrol and not v.cop and not v.driver_is_player and (v.chasing or not chasing_only):
			n += 1
	return n


## From heat 3 Vael patrol vehicles (hover chassis, spec `vael_patrol`) are sent after the player: one per tier (two on HIGH), one new attempt every PATROL_EVERY seconds,
## 55-100 m away in a lane, using a free car slot or the slot of the farthest ordinary car. Below heat 2 they stand down and are released once 45 m away.
func _tick_patrols(delta: float) -> void:
	var ppos := _player_pos()
	if not ppos.is_finite():
		return
	if Game.heat < VehicleSpecs.PATROL_STAND_DOWN:
		for v in list.duplicate():
			if v.patrol and not v.cop and not v.driver_is_player:
				v.chasing = false
				if _dist(v, ppos) > 45.0:
					_release(v)
		return
	for v in list:
		if v.patrol and not v.cop and v.active and not v.dead and not v.driver_is_player and not v.chasing and not v.ai and Game.heat >= VehicleSpecs.PATROL_HEAT:
			v.chasing = true                                  # a standing-down patrol picks the chase up again
	if Game.heat < VehicleSpecs.PATROL_HEAT:
		return
	_patrol_t -= delta
	if _patrol_t > 0.0 or patrol_count(true) >= patrol_cap():
		return
	_patrol_t = VehicleSpecs.PATROL_EVERY
	spawn_patrol()


# --- police pursuit ladder ---------------------------------------------------------------------------------------------------

func cop_count(chasing_only := false) -> int:
	var n := 0
	for v in list:
		if v.cop and not v.driver_is_player and (v.chasing or not chasing_only):
			n += 1
	return n


## Interceptors wanted at a heat: 1 from COP_HEAT, 2 from heat 2, 3 from heat 4 (capped by the tier).
func cop_want(heat: float) -> int:
	if heat < VehicleSpecs.COP_HEAT:
		return 0
	return mini(1 + int(heat >= 2.0) + int(heat >= 4.0), VehicleSpecs.COP_CAPS[clampi(Game.quality, 0, 2)])


## The ladder: heat 0.5 an interceptor tails the hero (siren, no contact), 2 they ram, 3 they box him in / block and lay SPIKE STRIPS across the road ahead of a driving hero, 4+ more cars.
## Below COP_STAND_DOWN they stop chasing and are released once 45 m away. Interceptors are patrol-style chasers (patrol + cop) on pooled cars.
func _tick_cops(delta: float) -> void:
	var ppos := _player_pos()
	if not ppos.is_finite():
		return
	if Game.heat < VehicleSpecs.COP_STAND_DOWN:
		for v in list.duplicate():
			if v.cop and not v.driver_is_player:
				v.chasing = false
				if _dist(v, ppos) > 45.0:
					_release(v)
		return
	for v in list:
		if v.cop and v.active and not v.dead and not v.driver_is_player and not v.chasing:
			v.chasing = true
	if Game.heat < VehicleSpecs.COP_HEAT:
		return
	for v in list:
		if v.cop and v.chasing and Game.heat >= 3.0 and v.tactic == &"ram" and cops_spawned % 2 == 0:
			v.tactic = &"boxin"
	_cop_t -= delta
	if _cop_t <= 0.0 and cop_count(true) < cop_want(Game.heat):
		_cop_t = VehicleSpecs.COP_EVERY
		spawn_cop()
	if spikes != null and Game.heat >= VehicleSpecs.COP_SPIKE_HEAT and driven != null:
		_spike_t -= delta
		if _spike_t <= 0.0 and driven.speed > 8.0 and cop_count(true) > 0:
			_spike_t = VehicleSpecs.SPIKE_EVERY
			lay_spikes_ahead()


## One strip across the road `SPIKE_AHEAD` m ahead of the driven car's motion, on the nearest road line. Returns the bar or null.
func lay_spikes_ahead() -> Node3D:
	if spikes == null or driven == null:
		return null
	var f := driven.forward()
	f.y = 0.0
	var at := driven.global_position + f.normalized() * VehicleSpecs.SPIKE_AHEAD
	var outside := absf(at.x) > CityLayout.HALF or absf(at.z) > CityLayout.HALF
	if W137 and outside:                                                 # w137 #9: in the open world the strip lies across the car's own lane of the road it drives, at the road's height
		var rn := RoadLanes.nearest(at.x, at.z)
		if int(rn[0]) >= 0 and float(rn[2]) < 14.0:
			var sm := RoadLanes.sample(int(rn[0]), float(rn[1]))
			var tan := Vector2(sm[2], sm[3])
			var dir := 1 if tan.dot(Vector2(f.x, f.z)) >= 0.0 else -1
			var lp: Array = RoadLanes.lane_point(int(rn[0]), float(rn[1]), dir)
			var q: Vector2 = lp[0]
			var lf: Vector2 = lp[1]
			return spikes.lay(Vector3(q.x, float(lp[2]), q.y), Vector3(lf.x, 0.0, lf.y))
		at.y = TerrainHeight.drive_height_at(at.x, at.z, driven.global_position.y)
		return spikes.lay(at, Vector3(f.x, 0.0, f.z).normalized())
	var axis := 0 if absf(f.x) > absf(f.z) else 1                      # travelling along x: the road centre line is z = road_center(...)
	if axis == 0:
		at.z = VehicleSpecs.road_center(VehicleSpecs.road_index(at.z))
	else:
		at.x = VehicleSpecs.road_center(VehicleSpecs.road_index(at.x))
	at.y = 0.0
	return spikes.lay(at, Vector3(f.x, 0.0, f.z).normalized())


## Place one chasing police interceptor on a road 50-95 m away (null when no spot or no slot).
func spawn_cop() -> Vehicle:
	var ppos := _player_pos()
	if not ppos.is_finite():
		return null
	var spot := _hunter_spot(ppos, VehicleSpecs.COP_MIN, VehicleSpecs.COP_MAX, &"interceptor")
	if spot.is_empty():
		return null
	if list.size() >= cap() and not _free_slot():
		return null
	var v := _acquire(&"interceptor")
	v.activate(spot[0], spot[4])
	v.patrol = true
	v.cop = true
	v.chasing = true
	v.tactic = VehicleSpecs.TACTICS[cops_spawned % VehicleSpecs.TACTICS.size()] if Game.heat >= VehicleSpecs.COP_RAM_HEAT else &"ram"
	list.append(v)
	cops_spawned += 1
	v.update_lod(_dist(v, ppos))
	return v


## A road spot for a hunting car (police interceptor, patrol vehicle): w130-hunters, never where the camera sees it (Hunters.in_view; up to 5 tries). W130H_OLD=1: the first spot found.
func _hunter_spot(ppos: Vector3, rmin: float, rmax: float, kind: StringName) -> Array:
	var spot := _hunter_try(ppos, rmin, rmax, kind)
	if not Hunters.on:
		return spot
	var tries := 0
	while not spot.is_empty() and Hunters.in_view(spot[0], 1.6):
		Hunters.spawn_rejects += 1
		tries += 1
		if tries >= 5:
			return []
		spot = _hunter_try(ppos, rmin, rmax, kind)
	return spot


## One spot for a hunter: the city grid in the city; w137 #9: on the highways and tracks of the open world (RoadLanes, the lanes the road traffic drives) outside it, where the city
## grid had none (no pursuit car came after a hero on the north highway at five stars). W137V_OLD=1: the city grid only.
func _hunter_try(ppos: Vector3, rmin: float, rmax: float, kind: StringName) -> Array:
	var outside := absf(ppos.x) > CityLayout.HALF - 40.0 or absf(ppos.z) > CityLayout.HALF - 40.0
	if W137 and outside:
		var ls := _lane_spot(ppos, rmin, rmax, kind)
		if not ls.is_empty() or absf(ppos.x) > CityLayout.HALF + rmax or absf(ppos.z) > CityLayout.HALF + rmax:
			return ls
	return _find_spot(ppos, false, rmin, rmax, kind, false)


var _lane_rng := RandomNumberGenerator.new()


## w137 #9: a free lane point of the open-world roads `rmin`..`rmax` from `ppos`, the car heading along the lane towards the hero: [pos, -1, dir, 0, heading] or [].
func _lane_spot(ppos: Vector3, rmin: float, rmax: float, kind: StringName) -> Array:
	RoadLanes.ensure()
	if RoadLanes.roads.is_empty():
		return []
	var spec: Dictionary = VehicleSpecs.SPECS.get(kind, VehicleSpecs.SPECS[&"sedan"])
	for attempt in 8:
		var pick := RoadLanes.random_near(Vector2(ppos.x, ppos.z), rmin, rmax, _lane_rng)
		if pick.x < 0:
			return []
		var road: Dictionary = RoadLanes.roads[pick.x]
		var s := (road["cum"] as PackedFloat32Array)[pick.y]
		if s < 12.0 or s > float(road["len"]) - 12.0:
			continue
		var dir := 1
		var a: Array = RoadLanes.lane_point(pick.x, s + 6.0, 1)
		var b: Array = RoadLanes.lane_point(pick.x, s - 6.0, 1)
		if (b[0] as Vector2).distance_to(Vector2(ppos.x, ppos.z)) < (a[0] as Vector2).distance_to(Vector2(ppos.x, ppos.z)):
			dir = -1                                                           # the lane that runs towards the hero
		var lp: Array = RoadLanes.lane_point(pick.x, s, dir)
		var q: Vector2 = lp[0]
		var f: Vector2 = lp[1]
		if absf(q.x) < CityLayout.HALF and absf(q.y) < CityLayout.HALF:
			continue                                                           # inside the city: the grid's
		var pos := Vector3(q.x, float(lp[2]), q.y)
		if TerrainHeight.depth_at(q.x, q.y) > 0.6 and not Bridges.on_deck(q.x, q.y, pos.y):
			continue
		if not _spot_free(pos, 10.0):
			continue
		if not TrafficField.clear(q.x, q.y, f.x, f.y, float(spec["len"]) * 0.5, float(spec["wid"]) * 0.5, 1.0):
			continue
		return [pos, -1, dir, 0.0, atan2(-f.x, -f.y)]
	return []


## Place one chasing patrol vehicle (null when no free road spot or no slot could be made).
func spawn_patrol() -> Vehicle:
	var ppos := _player_pos()
	if not ppos.is_finite():
		return null
	var spot := _hunter_spot(ppos, VehicleSpecs.PATROL_MIN, VehicleSpecs.PATROL_MAX, &"vael_patrol")
	if spot.is_empty():
		return null
	if list.size() >= cap() and not _free_slot():
		return null
	var v := _acquire(&"vael_patrol")
	v.activate(spot[0], spot[4])
	v.chasing = true
	v.tactic = VehicleSpecs.TACTICS[patrols_spawned % VehicleSpecs.TACTICS.size()]
	list.append(v)
	patrols_spawned += 1
	v.update_lod(_dist(v, ppos))
	return v


## Make room for one car: the farthest car that is not the starter, driven, held by a mission or a patrol goes back to the pool.
func _free_slot() -> bool:
	var ppos := _player_pos()
	var far: Vehicle = null
	var far_d := -1.0
	for v in list:
		if v == starter or v.driver_is_player or v.patrol or v.has_meta(&"hold") or keeps(v):
			continue
		var d := _dist(v, ppos) if ppos.is_finite() else 0.0
		if d > far_d:
			far_d = d
			far = v
	if far == null:
		return false
	_release(far)
	return true


func _trim_to_cap() -> void:
	var ppos := _player_pos()
	while list.size() > cap():
		var far: Vehicle = null
		var far_d := -1.0
		for v in list:
			if v == starter or v.driver_is_player or v.has_meta(&"hold") or (v.patrol and v.chasing) or keeps(v):       # a mission's target car (Contracts) is never recycled, nor a chasing patrol, nor the hero's own ride (w137)
				continue
			var d := _dist(v, ppos) if ppos.is_finite() else 0.0
			if d > far_d:
				far_d = d
				far = v
		if far == null:
			break
		_release(far)


func _lod_pass(ppos: Vector3) -> void:
	if not ppos.is_finite():
		return
	for v in list:
		v.update_lod(_dist(v, ppos))
	if is_instance_valid(Game.camera):
		VehicleVisual.aim_key(Game.camera.global_rotation.y)
		if Game.enemies == null:
			DynamicFill.aim_light(Game.camera.global_rotation.y)


static func _dist(v: Node3D, pos: Vector3) -> float:
	return Vector2(v.global_position.x - pos.x, v.global_position.z - pos.z).length()


## Place a new car 40-105 m from the player: parked on a bay beside a road, or driving in a lane. Returns null when no free spot was found.
func _spawn_streamed(parked: bool) -> Vehicle:
	var ppos := _player_pos()
	if not ppos.is_finite():
		return null
	var kind := VehicleSpecs.pick_kind(randf())
	var spot := _find_spot(ppos, parked, VehicleSpecs.SPAWN_MIN, VehicleSpecs.SPAWN_MAX, kind)
	if spot.is_empty():
		return null
	var v := _acquire(kind)
	v.activate(spot[0], spot[4])
	if not parked:
		v.set_traffic(spot[1], spot[2], spot[3], randf_range(VehicleSpecs.AI_CRUISE_MIN, VehicleSpecs.AI_CRUISE_MAX))
	list.append(v)
	v.publish_hull(parked)
	v.update_lod(_dist(v, ppos))
	return v


## [position, axis, dir, lane line, heading] of a free spot, or [].
func _find_spot(center: Vector3, parked: bool, rmin := VehicleSpecs.SPAWN_MIN, rmax := VehicleSpecs.SPAWN_MAX, kind := &"sedan", strict := true) -> Array:
	var w := Game.world
	if not is_instance_valid(w) or not w.has_method(&"road_point_near"):
		return []
	for attempt in 6:
		var pt: Vector3 = w.call(&"road_point_near", center, rmin, rmax)
		if not pt.is_finite():
			continue
		var ix := VehicleSpecs.road_index(pt.x)
		var iz := VehicleSpecs.road_index(pt.z)
		var offx := pt.x - VehicleSpecs.road_center(ix)
		var offz := pt.z - VehicleSpecs.road_center(iz)
		var axis := 0 if absf(offz) <= absf(offx) else 1      # axis 0: the road runs along X, its centre line is z = road_center(iz)
		var c := VehicleSpecs.road_center(iz if axis == 0 else ix)
		var u := pt.x if axis == 0 else pt.z
		if absf(u) > Game.HALF - 30.0:
			continue
		var dir := 1 if randf() < 0.5 else -1
		var across: float
		if parked:
			if absf(u - VehicleSpecs.road_center(VehicleSpecs.road_index(u))) < Game.ROAD * 0.5 + 5.0:
				continue                                        # not on a junction
			across = c + VehicleSpecs.lane_offset(axis, dir, VehicleSpecs.BAY)
		else:
			across = c + VehicleSpecs.lane_offset(axis, dir, Game.LANE)
		var pos := Vector3(u, 0.0, across) if axis == 0 else Vector3(across, 0.0, u)
		if Vector2(pos.x - center.x, pos.z - center.z).length() < 30.0:
			continue
		if FloodZone.contains(pos.x, pos.z):                    # the flooded quarter is for boats
			continue
		if parked and ArmourSites.no_parking(pos.x, pos.z):     # wave 118: nobody parks across the gate of the ARMY YARD
			continue
		if not _spot_free(pos, 7.0 if parked else 10.0):
			continue
		if not _hull_ok(kind, pos, VehicleSpecs.heading_for(axis, dir), parked, strict):
			continue
		return [pos, axis, dir, across, VehicleSpecs.heading_for(axis, dir)]
	return []


## The hull of `kind` at `pos` fits among every other vehicle (a real hull test, not a centre distance); a car that is about to drive away also needs a free lane ahead and nobody coming up fast behind it.
func _hull_ok(kind: StringName, pos: Vector3, heading: float, parked: bool, strict := true) -> bool:
	if not VehicleSpecs.SPECS.has(kind):
		return true
	var spec: Dictionary = VehicleSpecs.SPECS[kind]
	var hl := float(spec["len"]) * 0.5
	var hw := float(spec["wid"]) * 0.5
	var f := Vector2(-sin(heading), -cos(heading))
	if not TrafficField.clear(pos.x, pos.z, f.x, f.y, hl, hw, 1.0 if (parked or not strict) else 3.0):
		return false
	if parked or not strict:
		return true
	var ahead := TrafficField.lead(pos.x, pos.z, f.x, f.y, hl, hw, 40.0, -1, -1, 0.3)
	if ahead.x < INF and ahead.x < 16.0 and ahead.y < 3.0:
		return false                                                            # born into a standing queue
	var behind := TrafficField.lead(pos.x, pos.z, -f.x, -f.y, hl, hw, 45.0, -1, -1, 0.3)
	if behind.x < INF:
		var vb := maxf(-behind.y, 0.0)
		if behind.x < vb * vb / 9.0 + vb * 0.6 + 6.0:
			return false                                                        # a car coming up behind could not stop for it
	return true


func _spot_free(pos: Vector3, d: float) -> bool:
	for v in list:
		if Vector2(v.global_position.x - pos.x, v.global_position.z - pos.z).length() < d:
			return false
	return true


## w135-critic: the exit spot must be reachable from the seat: no wall, lift cabin or kiosk between the car and the spot, and the hero's body fits there (the critic's bike stopped
## against a street LIFT cabin and the hero stepped off THROUGH its wall into the cabin). W135CR_OLD=1 = the wave 134 exit (tests/test_critic_w135.gd fails with it).
static var EXIT_W135 := OS.get_environment("W135CR_OLD") != "1"
var _exit_shape: CapsuleShape3D


func _exit_clear(car: Vehicle, p: Vector3) -> bool:
	if not car.is_inside_tree():
		return true
	var space := car.get_world_3d().direct_space_state
	var from := car.global_position + Vector3(0.0, 0.9, 0.0)
	var to := Vector3(p.x, from.y, p.z)
	var q := PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * 0.4, Game.L_WORLD)
	if not space.intersect_ray(q).is_empty():
		return false
	if _exit_shape == null:
		_exit_shape = CapsuleShape3D.new()
		_exit_shape.radius = 0.35
		_exit_shape.height = 1.5
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = _exit_shape
	sq.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + 1.1, p.z))
	sq.collision_mask = Game.L_WORLD
	return space.intersect_shape(sq, 1).is_empty()


## w137 #21: the nearest dry spot within a few metres of a boat's hull (ahead of the bow first: a beached boat points at the shore), on ground that is not a cliff. INF when none.
func _beach_exit(car: Vehicle) -> Vector3:
	var base := car.global_position
	var f := car.forward()
	var r := car.right()
	var half := float(car.spec["len"]) * 0.5
	var side := float(car.spec["wid"]) * 0.5 + 1.0
	for off: Vector3 in [f * (half + 1.0), r * side + f * (half * 0.6), -r * side + f * (half * 0.6), r * side, -r * side, f * (half + 2.5), r * (side + 1.5), -r * (side + 1.5)]:
		var p := base + off
		if TerrainHeight.depth_at(p.x, p.z) > 0.0 or FloodZone.contains(p.x, p.z, 0.0):
			continue
		var gy := TerrainHeight.drive_height_at(p.x, p.z, base.y)
		if absf(gy - base.y) > 2.5:
			continue                                                                   # a bank higher than a step
		return Vector3(p.x, gy + 0.1, p.z)
	return Vector3.INF


## Where the player stands after getting out: the first free side of the car (right, left, behind, ahead).
func _exit_point(car: Vehicle) -> Vector3:
	var base := car.global_position
	var r := car.right()
	var f := car.forward()
	var w := Game.world
	var side := 1.5 if car.cls == &"bike" else (2.6 if car.cls == &"hover" else 2.8)      # a bike has no doors: step off right beside it
	side = float(car.spec.get("exit_side", side))
	var best := base + r * side
	var found := false
	var offs: Array[Vector3] = [r * side, -r * side, -f * 3.6, f * 3.6]
	if EXIT_W135:
		offs.append_array([(r - f) * side * 0.8, (-r - f) * side * 0.8, (r + f) * side * 0.8, (-r + f) * side * 0.8, r * (side + 1.5), -r * (side + 1.5)])
	for off: Vector3 in offs:
		var p := base + off
		if absf(p.x) > CityLayout.PLAY_HALF - 5.0 or absf(p.z) > CityLayout.PLAY_HALF - 5.0:
			continue
		if is_instance_valid(w) and w.has_method(&"is_inside_building") and w.call(&"is_inside_building", Vector3(p.x, 1.0, p.z)):
			continue
		if EXIT_W135 and not _exit_clear(car, p):
			continue
		best = p
		found = true
		break
	if EXIT_W135 and not found and car.craft == null:                                  # w135-critic: every side walled in: onto the roof of the car, never through a wall
		return base + Vector3(0.0, float(car.spec.get("hgt", 1.5)) + 0.15, 0.0)
	if car.cls == &"boat" and not FloodZone.contains(base.x, base.z):                  # a boat on the real water: the hero steps onto a dock when one is in reach, else into the water
		var dock := Harbour.exit_point(base)
		if dock.is_finite():
			return dock
		if W137:
			var land := _beach_exit(car)
			if land.is_finite():
				return land                                                            # w137 #21: a boat on the beach: out onto the dry sand, not into the water
		var wy := WaterWorld.surface_y(best.x, best.z)
		if wy != TerrainHeight.NO_WATER:
			return Vector3(best.x, wy + 0.25, best.z)
	var gy := TerrainHeight.drive_height_at(best.x, best.z, car.global_position.y) if (absf(best.x) > TerrainHeight.CITY_HALF or absf(best.z) > TerrainHeight.CITY_HALF) else 0.0
	if W137 and gy == 0.0 and car.is_inside_tree() and Vehicle.near_drivable(best, 1.0):
		gy = Vehicle.city_floor_at(car.get_world_3d().direct_space_state, best.x, best.z, car.global_position.y + 1.5)      # w137 #20: out onto the raised plaza the car stands on
	return Vector3(best.x, (gy + 0.1) if car.craft == null or car.cls == &"boat" or car.cls == &"tank" else car.global_position.y + 0.1, best.z)


func stats() -> Dictionary:
	return {"live": list.size(), "traffic": traffic_count(), "parked": parked_count(), "pooled": total_nodes() - list.size(), "cap": cap(),
		"driven": driven != null, "respawns": _respawns.size(), "patrols": patrol_count(), "chasing": patrol_count(true), "radio": radio.station if radio != null and radio.on else -1}
