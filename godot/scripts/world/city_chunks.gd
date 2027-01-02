extends RefCounted
## Streamed collision chunks of the outer districts (wave 84, big city).
##
## The original 8 x 8 core keeps its building colliders for good (they are part of `City.collision_body`). The 192 outer blocks of the 16 x 16 map
## would add about 1,300 box shapes that nobody can reach at the same time, so they are generated and freed by distance instead: a block (one
## StaticBody3D on layer world, shapes = the boxes of its buildings) exists while the follow point (player, or the camera) is within RADIUS of the block
## centre and goes back to the pool when it is further than KEEP. Bodies and shape nodes are POOLED: a freed body keeps its shape nodes (disabled, parked
## below the map) and is handed to the next block, so after the first minutes of play no node is created or freed while the player crosses the city and the
## number of live shapes depends on where the player stands, not on the size of the city.
##
## Refreshing costs a distance test per outer block (192) every STEP metres and at most PER_FRAME block (re)assignments per call; a teleport
## (`refill`) assigns everything around the new point at once so there is never a hole to fall through.

const BM := preload("res://scripts/world/building_meshes.gd")

const RADIUS := 300.0               ## blocks closer than this to the follow point have colliders (about 10 s of driving at 28 m/s)
const KEEP := 380.0                 ## ... and keep them until they are this far away (hysteresis: no churn at the border)
const STEP := 20.0                  ## re-evaluate when the follow point has moved this far
const PER_FRAME := 4                ## block assignments per call outside a refill
const PARK := Vector3(0.0, -1500.0, 0.0)

var root: Node3D
var _boxes := {}                    ## block key (i * N + j) -> Array of [center: Vector3, size: Vector3]
var _centres := {}                  ## block key -> Vector2
var _keys: Array[int] = []          ## the outer block keys, fixed order
var active := {}                    ## block key -> body
var _free: Array[StaticBody3D] = [] ## pooled bodies (shapes disabled)
var _all: Array[StaticBody3D] = []  ## every body ever made (pool + active)
var _shapes := {}                   ## body -> Array of [shape owner id, BoxShape3D]
var _last := Vector2(1.0e9, 1.0e9)
var assigned := 0                   ## block assignments so far (tests)
var released := 0                   ## blocks sent back to the pool so far (tests)
var created_bodies := 0
var created_shapes := 0             ## shapes ever created (pooling keeps this bounded)
var enabled := true                 ## false: nothing is assigned (tests that want the bare world)
## w137-world: a walk-in building of the outer districts (TowerFloors builds its inside in place) needs its solid box out of the doorway. The boxes here are pooled per
## block, so the lot's own boxes are found by their place in the block's list: lot index -> [block key, first box, box count]. `_open` = the lots whose boxes are off
## right now (lot index -> base_only); a block that streams in while its lot is open comes without them.
var _span := {}
var _open := {}


func build(parent: Node3D, layout: CityLayout, building_data: Array) -> void:
	root = Node3D.new()
	root.name = "OuterChunks"
	parent.add_child(root)
	_boxes.clear()
	_span.clear()
	_open.clear()
	_centres.clear()
	_keys.clear()
	for b in building_data:
		var lot: CityLayout.Lot = b.lot
		if CityLayout.is_core_block(lot.block_i, lot.block_j):
			continue
		var key := lot.block_i * CityLayout.N + lot.block_j
		if not _boxes.has(key):
			_boxes[key] = []
			_centres[key] = Vector2(-CityLayout.HALF + (lot.block_i + 0.5) * CityLayout.PITCH, -CityLayout.HALF + (lot.block_j + 0.5) * CityLayout.PITCH)
			_keys.append(key)
		var arr: Array = _boxes[key]
		var lot_boxes := BM.collision_boxes(b.cls, lot.cx, lot.cz, lot.w, lot.d, lot.h)
		_span[lot.index] = [key, arr.size(), lot_boxes.size()]
		arr.append_array(lot_boxes)
	_keys.sort()


## w137-world: how many collider boxes the outer lot `lot_i` has (0: not an outer lot).
func lot_boxes(lot_i: int) -> int:
	return int((_span[lot_i] as Array)[2]) if _span.has(lot_i) else 0


## w137-world: switch the collider boxes of the outer lot `lot_i` off (`solid` false: a walk-in building is open there) or back on. `base_only`: only its first box
## (a setback building is entered through its base, the parts above stay solid). Returns false for a lot this module does not own (the core's boxes are City's).
func set_lot_solid(lot_i: int, solid: bool, base_only := false) -> bool:
	if not _span.has(lot_i):
		return false
	if solid:
		_open.erase(lot_i)
	else:
		_open[lot_i] = base_only
	_apply_lot(lot_i, solid, base_only)
	return true


func _apply_lot(lot_i: int, solid: bool, base_only: bool) -> void:
	var sp: Array = _span[lot_i]
	var key := int(sp[0])
	if not active.has(key):
		return
	var shapes: Array = _shapes[active[key]]
	var boxes: Array = _boxes[key]
	for k in range(int(sp[1]), int(sp[1]) + (1 if base_only else int(sp[2]))):
		_put(active[key], shapes[k], boxes[k], solid)


## Blocks with a collider body right now.
func active_count() -> int:
	return active.size()


## Live (enabled) shapes of the active blocks.
func shape_count() -> int:
	var n := 0
	for key: int in active:
		n += (_boxes[key] as Array).size()
	return n


## Block count of the outer districts (what a non-streamed world would keep alive).
func block_total() -> int:
	return _keys.size()


