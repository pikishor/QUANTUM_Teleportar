class_name VegetationWorld
extends Node3D
## The forests, bushes, grass and rocks of the outskirts around the hero (wave 105). Child `vegetation` of the City (VegetationWorld.attach). Data: VegScatter (where things grow), pieces and
## materials: VegKit (assets/models/nature_kit.glb + generated far LODs, assets/shaders/vegetation.gdshader with wind and snow).
##
## How it stays cheap: ONE MultiMesh per piece and LOD (at most 17 draw calls, however big the forest), refilled from a worker thread whenever the hero has moved a few metres. The worker
## generates the scatter cells around the hero (cached, evicted when far), sorts every plant into its LOD by distance (trees: near piece, cone / blob mid LOD, tiny far LOD; the next LOD
## dissolves in over the last 15 % of the previous one through the shader's dither, no popping), and the main thread only assigns the buffers. Per tier (LOW MED HIGH): LOD radii, shrub and
## grass radii, rock radius, how many pine / broadleaf variants, how many tree trunks get a collider. A pool of StaticBody3D cylinders follows the hero: you cannot drive or walk through
## a trunk or a boulder (the nearest few dozen within about 28 m).
## Shutdown rule (see TerrainWorld): the worker task is waited for in _exit_tree.
##   VegetationWorld.instance      the node;   stats()  {instances, tris, slots, cells, jobs, colliders}
##   settle(pos)                   build everything around a point NOW on this thread (tests, teleports, captures)
## `QT_NO_VEGETATION=1` leaves it out (perf A/B runs).

## Wave 112: the trees are the nine species of LandKit (LOD0 full or lite, LOD1, one shared cross-billboard impostor mesh): `lite` = LOW uses the lite LOD0, `imp_keep` = the share of
## the far trees the impostors draw (the kept ones grow `imp_grow` times so the forest keeps its mass). Radii: LOD0 to r0, LOD1 to r1, impostors to r2.
const TIERS := [
	{"r0": 17.0, "r1": 58.0, "r2": 150.0, "shrub": 30.0, "grass": 15.0, "rock": 80.0, "variants": 1, "blockers": 26, "lite": true, "imp_keep": 0.5, "imp_grow": 1.25},
	{"r0": 27.0, "r1": 86.0, "r2": 240.0, "shrub": 44.0, "grass": 22.0, "rock": 120.0, "variants": 2, "blockers": 38, "lite": false, "imp_keep": 0.62, "imp_grow": 1.18},
	{"r0": 40.0, "r1": 124.0, "r2": 350.0, "shrub": 64.0, "grass": 32.0, "rock": 170.0, "variants": 2, "blockers": 52, "lite": false, "imp_keep": 0.8, "imp_grow": 1.1},
]
const TREE_NAMES := {0: "pine", 1: "oak", 2: "dead", 8: "fir", 9: "birch", 10: "palm", 11: "alien", 12: "poplar", 13: "acacia"}
const WAKE_EDGE := 470.0                           ## the vegetation sleeps until the hero is this far from the middle of the city (max of |x| and |z|): the start and the centre of the city pay for none of it (no kit, no textures, no collider pool)
const MOVE_TRIGGER := 5.0
const MIN_INTERVAL := 0.12
const BLOCK_RADIUS := 30.0
const FADE := 0.15
const FAR_KEEP := 0.55
const FAR_GROW := 1.3
## w134-world (owner round 9: "same appearing of cars happened with trees and shrubs in forest"): the dissolve of every plant is worked out on the GPU every frame from the LIVE
## eye (global `veg_eye`, assets/shaders/veg_fade.gdshaderinc) instead of once per refill: a refill only decides WHICH plants are in the buffers (a SLACK margin all round and the
## stretch ahead the hero will reach in LOOK_S seconds: streamed ahead in the direction of travel), each plant carries its fade BAND (VegetationWorld.band). LOD changes are complementary
## dithered cross-fades at least BAND_MIN wide (trees, rocks, logs, driftwood), the far trees that the impostors drop thin out one by one over the THIN_SPAN m past r1 and the kept ones grow
## smoothly into their bigger cards. `W134V_OLD=1` = the old per-refill dissolve.
static var OLD_W134 := OS.get_environment("W134V_OLD") == "1"
## w135-polish (critic w134: LOW grass popped at a start from rest while the refill lagged, and on sharp turns: the refill covers a capsule along the OLD heading):
## the stretch ahead counts the eye's ACCELERATION (a car pulling away: the first refill already reaches where it will be, a prefetch on start) and, while the eye turns,
## the capsule opens into a FAN of FAN_K x the turn the eye makes before the next refill lands, both ways (a slalom flips the turn), at most FAN_MAX rad. Straight on: as before.
## `W135G_OLD=1` = the wave 134 capsule.
static var OLD_W135 := OS.get_environment("W135G_OLD") == "1"
const FAN_K := 0.6
const FAN_MAX := 1.0
const FAN_MIN := 0.3                               ## the fan a fast eye always gets (rad) ...
const FAN_MIN_V := 8.0                             ## ... above this ground speed (m/s)
const FAN_REACH := 48.0                           ## w135-integrator: the fan's stretches reach at most this far (m): with the full look-ahead (up to LOOK_MAX) a slow refill made the fan bigger, the refill slower and so on (3 s refills under load)
const FAN_LAYERS := [0, 1, 2, 5, 6]                ## VegScatter layers the fan covers: trees, shrubs, grass, reeds / flowers, pebbles / driftwood (radii of _job_w134)
const ACC_MAX := 8.0
const START_ACC_CAR := 6.0                         ## m/s2 a car pulls away with (the prefetch at rest covers 0.5 a T2 ahead of its nose) ...
const START_ACC_FOOT := 2.0                        ## ... and the hero on foot
const START_V := 8.0                               ## below this ground speed (m/s) the prefetch of a start holds
const SLACK := 5.0
const LOOK_S := 2.0
const LOOK_MAX := 160.0
const MOVE_TRIGGER_W134 := 3.0
const BAND_MIN := 3.0
const AIR_K := [1.3, 1.5, 1.6]                     ## from the air the kept impostors reach this many m farther per m of the eye's height (land_impostor.gdshader air_k) ...
const AIR_MAX := [700.0, 850.0, 1000.0]             ## ... up to this much (LOW MED HIGH): 6 impostor triangles per kept tree, one draw call however far
const AIR_MARGIN := 40.0                           ## the refill covers a climb of this many m before the next one
const SWAP_S := 0.4                                ## a LOD cross-fade lasts at least this long at the hero's speed (the band widens when flying fast)
const THIN_SPAN := 30.0
const THIN_BAND := 12.0

static var instance: VegetationWorld = null
static var giants_list: Array = []                 ## the ancient trees round the hero from the last job: [{pos (the top), base, height, radius, name}] (AnchorWorld.anchors_near adds them as kind &"tree")

var quality := 1
var focus := Vector3.INF                          ## the point the plants are arranged around (the hero, the camera without one)
var enabled := true
var awake := false
var jobs_done := 0
var _played := 0.0
var _slots := {}                                  ## slot name -> {mi: MultiMeshInstance3D, mm: MultiMesh, cap: int, n: int, tris: int}
var _cells := {}                                  ## worker-side cache: (layer, ci, cj) key -> PackedFloat32Array (only the running job touches it)
var _task := -1
var _thread: Thread = null                        ## w134-world: the refills run on a thread of their own (they waited seconds behind the terrain's jobs in the shared pool after a teleport)
var _sem: Semaphore = null
var _req: Array = []                              ## the next refill's arguments (under _mutex)
var _busy := false                                ## a refill is queued or running on _thread (under _mutex)
var _quit := false
var _result := {}
var _mutex := Mutex.new()
var _center := Vector2(1.0e9, 1.0e9)
var _t := 0.0
var _threaded := true
var _land := false                                ## the landscape trees (LandKit) are available; without them the old Quaternius pieces are drawn
var _pool: Array[StaticBody3D] = []
var _pool_used := 0
var _pending_force := true
var _tier: Dictionary = TIERS[1]
var eye := Vector3.INF                            ## w134-world: the live eye the shaders dissolve by (published as the global `veg_eye` every frame)
var eye_alt := 0.0                                ## w134-world: its height over the ground (veg_eye.w - 1)
var _set_ahead := Vector2.ZERO                    ## the stretch ahead the last refill was given
var _job_alt := 0.0                               ## eye_alt when the last refill started (a climb of AIR_MARGIN / 2 starts a new one)
var _vy := 0.0                                    ## w134-world: the eye's vertical speed (m/s, smoothed)
var _vel := Vector2.ZERO                          ## w134-world: the eye's ground speed (m/s, smoothed): the refill streams ahead along it
var _last_eye := Vector3.INF
var _acc := Vector2.ZERO                          ## w135-polish: the eye's ground acceleration (m/s2, smoothed)
var _turn := 0.0                                  ## w135-polish: the eye's turn rate (rad/s, smoothed) ...
var _turn_peak := 0.0                             ## ... and its recent peak (a slalom keeps it)
var _set_fan := 0.0                               ## the fan the last refill was given (rad)
var _job_t0 := 0
var lag_s := 0.15                                 ## w134-world: the smoothed time from a refill's start to its buffers on screen (s): the stream-ahead reaches this far
var lag_max := 0.0
var lag_max_parts := {}                           ## w147 (tests, diagnosis): the slowest refill: wall s, game s (physics ticks), its thread work (ms)
var _job_pf0 := 0
var _job_cells := 0                               ## worker side: cells the running refill made itself
var _holding := false
var dbg_job: Array = []                           ## (tests) [centre, ahead, fan] of the refill running / of the buffers on screen
var dbg_applied: Array = []
static var test_hold := 0.0                       ## w135-polish (tests only): a refill runs at once on the main thread and its buffers wait this long (GAME seconds) from its start before they go on screen: the refill lag of a loaded phone, the same on any machine
var job_ms := 0.0                                 ## w134-world: the last refill's own work on its thread (ms)
var _stats := {"instances": 0, "tris": 0, "cells": 0, "jobs": 0, "colliders": 0}


