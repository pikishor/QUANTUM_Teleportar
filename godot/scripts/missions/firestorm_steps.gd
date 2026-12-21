class_name FirestormSteps
extends RefCounted
## w145-missions: the FIRESTORM job's step logic (QuantumJobs, scripts/missions/quantum_jobs.gd), owned by the CampaignRunner like WorldSteps / AirSteps / TankSteps.
##   smash + `burn`   `n` Vael fuel trucks (`truck` kind, `hp` each) stand staggered over both lanes just beyond the step's goal, `guards` unaware operatives around them. A truck is TORCHED the moment it
##                    burns (Vehicle.dmg_state 2: under 15 % hp, a fuse from the truck that blew up beside it, a fire field) or is a wreck. The HUD line counts them, the waypoint
##                    is the nearest truck still sound. Done when every truck is torched. A wrecked truck is the mission's business: it adds no wanted heat.
##   reach + `detonate`  the step after it: when the hero has reached the ring away from the dump, the dump goes up in ONE pooled quantum blast (BlastTable `BLAST_ID`, credited
##                    to the hero: its fire is his) and the tanks at both ends of the line cook off after it (CHAIN_ID): the payoff of the job.
## No nodes of its own: the trucks are pooled Vehicles of the VehicleManager (outside the street cap while the step holds them, VehicleManager.outside_cap; FREE_FIRST street cars are pooled first), the guards pooled enemies, the blast a table blast.

const GAP := 12.0                    ## metres between two trucks (wider than VehicleSpecs.CHAIN_RADIUS: the fire has to be carried, the blast of one still scorches the next)
const LANE := 5.0
const FREE_FIRST := 2                ## street cars sent back to the pool before the trucks are placed (LOW's whole street cap): the job adds at most one vehicle to a LOW frame
const AHEAD := 8.0                   ## the first truck stands this far beyond the goal ring's middle (the hero enters the ring 16 m before it: the line starts 24 m ahead of him)
const CLEAR_BACK := 50.0             ## the GET CLEAR ring: this far back down the street from the goal (about 70 m from the middle of the dump)
const SAFE := 42.0                   ## the dump blows the moment the hero is this far from it (the blast reaches 21 m, its fire further)
const BLAST_ID := &"ord_air_qbomb"
const CHAIN_ID := &"ord_tank_he"     ## the trucks' tanks cooking off after the main blast: one pooled table blast at each end of the line
const CHAIN_GAP := 0.35              ## seconds between the blasts of the chain
const SAY_TIME := 1.6
const HEAT_KEEP := 0.5               ## the wanted heat the trucks' blasts and the guards may add while the job runs

var r: CampaignRunner
var trucks: Array = []                ## Vehicle (untyped: a wreck the manager pooled can be freed while the step still counts it)
var torched: Array = []               ## indices of `trucks` already counted
var dump := Vector3.INF              ## the middle of the truck line (kept after the burn step: the detonate step blows it)
var detonations := 0                 ## dumps blown this session (tests, the probe)
var torched_total := 0               ## fuel trucks set alight this session (tests, the probe)
var last_blast := {}                 ## what BlastTable.apply returned for the last dump
var hero_at_blast := INF             ## metres between the hero and the dump when it blew
var _back := Vector3.INF             ## where the GET CLEAR ring goes
var _ends: Array[Vector3] = []       ## where the first and the last truck stood (the chain blasts)
var chain_blasts := 0                ## chain blasts set off this session (tests)
var _heat0 := -1.0                   ## the wanted heat when the burn step began (-1: no job)
## w146-more-fights: the job's own verb, HURL (HeroVerbs.fuel_hurl): WARP GRAB a fuel truck and throw it into the line; where it lands the spilled fuel lights every truck near it.
const HURL_SAY := "TORCH THE TRUCKS: SHOOT ONE, OR HOLD GRAB ON ONE AND HURL IT"
var hurled := 0                      ## fuel trucks hurled during this job's burn steps (tests, the probe)
var _hurls0 := -1


func _init(runner: CampaignRunner) -> void:
	r = runner
	r.step_completed.connect(_on_step_done)
	r.chapter_started.connect(func(_ch: int) -> void:      # a new job: nothing of a dropped one is left to blow
		dump = Vector3.INF
		_heat0 = -1.0)


func _vm() -> VehicleManager:
	return Game.vehicles as VehicleManager if is_instance_valid(Game.vehicles) else null


