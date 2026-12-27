extends Node3D
## The living city: far traffic, a pedestrian crowd and overhead patrols on top of the static world. A child of City (city.gd builds it and fans the
## graphics tier out), it owns three cheap systems (see ambient_traffic.gd, ambient_crowd.gd, ambient_sky.gd) and the rules they share:
## - simulation only while Game.is_playing() (paused, dead, menu: everything stands still), an ambient clock that restarts on new game / respawn / next sector;
## - tiers (Game.quality through City.set_quality): far cars LOW 80 / MED 150 / HIGH 240 (cap 300), crowd LOW 24 (nobody beyond 40 m) / MED 40 / HIGH 90 (a near and a far MultiMesh, see ambient_crowd.gd),
##   no airship searchlight on LOW; the crowd reacts to the player's gunfire (`Player.fired`);
## - budget: traffic 1 draw (+1 mirrored copy on MED / HIGH), crowd 1 draw (+1 mirrored copy on HIGH only), searchlight 1 draw while a sweep is on;
##   all nodes and buffers are created once, nothing is allocated per frame.

const Traffic := preload("res://scripts/ambient/ambient_traffic.gd")
const Crowd := preload("res://scripts/ambient/ambient_crowd.gd")
const Patrol := preload("res://scripts/ambient/ambient_sky.gd")
const Fauna := preload("res://scripts/ambient/ambient_fauna.gd")
const NpcLife := preload("res://scripts/npc/npc_life.gd")
const TerraceLifeScript := preload("res://scripts/ambient/terrace_life.gd")
const DistrictLife := preload("res://scripts/ambient/district_life.gd")
const CitizenActors := preload("res://scripts/npc/citizen_actors.gd")

var traffic := Traffic.new()
var beats := StreetBeats.new()          ## street vignettes around the hero: an argument, a street show, a runner, a horn (street_beats.gd)
var vendors := StreetVendors.new()      ## the people behind the market stalls near the hero (street_vendors.gd)
var life := StreetLife.new()            ## w123-life: people sitting on the street benches (street_life.gd)
var rows: Array = [DistrictLife.new(DistrictLife.SIT), DistrictLife.new(DistrictLife.TALK), DistrictLife.new(DistrictLife.KEEP)]       ## w148: the people of the district rows
var terraces := TerraceLifeScript.new()       ## w146-world-hero: people sitting at the cafe terraces (terrace_life.gd)
var field_folk := LifeW130.new()        ## w130-life: ground crew, travellers and soldiers at the airport and the army base (life_w130.gd)
var near_traffic := NearTraffic.new()    ## cars of the street around the hero: ONE MultiMesh, CPU lanes, stop for lights and people (near_traffic.gd)
var parked := ParkedCars.new()           ## parked cars along every kerb and on the driveways of the outskirts (parked_cars.gd)
var road_traffic := RoadTraffic.new()    ## cars of the highways and tracks outside the city: CPU lanes on the real road polylines, drawn as meshes near the hero and light pairs far away (road_traffic.gd)
var crowd := Crowd.new()
var sky := Patrol.new()
var fauna := Fauna.new()                 ## flocks above the roofs and street crawlers: one MultiMesh, one draw (ambient_fauna.gd)
var npc := NpcLife.new()                 ## citizen schedules / reactions / barks on top of the crowd (scripts/npc)
var citizens := CitizenActors.new()      ## the nearest promoted citizens as real skinned humanoids (HumanoidVariants), the crowd skips them
var quality := 1
var density := 1.0
var share_traffic := 1.0                     ## w149: the demo's TRAFFIC and PEOPLE settings (DemoCaps), shares of what the tier allows (never more than it)
var share_crowd := 1.0
## The ambient clock in seconds of game time (drives the traffic shader).
var clock := 0.0
## Master switch (tests, photo mode): false freezes the clock and hides nothing.
var simulate := true
## w1242-fps: with the hero this high over the ground (snake flight, a roof, an aircraft) the street people (crowd, stall vendors, bench sitters, street beats, citizen life, the promoted
## citizens) and the parked cars step every ALT_EVERY-th frame with the summed time: from 35 m up a walker moves 0.14 m per step, under a pixel. W124_OLD=1 switches it off (the old code).
static var alt_throttle := OS.get_environment("W124_OLD") != "1"
const ALT_HIGH := 35.0
const ALT_EVERY := 3
var _alt_n := 0
var _alt_dt := 0.0
var ticks := 0                           ## simulated frames / of them with a street step (tests read the ratio)
var street_ticks := 0