static func attach(parent: Node) -> VegetationWorld:
	var w := VegetationWorld.new()
	w.name = "Vegetation"
	parent.add_child(w)
	return w


func _ready() -> void:
	instance = self
	_tier = TIERS[quality]
	set_process(true)


## Loads the kit (meshes, the foliage and bark textures), builds the collider pool and starts the wind: called when the hero leaves the middle of the city, by `settle` and by tests.
func wake() -> void:
	if awake:
		return
	awake = true
	if not VegKit.available():
		enabled = false
		return
	VegScatter.warm()
	LandClimate.ensure()
	_land = LandKit.available()
	LandClimate.attach(self)
	set_quality(quality)


func _exit_tree() -> void:
	if instance == self:
		instance = null
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _thread != null:
		_mutex.lock()
		_quit = true
		_mutex.unlock()
		_sem.post()
		_thread.wait_to_finish()
		_thread = null


func _busy_now() -> bool:
	_mutex.lock()
	var b := _busy
	_mutex.unlock()
	return b


func _wait_idle() -> void:
	while _thread != null and _busy_now():
		OS.delay_usec(300)
	_halt_warm()


## w147: THE CELLS ARE MADE AHEAD OF THE REFILLS. A refill's own work is 20 to 50 ms when it finds its cells in the cache, but every cell it meets for the first time is
## scattered inside it (VegScatter.cell: terrain heights and noise for every plant): the refill that enters new land (a start from rest, a bend, a climb) took 0.7 to 1.3 s
## on a quiet machine and 1.6 to 2.0 s on a loaded one, all of it its own thread work (lag_max_parts: wall 1.28 s = thread 1.278 s), and the plants it brought were
## already inside their bands: they popped (tests/test_popin_forest_w134.gd and _b, flaky since wave 137: 13 to 40 pops driving, only when that one refill was slow).
## The worker now goes on after a refill: it scatters the cells a little further along the way and to the sides (WARM_AHEAD, WARM_SIDE), nearest first, one cell at a
## time, and drops the pass the moment a refill is asked for. The next refill finds its cells made. Nothing is drawn sooner and no buffer changes: the cache is the same
## cells, made earlier. `W147V_OLD=1`: no warm pass (a refill makes its own cells).
const WARM_AHEAD := 96.0
const WARM_SIDE := 40.0
const WARM_FORGET := 1200.0                        ## past every layer radius, air reach and look-ahead of a refill
static var warm_on := OS.get_environment("W147V_OLD") != "1"
var cells_warmed := 0                             ## cells made by warm passes
var cells_in_jobs := 0                            ## cells a refill had to make itself (the slow kind)
var job_cells_last := 0                           ## ... in the last refill
var _warm_job: Array = []                         ## worker side: [centre, ahead, radii of the layers] of the last refill
var _warm_ok := false                             ## (under _mutex) the worker may warm: false while the main thread works on the cells itself
var _warming := false                             ## (under _mutex) a warm pass is running
var _warm_face := Vector2.ZERO                    ## (under _mutex) the way the car / hero faces: at rest the warm pass reaches that way (where a start goes)


## The main thread is about to touch the worker's cells (settle, a refill on this thread): the warm pass stops and stays off until the next threaded refill.
func _halt_warm() -> void:
	if _thread == null:
		return
	_mutex.lock()
	_warm_ok = false
	var w := _warming
	_mutex.unlock()
	while w:
		OS.delay_usec(200)
		_mutex.lock()
		w = _warming
		_mutex.unlock()


## (tests) no warm pass is running or due.
func warm_idle() -> bool:
	_mutex.lock()
	var idle := not _warming and not _busy
	_mutex.unlock()
	return idle


## Scatters the cells the next refills will want (see above). `limit` < 0: until done or until a refill is asked for (the worker); else at most `limit` cells (tests, on
## the calling thread). Returns the cells made.
func _warm_pass(limit: int) -> int:
	if not warm_on or _warm_job.size() != 3:
		return 0
	var c: Vector2 = _warm_job[0]
	var ahead: Vector2 = _warm_job[1]
	var radii: Array = _warm_job[2]
	if ahead.length() <= 0.5:
		# at rest: the start prefetch of the first refill reaches up to 110 m the way the car faces (178 cells were made inside that one refill, 1.4 to 2.0 s)
		_mutex.lock()
		ahead = _warm_face * WARM_AHEAD
		_mutex.unlock()
	var c2 := c + (ahead.normalized() * (ahead.length() + WARM_AHEAD) if ahead.length() > 0.5 else Vector2.ZERO)
	var cs := VegScatter.CELL
	# The warm pass drops only the cells of ANOTHER place (a teleport, a long drive: farther than WARM_FORGET), never the neighbourhood: it evicted by the layer radii at
	# first, which do not know the air reach or the fan of the refill in flight, and the next refill scattered them again (263 cells inside one refill, 2.9 s: 163 plants
	# popped). So a session's tour of far places keeps no memory (tests/test_w147_memory_tour.gd) and nothing a refill can want is lost.
	var drop: Array = []
	for key in _cells.keys():
		var mid := Vector2((float(((int(key) >> 20) & 0xfffff) - 4096) + 0.5) * cs, (float((int(key) & 0xfffff) - 4096) + 0.5) * cs)
		if mid.distance_to(c) > WARM_FORGET:
			drop.append(key)
	for key in drop:
		_cells.erase(key)
	var todo: Array = []
	for layer in VegScatter.LAYERS:
		var radius := float(radii[layer]) + SLACK + WARM_SIDE
		var lo := Vector2(minf(c.x, c2.x) - radius, minf(c.y, c2.y) - radius)
		var hi := Vector2(maxf(c.x, c2.x) + radius, maxf(c.y, c2.y) + radius)
		for cj in range(int(floor(lo.y / cs)), int(floor(hi.y / cs)) + 1):
			for ci in range(int(floor(lo.x / cs)), int(floor(hi.x / cs)) + 1):
				var md := _seg_dist(Vector2((float(ci) + 0.5) * cs, (float(cj) + 0.5) * cs), c, c2)
				if md > radius + cs * 0.75 or _cells.has(_ckey(layer, ci, cj)):
					continue
				todo.append([_warm_need(Vector2((float(ci) + 0.5) * cs, (float(cj) + 0.5) * cs), c, c2, float(radii[layer]) + SLACK + cs * 0.75), layer, ci, cj])
	todo.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))       # the cells a refill reaches first
	var made := 0
	for t: Array in todo:
		if limit >= 0 and made >= limit:
			break
		if limit < 0:
			_mutex.lock()
			var stop := _quit or not _warm_ok or not _req.is_empty()
			_mutex.unlock()
			if stop:
				break
		_cells[_ckey(int(t[1]), int(t[2]), int(t[3]))] = VegScatter.cell(int(t[1]), int(t[2]), int(t[3]))
		made += 1
	cells_warmed += made
	return made