## The burn step begins: the trucks and their guards. True also in a world without vehicles (a stub): the step then degrades to "be there", like smash without breakables.
func begin() -> bool:
	clean()
	dump = r.pos
	var vm := _vm()
	r._smash_pos = r.pos
	r.progress = 0.0
	if vm == null:
		return true
	var hero := r._ref_pos_or_spawn()
	var d := Vector3(r.pos.x - hero.x, 0.0, r.pos.z - hero.z)
	var dir := Vector3(signf(d.x) if d.x != 0.0 else 1.0, 0.0, 0.0) if absf(d.x) >= absf(d.z) else Vector3(0.0, 0.0, signf(d.z) if d.z != 0.0 else 1.0)       # along the street the hero came down
	var side := Vector3(-dir.z, 0.0, dir.x)
	var h := atan2(-dir.x, -dir.z)
	var n := int(r.step["n"])
	var kind := StringName(str(r.step.get("truck", "truck")))
	if not VehicleSpecs.SPECS.has(kind):
		kind = &"truck"
	var mid := Vector3.ZERO
	for i in n:
		var at := r.pos + dir * (AHEAD + GAP * float(i)) + side * (LANE if i % 2 == 0 else -LANE)       # staggered over both lanes: every truck is in view from the street (a straight line hid two behind the first)
		at.y = r._ground(at.x, at.z) + 0.3
		if i < FREE_FIRST:
			r._free_a_car(vm)                               # free budget before spending it: a street car (the farthest one that is not the hero's) goes back to the pool for each of the first trucks
		vm._fixed_n += 1                                    # the job's trucks stand outside the street cap like a tank mission's targets (LOW keeps 2 street cars: three trucks never fit in it)
		var t := vm.spawn_parked(kind, at, h)
		if t == null:
			vm._count_fixed()
			break
		t.set_meta(&"hold", true)
		t.set_meta(&"fuel_truck", true)
		vm._count_fixed()
		t.max_hp = float(r.step.get("hp", t.max_hp))            # a truck is big (650 hp): amped guns need something to chew on
		t.hp = t.max_hp
		t.exploded.connect(_on_truck_down)
		trucks.append(t)
		mid += t.global_position
	if trucks.is_empty():
		return false
	_back = r.pos - dir * CLEAR_BACK
	_ends.clear()
	if trucks.size() >= 2:
		_ends.append((trucks[0] as Vehicle).global_position)
		_ends.append((trucks[trucks.size() - 1] as Vehicle).global_position)
	r.step["n"] = trucks.size()
	dump = mid / float(trucks.size())
	dump.y = r._ground(dump.x, dump.z)
	var guards := int(r.step.get("guards", 2))
	for i in guards:
		var a := TAU * (float(i) + r.rng.randf()) / float(maxi(guards, 1))
		r._spawn(&"operative", dump - dir * (GAP * 0.5) + Vector3(cos(a), 0.0, sin(a)) * r.rng.randf_range(3.0, 7.0), false)
	r._smash_pos = trucks[0].global_position
	r.visuals.show_marker(0, r._smash_pos, 3.0, ContractTypes.RED, -1.0, true)
	Game.add_heat(0.3)
	_heat0 = Game.heat
	_hurls0 = HeroVerbs.hurls_total
	if HeroVerbs.fuel_hurl:
		Game.say(HURL_SAY, 3.2)
	return true


func is_torched(tv: Variant) -> bool:
	if not is_instance_valid(tv):
		return true                                         # a wreck the manager already took away
	var t := tv as Vehicle
	return t == null or t.dead or t.wreck or not t.active or t.dmg_state >= 2 or t.fuse >= 0.0


func torched_count() -> int:
	var n := 0
	for tv: Variant in trucks:
		if is_torched(tv):
			n += 1
	return n