var _city: Node3D
## w130-life: the crowd's MultiMesh nodes (far, its mirror, near). Their cull box was the city (CityLayout.HALF + 100): the town folk, the airfield crew and the army base soldiers
## stand outside it and were never drawn (the town folk since wave 112). The box now follows the hero (the ring the crowd lives in).
var _crowd_nodes: Array[GeometryInstance3D] = []
var _crowd_box_at := Vector3.INF
var _hooked: Object = null


func setup(city: Node3D, light_map: Texture2D) -> void:
	name = "Ambient"
	_city = city
	traffic.build()
	near_traffic.build(light_map)
	road_traffic.build(light_map)
	parked.build(light_map, self)
	crowd.build(light_map)
	sky.build(self)
	npc.setup(crowd)
	citizens.setup(crowd, npc)
	vendors.setup(crowd)
	life.setup(crowd)                                          # w123-life: people on the benches
	for r in rows:
		r.setup(crowd)
	terraces.setup(crowd)                                      # w146: people at the cafe terraces
	field_folk.setup(crowd)                                    # w130-life
	beats.setup(crowd, near_traffic)
	add_child(citizens)
	fauna.build()
	city.add_multimesh("AmbientFauna", fauna.mm, fauna.material, null, false, 0, 1)
	var near_node: MultiMeshInstance3D = city.add_multimesh("NearTraffic", near_traffic.mm, near_traffic.material, null, false, 0, 1)
	var hi_node: MultiMeshInstance3D = city.add_multimesh("NearTrafficHi", near_traffic.mm_hi, near_traffic.material_hi, null, false, 0, 1)          # the nearest cars (HI mesh, a handful of instances): hidden while it holds none
	near_traffic.hi_node = hi_node
	hi_node.visible = false
	near_node.layers |= VehicleVisual.KEY_BIT | DynamicFill.FILL_BIT       # the real cars' own lights (VehicleVisual key light, DynamicFill fill) light the near cars too: a lit and a shaded side as on a real car, not a black door on the side away from the moon
	hi_node.layers |= VehicleVisual.KEY_BIT | DynamicFill.FILL_BIT
	# the parked cars and the road cars are drawn by the NearTraffic MultiMesh above (NearTraffic.append_cars: one draw call for every car on the ground); only the far lamp pairs have a node of their own
	road_traffic.lamp_node = city.add_multimesh("RoadLamps", road_traffic.lamp_mm, road_traffic.lamp_material, road_traffic.lamp_mirror, false, 0, 1)
	road_traffic.lamp_mirror_node = city.mirror_nodes[city.mirror_nodes.size() - 1]
	road_traffic.lamp_node.visible = false                              # shown by the road layer while a lamp pair is drawn
	road_traffic.lamp_mirror_node.visible = false
	city.add_multimesh("AmbientTraffic", traffic.mm, traffic.material, traffic.mirror_material, false, 0, 1)
	_crowd_nodes.append(city.add_multimesh("AmbientCrowd", crowd.mm, crowd.material, crowd.mirror_material, false, 0, 2))
	var mirrors: Array = city.get(&"mirror_nodes")
	if not mirrors.is_empty() and mirrors[mirrors.size() - 1].multimesh == crowd.mm:
		_crowd_nodes.append(mirrors[mirrors.size() - 1])
	_crowd_nodes.append(city.add_multimesh("AmbientCrowdNear", crowd.mm_near, crowd.material, null, false, 0, 2))          # no mirrored copy: the street core is full of near people now (+draws on HIGH)
	if crowd.mm_hi != null and crowd.hi_on:                                                                               # w147: the nearest few people in the detailed mesh (HI_CAPS), off by default
		_crowd_nodes.append(city.add_multimesh("AmbientCrowdHi", crowd.mm_hi, crowd.material, null, false, 0, 2))
		_crowd_nodes[-1].lod_bias = 8.0                        # the engine measures the LOD distance to the far side of the crowd's ring: the nearest people keep the full mesh
	Game.new_game.connect(reset)
	Game.respawn.connect(reset)
	Game.next_sector.connect(reset)
	set_quality(quality)