## How soon a refill wants a cell (metres of travel): the shortest way along c..c2 to a point whose circle of radius `r` holds the cell's middle; a cell outside every
## circle (the side margin, wanted by a turn) counts its gap twice. The first order was the distance to the line itself: the cells of the middle of the way 100 m on
## were made before the rim cells of the next 10 m, and the refill of a start from rest still made 142 to 190 cells itself (w147 checker).
static func _warm_need(mid: Vector2, c: Vector2, c2: Vector2, r: float) -> float:
	var l := c.distance_to(c2)
	var best := INF
	var s := 0.0
	while true:
		var q := c.lerp(c2, s / l) if l > 0.01 else c
		best = minf(best, s + 2.0 * maxf(0.0, mid.distance_to(q) - r))
		if s >= l or best <= s:
			return best
		s = minf(s + 8.0, l)
	return best


func _thread_loop() -> void:
	while true:
		_sem.wait()
		_mutex.lock()
		var q := _quit
		var a := _req
		_req = []
		_mutex.unlock()
		if q:
			return
		if a.size() == 4:
			_job(float(a[0]), float(a[1]), a[2], a[3])
		_mutex.lock()
		_busy = false
		var warm := warm_on and _warm_ok and not _warm_job.is_empty()
		_warming = warm
		_mutex.unlock()
		if warm:
			_warm_pass(-1)
			_mutex.lock()
			_warming = false
			_mutex.unlock()


func set_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	_tier = TIERS[quality]
	if not awake:
		return                                                                 # asleep: only the tier is remembered
	LandKit.set_quality(quality)
	var im := LandKit.material_for("imp") if _land else null
	if im != null:                                                             # w134-world: the kept far trees grow smoothly on the GPU (0 = the old CPU scale)
		im.set_shader_parameter(&"grow", 0.0 if OLD_W134 else float(_tier["imp_grow"]) - 1.0)
		im.set_shader_parameter(&"grow_at", float(_tier["r1"]))
		im.set_shader_parameter(&"grow_keep", float(_tier["imp_keep"]))
		im.set_shader_parameter(&"air_k", 0.0 if OLD_W134 else float(AIR_K[quality]))
		im.set_shader_parameter(&"air_max", float(AIR_MAX[quality]))
		im.set_shader_parameter(&"top_on", 0.0 if OLD_W134 else 1.0)
	_ensure_pool(int(_tier["blockers"]))
	_pending_force = true


func _focus_point() -> Vector3:
	var p := Game.player as Node3D
	if is_instance_valid(p):
		return p.global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	return cam.global_position if cam != null else Vector3.INF


func _process(delta: float) -> void:
	if not enabled:
		return
	if not awake:
		var f0 := _focus_point()
		if f0.is_finite() and maxf(absf(f0.x), absf(f0.z)) > WAKE_EDGE:
			wake()
		elif Landscape.early and Game.is_playing():                        # w148: after a while of play in the city too (Landscape.WAKE_AFTER says why), some seconds before the landscape's own steps
			_played += delta
			if _played > Landscape.WAKE_AFTER - 10.0:
				wake()
		return
	_t += delta
	_publish_eye(delta)
	_poll()
	if _task >= 0 or _t < MIN_INTERVAL or (_thread != null and _busy_now()) or _holding:
		return
	var f := _focus_point()
	if not f.is_finite():
		return
	focus = f
	var c := Vector2(f.x, f.z)
	var stale := not OLD_W134 and ((_ahead() - _set_ahead).length() > 3.0 or absf(_fan() - _set_fan) > 0.25)         # w134-world: the hero sped up or turned: the buffers' stretch ahead no longer fits (a start from rest)
	var lift_off := not OLD_W134 and not AIR_GATE_OLD and not _job_air and _alt_soon() > AIR_GATE         # w136-ci: leaving the ground: the buffers have no air reach yet
	if not _pending_force and not stale and not lift_off and c.distance_to(_center) < (MOVE_TRIGGER if OLD_W134 else MOVE_TRIGGER_W134) and (OLD_W134 or absf(eye_alt - _job_alt) < AIR_MARGIN * 0.5):
		return
	var reach := float(_tier["r2"]) + 60.0 + (minf(eye_alt * float(AIR_K[quality]), float(AIR_MAX[quality])) if not OLD_W134 else 0.0)
	# w134-world: "deep inside" is measured INTO the city (the old test, city_distance > reach, is the distance OUTSIDE it: after a teleport from the city to a far forest
	# nothing was drawn there until the tier changed)
	var deep := (TerrainHeight.CITY_HALF - maxf(absf(f.x), absf(f.z)) > reach) if not OLD_W134 else (TerrainHeight.city_distance(f.x, f.z) > reach)
	if deep and _stats["instances"] == 0 and not _pending_force:
		return                                                             # deep inside the city: nothing to draw, nothing to compute
	_start(c)


## The tier's numbers for a refill plus the eye's state now: speed (the LOD cross-fades widen with it, never shorter than SWAP_S) and the impostors' reach from the air.
func _job_tier() -> Dictionary:
	var td := _tier.duplicate()
	td["spd"] = _vel.length()
	td["alt"] = eye_alt if not OLD_W134 else 0.0
	td["alt_slack"] = 2.0 + absf(_vy) * maxf(LOOK_S, 2.0 * lag_s + 0.3)         # a dive before the next refill lands
	td["fan"] = _fan()
	td["fan_low"] = _fan(true)
	_set_fan = td["fan"]
	var up := (_alt_soon() > AIR_GATE) if not AIR_GATE_OLD else (eye_alt > AIR_GATE)
	td["air"] = minf((eye_alt + AIR_MARGIN) * float(AIR_K[quality]), float(AIR_MAX[quality])) if up and not OLD_W134 else 0.0
	_job_air = float(td["air"]) > 0.0
	_job_alt = eye_alt
	return td


## w136-ci: a refill made on the ground (eye under AIR_GATE m) gives the kept impostors no air reach, but their shader pushes them out by alt x AIR_K the moment the eye rises,
## and the next refill came only after a 20 m climb: on every take-off the far trees at r2 + 5..10 m dissolved in from nothing (test_popin_forest_w134_b "flying low": 2-3
## impostors at 248 m in the first 0.2 s, the same trees on both CI attempts of run 46948295741). The gate now looks at the height the eye will have when the refill lands
## (its climb rate over two refill lags), and a climb past it starts a refill at once. On the ground (no climb) nothing changes, so no extra pieces there.
## `W136V_OLD=1` = the wave 134 gate (the eye's height now, retriggered by a 20 m change only).
const AIR_GATE := 2.0
static var AIR_GATE_OLD := OS.get_environment("W136V_OLD") == "1"
var _job_air := false


func _alt_soon() -> float:
	return eye_alt + maxf(_vy, 0.0) * (2.0 * lag_s + 0.3)


## w147: ENTER moved the hero 3 m into the seat in one frame: read as 180 m/s, the refill of the start then reached 76 m SIDEWAYS and made 175 cells nobody drove to (1.9 s, while the
## car pulled away down the road and its plants popped). One frame that asks for SEAT_V more than the eye's speed is a place, not a speed; on the ground only, and never two within
## SEAT_PAUSE, so a truly fast eye is still followed.
const SEAT_V := 60.0
const SEAT_PAUSE := 0.25
var _seat_t := 0.0


## w134-world: the live eye for the shaders (every frame) and its smoothed ground speed (a teleport resets it).
func _publish_eye(delta: float) -> void:
	var f := _focus_point()
	if not f.is_finite():
		return
	if _last_eye.is_finite() and delta > 0.0:
		var step := Vector2(f.x - _last_eye.x, f.z - _last_eye.z)
		if step.length() > 40.0:
			_vel = Vector2.ZERO
			_vy = 0.0
			_acc = Vector2.ZERO
			_turn = 0.0
			_turn_peak = 0.0
		elif warm_on and _on_ground() and _seat_t <= 0.0 and step.length() > (_vel.length() + SEAT_V) * delta:
			_seat_t = SEAT_PAUSE                                                   # w147: set down a few metres off in one frame (ENTER seats him, EXIT puts him beside the car): not motion
		else:
			var v_old := _vel
			_vel = _vel.lerp(step / delta, clampf(delta * 10.0, 0.0, 1.0))
			_acc = _acc.lerp((_vel - v_old) / delta, clampf(delta * 5.0, 0.0, 1.0))
			var w := v_old.angle_to(_vel) / delta if v_old.length() > 3.0 and _vel.length() > 3.0 else 0.0
			_turn = lerpf(_turn, w, clampf(delta * 6.0, 0.0, 1.0))
			_turn_peak = maxf(absf(_turn), _turn_peak - delta * 0.4)
			_vy = lerpf(_vy, (f.y - _last_eye.y) / delta, clampf(delta * 10.0, 0.0, 1.0))
	_seat_t = maxf(0.0, _seat_t - delta)
	var jumped := not _last_eye.is_finite() or Vector2(f.x - _last_eye.x, f.z - _last_eye.z).length() > 40.0
	_last_eye = f
	eye = f
	var raw_alt := maxf(f.y - maxf(TerrainHeight.height_at(f.x, f.z), 0.0), 0.0)
	eye_alt = raw_alt if jumped else lerpf(eye_alt, raw_alt, clampf(delta * 3.0, 0.0, 1.0))     # eased: a bridge's end or a cliff edge under the hero must not snap the bands
	RenderingServer.global_shader_parameter_set(&"veg_eye", Vector4(f.x, f.y, f.z, 0.0 if OLD_W134 else 1.0 + eye_alt))