func tick(_delta: float, p: Vector3) -> void:
	_cap_heat()
	if _hurls0 >= 0 and HeroVerbs.hurls_total > _hurls0:
		hurled += HeroVerbs.hurls_total - _hurls0
		_hurls0 = HeroVerbs.hurls_total
		Game.say("FUEL TRUCK HURLED  THE LINE CATCHES", SAY_TIME)
	if trucks.is_empty():                                   # a world without vehicles: be there
		r._complete_step(Vector3(p.x, 0.0, p.z) if p.is_finite() else r.pos)
		return
	var near: Vehicle = null
	var bd := INF
	var got := 0
	for i in trucks.size():
		var tv: Variant = trucks[i]
		if is_torched(tv):
			got += 1
			if not torched.has(i):
				torched.append(i)
				torched_total += 1
				Sfx.play(&"ui_contract_accept")
				Game.say("FUEL TRUCK BURNING  %d/%d" % [torched.size(), trucks.size()], SAY_TIME)
			continue
		var t := tv as Vehicle
		var d := r._hdist(t.global_position, p) if p.is_finite() else 0.0
		if d < bd:
			bd = d
			near = t
	r.progress = float(got) / float(trucks.size())
	if near == null:
		var nxt := r.step_index + 1
		if nxt < r.steps.size() and bool(r.steps[nxt].get("detonate", false)) and _back.is_finite() and not (r.steps[nxt]["pos"] as Vector3).is_finite():
			r.steps[nxt]["pos"] = Vector3(_back.x, 0.0, _back.z)       # GET CLEAR: back down the street he came by, away from the dump
		r._complete_step(Vector3(p.x, 0.0, p.z) if p.is_finite() else r.pos)
		return
	r._smash_pos = near.global_position
	r.visuals.move_marker(0, r._smash_pos)


## A truck of the job blew up: the job's business, not a crime (Vehicle.explode added the street's CARJACK_HEAT; a guard its blast dropped added his own).
func _on_truck_down(_v: Vehicle) -> void:
	_cap_heat()


## The job does not escalate the wanted level while it runs: the heat stays within HEAT_KEEP of what the burn step began with (as the escape and the tank steps hold theirs).
func _cap_heat() -> void:
	if _heat0 >= 0.0:
		Game.heat = minf(Game.heat, _heat0 + HEAT_KEEP)


## The GET CLEAR step (reach + `detonate`), every tick: the dump goes up the moment the hero is SAFE metres from it, so he sees and hears it before the result card.
func tick_clear(p: Vector3) -> void:
	_cap_heat()
	if dump.is_finite() and p.is_finite() and r._hdist(p, dump) >= SAFE:
		detonate()


## The GET CLEAR step is done and the dump still stands (a ring closer than SAFE, a skipped step): it goes up now.
func _on_step_done(_ch: int, idx: int, _kind: StringName) -> void:
	if idx < 0 or idx >= r.steps.size() or not bool(r.steps[idx].get("detonate", false)) or not dump.is_finite():
		return
	detonate()


func detonate() -> void:
	var at := dump + Vector3(0.0, 1.0, 0.0)
	var hp := r._ref_pos()
	hero_at_blast = r._hdist(hp, dump) if hp.is_finite() else INF
	dump = Vector3.INF
	detonations += 1
	AirArms.ensure_blast(BLAST_ID)                          # the QUANTUM BOMB row (registered on first use)
	last_blast = BlastTable.apply(BLAST_ID, at, Game.player if is_instance_valid(Game.player) else null, {"by_hero": true})
	last_blast["pos"] = at
	Game.say("THE DUMP IS GONE", 2.2)
	for i in (_ends.size() if r.is_inside_tree() else 0):      # the firestorm: the tanks at both ends of the line cook off one after the other
		var spot := _ends[i] + Vector3(0.0, 1.0, 0.0)
		r.get_tree().create_timer(CHAIN_GAP * float(i + 1), false).timeout.connect(func() -> void:
			chain_blasts += 1
			BlastTable.apply(CHAIN_ID, spot, Game.player if is_instance_valid(Game.player) else null, {"by_hero": true}))
	_ends.clear()


## The step ended or was dropped: the trucks that still stand go back to the pool (a wreck stays a wreck until the manager clears it). `dump` is kept for the detonate step.
func clean() -> void:
	var vm := _vm()
	for tv: Variant in trucks:
		if not is_instance_valid(tv):
			continue
		var t := tv as Vehicle
		if t.exploded.is_connected(_on_truck_down):
			t.exploded.disconnect(_on_truck_down)
		if t.has_meta(&"hold"):
			t.remove_meta(&"hold")
		if t.has_meta(&"fuel_truck"):
			t.remove_meta(&"fuel_truck")
		if vm != null and not t.dead and not t.wreck and t.active and not t.driver_is_player and not is_torched(t):
			vm._release(t)
	if vm != null and not trucks.is_empty():
		vm._count_fixed()
	trucks.clear()
	torched.clear()
	_hurls0 = -1


## A new chapter or an abort: nothing of the last job is left to blow.
func reset() -> void:
	clean()
	dump = Vector3.INF