func _exit_tree() -> void:
	for sig: Signal in [Game.new_game, Game.respawn, Game.next_sector]:
		if sig.is_connected(reset):
			sig.disconnect(reset)


## 0 low, 1 medium, 2 high (called by City.set_quality).
func set_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	traffic.set_count(_traffic_n(density * share_traffic))
	near_traffic.set_tier(quality, density * share_traffic)
	road_traffic.set_tier(quality, density * share_traffic)
	parked.set_tier(quality, density)
	crowd.set_tier(quality, density * share_crowd)
	sky.set_enabled(quality >= 1)
	fauna.set_tier(quality)
	citizens.set_tier(quality)
	vendors.set_tier(quality)
	life.set_tier(quality)
	for r in rows:
		r.set_tier(quality)
	terraces.set_tier(quality)
	field_folk.set_tier(quality)


func _traffic_n(f: float) -> int:
	var n := int(Traffic.COUNTS[quality] * f)
	return LowPlus.scaled(n, LowPlus.TRAFFIC_SHARE, 20) if quality == 0 else n        # LOW+ draws less than half of LOW's far cars


## Hour-of-day multiplier (DayNight): slightly fewer cars and people in the small hours, more at rush hour.
func set_density(f: float) -> void:
	density = f
	traffic.set_count(_traffic_n(f * share_traffic))
	near_traffic.set_tier(quality, f * share_traffic)
	road_traffic.set_tier(quality, f * share_traffic)
	parked.density = f                                         # the hour (DayNight.density_for): cells generated from now on are fuller at night
	crowd.set_tier(quality, f * share_crowd)


func reset() -> void:
	clock = 0.0
	traffic.set_time(0.0)
	near_traffic.reset()
	road_traffic.reset()
	parked.reset()
	crowd.reset()
	vendors.reset()
	life.reset()
	for r in rows:
		r.reset()
	terraces.reset()
	field_folk.reset()
	beats.reset()
	citizens.reset()
	npc.reset()
	sky.reset()
	fauna.reset()


func _process(delta: float) -> void:
	if not simulate or not Game.is_playing() or (InteriorGameplay.active and Vehicle.SEAL_ON):     # w133-fixes: in a USE-door room the street is hidden AND stands still (it promoted a passing car into a real one inside the room)
		sky.pause_siren()
		return
	delta = minf(delta, 0.1)
	clock += delta
	traffic.set_time(clock)
	var p := _center()
	if p != Vector3.INF:
		var t0 := PerfTimers.start()
		near_traffic.step(delta, p)
		road_traffic.set_time(clock)
		road_traffic.step(delta, p)
		var sd := delta                                    # the street step's time: the whole delta, or the sum of the skipped frames high up
		var street := true
		if alt_throttle and p.y - TerrainHeight.height_at(p.x, p.z) > ALT_HIGH:
			_alt_dt += delta
			_alt_n += 1
			street = _alt_n >= ALT_EVERY
			sd = minf(_alt_dt, 0.15)
		ticks += 1
		if street:
			street_ticks += 1
			_alt_n = 0
			_alt_dt = 0.0
			parked.step(sd, p)
		PerfTimers.stop(PerfTimers.VEHICLES, t0)
		if street:
			t0 = PerfTimers.start()
			crowd.step(sd, p)
			vendors.step(sd, p)
			life.step(sd, p)
			terraces.step(sd, p)
			for r in rows:
				r.step(sd, p)
			field_folk.step(sd, p)
			_crowd_box(p)
			beats.step(sd, p)
			PerfTimers.stop(PerfTimers.CROWD, t0)
			t0 = PerfTimers.start()
			npc.step(sd, p)
			PerfTimers.stop(PerfTimers.NPC, t0)
			t0 = PerfTimers.start()
			citizens.step(sd, p)
			PerfTimers.stop(PerfTimers.CITIZENS, t0)
		t0 = PerfTimers.start()
		fauna.step(delta, p, _night())
		PerfTimers.stop(PerfTimers.FAUNA, t0)
		t0 = PerfTimers.start()
		sky.step(delta, p, traffic, clock, quality)
		PerfTimers.stop(PerfTimers.SKY, t0)
	_hook_player()


