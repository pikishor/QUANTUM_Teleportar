class_name Freedom
extends Node
## Open-world freedom (GTA / COD style), the director: one node of Main that owns the pieces and the one contextual prompt.
##   Hijack   take any vehicle (traffic, parked, bikes, buses, patrol cars, hover): entry ghost, the driver thrown out on the kerb side (scripts/freedom/hijack.gd)
##   Charges  QUANTUM CHARGES (C4) with a detonator, chained to every other blast (scripts/freedom/charges.gd)
##   Jobs     street races, taxi fares, deliveries, bounties and stunt jumps on markers across the whole map (scripts/freedom/jobs.gd)
## Also here: `Freedom.job_prompt()` / `Freedom.vehicle_prompt()` (the one contextual line the HUD shows: a job marker, a vehicle to take) and `Freedom.markers()` for
## the minimap. Doors are a separate layer (scripts/world/city_doors.gd, scripts/interiors_gameplay/): every lot has one, always glowing, with an ENTER prompt.

static var current: Freedom

var hijack: Hijack
var charges: Charges
var jobs: Jobs
var crates: WeaponCrates
var repairs: RepairStations
var roam: WorldRoam                    ## free-roam activities of the big world: flight school, off-road trial, jet-ski laps, scanner treasure hunt (scripts/missions/world_roam.gd)
var roam_world: RoamWorld              ## the discovery layer of the big world: quantum pads, relics, photo spots, fishing, hunt log, stunts, landmark races, world events (scripts/roam/)


func _ready() -> void:
	name = "Freedom"
	current = self
	hijack = Hijack.new()
	add_child(hijack)
	charges = Charges.new()
	add_child(charges)
	jobs = Jobs.new()
	add_child(jobs)
	crates = WeaponCrates.new()
	add_child(crates)
	repairs = RepairStations.new()
	add_child(repairs)
	roam = WorldRoam.new()
	add_child(roam)
	roam_world = RoamWorld.new()
	add_child(roam_world)


func _exit_tree() -> void:
	if current == self:
		current = null


## The job on this marker ("STREET RACE  SLOW DOWN", ...), "" when none. No key: jobs start by themselves.
static func job_prompt() -> String:
	if current == null or current.jobs == null or not Game.is_playing():
		return ""
	if current.jobs.prompt == "" and current.roam_world != null:
		return current.roam_world.prompt                     # fishing, a race ring, a quantum pad (scripts/roam/)
	return current.jobs.prompt


## The quiet line of the free-roam world (a photo spot, the running world event): the HUD shows it only when no other prompt (a job, a ride, ENTER VEHICLE) wants the slot.
static func roam_hint() -> String:
	if current == null or current.roam_world == null or not Game.is_playing() or InteriorGameplay.active:
		return ""
	return current.roam_world.hint


## The vehicle the hero could take from here ("HIJACK TAXI", "ENTER BUS"), "" when none or already driving.
static func vehicle_prompt() -> String:
	if current == null or not is_instance_valid(Game.player) or not Game.is_playing() or Game.player.get(&"vehicle") != null:
		return ""
	if InteriorGameplay.active:
		return ""                                          # inside a building there is no street car to hijack (director review 4, #2: HIJACK SEDAN in the job room)
	if VehicleManager.W137 and Game.vehicles is VehicleManager:      # w137 #1 / #5: the car a USE press would take, named, without promoting a street car from this poll
		if UseRouter.target() != &"car":
			return ""
		var q := (Game.vehicles as VehicleManager).reach_query(Game.player.global_position)
		if q.is_empty():
			return ""
		return ("HIJACK " if bool(q["ai"]) else "ENTER ") + Hijack.vehicle_name(q["kind"])
	if is_instance_valid(Game.vehicles) and Game.vehicles.has_method(&"reach_car"):
		var car := Game.vehicles.call(&"reach_car", Game.player.global_position) as Vehicle
		if car != null:
			return ("HIJACK " if (car.ai or car.chasing) else "ENTER ") + Hijack.vehicle_name(car.kind)
	return ""


## Minimap markers {pos, color, radius, goal} of the jobs and stunt rings.
static func markers() -> Array[Dictionary]:
	if current == null or current.jobs == null:
		return []
	var out := current.jobs.markers()
	if current.crates != null:
		out.append_array(current.crates.markers())
	if current.repairs != null:
		out.append_array(current.repairs.markers())
	if RailWorld.instance != null:
		out.append_array(RailWorld.instance.jobs.markers())
	if current.roam != null:
		out.append_array(current.roam.markers())
	if current.roam_world != null:
		out.append_array(current.roam_world.markers())
	return out