## How far ahead the next refill reaches: the travel until its buffers are replaced (two refill lags, LOOK_S at least): a refill waits behind the terrain's jobs on the worker threads.
func _ahead() -> Vector2:
	var tt := maxf(LOOK_S, 2.0 * lag_s + 0.3)
	var a := _vel * tt
	if not OLD_W135 and _on_ground():                                           # w135-polish: a car pulling away from rest is where its acceleration takes it, not where its speed of now does
		var spd := _vel.length()
		var dirn := _vel.normalized() if spd > 0.5 else _facing()
		var along := _acc.dot(dirn)
		var ts := tt
		if spd < START_V:                                                        # at rest or pulling away: PREFETCH at least the stretch a start covers, along the way it faces / moves
			along = maxf(along, START_ACC_CAR if _in_vehicle() else START_ACC_FOOT)
			if not START_OLD and _in_vehicle():                                 # a car only: on foot the start is slow and short (and the MED forest triangle budget of test_outskirts_sites has no room)
				ts = maxf(tt, START_T)                                           # w136-ci: the refill a start sets off is the slow one (see START_T)
		if along > 0.5 and dirn != Vector2.ZERO:
			a += dirn * 0.5 * minf(along, ACC_MAX) * ts * ts
	return a.limit_length(LOOK_MAX)


## w136-ci: the start prefetch was sized by the refill lag of the hero standing still (0.05-0.3 s, so LOOK_S = 2 s: 12 m for a car), but the refill a start sets off is the
## slowest of all (new cells all along the way: 1.6 s on the CI runner): the car pulled out of the prefetched stretch before it landed and shrubs and grass 20-45 m ahead
## dissolved in from nothing (test_popin_forest_w134_b "driving", the same fern on both CI attempts of run 46948295741). At rest the prefetch now covers a START_T s start
## (19 m) when the hero is in a vehicle. A fixed time, not the measured lag: a lag-sized prefetch makes a bigger refill, a longer lag and so on (tried: 3-4 s refills).
## On the move nothing changes. `W136V_OLD=1` = off.
const START_T := 2.5
static var START_OLD := OS.get_environment("W136V_OLD") == "1"


## The clock refills are timed by (microseconds): the wall clock, or game time while a test holds refills back (test_hold).
func _now_us() -> int:
	if test_hold > 0.0:
		return 1 + int(float(Engine.get_physics_frames()) * 1.0e6 / float(Engine.physics_ticks_per_second))
	return Time.get_ticks_usec()


## w135-integrator: the start prefetch and the turn fan are for the ground (a car, the hero on foot): in the air they doubled the pieces a refill handles (MED low flight 6k -> 12k)
## and under a loaded CPU the refill lagged 2-3 s and whole trees popped (test_popin_forest_w134_b flying low: 194-234 pops in the suite). `W135F_OLD=1` = the w135-polish fan as it came (in the air too, unbounded, every piece).
static var AIR_FAN_OLD := OS.get_environment("W135F_OLD") == "1"
const GROUND_ALT := 4.0


func _on_ground() -> bool:
	return AIR_FAN_OLD or eye_alt < GROUND_ALT


func _in_vehicle() -> bool:
	var p := Game.player as Player
	return p != null and is_instance_valid(p.vehicle)


## The way the car (or the hero on foot) faces, on the ground (zero when unknown).
func _facing() -> Vector2:
	var p := Game.player as Player
	if p == null:
		return Vector2.ZERO
	if is_instance_valid(p.vehicle):
		var z := (p.vehicle as Node3D).global_transform.basis.z
		return Vector2(-z.x, -z.z).normalized()
	return Vector2(-sin(p.yaw), -cos(p.yaw))


## w135-polish: the half angle (rad) of the fan the next refill covers ahead: the turn the eye makes before it lands, FAN_K of it each way.
## `low`: the fan of the low layers (grass, shrubs: light pieces), which a fast eye always gets at least FAN_MIN of (a turn may start any moment before the refill lands).
func _fan(low := false) -> float:
	if OLD_W135 or _vel.length() < 3.0 or not _on_ground():
		return 0.0
	var f := minf(_turn_peak * maxf(LOOK_S, 2.0 * lag_s + 0.3) * FAN_K, FAN_MAX)
	if low and _vel.length() > FAN_MIN_V:
		f = maxf(f, FAN_MIN)
	return f if f > 0.08 else 0.0


func _start(c: Vector2) -> void:
	_t = 0.0
	_center = c
	_pending_force = false
	var ah := _ahead()
	_set_ahead = ah
	var td := _job_tier()
	_job_t0 = _now_us()
	_job_pf0 = Engine.get_physics_frames()
	dbg_job = [c, ah, td.get("fan", 0.0)]
	if _threaded and not OLD_W134 and test_hold <= 0.0:
		if _thread == null:
			_sem = Semaphore.new()
			_thread = Thread.new()
			_thread.start(_thread_loop)
		_mutex.lock()
		_req = [c.x, c.y, td, ah]
		_busy = true
		_warm_ok = true
		_warm_face = _facing()
		_mutex.unlock()
		_sem.post()
	elif _threaded and test_hold <= 0.0:
		_task = WorkerThreadPool.add_task(_job.bind(c.x, c.y, _tier.duplicate(), ah), false, "vegetation")
	else:
		_halt_warm()
		_job(c.x, c.y, td if not OLD_W134 else _tier.duplicate(), ah)
		_poll()


func _poll() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_mutex.lock()
	_holding = not _busy and test_hold > 0.0 and _job_t0 > 0 and not _result.is_empty() and _now_us() >= _job_t0 and float(_now_us() - _job_t0) * 1.0e-6 < test_hold     # w135-polish: a test holds a refill back (a phone's slow refill)
	if _busy or _holding:
		_mutex.unlock()
		return
	var res := _result
	_result = {}
	_mutex.unlock()
	if not res.is_empty():
		_apply(res)
		dbg_applied = dbg_job
		if _job_t0 > 0:
			var lag := float(_now_us() - _job_t0) * 1.0e-6
			if lag > lag_max:                                                    # w147 (diagnosis only): what the slowest refill was made of
				lag_max_parts = {"wall_s": lag, "game_s": float(Engine.get_physics_frames() - _job_pf0) / float(Engine.physics_ticks_per_second), "thread_ms": job_ms,
					"ticks": Engine.get_physics_frames() - _job_pf0, "cells_made_in_it": int(res.get("new_cells", 0))}
			lag_max = maxf(lag_max, lag)
			lag_s = maxf(lag, lerpf(lag_s, lag, 0.08))                         # follows a slow refill at once, forgets it slowly
			_job_t0 = 0


## Build everything around `p` right now (tests, teleports): same code as the worker, on this thread, waiting for a running job first.
func settle(p: Vector3) -> void:
	wake()
	if not enabled:
		return
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_wait_idle()
	_mutex.lock()
	_result = {}
	_mutex.unlock()
	_job_t0 = 0
	focus = p
	eye = p
	_last_eye = p
	_vel = Vector2.ZERO
	_set_ahead = Vector2.ZERO
	eye_alt = maxf(p.y - maxf(TerrainHeight.height_at(p.x, p.z), 0.0), 0.0)
	RenderingServer.global_shader_parameter_set(&"veg_eye", Vector4(p.x, p.y, p.z, 0.0 if OLD_W134 else 1.0 + eye_alt))
	_center = Vector2(p.x, p.z)
	_pending_force = false
	_job(p.x, p.z, _job_tier())
	_poll()
	# w147: the land round the place the hero was set down at is warmed too (the worker is idle here): the first refill of a start from that place, the slowest of
	# all (146 to 186 cells made inside it, 1.6 to 2.0 s: the driving part of the forest pop-in tests), finds its cells made
	if warm_on and _threaded and not OLD_W134 and test_hold <= 0.0:
		if _thread == null:
			_sem = Semaphore.new()
			_thread = Thread.new()
			_thread.start(_thread_loop)
		_mutex.lock()
		_warm_ok = true
		_warm_face = _facing()
		_mutex.unlock()
		_sem.post()


# --- the worker -------------------------------------------------------------------------------------------------------------------------------