func _crowd_box(p: Vector3) -> void:
	if not LifeW130.on or (_crowd_box_at.is_finite() and Vector2(p.x - _crowd_box_at.x, p.z - _crowd_box_at.z).length() < 8.0 and absf(p.y - _crowd_box_at.y) < 8.0):
		return
	_crowd_box_at = p
	var r := float(crowd.radius) * 1.1 + 16.0
	var box := AABB(Vector3(p.x - r, minf(p.y, TerrainHeight.height_at(p.x, p.z)) - 60.0, p.z - r), Vector3(2.0 * r, 200.0, 2.0 * r))
	for n in _crowd_nodes:
		if is_instance_valid(n):
			n.custom_aabb = box


func _night() -> float:
	return clampf(DayNight.night_now, 0.0, 1.0)                 # not RenderingServer.global_shader_parameter_get: editor only, an error per call on a device


func _center() -> Vector3:
	if is_instance_valid(Game.player):
		return (Game.player as Node3D).global_position
	if is_instance_valid(Game.camera):
		return Game.camera.global_position
	return Vector3.INF


## Connect to the player's `fired` signal once per player instance (the crowd runs from gunfire).
func _hook_player() -> void:
	var pl := Game.player
	if pl == _hooked or not is_instance_valid(pl):
		return
	_hooked = pl
	if pl.has_signal(&"fired"):
		pl.connect(&"fired", _on_player_fired)


func _on_player_fired() -> void:
	if Game.is_playing() and is_instance_valid(Game.player):
		var pp := (Game.player as Node3D).global_position
		npc.on_shot(pp, pp)
		fauna.on_shot(pp)


## --- the people can be shot (crowd.gd has the bodies, npc_life.gd the consequences) ---------------------------------------------------------

const VENDOR_SLACK := 2.2                ## metres past the first obstacle a stall vendor can still be hit (the counter in front of him)


## A ray against the people of the street: {i, t, head} or an empty dictionary (also when civilian casualties are off: shots pass through them).
func civilian_ray(origin: Vector3, dir: Vector3, max_t: float) -> Dictionary:
	if not Game.civilian_casualties or crowd.count == 0:
		return {}
	var r := crowd.ray(origin, dir, max_t)
	if r.x < 0.0:
		# a vendor stands 1.2 m behind the counter of his stall: the counter's collider stops the physics ray first, so a shot straight at him must still find him
		var r2: Vector3 = crowd.ray(origin, dir, max_t + VENDOR_SLACK)
		if r2.x < 0.0 or not crowd.is_vendor(int(r2.x)):
			return {}
		r = r2
	return {"i": int(r.x), "t": r.y, "head": r.z > 0.5}


## The hero's shot hits person `i`. Returns true when it killed.
func hurt_civilian(i: int, amount: float, from: Vector3, head: bool) -> bool:
	var pos: Vector3 = crowd.person_position(i)
	var killed: bool = crowd.damage_person(i, amount * (2.0 if head else 1.0), from)
	if killed:
		npc.on_civilian_down(i, pos, true, &"gun")
	else:
		npc.on_civilian_hurt(i, pos, true)
	return killed


## A blast, a swing or a car hurts everybody within `r`; `by_player` = the hero's doing (heat, drops). Returns the killed.
func blast_civilians(pos: Vector3, r: float, by_player: bool, amount := 200.0, cause := &"blast") -> int:
	if not Game.civilian_casualties or crowd.count == 0:
		return 0
	var before := PackedInt32Array()
	for i in crowd.count:
		if crowd.is_alive(i) and Vector2(crowd.person_position(i).x - pos.x, crowd.person_position(i).z - pos.z).length() < r:
			before.append(i)
	var killed: int = crowd.damage_in_radius(pos, r, amount)
	for i in before:
		if crowd.is_dying(i):
			npc.on_civilian_down(i, crowd.person_position(i), by_player, cause)
	return killed


## Counts for tests and the budget report.
func stats() -> Dictionary:
	return {
		"traffic": traffic.count,
		"near_cars": near_traffic.alive_count(),
		"road_cars": road_traffic.alive_count(),
		"parked_cars": parked.alive_count(),
		"vendors": vendors.active_count(),
		"beats": beats.started,
		"traffic_cap": Traffic.CAP,
		"crowd": crowd.count,
		"crowd_alive": crowd.alive_count(),
		"crowd_radius": crowd.radius,
		"sweeping": sky.active,
		"clock": clock,
		"npc": npc.stats(),
		"citizen_actors": citizens.active_count(),
		"fauna": fauna.count,
		"fauna_alive": fauna.alive_count(),
	}