func is_active(i: int, j: int) -> bool:
	return active.has(i * CityLayout.N + j)


## Shapes that exist (live and pooled): bounded by the largest neighbourhood the player has stood in.
func pooled_shapes() -> int:
	var n := 0
	for body in _all:
		n += (_shapes[body] as Array).size()
	return n


## w148: a trip over the outer city left its bodies in the pool for good (250 to 290 nodes, 1.3 MB). When no block changed for POOL_IDLE_S the spare bodies beyond POOL_KEEP are freed, one a
## call; the next trip makes them again as the first one did (at most PER_FRAME a call). W148M_OLD=1: never.
const POOL_IDLE_S := 45.0
const POOL_KEEP := 6
static var trim_on := OS.get_environment("W148M_OLD") != "1"
var _idle := 0.0
var _seen := 0
var trimmed := 0                    ## shapes freed (tests)

func _trim(delta: float) -> void:
	if not trim_on or _free.size() <= POOL_KEEP:
		_idle = 0.0
		return
	_idle = 0.0 if _seen != assigned + released else _idle + delta
	_seen = assigned + released
	if _idle < POOL_IDLE_S:
		return
	var body: StaticBody3D = _free.pop_back()
	trimmed += (_shapes[body] as Array).size()
	_shapes.erase(body)
	_all.erase(body)
	body.queue_free()


## Follow the player (or camera) at `p`: assign blocks that came into RADIUS, release blocks beyond KEEP.
func follow(p: Vector3, delta := 0.0) -> void:
	if not enabled or _keys.is_empty():
		return
	_trim(delta)
	var q := Vector2(p.x, p.z)
	if q.distance_to(_last) < STEP and not active.is_empty():
		return
	_last = q
	_update(q, PER_FRAME)


## Assign every block around `p` now and release the far ones (teleports, respawns, tests).
func refill(p: Vector3) -> void:
	if not enabled or _keys.is_empty():
		return
	var q := Vector2(p.x, p.z)
	_last = q
	_update(q, 1 << 20)


## Every outer block gets its colliders (tests of the whole map; the pool grows to the whole city).
func activate_all() -> void:
	for key in _keys:
		if not active.has(key):
			_assign(key)


func _update(q: Vector2, budget: int) -> void:
	for key in active.keys():                                   # release first, so the pool serves the blocks that come into range
		if (_centres[key] as Vector2).distance_to(q) > KEEP:
			_release(key)
	var wanted: Array = []
	for key in _keys:
		if active.has(key):
			continue
		var d := (_centres[key] as Vector2).distance_to(q)
		if d <= RADIUS:
			wanted.append([d, key])
	if wanted.is_empty():
		return
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in wanted:
		if budget <= 0:
			_last = Vector2(1.0e9, 1.0e9)                       # more are waiting: try again next call
			return
		_assign(int(w[1]))
		budget -= 1


func _assign(key: int) -> void:
	var body: StaticBody3D
	if _free.is_empty():
		body = StaticBody3D.new()
		body.name = "Chunk%d" % created_bodies
		created_bodies += 1
		body.collision_layer = Game.L_WORLD
		body.collision_mask = 0
		root.add_child(body)
		_all.append(body)
		_shapes[body] = []
	else:
		body = _free.pop_back()
	var shapes: Array = _shapes[body]
	var boxes: Array = _boxes[key]
	while shapes.size() < boxes.size():
		var o := body.create_shape_owner(body)                      # w148: a shape owner of the body, not a CollisionShape3D child: 250 to 350 nodes fewer round the hero out there
		var bs := BoxShape3D.new()
		body.shape_owner_add_shape(o, bs)
		body.shape_owner_set_disabled(o, true)
		shapes.append([o, bs])
		created_shapes += 1
	for k in boxes.size():
		_put(body, shapes[k], boxes[k], true)
	body.set_meta(&"block", key)
	active[key] = body
	assigned += 1
	for lot_i: int in _open:                                   # w137-world: an open walk-in building stays open when its block streams in again
		if int((_span[lot_i] as Array)[0]) == key:
			_apply_lot(lot_i, false, bool(_open[lot_i]))


## One box of a body: its size and place, solid or parked.
func _put(body: StaticBody3D, sh: Array, box: Array, solid: bool) -> void:
	var hull := box.size() > 2 and solid                          # w150: a building part with cut or rounded corners stands as a convex solid in the same shape owner
	if hull or sh.size() > 2:
		body.shape_owner_clear_shapes(sh[0])
		if hull:
			var cv := ConvexPolygonShape3D.new()
			cv.points = box[2]
			body.shape_owner_add_shape(sh[0], cv)
			if sh.size() < 3:
				sh.append(true)
			body.shape_owner_set_transform(sh[0], Transform3D(Basis.IDENTITY, box[0]))
			body.shape_owner_set_disabled(sh[0], false)
			return
		body.shape_owner_add_shape(sh[0], sh[1])
		sh.resize(2)
	if (sh[1] as BoxShape3D).size != box[1]:
		(sh[1] as BoxShape3D).size = box[1]
	body.shape_owner_set_transform(sh[0], Transform3D(Basis.IDENTITY, box[0] if solid else PARK))
	body.shape_owner_set_disabled(sh[0], not solid)


func _release(key: int) -> void:
	var body: StaticBody3D = active[key]
	for sh: Array in _shapes[body]:
		if not body.is_shape_owner_disabled(sh[0]):
			_put(body, sh, [PARK, (sh[1] as BoxShape3D).size], false)
	active.erase(key)
	_free.append(body)
	released += 1