static func _ckey(layer: int, ci: int, cj: int) -> int:
	return (layer << 40) | ((ci + 4096) << 20) | (cj + 4096)


func _cell_list(layer: int, c: Vector2, radius: float, c2 := Vector2.INF, fan: Array = []) -> Array:
	var out: Array = []
	var cs := VegScatter.CELL
	var two := c2.is_finite()                                                    # w134-world: the circle round the look-ahead point too (the stretch the hero heads into)
	var lo := c - Vector2(radius, radius)
	var hi := c + Vector2(radius, radius)
	if two:
		lo = Vector2(minf(lo.x, c2.x - radius), minf(lo.y, c2.y - radius))
		hi = Vector2(maxf(hi.x, c2.x + radius), maxf(hi.y, c2.y + radius))
	for f: Vector2 in fan:                                                       # w135-polish: the fan's edge stretches (a turning eye)
		lo = Vector2(minf(lo.x, f.x - radius), minf(lo.y, f.y - radius))
		hi = Vector2(maxf(hi.x, f.x + radius), maxf(hi.y, f.y + radius))
	var i0 := int(floor(lo.x / cs))
	var i1 := int(floor(hi.x / cs))
	var j0 := int(floor(lo.y / cs))
	var j1 := int(floor(hi.y / cs))
	for cj in range(j0, j1 + 1):
		for ci in range(i0, i1 + 1):
			var mx := (float(ci) + 0.5) * cs
			var mz := (float(cj) + 0.5) * cs
			var md := Vector2(mx, mz).distance_to(c)
			if two:
				md = _seg_dist(Vector2(mx, mz), c, c2)
			for f: Vector2 in fan:
				md = minf(md, _seg_dist(Vector2(mx, mz), c, f))
			if md > radius + cs * 0.75:
				continue
			var key := _ckey(layer, ci, cj)
			var arr: PackedFloat32Array
			if _cells.has(key):
				arr = _cells[key]
			else:
				arr = VegScatter.cell(layer, ci, cj)
				_cells[key] = arr
				_job_cells += 1
			if not arr.is_empty():
				out.append(arr)
	return out


func _slot_name(species: int, variant: int, lod: int, variants: int) -> String:
	if _land:
		match species:
			VegScatter.GRASS:
				return "g_grass1" if variant != 1 else "g_grass2"
			VegScatter.TUFT:
				return "g_dry" if variant != 2 else "g_tall"
			VegScatter.FLOWER:
				return ["g_daisy", "g_poppy", "g_lav", "g_clover"][variant % 4]
			VegScatter.FERN:
				return "g_fern1" if variant != 1 else "g_fern2"
			VegScatter.BUSH:
				return "g_bush1" if variant != 1 else "g_bush2"
			VegScatter.REED:
				return "g_reed"
	match species:
		VegScatter.PINE:
			return "pine_l%d" % lod if lod > 0 else ("pine_b" if (variant > 0 and variants > 1) else "pine_a")
		VegScatter.BROAD:
			return "broad_l%d" % lod if lod > 0 else ("broad_b" if (variant > 0 and variants > 1) else "broad_a")
		VegScatter.DEAD:
			return "dead_b" if (variant > 0 and variants > 1) else "dead_a"
		VegScatter.BUSH:
			return "bush"
		VegScatter.FERN:
			return "fern"
		VegScatter.GRASS, VegScatter.REED:
			return "grass"
		VegScatter.TUFT, VegScatter.FLOWER:
			return "tuft"
		VegScatter.FIR, VegScatter.POPLAR:
			return "pine_l%d" % lod if lod > 0 else "pine_a"
		VegScatter.BIRCH, VegScatter.PALM, VegScatter.ALIEN, VegScatter.ACACIA:
			return "broad_l%d" % lod if lod > 0 else "broad_a"
	return ["rock_a", "rock_b", "rock_c"][variant % 3]


func _job(cx: float, cz: float, tier: Dictionary, ahead := Vector2.ZERO) -> void:
	if not OLD_W134 and _land:
		_job_w134(cx, cz, tier, ahead)
		return
	var c := Vector2(cx, cz)
	var out := {}                                                           # slot -> PackedFloat32Array (16 floats per instance)
	var near: Array = []
	var giants: Array = []
	var r0: float = tier["r0"]
	var r1: float = tier["r1"]
	var r2: float = tier["r2"]
	var variants: int = tier["variants"]
	var lite: bool = tier["lite"]
	var imp_keep: float = tier["imp_keep"]
	var imp_grow: float = tier["imp_grow"]
	var land := _land
	var radii := [r2 + 20.0, float(tier["shrub"]) + 10.0, float(tier["grass"]) + 10.0, maxf(float(tier["rock"]), 420.0), r2 + 20.0, float(tier["grass"]) * 1.4 + 10.0, float(tier["grass"]) * 4.6 + 10.0]
	for layer in VegScatter.LAYERS:
		for arr: PackedFloat32Array in _cell_list(layer, c, float(radii[layer])):
			var n := arr.size() / VegScatter.STRIDE
			for k in n:
				var o := k * VegScatter.STRIDE
				var x := arr[o]
				var z := arr[o + 2]
				var d := Vector2(x - cx, z - cz).length()
				var sp := int(arr[o + 5])
				var sc := arr[o + 4]
				var rnd := arr[o + 6]
				var variant := int(arr[o + 7])
				var lod := 0
				var g := 0.0                                                # dissolve: + fading out, - fading in
				var g2 := 0.0                                               # the second LOD present in a crossfade band
				var lod2 := -1
				if land and (sp == VegScatter.DRIFT or sp == VegScatter.PEBBLE):                  # the shore: pebbles near, logs of driftwood a bit farther
					var lims: float = float(tier["grass"]) * (4.6 if sp == VegScatter.DRIFT else 2.0)
					if d > lims:
						continue
					var gsh := maxf(0.0, (d - lims * 0.8) / (lims * 0.2))
					if sp == VegScatter.DRIFT:
						_put(out, "drift_%s_%s" % ["a" if variant == 0 else "b", "1" if d > 30.0 else "0"], x, arr[o + 1], z, arr[o + 3], sc, rnd, gsh)
					else:
						var pl := 9 if rnd < 0.5 else (10 if rnd < 0.8 else 4)                      # scree grey, dark sea-worn stones, a few pale ones (never the beach layer: they melted into the sand)
						_put(out, "pebble_%s_0" % ["a" if variant == 0 else "c"], x, arr[o + 1], z, arr[o + 3], sc, rnd, gsh, -1.0, -1.0, float(pl), 1.0)
					continue
				if land and sp == VegScatter.LOG:                                                 # a fallen trunk of the forest floor
					var lim_l: float = float(tier["shrub"])
					if d > lim_l:
						continue
					_put(out, "log_%s_%s" % ["a" if variant == 0 else "b", "1" if d > 36.0 else "0"], x, arr[o + 1], z, arr[o + 3], sc, rnd, maxf(0.0, (d - lim_l * 0.8) / (lim_l * 0.2)))
					continue
				var is_tree := land and TREE_NAMES.has(sp)
				if is_tree or sp == VegScatter.PINE or sp == VegScatter.BROAD:
					if d <= r0 * (1.0 - FADE):
						lod = 0
					elif d <= r0:
						lod = 0
						g = (d - r0 * (1.0 - FADE)) / (r0 * FADE)
						lod2 = 1
						g2 = -g
					elif d <= r1 * (1.0 - FADE):
						lod = 1
					elif d <= r1:
						lod = 1
						g = (d - r1 * (1.0 - FADE)) / (r1 * FADE)
						lod2 = 2
						g2 = -g
					elif d <= r2 * (1.0 - FADE):
						lod = 2
					elif d <= r2:
						lod = 2
						g = (d - r2 * (1.0 - FADE)) / (r2 * FADE)
					else:
						continue
				elif sp == VegScatter.DEAD or sp == VegScatter.FIR or sp == VegScatter.BIRCH or sp == VegScatter.PALM or sp == VegScatter.ALIEN or sp == VegScatter.POPLAR or sp == VegScatter.ACACIA:
					var limd := r1 * 0.9
					if d > limd:
						continue
					g = maxf(0.0, (d - limd * 0.85) / (limd * 0.15))
				elif sp == VegScatter.BUSH or sp == VegScatter.FERN:
					var lim2: float = tier["shrub"]
					if d > lim2:
						continue
					g = maxf(0.0, (d - lim2 * 0.8) / (lim2 * 0.2))
				elif sp == VegScatter.GRASS or sp == VegScatter.TUFT or sp == VegScatter.FLOWER or sp == VegScatter.REED:
					var lim3: float = tier["grass"] * (1.4 if sp == VegScatter.REED else 1.0)
					if d > lim3:
						continue
					g = maxf(0.0, (d - lim3 * 0.7) / (lim3 * 0.3))
				else:
					var lim4: float = tier["rock"] if sc < 2.4 else float(tier["rock"]) * 2.4
					if d > lim4:
						continue
					g = maxf(0.0, (d - lim4 * 0.85) / (lim4 * 0.15))
				if is_tree:
					var nm: String = TREE_NAMES[sp]
					if lod == 2:
						if rnd > imp_keep:
							continue
						sc *= imp_grow
					_put_tree(out, nm, lod, lite, x, arr[o + 1], z, arr[o + 3], sc, rnd, g)
					if variant == VegScatter.GIANT and d < 260.0:
						var gh := LandKit.height(nm) * sc
						giants.append({"pos": Vector3(x, arr[o + 1] + gh * 0.92, z), "base": Vector3(x, arr[o + 1], z), "height": gh, "radius": LandKit.trunk_radius(nm) * sc, "name": "ANCIENT " + nm.to_upper()})
					if lod2 == 1 or (lod2 == 2 and rnd <= imp_keep):
						_put_tree(out, nm, lod2, lite, x, arr[o + 1], z, arr[o + 3], sc * (imp_grow if lod2 == 2 else 1.0), rnd, g2)
					if d < BLOCK_RADIUS:
						var rad := LandKit.trunk_radius(nm) * sc * 0.9 + 0.12
						near.append([d, x, arr[o + 1], z, clampf(rad, 0.3, 1.8), 7.0 if variant != VegScatter.GIANT else 16.0])
					continue
				if land and sp == VegScatter.ROCK:
					var shape: String = ["a", "b", "c", "d"][int(rnd * 4.0) % 4]
					var lod_d := 34.0 * sqrt(maxf(sc, 1.0))
					var rlayer := 4
					var dwq := TerrainBase.desert_weight(x, z)
					if dwq > 0.4 or rnd > 0.84:
						rlayer = 8 if rnd < 0.9 else 9
					elif arr[o + 1] > 120.0 or rnd < 0.2:
						rlayer = 10
					elif rnd > 0.7:
						rlayer = 4
					_put(out, "rock_%s%s" % [shape, "_1" if d > lod_d else ""], x, arr[o + 1], z, arr[o + 3], sc, rnd, g, -1.0, -1.0, float(rlayer))
					if d < BLOCK_RADIUS and sc > 0.9:
						near.append([d, x, arr[o + 1], z, clampf(1.15 * sc, 0.3, 4.5), 1.6 * sc])
					continue
				if lod == 2:                                                    # old pieces (without the landscape kit): the far LOD draws about half of the trees, a third bigger
					if rnd > FAR_KEEP:
						continue
					sc *= FAR_GROW
				_put(out, _slot_name(sp, variant, lod, variants), x, arr[o + 1], z, arr[o + 3], sc, rnd, g)
				if lod2 == 1 or (lod2 == 2 and rnd <= FAR_KEEP):
					_put(out, _slot_name(sp, variant, lod2, variants), x, arr[o + 1], z, arr[o + 3], sc * (FAR_GROW if lod2 == 2 else 1.0), rnd, g2)
				if d < BLOCK_RADIUS and (sp == VegScatter.PINE or sp == VegScatter.BROAD or sp == VegScatter.DEAD or (sp == VegScatter.ROCK and sc > 0.9)):
					var rad2 := 0.3 * sc if sp != VegScatter.ROCK else 1.15 * sc
					near.append([d, x, arr[o + 1], z, clampf(rad2, 0.3, 4.5), 7.0 if sp != VegScatter.ROCK else 1.6 * sc])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if near.size() > int(tier["blockers"]):
		near.resize(int(tier["blockers"]))
	# forget the cells that are far away now
	if _cells.size() > 4200:
		var drop: Array = []
		for key in _cells.keys():
			var layer2 := int(key) >> 40
			var ci := ((int(key) >> 20) & 0xfffff) - 4096
			var cj := (int(key) & 0xfffff) - 4096
			var mid := Vector2((float(ci) + 0.5) * VegScatter.CELL, (float(cj) + 0.5) * VegScatter.CELL)
			if mid.distance_to(c) > float(radii[layer2]) * 1.6:
				drop.append(key)
		for key in drop:
			_cells.erase(key)
	_mutex.lock()
	_result = {"slots": out, "near": near, "cells": _cells.size(), "giants": giants}
	_mutex.unlock()


# --- w134-world: the refill with live dissolve bands ------------------------------------------------------------------------------------------

## w135-polish: the ends of the fan's stretches (the capsule's own end c + ahead is not among them), none for a fan of 0.
static func _fan_points(c: Vector2, ahead: Vector2, a: float) -> Array:
	if a <= 0.0 or ahead.length() <= 1.0:
		return []
	return [c + ahead.rotated(a), c + ahead.rotated(-a), c + ahead.rotated(a * 0.5), c + ahead.rotated(-a * 0.5)]


## w135-integrator: distance from a point (dx, dz from the centre, r = its length) to the sector of half angle `a` round the direction `ang`, radius `l` (the fan as a whole).
static func _sector_dist(dx: float, dz: float, r: float, ang: float, a: float, l: float) -> float:
	if r < 0.001:
		return 0.0
	var phi := absf(wrapf(atan2(dz, dx) - ang, -PI, PI))
	if phi <= a:
		return maxf(r - l, 0.0)
	var dl := phi - a
	if dl >= PI * 0.5:
		return r
	var cs := cos(dl)
	if r * cs <= l:
		return r * sin(dl)
	return sqrt(maxf(r * r + l * l - 2.0 * r * l * cs, 0.0))


## Distance from q to the segment a-b (the stretch from the refill's centre to its look-ahead point: the capsule a refill covers).
static func _seg_dist(q: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1.0e-6:
		return q.distance_to(a)
	return q.distance_to(a + ab * clampf((q - a).dot(ab) / l2, 0.0, 1.0))


## A fade band for INSTANCE_CUSTOM.g (veg_fade.gdshaderinc): the piece fades OUT (`out` true) or IN over [start, start + length] of the live distance from the eye.
static func band(start: float, length: float, out: bool) -> float:
	var s := floorf(maxf(start, 0.0))
	var l := clampf(length + (maxf(start, 0.0) - s), 0.5, 1000.0)
	var v := 2.0 + s + l / 1024.0
	return v if out else -v


## The share of a piece's pixels drawn for its dissolve codes (INSTANCE_CUSTOM.g, .a) at a live distance `d` (the shader's rule, veg_fade.gdshaderinc; for tests).
static func shown(code: float, d: float, code_in := 0.0, shift := 0.0) -> float:
	var p_in := 1.0
	if absf(code_in) >= 1.5:
		var bi := absf(code_in) - 2.0
		p_in = clampf((d - floorf(bi)) / maxf((bi - floorf(bi)) * 1024.0, 0.5), 0.0, 1.0)
	var a := absf(code)
	if a < 1.5:
		return minf(p_in, 1.0 - code if code > 0.0 else (-code if code < 0.0 else 1.0))
	var b := a - 2.0
	var start := floorf(b)
	var ln := maxf((b - start) * 1024.0, 0.5)
	var t := clampf((d - start - (shift if code > 0.0 else 0.0)) / ln, 0.0, 1.0)
	return clampf(p_in - t, 0.0, 1.0) if code > 0.0 else minf(p_in, t)


## A piece with LOD levels: level k fades out over [edges[k], edges[k] + lens[k]] (INSTANCE_CUSTOM.g) while level k + 1 fades in over the same band (INSTANCE_CUSTOM.a: the exact
## complementary pixels); the last edge is the end of its range. `names` one per level. A level goes into the buffers when the eye can reach it before the next refill (d now,
## d at the look-ahead point, SLACK). `flag` (a pebble) rides in .a of a level without a fade-in.
static func _levels(out: Dictionary, names: Array, edges: Array, lens: Array, _d: float, dmin: float, dmax: float, x: float, y: float, z: float, yaw: float, sc: float, rnd: float, width := -1.0, hgt := -1.0, cell := 0.0, flag := 0.0) -> void:
	var n := names.size()
	for k in n:
		var e: float = edges[k]
		var l: float = lens[k]
		# a sideways step of SLACK m before the next refill: a piece left out shows at most (SLACK - margin) / l of itself when it is put in (a wide band needs no margin);
		# the heavy full-detail level half of it (its next level covers the band meanwhile)
		var margin := maxf(SLACK - 0.4 * l, 0.0) * (1.0 if (k > 0 or n == 1) else 0.5)
		if dmin > e + l + margin:
			continue
		var a := flag
		if k > 0:
			var pe: float = edges[k - 1]
			var pl: float = lens[k - 1]
			if dmax < pe:                                                   # (moving away, dmax is the look-ahead point's distance)
				continue
			a = band(pe, pl, false)
		_put(out, String(names[k]), x, y, z, yaw, sc, rnd, band(e, l, true), width, hgt, cell, a)


func _job_w134(cx: float, cz: float, tier: Dictionary, ahead: Vector2) -> void:
	var us0 := Time.get_ticks_usec()
	_job_cells = 0
	var c := Vector2(cx, cz)
	var cp := c + ahead
	var out := {}
	var near: Array = []
	var giants: Array = []
	var r0: float = tier["r0"]
	var r1: float = tier["r1"]
	var r2: float = tier["r2"]
	var lite: bool = tier["lite"]
	var imp_keep: float = tier["imp_keep"]
	var imp_grow: float = tier["imp_grow"]
	var bmin := maxf(BAND_MIN, float(tier.get("spd", 0.0)) * SWAP_S)
	var w0 := minf(maxf(r0 * FADE, bmin), r0 * 0.6)
	var w1 := minf(maxf(r1 * FADE, bmin), (r1 - r0) * 0.6)
	var w2 := maxf(r2 * FADE, BAND_MIN)
	var grass: float = tier["grass"]
	var shrub: float = tier["shrub"]
	var reach := ahead.length() + SLACK
	var alt: float = tier.get("alt", 0.0)                                     # the eye's height over the ground counts in every distance (veg_dist in the shaders)
	var alt_s: float = tier.get("alt_slack", 0.0)
	var a_lo := maxf(alt - alt_s, 0.0)
	var a_hi := alt + alt_s
	var cp_cells := cp if ahead.length() > 1.0 else Vector2.INF
	var fan_ah := ahead if AIR_FAN_OLD else ahead.limit_length(FAN_REACH)       # w135-integrator: a bounded fan (no runaway with the refill lag)
	var fan_l := fan_ah.length()
	var fan_ang := fan_ah.angle()
	var fan := _fan_points(c, fan_ah, tier.get("fan", 0.0))                  # w135-polish: a turning eye: the capsule opens into a fan both ways (trees) ...
	var fan_low := _fan_points(c, fan_ah, tier.get("fan_low", 0.0))          # ... and the light low layers get one whenever the eye is fast
	var air: float = tier.get("air", 0.0)                                    # the farthest a kept impostor may reach out before the next refill (eye height)
	var radii := [r2 + THIN_SPAN + 20.0 + air, shrub + 10.0, grass + 10.0, maxf(float(tier["rock"]), 420.0), r2 + 20.0, grass * 1.4 + 10.0, grass * 4.6 + 10.0]
	for layer in VegScatter.LAYERS:
		var lfan: Array = (fan if layer == 0 else fan_low) if FAN_LAYERS.has(layer) else []
		var lang: float = float(tier.get("fan" if layer == 0 else "fan_low", 0.0))
		for arr: PackedFloat32Array in _cell_list(layer, c, float(radii[layer]) + SLACK, cp_cells, lfan):
			var n := arr.size() / VegScatter.STRIDE
			for k in n:
				var o := k * VegScatter.STRIDE
				var x := arr[o]
				var y := arr[o + 1]
				var z := arr[o + 2]
				var yaw := arr[o + 3]
				var dh := Vector2(x - cx, z - cz).length()
				var dp := Vector2(x - cp.x, z - cp.y).length()
				var d := sqrt(dh * dh + alt * alt)
				var ds := _seg_dist(Vector2(x, z), c, cp)
				if not lfan.is_empty():
					if AIR_FAN_OLD:
						for f: Vector2 in lfan:
							ds = minf(ds, _seg_dist(Vector2(x, z), c, f))
					elif dh - fan_l < ds:                                      # w135-integrator: one sector distance instead of four stretches (the refill's own work was 3-4x the wave 134 one)
						ds = minf(ds, _sector_dist(x - cx, z - cz, dh, fan_ang, lang, fan_l))
					if AIR_FAN_OLD or dh + fan_l > dp:
						for fi in (lfan.size() if AIR_FAN_OLD else 2):          # the farthest: the fan's two outer ends
							dp = maxf(dp, Vector2(x - lfan[fi].x, z - lfan[fi].y).length())
				var dmin := sqrt(ds * ds + a_lo * a_lo)                     # nearest the eye comes before the next refill lands (along the way it heads, sinking at most alt_slack)
				var dmax := sqrt(maxf(dh, dp) * maxf(dh, dp) + a_hi * a_hi)
				var sp := int(arr[o + 5])
				var sc := arr[o + 4]
				var rnd := arr[o + 6]
				var variant := int(arr[o + 7])
				if sp == VegScatter.DRIFT or sp == VegScatter.PEBBLE:
					var lims: float = grass * (4.6 if sp == VegScatter.DRIFT else 2.0)
					if dmin > lims + SLACK:
						continue
					if sp == VegScatter.DRIFT:
						var dn := "drift_%s_" % ("a" if variant == 0 else "b")
						if lims * 0.8 > 34.0:
							_levels(out, [dn + "0", dn + "1"], [34.0 - bmin, lims * 0.8], [bmin, lims * 0.2], d, dmin, dmax, x, y, z, yaw, sc, rnd)
						else:
							_levels(out, [dn + "0"], [lims * 0.8], [lims * 0.2], d, dmin, dmax, x, y, z, yaw, sc, rnd)
					else:
						var pl := 9 if rnd < 0.5 else (10 if rnd < 0.8 else 4)
						_levels(out, ["pebble_%s_0" % ["a" if variant == 0 else "c"]], [lims * 0.8], [lims * 0.2], d, dmin, dmax, x, y, z, yaw, sc, rnd, -1.0, -1.0, float(pl), 1.0)
					continue
				if sp == VegScatter.LOG:
					if dmin > shrub + SLACK:
						continue
					var ln := "log_%s_" % ("a" if variant == 0 else "b")
					if shrub * 0.8 > 40.0 + bmin:
						_levels(out, [ln + "0", ln + "1"], [39.0 - bmin, shrub * 0.8], [bmin, shrub * 0.2], d, dmin, dmax, x, y, z, yaw, sc, rnd)
					else:
						_levels(out, [ln + "0"], [shrub * 0.8], [shrub * 0.2], d, dmin, dmax, x, y, z, yaw, sc, rnd)
					continue
				if TREE_NAMES.has(sp):
					var nm: String = TREE_NAMES[sp]
					var kept := rnd <= imp_keep
					var e2 := r2 - w2
					var l2 := w2
					var reach_air := 0.0
					if kept and air > 0.0:
						reach_air = air * (1.0 - rnd / maxf(imp_keep, 0.01))
					if not kept:                                                # thinned out one by one over THIN_SPAN m past r1 (not all at r1)
						e2 = r1 + (rnd - imp_keep) / maxf(1.0 - imp_keep, 0.01) * THIN_SPAN
						l2 = THIN_BAND
					if dmin > e2 + l2 + SLACK + reach_air:
						continue
					var n0 := nm + ("_0l" if lite else "_0")
					var n1 := nm + "_1"
					# LOD0 and LOD1 (meshes)
					_levels(out, [n0, n1], [r0 - w0, r1 - w1], [w0, w1], d, dmin, dmax, x, y, z, yaw, sc, rnd)
					# the impostor: fades in over LOD1's out-band, out over [e2, e2 + l2]
					if dmax >= r1 - w1 - SLACK:                                 # (a kept one grows by the shader: grow / grow_at / grow_keep of the impostor material)
						var sz := LandKit.impostor_size(nm)
						_put(out, "imp", x, y, z, yaw, sc, rnd, band(e2, l2, true), sz.x, sz.y, float(LandKit.impostor_cell(nm)), band(r1 - w1, w1, false))
					if variant == VegScatter.GIANT and dh < 260.0:
						var gh := LandKit.height(nm) * sc
						giants.append({"pos": Vector3(x, y + gh * 0.92, z), "base": Vector3(x, y, z), "height": gh, "radius": LandKit.trunk_radius(nm) * sc, "name": "ANCIENT " + nm.to_upper()})
					if dh < BLOCK_RADIUS:
						var rad := LandKit.trunk_radius(nm) * sc * 0.9 + 0.12
						near.append([dh, x, y, z, clampf(rad, 0.3, 1.8), 7.0 if variant != VegScatter.GIANT else 16.0])
					continue
				if sp == VegScatter.ROCK:
					var lim4: float = tier["rock"] if sc < 2.4 else float(tier["rock"]) * 2.4
					if dmin > lim4 + SLACK:
						continue
					var shape: String = ["a", "b", "c", "d"][int(rnd * 4.0) % 4]
					var lod_d := 34.0 * sqrt(maxf(sc, 1.0))
					var rlayer := 4
					var dwq := TerrainBase.desert_weight(x, z)
					if dwq > 0.4 or rnd > 0.84:
						rlayer = 8 if rnd < 0.9 else 9
					elif y > 120.0 or rnd < 0.2:
						rlayer = 10
					elif rnd > 0.7:
						rlayer = 4
					var re := lim4 * 0.85
					var rl := lim4 * 0.15
					if lod_d + bmin < re:
						_levels(out, ["rock_%s" % shape, "rock_%s_1" % shape], [lod_d - bmin, re], [bmin, rl], d, dmin, dmax, x, y, z, yaw, sc, rnd, -1.0, -1.0, float(rlayer))
					else:
						_levels(out, ["rock_%s" % shape], [re], [rl], d, dmin, dmax, x, y, z, yaw, sc, rnd, -1.0, -1.0, float(rlayer))
					if dh < BLOCK_RADIUS and sc > 0.9:
						near.append([dh, x, y, z, clampf(1.15 * sc, 0.3, 4.5), 1.6 * sc])
					continue
				var lim := 0.0
				var fr := 0.2
				if sp == VegScatter.BUSH or sp == VegScatter.FERN:
					lim = shrub
				elif sp == VegScatter.GRASS or sp == VegScatter.TUFT or sp == VegScatter.FLOWER or sp == VegScatter.REED:
					lim = grass * (1.4 if sp == VegScatter.REED else 1.0)
					fr = 0.3
				else:
					continue
				if dmin > lim + SLACK:
					continue
				_levels(out, [_slot_name(sp, variant, 0, 1)], [lim * (1.0 - fr)], [lim * fr], d, dmin, dmax, x, y, z, yaw, sc, rnd)
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if near.size() > int(tier["blockers"]):
		near.resize(int(tier["blockers"]))
	if _cells.size() > 4200:
		var drop: Array = []
		for key in _cells.keys():
			var layer2 := int(key) >> 40
			var ci := ((int(key) >> 20) & 0xfffff) - 4096
			var cj := (int(key) & 0xfffff) - 4096
			var mid := Vector2((float(ci) + 0.5) * VegScatter.CELL, (float(cj) + 0.5) * VegScatter.CELL)
			if mid.distance_to(c) > maxf((float(radii[layer2]) + reach) * 1.6, float(radii[layer2]) + reach + WARM_AHEAD + WARM_SIDE + 2.0 * VegScatter.CELL):       # w147: never the cells the warm pass just made
				drop.append(key)
		for key in drop:
			_cells.erase(key)
	_warm_job = [c, ahead, radii]
	job_cells_last = _job_cells
	cells_in_jobs += _job_cells
	_mutex.lock()
	_result = {"slots": out, "near": near, "cells": _cells.size(), "giants": giants, "us": Time.get_ticks_usec() - us0, "new_cells": _job_cells}
	_mutex.unlock()


static func _put_tree(out: Dictionary, nm: String, lod: int, lite: bool, x: float, y: float, z: float, yaw: float, sc: float, rnd: float, g: float) -> void:
	if lod >= 2:
		var sz := LandKit.impostor_size(nm)
		_put(out, "imp", x, y, z, yaw, sc, rnd, g, sz.x, sz.y, float(LandKit.impostor_cell(nm)))
	elif lod == 1:
		_put(out, nm + "_1", x, y, z, yaw, sc, rnd, g)
	else:
		_put(out, nm + ("_0l" if lite else "_0"), x, y, z, yaw, sc, rnd, g)


static func _put(out: Dictionary, slot: String, x: float, y: float, z: float, yaw: float, sc: float, rnd: float, g: float, width := -1.0, hgt := -1.0, cell := 0.0, flag := 0.0) -> void:
	var buf: PackedFloat32Array = out.get(slot, PackedFloat32Array())
	var j := 0.92 + 0.16 * rnd
	var sw := (width if width > 0.0 else 1.0) * sc * j
	var sh := (hgt if hgt > 0.0 else 1.0) * sc * j
	var cy := cos(yaw)
	var sy := sin(yaw)
	buf.append_array(PackedFloat32Array([cy * sw, 0.0, sy * sw, x, 0.0, sh, 0.0, y, -sy * sw, 0.0, cy * sw, z, rnd, g, cell, flag]))
	out[slot] = buf


# --- the main thread --------------------------------------------------------------------------------------------------------------------------

func _apply(res: Dictionary) -> void:
	jobs_done += 1
	var slots: Dictionary = res["slots"]
	var total := 0
	var tris := 0
	for name_k in slots.keys():
		var buf: PackedFloat32Array = slots[name_k]
		var n := buf.size() / 16
		var s := _slot(String(name_k))
		_fill(s, buf, n)
		total += n
		tris += n * int(s["mtris"])
	for name_k in _slots.keys():
		if not slots.has(name_k):
			var s2: Dictionary = _slots[name_k]
			if int(s2["n"]) > 0:
				_fill(s2, PackedFloat32Array(), 0)
	_stats["instances"] = total
	_stats["tris"] = tris
	_stats["cells"] = int(res["cells"])
	_stats["jobs"] = jobs_done
	job_ms = float(res.get("us", 0)) * 0.001
	_place_blockers(res["near"])
	giants_list = res.get("giants", [])


func _slot(nm: String) -> Dictionary:
	if _slots.has(nm):
		return _slots[nm]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = VegKit.mesh(nm)
	mm.instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = VegKit.material(nm)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.top_level = true
	mi.visible = false
	mi.custom_aabb = AABB(Vector3(-TerrainHeight.WORLD_HALF, -60.0, -TerrainHeight.WORLD_HALF), Vector3(2.0 * TerrainHeight.WORLD_HALF, 700.0, 2.0 * TerrainHeight.WORLD_HALF))
	add_child(mi)
	var s := {"mi": mi, "mm": mm, "cap": 0, "n": 0, "mtris": VegKit.tris(nm)}
	_slots[nm] = s
	return s


func _fill(s: Dictionary, buf: PackedFloat32Array, n: int) -> void:
	var mm: MultiMesh = s["mm"]
	var mi: MultiMeshInstance3D = s["mi"]
	if n == 0:
		mm.visible_instance_count = 0
		mi.visible = false
		s["n"] = 0
		return
	var cap: int = s["cap"]
	if n > cap or n < cap / 3:
		cap = ((int(float(n) * 1.3) + 63) / 64) * 64
		mm.instance_count = cap
		s["cap"] = cap
	if buf.size() < cap * 16:
		buf.resize(cap * 16)
	mm.buffer = buf
	mm.visible_instance_count = n
	s["n"] = n
	mi.visible = true


func _ensure_pool(n: int) -> void:
	while _pool.size() < n:
		var b := StaticBody3D.new()
		b.name = "Trunk%d" % _pool.size()
		b.collision_layer = Game.L_WORLD
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = CylinderShape3D.new()
		b.add_child(cs)
		b.top_level = true
		b.position = Vector3(0.0, -2000.0, 0.0)
		add_child(b)
		_pool.append(b)
	for i in _pool.size():
		_pool[i].process_mode = Node.PROCESS_MODE_INHERIT if i < n else Node.PROCESS_MODE_DISABLED


func _place_blockers(near: Array) -> void:
	var used := mini(near.size(), int(_tier["blockers"]))
	for i in _pool.size():
		var b := _pool[i]
		if i < used:
			var e: Array = near[i]
			var cyl := (b.get_child(0) as CollisionShape3D).shape as CylinderShape3D
			cyl.radius = float(e[4])
			cyl.height = float(e[5])
			b.global_position = Vector3(float(e[1]), float(e[2]) + float(e[5]) * 0.5 - 0.1, float(e[3]))
			b.set_meta(&"surface", &"wood" if float(e[5]) >= 5.0 else &"concrete")      # wave 114: a bullet knows a trunk from a boulder (impact sound, splinters, no hole)
		else:
			b.global_position = Vector3(0.0, -2000.0, 0.0)
	_pool_used = used
	_stats["colliders"] = used


func stats() -> Dictionary:
	var d := _stats.duplicate()
	var drawn := 0
	for s: Dictionary in _slots.values():
		if int(s["n"]) > 0:
			drawn += 1
	d["slots"] = drawn
	return d


## The names and instance counts of the pieces drawn right now ({slot: n}).
func slot_counts() -> Dictionary:
	var out := {}
	for k in _slots.keys():
		if int((_slots[k] as Dictionary)["n"]) > 0:
			out[k] = int((_slots[k] as Dictionary)["n"])
	return out
