class_name TowerFloors
extends Node3D
## w121-floors (owner round 7: "building detail and interiors with stairs"): the tall city buildings (class "block", core districts, LOT >= MIN_H m) can be WALKED INTO from the
## street, with no loading screen: a street door on the street face the USE door (city_doors.gd) does not use. When the hero comes within NEAR m of such a building its own
## collider boxes (city.gd "Building<lot>_<k>") are switched off and this node builds the inside IN PLACE, the same size as the outside:
##   outer walls 0.35 m inside the facade with window holes on the facade shader's own grid (building_core.gdshaderinc: ground floor GROUND_H, floors fh = body / nfl, columns by
##   style), floor slabs at the facade's floor lines, a switchback STAIRWELL at the back wall (real steps, ramp colliders under them, no teleport) from the street floor to the roof,
##   a stair house with a door on the roof (roof height = lot.h: the same roof the zip / swing reach), and rooms per kind (OFFICE desks, APARTMENTS rooms with beds, HOTEL TOWER
##   lounges) built only for the hero's floor and the floors next to it (rebuilt when he changes floor, freed after).
## When he is more than FAR m away (and not inside) everything is freed and the building's colliders come back. One MeshInstance3D (one draw call) and one StaticBody3D.
## Frame of a tower: t = along the back wall, n = the street door's outward normal; (u, v) are metres from the back corner (u along t, v toward the street door).
## For w121-lifts: `current()` describes the open tower (levels, shaft, LIFT_BAY: a free 2.4 x 2.6 m bay beside the stairwell on every floor).

const SHADER := preload("res://assets/shaders/tower_floors.gdshader")
const PopFade := preload("res://scripts/common/pop_fade.gd")      # w133-popin
const PropCols := preload("res://scripts/world/city_colliders.gd")
const MIN_H := 24.0
const NEAR := 30.0
const FAR := 42.0
const IN := 0.35                 ## inner wall plane, metres inside the facade
const WALL_T := 0.3
const SLAB := 0.3
const GROUND_H := 5.0            ## the facade shader's numbers (building_core.gdshaderinc)
const FLOOR_H := 3.5
const PARAPET_H := 1.2
const LANE := 1.3                ## stairwell: two lanes of LANE m, a floor landing of LAND m, flights of RUN m, a mid landing of LAND m
const LAND := 1.4
const RUN := 5.0
const SHAFT_L := LAND + RUN + LAND
const SHAFT_W := 2.0 * LANE
const LIFT_BAY := Rect2(SHAFT_L, 0.0, 2.4, SHAFT_W)      ## (u, v) rect left free on every floor for w121-lifts
const DOOR_W := 2.0
const SW_T := 0.35                 ## stairwell wall thickness (thin walls let a running capsule through at a turn)
const DOOR_H := 2.8
const STEP_MAX := 0.19
const GLOW_A := 2.0               ## colour alpha that marks a light panel / screen (survives the face shading factors)
const RAMP_T := 0.9               ## ramp collider thickness (solid under the treads)
const RAMP_EXT := 0.6
const HOUSE_H := 2.7
const KINDS := {&"office": "OFFICE TOWER", &"apartment": "APARTMENTS", &"hotel": "HOTEL TOWER", &"house": "HOUSE", &"warehouse": "WAREHOUSE", &"shopflat": "SHOP AND FLATS"}
const BM := preload("res://scripts/world/building_meshes.gd")
const ArchStyles := preload("res://scripts/world/arch_styles.gd")      # w150-city
const SETBACK: Array[StringName] = [&"offset", &"stepped", &"tiered", &"landmark", &"podium"]    ## w134: walked into through their full-footprint base (part 0); its top is a roof terrace
const WAREHOUSE_TYPES: Array[StringName] = [&"warehouse", &"cargo_bay"]                               ## w134: a lot whose door was one of these rooms is a WAREHOUSE (halls of racks and crates)
const SHOP_TYPES: Array[StringName] = [&"bodega", &"bar", &"club", &"clinic", &"weapons", &"tech", &"med_bay"]   ## w134: a low walk-in lot with one of these doors: a SHOP with flats above
const KEEP_OUT := Rect2(-0.6, -0.6, 11.2, 4.9)     ## w134: (u, v) the stair house, the lift head and the roof door's apron need free of a setback building's upper parts
const LOOT_CHANCE := 0.55                           ## w134: share of floors with a health / energy pack in a room
const FOE_CHANCE_W134 := 0.6                        ## w134: share of walk-in buildings with armed men, on a floor chosen by the lot (any floor above the street)
const HOUSE_MIN_H := 12.0         ## w122-rooms: every city "block" lot from this height (any district) is walked into in place; under MIN_H it is a HOUSE (2 to 4 floors)
const ACTOR_MAX := 3              ## w122-rooms: people at work / at home on the hero's floor (pooled InteriorCivilian, one draw each, only while he is inside)
const FOE_CHANCE := 0.4           ## w122-rooms: share of towers (not houses) whose top floor is held by armed men

static var enabled := true       ## FLOORS_OLD=1 in the tests: the wave 120 buildings (solid boxes, USE door only)
static var instance: TowerFloors
static var open_lot := -1        ## lot index of the open tower (-1: none)
static var diag := {}            ## w134: why setback lots were left out (probe)
static var open_top := INF       ## w134: the terrace height of an open setback building (its parts above stay the city's); INF for a block
static var builds := 0           ## how many times a tower was opened (tests)
static var critic_on := true
static var shell_facade := OS.get_environment("W128CI_OLD") != "1"      ## w128-ci: the outer walls of an open tower shell are FACADES for the camera (CameraRig._is_facade reads shapes named Building*): before, a hero with his back to a tower lost the see-through-the-facade arm the moment the shell opened, and the lens snapped into his shoulder (test_hud_camera_final "walking off the wall", CI 46059341693). W128CI_OLD=1 = off
static var crit_on := OS.get_environment("W122C_OLD") != "1"        ## w122-critic: the house hall's separator walls kept off the street door path, etc. (W122C_OLD=1 in tests/test_doors_w122c.gd: off)
static var stair_tex := OS.get_environment("W136S_OLD") != "1"   ## w136-leftovers: the stairwell walls / landings / steps take the shader's stair classes 4 (painted block) and 5 (concrete steps), not flat class 0
static var w134 := OS.get_environment("W134_OLD") != "1"         ## w134-buildings (owner round 8 item 4, "inside a building I still just see one room"): W134_OLD=1 = the wave 133 buildings
static var critic134 := OS.get_environment("W134C_OLD") != "1"   ## w134-critic: W134C_OLD=1 = every fix of the wave 134 review off (men in the lift block, top group spawn, melee through floors)
                                 ## (a walk-in tower kept a glowing USE door into ONE room on its other face; offset / stepped / tiered / landmark / podium lots were USE rooms only;
                                 ## armed men on the top floor only; no ladders, no warehouse or shop-with-flats kinds)
static var outer_fix := WorldW137.fix("outer")     ## w137-world: W137W_OLD=1 = the outer districts' walk-in buildings keep their solid box (nobody gets in)
## w137-world (audit world.md 8): a walk-in building remembers this session what the hero did in it: the armed men he killed stay dead, the floors that gave their loot
## stay empty (it forgot everything when it closed at 42 m: the same men and the same packs again on the way back, loot without end). Men who are after him when the
## building closes come out of its street door as ordinary street enemies (they vanished). lot index -> {"looted": {floor: true}, "gone": {slot: true}}.
static var memory_on := WorldW137.fix("memory")
static var memo := {}
static var loot_drops := 0      ## packs dropped on floors so far (tests)
## w137-world (audit world.md 14): a walk-in building whose door was a shop (SHOP_TYPES with a vendor) has its shopkeeper on the street floor, BUY beside him.
static var vendor_on := WorldW137.fix("vendor")
static var shop_prompt := ""     ## "BUY  <name>" while the hero stands at the shopkeeper of the open building (ShopFronts.prompt hands it to the context button)
const REACH_BUY := 2.6
static var rooms_on := true      ## w122-rooms: W122_OLD=1 in the checks = the wave 121 towers (core towers only, bare rooms, stairwell windows, no people)     ## w121-critic: W121_CRITIC_OLD=1 in the checks = the builders' code (enemies on the street under the floors, through the walls)

var towers: Array[Dictionary] = []     ## candidates: {lot, b, kind, face, n, t}
var _cur: Dictionary = {}
var _mesh: MeshInstance3D
var _body: StaticBody3D
var _room_body: StaticBody3D
var _door_bar: StaticBody3D                ## w133-fixes: the vehicles-only bar across the street door (Vehicle.DOOR_BLOCK)
var _mat: ShaderMaterial
var _scan := 0.0
var _floor := -99
var _levels := PackedFloat32Array()
# mesh scratch
var _v := PackedVector3Array()
var _nm := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _gl := PackedVector3Array()   ## w1242-street: glass panes in the window holes (second surface, transparent)
var glass_panes := 0              ## w1242-street: panes in the open tower's mesh (tests)
var _cy := 0.0                    ## w150-rooms: world height of the ceiling over the quads being written (UV.y: the shader's lamps and occlusion)
var _sh_v := PackedVector3Array() ## w150-rooms: soft contact shadows (a multiplying surface)
var _sh_c := PackedColorArray()
var _doors: Array[RoomDoor] = []
var _dead := PackedVector3Array()  ## w150-rooms: lamps shot out (cell u, cell v, ceiling y)
var broken := DamageLedger.rooms if DamageLedger.on else {}          ## w150-rooms: lot -> {"floor:box": true, "L<u>:<v>:<y>": true} things smashed and lamps shot out, saved with the city's damage
var _cls := 0.0                   ## surface class of the quads being written (w122: 0 furniture, 1 floor, 2 wall, 3 ceiling; the shader draws tiles / plaster / panels by class)
var _actors: Array[InteriorCivilian] = []
var _actor_mat: ShaderMaterial
var _foes: Array = []
var _peopled := -99
var _looted := {}                 ## w134: floors that already dropped their loot in this opening
var _zones: Array[Dictionary] = []   ## w134: the ladder zones (Traversal.zones) this opening added
var _ladders: Array = []          ## w134: [fixed_u, at (u or v of the wall), lateral (v or u), out sign, y0, y1] of this opening's ladders (drawn in the mesh)
var _solid: Array = []            ## w134: [Rect2 (u, v), y0, y1] of the solid room walls / furniture over 0.7 m of the built floors (walker_blocks)
var _top_tried := false          ## w134: the wave 122 top-floor group was tried in this opening
var foe_floor := -1               ## w134: the floor the open building's armed men hold (tests)
var _slots := {}                  ## w137-world: Drone -> its slot name in this building ("f0".., "t0"..)
var _keeper: InteriorCivilian     ## w137-world: the shopkeeper of the open building (one of its ACTOR_MAX people, on the street floor)

func _ready() -> void:
	instance = self
	name = "TowerFloors"
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	RoomsTex.bind(_mat)
	_dead.clear()
	Game.exploded.connect(func(pos: Vector3, radius: float) -> void: damage_at(pos, radius))
	_actor_mat = ShaderMaterial.new()
	_actor_mat.shader = SHADER
	_actor_mat.set_shader_parameter(&"actors", 1.0)
	for sig: Signal in [Game.new_game, Game.next_sector]:
		sig.connect(func() -> void: memo.clear())          # w137-world: a new campaign / sector starts with every building as it was
	# w122-rooms: the pool of people is made once, at the first entry (`_place_actors`), and kept (no nodes come and go with each entry).
	# w122-ci: not here: nine idle nodes from the start pushed the composed game past its 3000-node budget (tests/test_integration.gd) though nobody is in a tower yet


func _exit_tree() -> void:
	_poll_job(true)
	close()
	if instance == self:
		instance = null


## OFFICE behind ribbon / curtain glass, HOTEL TOWER behind fins and half of the punched facades, APARTMENTS behind brick and the other punched ones.
static func kind_of(style: int, idx := 0) -> StringName:
	if style == 3 or (style == 0 and fposmod(sin(float(idx) * 12.9898 + 77.0 * 78.233) * 43758.5453, 1.0) < 0.5):
		return &"hotel"
	if style == 1 or style == 2:
		return &"office"
	if style == 3:
		return &"hotel"
	return &"apartment"


func _collect() -> void:
	towers.clear()
	_tcells_n = -1
	var city = Game.world
	if city == null or not is_instance_valid(city) or not (&"building_data" in city):
		return
	if w134 and ShopFronts.enabled and ShopFronts.instance != null and not ShopFronts.instance._collected:
		ShopFronts.instance._collect()   # w134: the walk-in street shops first (a setback lot that is a shop stays a shop)
	var door_face := {}
	var door_type := {}
	var shop_lot := {}
	for d: Dictionary in city.doors:
		if d.get("walk_in", false) and not d.get("tower", false):
			shop_lot[int(d["id"])] = true
		var nn: Vector3 = d["normal"]
		if d.has("n0"):
			nn = d["n0"]                 # w134: a door this module moved keeps its first face (the walk-in face is still the other one)
		door_face[int(d["id"])] = 0 if nn.x > 0.5 else (1 if nn.x < -0.5 else (2 if nn.z > 0.5 else 3))
		door_type[int(d["id"])] = d.get("base", d["type"])          # w149 checker: its own trade: the new room kinds (behind USE doors) had turned walk-in shops with a vendor into plain houses
	var cb: Node = city.get(&"collision_body")
	for b in city.building_data:
		var lot: CityLayout.Lot = b.lot
		var setback := false
		if b.cls != &"block":
			# w134: the setback classes are walked into through their base (part 0) where it is a building of floors of its own (core colliders, a terrace roof, no street shop)
			if not (w134 and rooms_on and SETBACK.has(b.cls)) or minf(lot.w, lot.d) < SHAFT_L + LIFT_BAY.size.x + 1.5:
				continue
			if shop_lot.has(lot.index):
				continue                 # a walk-in street shop (ShopFronts) stays a shop
			if cb == null or (cb.get_node_or_null("Building%d_1" % lot.index) == null and not (outer_fix and city.has_method(&"collision_chunks") and city.collision_chunks().lot_boxes(lot.index) >= 2)):
				continue                 # outer districts: streamed colliders (w137-world: their per-part boxes are switched through CityChunks.set_lot_solid)
			setback = true
		elif minf(lot.w, lot.d) < SHAFT_L + LIFT_BAY.size.x + 1.5:
			continue
		if rooms_on:
			if lot.h < HOUSE_MIN_H:
				continue
		elif lot.h < MIN_H or not CityLayout.is_core_block(lot.block_i, lot.block_j):
			continue
		var bx := -CityLayout.HALF + (lot.block_i + 0.5) * CityLayout.PITCH
		var bz := -CityLayout.HALF + (lot.block_j + 0.5) * CityLayout.PITCH
		var faces: Array[int] = [0 if lot.cx > bx else 1, 2 if lot.cz > bz else 3]
		var face: int = faces[1] if int(door_face.get(lot.index, -1)) == faces[0] else faces[0]
		var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][face]
		var t := Vector3(n.z, 0.0, -n.x)
		if t.x + t.z < 0.0:
			t = -t
		var tw := {"lot": lot, "b": b, "kind": (&"house" if lot.h < MIN_H else kind_of(b.style, lot.index)), "face": face, "n": n, "t": t}
		if setback:
			var top0: float = (BM.CLASSES[b.cls][0] as Array)[5] * lot.h
			tw["h"] = top0
			tw["kind"] = &"house" if top0 < MIN_H else tw["kind"]
			if not _levels_ok(levels_of(lot, top0)):
				continue                 # a podium of one tall shop floor: no floor to climb to
			# the stair house in a back corner clear of the parts above: the other back corner, then the other street face for the door
			var fits := false
			for f2: int in [face, faces[0] if face == faces[1] else faces[1]]:
				var n2: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][f2]
				var t2 := Vector3(n2.z, 0.0, -n2.x)
				if t2.x + t2.z < 0.0:
					t2 = -t2
				for sg in [1.0, -1.0]:
					tw["face"] = f2
					tw["n"] = n2
					tw["t"] = t2 * sg
					if not _upper_hits(tw):
						fits = true
						break
				if fits:
					break
			if not fits:
				diag["upper"] = int(diag.get("upper", 0)) + 1
				continue
		if w134:
			var dt: StringName = door_type.get(lot.index, &"")
			if WAREHOUSE_TYPES.has(dt):
				tw["kind"] = &"warehouse"
			elif tw["kind"] == &"house" and SHOP_TYPES.has(dt):
				tw["kind"] = &"shopflat"
			if vendor_on and SHOP_TYPES.has(dt) and InteriorData.has_vendor(dt):
				tw["vendor"] = dt        # w137-world: the shop's trade goes on inside (its USE door, the only way to its vendor, was taken away)
		tw["du"] = _free_door_u(tw)
		if rooms_on and (lot.h < MIN_H or setback or not CityLayout.is_core_block(lot.block_i, lot.block_j)) and not _door_clear(tw, float(tw["du"])):
			if setback:
				diag["door"] = int(diag.get("door", 0)) + 1
			continue                     # w122-rooms: a new walk-in lot whose street face has no clear door spot (props everywhere) keeps its USE door only
		towers.append(tw)
	if w134:
		_claim_doors(city)


## w134: the walk-in building's own glowing door. Its USE door (city_doors.gd: a fade into ONE room at InteriorGameplay.ORIGIN) moves onto the street door the hero walks
## through, and is a walk-in door from now on (no USE prompt, no fade: InteriorGameplay.nearest_door skips it; the map and the campaign's door lookups too).
func _claim_doors(city: Object) -> void:
	var by_lot := {}
	for tw in towers:
		by_lot[(tw["lot"] as CityLayout.Lot).index] = tw
	var moved := 0
	for d: Dictionary in city.doors:
		var tw: Dictionary = by_lot.get(int(d["id"]), {})
		if tw.is_empty() or d.get("tower", false):
			continue
		if _bench_blocks(tw, door_u(tw)):
			continue                     # w134-integrator: no street spot clear of a bench set (1 lot): it keeps its USE door where the benches were laid out round it
		if not d.has("pos0"):
			d["pos0"] = d["pos"]
		d["n0"] = d["normal"]
		d["name0"] = d["name"]
		var n: Vector3 = tw["n"]
		d["wall"] = door_pos(tw, 0.0)
		d["pos"] = door_pos(tw, 1.3)
		d["normal"] = n
		d["yaw"] = atan2(n.x, n.z)
		d["face_yaw"] = atan2(-n.x, -n.z)
		d["walk_in"] = true
		d["tower"] = true
		if d.has("base"):
			if not d.has("type0"):
				d["type0"] = d["type"]
			d["type"] = d["base"]        # w149 checker: nobody is sent to a bank that this walk-in house is not
		d["name"] = "%s %s" % [InteriorData.NAME_A[int(d["id"]) % InteriorData.NAME_A.size()], KINDS[tw["kind"]]]
		moved += 1
	if moved > 0 and InteriorGameplay.instance != null:
		InteriorGameplay.instance.call(&"redo_markers")


## w134: the switch at run time (tests: W134_OLD=1 picks the buildings with the new rules, then turns them off): moved doors go back to their USE spots, the list is made again.
func set_w134(on: bool) -> void:
	close()
	w134 = on
	var city = Game.world
	if city != null and is_instance_valid(city) and not on:
		for d: Dictionary in city.doors:
			if d.get("tower", false):
				d["pos"] = d["pos0"]
				d["normal"] = d["n0"]
				var n: Vector3 = d["n0"]
				d["wall"] = (d["pos0"] as Vector3) - n * 1.3
				d["yaw"] = atan2(n.x, n.z)
				d["face_yaw"] = atan2(-n.x, -n.z)
				d["name"] = d["name0"]
				d["type"] = d.get("type0", d["type"])
				for k in ["type0", "tower", "walk_in", "n0", "pos0", "name0"]:
					d.erase(k)
		if InteriorGameplay.instance != null:
			InteriorGameplay.instance.redo_markers()
	_collect()


## w134: every storey of a setback base tall enough to stand in (a one-floor podium is not a building of floors).
static func _levels_ok(lv: PackedFloat32Array) -> bool:
	if lv.size() < 3:
		return false
	for i in lv.size() - 1:
		if lv[i + 1] - lv[i] < 2.9:
			return false
	return true


## w134: (u, v) rects of the parts above part 0 (setback lots).
static func upper_rects(tw: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var b = tw["b"]
	var lot: CityLayout.Lot = tw["lot"]
	var parts: Array = BM.CLASSES[b.cls]
	for i in range(1, parts.size()):
		var p: Array = parts[i]
		var a := uv_of(tw, Vector3(lot.cx + p[0] * lot.w, 0.0, lot.cz + p[2] * lot.d))
		var c := uv_of(tw, Vector3(lot.cx + p[1] * lot.w, 0.0, lot.cz + p[3] * lot.d))
		out.append(Rect2(minf(a.x, c.x), minf(a.y, c.y), absf(c.x - a.x), absf(c.y - a.y)))
	return out


static func _upper_hits(tw: Dictionary) -> bool:
	var rs := upper_rects(tw)
	return not rs.is_empty() and rs[0].intersects(KEEP_OUT)


## The walk-in height: the roof of a block, the terrace (part 0 top) of a setback building.
static func top_of(tw: Dictionary) -> float:
	return float(tw.get("h", (tw["lot"] as CityLayout.Lot).h))


## The tower whose street door is nearest to `p` (tests and the probe): {} when none. Only lots of at least `min_h` m (the tall towers; w122 houses with min_h 0).
func nearest(p: Vector3, min_h := MIN_H, kind: StringName = &"", setback := false) -> Dictionary:
	if towers.is_empty():
		_collect()
	var best: Dictionary = {}
	var bd := INF
	for tw in towers:
		if (tw["lot"] as CityLayout.Lot).h < min_h or (kind != &"" and tw["kind"] != kind) or (tw.has("h") and not setback):
			continue                     # w134: the setback buildings (base walked into, roof terrace) only when asked
		var d := door_pos(tw).distance_to(Vector3(p.x, 0.0, p.z))
		if d < bd:
			bd = d
			best = tw
	return best


# --- frame ---------------------------------------------------------------------------------------------------------------

static func _half_t(tw: Dictionary) -> float:
	var lot: CityLayout.Lot = tw["lot"]
	return (lot.w if absf((tw["t"] as Vector3).x) > 0.5 else lot.d) * 0.5


static func _half_n(tw: Dictionary) -> float:
	var lot: CityLayout.Lot = tw["lot"]
	return (lot.w if absf((tw["n"] as Vector3).x) > 0.5 else lot.d) * 0.5


## World point of (u, v) at height y.
static func at(tw: Dictionary, u: float, v: float, y := 0.0) -> Vector3:
	var lot: CityLayout.Lot = tw["lot"]
	var t: Vector3 = tw["t"]
	var n: Vector3 = tw["n"]
	return Vector3(lot.cx, y, lot.cz) + t * (-_half_t(tw) + IN + u) + n * (-_half_n(tw) + IN + v)


static func inner_u(tw: Dictionary) -> float:
	return 2.0 * (_half_t(tw) - IN)


static func inner_v(tw: Dictionary) -> float:
	return 2.0 * (_half_n(tw) - IN)


## u of the street door's middle: the middle of the street face, moved along it when a street prop (planter, kiosk, hydrant ...) stands in front of the middle (w121-critic: a
## planter blocked the door of lot 77).
static func door_u(tw: Dictionary) -> float:
	return float(tw.get("du", inner_u(tw) * 0.5))


## w121-critic: the first door u (the middle, then 2.5 m steps to either side) with no collidable street prop within 1.7 m of the walk-in path in front of it.
static func _free_door_u(tw: Dictionary) -> float:
	var mid := inner_u(tw) * 0.5
	if not critic_on:
		return mid
	var city = Game.world
	var pc = city.prop_colliders() if city != null and city.has_method(&"prop_colliders") else null
	if pc == null:
		return mid
	var xf: Array = pc._xf
	var iv := inner_v(tw)
	for k in ([0.0, 2.5, -2.5, 5.0, -5.0, 7.5, -7.5] + ([1.25, -1.25, 3.75, -3.75, 6.25, -6.25, 8.75, -8.75] if w134 else [])):          # w134-integrator: finer spots when a bench takes the first ones
		var u: float = mid + k
		if u < 3.0 or u > inner_u(tw) - 5.5:
			continue
		var clear := true
		for out in [0.6, 1.6, 2.6]:
			var q := at(tw, u, iv + IN + out)
			for dx in [-1.7, 1.7]:
				for dz in [-1.7, 1.7]:
					for id in (pc._grid.get(PropCols._key(q.x + dx, q.z + dz), PackedInt32Array()) as PackedInt32Array):
						var o: Vector3 = (xf[id] as Transform3D).origin
						if absf(o.y) < 1.5 and Vector2(o.x - q.x, o.z - q.z).length() < 1.7:
							clear = false
			if not clear:
				break
		if clear and not _bench_blocks(tw, u):
			return u
	return mid


## w134-integrator: a sidewalk bench set (CityProps StreetDress, solid since w123) in front of street door u? The bench sets were slid out of the USE doors' lanes at
## build time, but the w134 walk-in door is a new door lane (test_critic_w123 "no sidewalk bench stands in front of a door": 17 after wave 134). Same lane rule as the
## test (StreetClutter.in_lane, the seat's set point, r 0.9). Off with W134_OLD=1.
static var _bench_grid := {}
static var _bench_n := -1

static func _bench_blocks(tw: Dictionary, u: float) -> bool:
	if not w134 or StreetLife.benches.is_empty():
		return false
	if _bench_n != StreetLife.benches.size():
		_bench_grid.clear()
		for b in StreetLife.benches:
			var k := Vector2i(floori(b.x / 8.0), floori(b.z / 8.0))
			if not _bench_grid.has(k):
				_bench_grid[k] = []
			(_bench_grid[k] as Array).append(Vector2(b.x, b.z - b.y * 0.1))
		_bench_n = StreetLife.benches.size()
	var n: Vector3 = tw["n"]
	var w := at(tw, u, inner_v(tw) + IN)
	w.y = 0.0
	var kerb := StreetClutter.kerb_out(w, n)
	for s in [0.0, 0.5, 1.0]:
		var q: Vector3 = w + n * (kerb * float(s))
		var kq := Vector2i(floori(q.x / 8.0), floori(q.z / 8.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for bp: Vector2 in _bench_grid.get(kq + Vector2i(dx, dz), []):
					if StreetClutter.in_lane(w, n, kerb, bp.x, bp.y, 0.9):
						return true
	return false


## w122-rooms: is the walk-in path in front of door u free of street props (the test of _free_door_u)?
static func _door_clear(tw: Dictionary, u: float) -> bool:
	var city = Game.world
	var pc = city.prop_colliders() if city != null and city.has_method(&"prop_colliders") else null
	if pc == null:
		return true
	var xf: Array = pc._xf
	var iv := inner_v(tw)
	for out in [0.6, 1.6, 2.6]:
		var q := at(tw, u, iv + IN + out)
		for dx in [-1.7, 1.7]:
			for dz in [-1.7, 1.7]:
				for id in (pc._grid.get(PropCols._key(q.x + dx, q.z + dz), PackedInt32Array()) as PackedInt32Array):
					var o: Vector3 = (xf[id] as Transform3D).origin
					if absf(o.y) < 1.5 and Vector2(o.x - q.x, o.z - q.z).length() < 1.7:
						return false
	return true


## The street door: the sidewalk point in front of it (y 0).
static func door_pos(tw: Dictionary, out := 1.3) -> Vector3:
	return at(tw, door_u(tw), inner_v(tw) + IN + out)


## Floor levels: [0 (street), floor 1, ..., floor nfl, roof]. Same numbers as the facade shader, so slabs sit at the facade's floor lines.
static func levels_of(lot: CityLayout.Lot, h := -1.0) -> PackedFloat32Array:
	if h < 0.0:
		h = lot.h                    # w134: a setback building's base passes its own top (the facade shader lays out each part by its own height)
	var gh := 4.6 if h < 20.0 else GROUND_H
	var body := maxf(h - gh - PARAPET_H, FLOOR_H)
	var nfl := maxi(1, int(floor(body / FLOOR_H + 0.5)))
	var fh := body / nfl
	var out := PackedFloat32Array([0.0])
	for k in nfl:
		out.append(gh + k * fh)
	out.append(h)
	return out


## Which level the height y stands on (0 street ... size-1 roof).
func floor_of(y: float) -> int:
	var k := 0
	for i in _levels.size():
		if y >= _levels[i] - 0.6:
			k = i
	return k


## The open tower for other modules (w121-lifts): {} when none, else {lot, kind, name, levels, floor, shaft: world points of the stair landing per level, lift_bay: world rect corners}.
static func current() -> Dictionary:
	if instance == null or instance._cur.is_empty():
		return {}
	var tw: Dictionary = instance._cur
	var land: Array = []
	for y in instance._levels:
		land.append(at(tw, LAND * 0.5, SHAFT_W + 0.6, y))
	return {"lot": (tw["lot"] as CityLayout.Lot).index, "kind": tw["kind"], "name": KINDS[tw["kind"]], "levels": instance._levels, "floor": instance._floor,
		"landing": land, "lift_bay": [at(tw, LIFT_BAY.position.x, 0.0), at(tw, LIFT_BAY.end.x, LIFT_BAY.end.y)], "door": door_pos(tw), "frame": tw, "top": top_of(tw)}


## Is p inside the open tower's walls (between the street and the roof)?
static func inside(p: Vector3) -> bool:
	if instance == null or instance._cur.is_empty():
		return false
	var tw: Dictionary = instance._cur
	var lot: CityLayout.Lot = tw["lot"]
	return p.y > -1.0 and p.y < top_of(tw) - 0.2 and absf(p.x - lot.cx) < lot.w * 0.5 - 0.05 and absf(p.z - lot.cz) < lot.d * 0.5 - 0.05


## w136-ci: is p in the stairwell shaft of the open tower (its flights, landings and the stair door frame), not out on a floor? The stairwell crane of CameraRig is for this
## 2.6 m shaft only: on an open floor it tipped the lens (and the screen-centre aim with it) 0.5-0.7 rad down at the floor, so a held FIRE hit the floor in front of the armed men
## (test_buildings_w134 "fight", CI 46923903386, both attempts).
static func in_stairwell(p: Vector3) -> bool:
	if not inside(p):
		return false
	var uv := uv_of(instance._cur, p)
	return uv.x > -0.2 and uv.x < SHAFT_L + SW_T + 0.1 and uv.y > -0.2 and uv.y < SHAFT_W + SW_T + 0.1


## w121-critic: (u, v) of a world point in the frame of `tw` (inverse of at()).
static func uv_of(tw: Dictionary, p: Vector3) -> Vector2:
	var lot: CityLayout.Lot = tw["lot"]
	var rel := Vector3(p.x - lot.cx, 0.0, p.z - lot.cz)
	return Vector2(rel.dot(tw["t"]) + _half_t(tw) - IN, rel.dot(tw["n"]) + _half_n(tw) - IN)


## w121-critic: the walkable level under (x, z) of the open tower for feet below `from_y` (enemies and NPCs stand on its floors, not on the street under them);
## NAN when (x, z) is not inside the open tower.
static func floor_under(x: float, z: float, from_y: float) -> float:
	if not critic_on or instance == null or instance._cur.is_empty():
		return NAN
	var tw: Dictionary = instance._cur
	var uv := uv_of(tw, Vector3(x, 0.0, z))
	if uv.x < -IN or uv.y < -IN or uv.x > inner_u(tw) + IN or uv.y > inner_v(tw) + IN:
		return NAN
	var best := 0.0
	for y in instance._levels:
		if y <= from_y + 0.9:
			best = y
	return best


## w121-critic: is p inside a solid part of the open tower for walkers that do not use its colliders (enemies, NPCs): its outer walls (the street door is a gap). Above the roof: nothing.
static func blocks(p: Vector3) -> bool:
	if instance == null or instance._cur.is_empty():
		return false
	var tw: Dictionary = instance._cur
	var lot: CityLayout.Lot = tw["lot"]
	if p.y < 0.0 or p.y >= top_of(tw):
		return false
	var uv := uv_of(tw, p)
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	if uv.x < 0.0 or uv.x > iu or uv.y < 0.0 or uv.y > iv:
		return not (uv.y > iv and absf(uv.x - door_u(tw)) < DOOR_W * 0.5 - 0.1 and p.y < DOOR_H)
	return false                     # inside: free (the stairwell and the lift have real colliders; a teleport or respawn there must not be pushed out of the building)


## w134: the inner walls of the open building for enemies and their bolts (they do not use its colliders): the stairwell and lift block, and the solid room walls and
## furniture of the floors built around the hero. A foe hid INSIDE the stairwell's wall and the hero's rounds hit the wall (tests/test_buildings_w134.gd fight); room walls
## are cover now. Not for the hero (safe_spot must keep him on the stairs) nor for the outer shell (blocks()).
## w134-critic: `r` > 0 = a walker of that radius centred on p (its whole body, not one point): the leading-corner test of Drone._step let a man moving diagonally slip past a
## block's corner into the stairwell / lift block, and the block ended 0.05 m short of the lift's side wall (to end + 0.2), so men stood in it: unshootable, their bolts died at once.
static func walker_blocks(p: Vector3, r := 0.0) -> bool:
	if not w134 or instance == null or instance._cur.is_empty():
		return false
	var tw: Dictionary = instance._cur
	if p.y < 0.0 or p.y >= top_of(tw) or not inside(p):
		return false
	var uv := uv_of(tw, p)
	var lift_end := LIFT_BAY.end.x + (0.2 if critic134 else 0.05)
	if uv.x > -0.05 - r and uv.x < lift_end + r and uv.y > -0.05 - r and uv.y < SHAFT_W + SW_T + 0.05 + r:
		return true
	for b: Array in instance._solid:
		if p.y >= float(b[1]) and p.y <= float(b[2]) and (b[0] as Rect2).grow(r).has_point(uv):
			return true
	return false


## Walk route (world points) from the street door up the stairs: [door in, lobby, landing 0, A top, B top = landing 1, ...] up to `level`; the last point steps out
## through the landing's door (or the roof door). For tests and bots: every point is reached by walking.
func route(level: int) -> Array[Vector3]:
	var tw: Dictionary = _cur
	var out: Array[Vector3] = []
	if tw.is_empty():
		return out
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	out.append(at(tw, door_u(tw), iv - 1.0))
	out.append(at(tw, LAND * 0.5, SHAFT_W + 1.2))
	for k in level:
		var y0 := _levels[k]
		var y1 := _levels[k + 1]
		out.append(at(tw, 0.8, LANE + 0.3, y0))
		out.append(at(tw, LAND + 0.8, SHAFT_W - LANE * 0.5, y0 + 0.3))
		out.append(at(tw, LAND + RUN + LAND * 0.5, SHAFT_W - LANE * 0.5, (y0 + y1) * 0.5))
		out.append(at(tw, LAND + RUN + LAND * 0.5, LANE * 0.5, (y0 + y1) * 0.5))
		out.append(at(tw, LAND * 0.5, LANE * 0.5, y1))
	out.append(at(tw, LAND * 0.5, SHAFT_W + 1.2, _levels[level]))
	return out


# --- open / close --------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _keeper != null or shop_prompt != "":
		_shop_tick()
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 0.2
	var p := Game.player
	if not enabled or p == null or not is_instance_valid(p) or InteriorGameplay.active:
		if not _cur.is_empty():
			close()
		return
	var pp: Vector3 = p.global_position
	if towers.is_empty():
		_collect()
	# the tower nearest to the hero (distance to its footprint); a neighbour takes over only when it is clearly nearer
	var best: Dictionary = {}
	var bd := INF
	for tw: Dictionary in _towers_near(pp):
		var lot: CityLayout.Lot = tw["lot"]
		var d := _rect_dist(lot.rect, pp)
		if d < bd:
			bd = d
			best = tw
	if not _cur.is_empty():
		var lot: CityLayout.Lot = _cur["lot"]
		var dc := _rect_dist(lot.rect, pp)
		var keep := inside(pp) or (dc < FAR and pp.y < top_of(_cur) + 30.0 and not (best != _cur and bd + 3.0 < dc and bd < NEAR))
		if keep:
			var k := floor_of(pp.y) if inside(pp) or pp.y > top_of(_cur) - 1.0 else 0
			if k != _floor:
				_floor = k
				_build_mesh()
				_build_rooms()
			elif TowerDress.enabled and (inside(pp) != _indoors or clampi(Game.quality, 0, 2) != _tier) and _job.is_empty():
				_build_mesh()
			if rooms_on:
				_people(inside(pp))
			_track_foes()
			return
		close(true)
	if not best.is_empty() and bd < NEAR and pp.y < top_of(best) + 25.0:
		open(best)


## w148: the towers whose footprint can be within NEAR of `pp`, by 64 m cells: the scan measured all of them five times a second and only one nearer than NEAR can open. W148P_OLD=1: all.
static var by_cell := OS.get_environment("W148P_OLD") != "1"
var looked := 0                             ## tests: footprints measured
var _tcells := {}
var _tcells_n := -1
const TCELL := 64.0

func _towers_near(pp: Vector3) -> Array:
	if not by_cell:
		looked += towers.size()
		return towers
	if _tcells_n != towers.size():
		_tcells_n = towers.size()
		_tcells.clear()
		for tw in towers:
			var r := (tw["lot"] as CityLayout.Lot).rect.grow(NEAR)
			for cx in range(floori(r.position.x / TCELL), floori(r.end.x / TCELL) + 1):
				for cz in range(floori(r.position.y / TCELL), floori(r.end.y / TCELL) + 1):
					var c := Vector2i(cx, cz)
					if not _tcells.has(c):
						_tcells[c] = []
					(_tcells[c] as Array).append(tw)
	var out: Array = _tcells.get(Vector2i(floori(pp.x / TCELL), floori(pp.z / TCELL)), [])
	looked += out.size()
	return out


static func _rect_dist(r: Rect2, p: Vector3) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


func open(tw: Dictionary) -> void:
	close()
	_cur = tw
	_dead.clear()                              # the lamps shot out in THIS building (the cells are relative: before, a lamp shot here was out in every tower)
	for key: String in (broken.get((tw["lot"] as CityLayout.Lot).index, {}) as Dictionary):
		if key.begins_with("L"):
			var q := key.substr(1).split(":")
			_dead.append(Vector3(q[0].to_float(), q[1].to_float(), q[2].to_float() * 0.1))
	_box_cache.clear()
	_seat_cache.clear()
	var lot: CityLayout.Lot = tw["lot"]
	open_lot = lot.index
	open_top = top_of(tw) if tw.has("h") else INF
	builds += 1
	_levels = levels_of(lot, top_of(tw))
	_floor = floor_of(Game.player.global_position.y) if Game.player != null and inside(Game.player.global_position) else 0
	if memory_on and memo.has(lot.index):
		_looted = (memo[lot.index]["looted"] as Dictionary).duplicate()      # w137-world: the floors that gave their pack on an earlier visit give none again
	_set_city_boxes(lot.index, true, tw.has("h"))
	_body = StaticBody3D.new()
	_body.name = "TowerShell"
	_body.collision_layer = Game.L_WORLD
	_body.collision_mask = 0
	add_child(_body)
	_room_body = StaticBody3D.new()
	_room_body.name = "TowerRooms"
	_room_body.collision_layer = Game.L_WORLD
	_room_body.collision_mask = 0
	add_child(_room_body)
	_mesh = MeshInstance3D.new()
	_mesh.name = "TowerMesh"
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.material_override = _mat
	_mesh.set_meta(&"pop_same", true)                     # w133-popin: a floor change rebuilds the rooms inside; the outside (shell, stair house, parapet) stays the same (tests/popin_lib.gd)
	add_child(_mesh)
	_build_shell()
	if w134:
		_add_ladders()
	_build_mesh()
	_build_rooms()
	PopFade.fade_in(_mesh)                               # w133-popin: ... and dissolve in (they appeared in one frame at 30-47 m, seen from the street and in flight)


## `handoff` (w137-world): the hero walked away (not a room fade, not the end of the scene): men who are after him come out of the street door.
func close(handoff := false) -> void:
	if _cur.is_empty():
		return
	_people_off(handoff)
	for z in _zones:
		Traversal.zones.erase(z)
		Traversal.zones_rev += 1
	_zones.clear()
	_ladders.clear()
	for d in _doors:
		if is_instance_valid(d):
			d.queue_free()
	_doors.clear()
	_set_city_boxes((_cur["lot"] as CityLayout.Lot).index, false, _cur.has("h"))
	if is_instance_valid(_door_bar):
		_door_bar.queue_free()
	_door_bar = null
	for n in [_mesh, _body, _room_body]:
		if n != null and is_instance_valid(n):
			if n == _mesh and PopFade.on and n.is_inside_tree():
				PopFade.fade_out_free(n)                # w133-popin: the roof's stair house and parapet dissolve out (they vanished in one frame at 42 m)
				continue
			remove_child(n)
			n.queue_free()
	_mesh = null
	_body = null
	_room_body = null
	_solid.clear()
	_cur = {}
	open_lot = -1
	open_top = INF
	_floor = -99


func _set_city_boxes(idx: int, off: bool, base_only := false) -> void:
	var city = Game.world
	if city == null or not is_instance_valid(city) or city.get(&"collision_body") == null:
		return
	var cb: Node = city.collision_body
	var k := 0
	while true:
		var cs := cb.get_node_or_null("Building%d_%d" % [idx, k]) as CollisionShape3D
		if cs == null:
			if k == 0 and outer_fix and city.has_method(&"collision_chunks"):
				city.collision_chunks().set_lot_solid(idx, not off, base_only)      # w137-world: an outer lot's box is in the streamed chunk of its block (it stayed in the doorway: 876 of 972 walk-in buildings could not be entered)
			break
		cs.set_deferred(&"disabled", off)
		k += 1
		if base_only:
			break                    # w134: a setback building: only its base (part 0) is opened; the parts above stay solid


# --- w134: ladders -------------------------------------------------------------------------------------------------------
## Climbing where it makes sense (owner: "allow to climb and do everything"): a ladder up the roof's stair house (the highest point, a look over the city), and on a setback
## building one up each part above the terrace (terrace -> the next roof -> the crown). Walk into a ladder with the stick to climb it (Traversal zones, no button).
func _add_ladders() -> void:
	var tw := _cur
	var H := top_of(tw)
	_ladder(false, SHAFT_W + SW_T, LAND + 3.0, 1.0, H, H + HOUSE_H + 0.2)
	if not tw.has("h"):
		return
	var lot: CityLayout.Lot = tw["lot"]
	var parts: Array = BM.CLASSES[tw["b"].cls]
	var rs := upper_rects(tw)
	var below := Rect2(0.0, 0.0, inner_u(tw), inner_v(tw))
	for i in rs.size():
		var r: Rect2 = rs[i]
		var y0: float = (parts[i + 1] as Array)[4] * lot.h
		var y1: float = (parts[i + 1] as Array)[5] * lot.h
		# the face with the widest ledge in front of it
		var opts := [[r.position.x - below.position.x, true, r.position.x, -1.0], [below.end.x - r.end.x, true, r.end.x, 1.0],
				[r.position.y - below.position.y, false, r.position.y, -1.0], [below.end.y - r.end.y, false, r.end.y, 1.0]]
		opts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		for o: Array in opts:
			if float(o[0]) < 1.4:
				break
			var fixed_u: bool = o[1]
			var lat := (r.position.y + r.end.y) * 0.5 if fixed_u else (r.position.x + r.end.x) * 0.5
			var foot := Vector2(float(o[2]) + float(o[3]) * 0.8, lat) if fixed_u else Vector2(lat, float(o[2]) + float(o[3]) * 0.8)
			if i == 0 and KEEP_OUT.has_point(foot):
				lat = (r.position.y * 0.25 + r.end.y * 0.75) if fixed_u else (r.position.x * 0.25 + r.end.x * 0.75)
			_ladder(fixed_u, float(o[2]), lat, float(o[3]), y0, y1)
			break
		below = r


## One ladder on a wall plane (u = at when fixed_u, else v = at), centred on `lat` along the wall, standing out toward `sgn`, from y0 up to the roof edge y1.
func _ladder(fixed_u: bool, at_c: float, lat: float, sgn: float, y0: float, y1: float) -> void:
	_ladders.append([fixed_u, at_c, lat, sgn, y0, y1])
	var tw := _cur
	var base := at(tw, at_c, lat, y0) if fixed_u else at(tw, lat, at_c, y0)
	var out: Vector3 = (tw["t"] if fixed_u else tw["n"]) * sgn
	var z := {"base": base, "out": Vector3(out.x, 0.0, out.z).normalized(), "top_y": y1}
	Traversal.zones.append(z)
	Traversal.zones_rev += 1
	_zones.append(z)


## The ladders' rails and rungs (own boxes in the tower mesh).
func _ladder_mesh() -> void:
	_cls = 0.0
	var c := Color(0.32, 0.34, 0.36)
	for l: Array in _ladders:
		var fixed_u: bool = l[0]
		var w: float = l[1]
		var lat: float = l[2]
		var sg: float = l[3]
		var y0: float = l[4]
		var y1: float = l[5]
		var o0 := w + sg * 0.08
		var o1 := w + sg * 0.22
		for side in [-0.3, 0.26]:
			if fixed_u:
				_mbox(minf(o0, o1), lat + side, y0, maxf(o0, o1), lat + side + 0.04, y1 + 0.9, c)
			else:
				_mbox(lat + side, minf(o0, o1), y0, lat + side + 0.04, maxf(o0, o1), y1 + 0.9, c)
		var y := y0 + 0.3
		while y < y1 + 0.1:
			if fixed_u:
				_mbox(minf(o0, o1), lat - 0.28, y, maxf(o0, o1), lat + 0.28, y + 0.04, c, 63)
			else:
				_mbox(lat - 0.28, minf(o0, o1), y, lat + 0.28, maxf(o0, o1), y + 0.04, c, 63)
			y += 0.3


# --- colliders -----------------------------------------------------------------------------------------------------------

## A box between (u0, v0, y0) and (u1, v1, y1) of the frame.
func _box(body: StaticBody3D, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, facade := false) -> void:
	var a := at(_cur, u0, v0, y0)
	var b := at(_cur, u1, v1, y1)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(absf(b.x - a.x), absf(b.y - a.y), absf(b.z - a.z)).max(Vector3(0.02, 0.02, 0.02))
	cs.shape = sh
	cs.position = (a + b) * 0.5
	if facade and shell_facade:
		cs.name = "BuildingTowerWall"          # the street side of the shell: see-through from behind for the camera (THROUGH_ARM), as the city box it replaces
		body.add_child(cs, true)               # readable unique names (BuildingTowerWall2 ...): a plain add_child renames a duplicate to "@BuildingTowerWall@n"
		return
	body.add_child(cs)


## A ramp along u from (u0, y0) to (u1, y1) over the lane v0..v1 (its top runs half a step over the step noses, so the feet stand on the treads).
func _ramp(u0: float, y0: float, u1: float, y1: float, v0: float, v1: float) -> void:
	var a := at(_cur, u0, (v0 + v1) * 0.5, y0)
	var b := at(_cur, u1, (v0 + v1) * 0.5, y1)
	var d := b - a
	var x := d.normalized()
	var lo := a if y0 < y1 else b
	var hi := b if y0 < y1 else a
	var dn := (hi - lo).normalized()
	lo -= dn * RAMP_EXT                 # the foot of the ramp runs on under the floor: no lip to catch the feet, no gap to slip under
	hi += dn * 0.05
	var len := lo.distance_to(hi)
	var up := (Vector3.UP - x * x.y).normalized()
	var side := x.cross(up)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(len, RAMP_T, v1 - v0 - 0.02)
	cs.shape = sh
	var lift := absf(y1 - y0) / maxf(1.0, ceilf(absf(y1 - y0) / STEP_MAX)) * 0.5
	cs.transform = Transform3D(Basis(x, up, side), (lo + hi) * 0.5 - up * RAMP_T * 0.5 + Vector3.UP * lift)
	_body.add_child(cs)


## A rect (u0..u1, v0..v1) minus the stair hole: up to four rects.
func _minus_hole(u0: float, v0: float, u1: float, v1: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var hu0 := LAND
	var hu1 := SHAFT_L
	var hv1 := SHAFT_W
	var bu1 := LIFT_BAY.end.x if TowerLift.instance != null else hu1      # w121-lifts: the LIFT_BAY is a hole too (the lift shaft runs through every slab; TowerLift fences it)
	out.append(Rect2(bu1, v0, u1 - bu1, v1 - v0))                  # beyond the hole (and the lift bay) along u
	out.append(Rect2(u0, hv1, bu1 - u0, v1 - hv1))                 # in front of the hole, the lift bay and the landing
	out.append(Rect2(u0, v0, hu0 - u0, hv1 - v0))                  # the landing
	return out


func _build_shell() -> void:
	var tw := _cur
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var H := top_of(tw)
	var top := H - PARAPET_H
	# outer walls (WALL_T thick, outside the inner plane), the street door a gap in the n wall
	var du := door_u(tw)
	_box(_body, -WALL_T, -WALL_T, 0.0, 0.0, iv + WALL_T, top, true)                  # u = 0 side
	_box(_body, iu, -WALL_T, 0.0, iu + WALL_T, iv + WALL_T, top, true)               # far side
	_box(_body, 0.0, -WALL_T, 0.0, iu, 0.0, top, true)                               # back wall
	_box(_body, 0.0, iv, 0.0, du - DOOR_W * 0.5, iv + WALL_T, top, true)             # street wall, left of the door
	_box(_body, du + DOOR_W * 0.5, iv, 0.0, iu, iv + WALL_T, top, true)              # right of the door
	_box(_body, du - DOOR_W * 0.5, iv, DOOR_H, du + DOOR_W * 0.5, iv + WALL_T, top, true)
	if Vehicle.SEAL_ON:                                                          # w133-fixes: the street door is barred for vehicles only (a bike rode in; the hero passes)
		_door_bar = StaticBody3D.new()
		_door_bar.name = "TowerDoorBar"
		_door_bar.collision_layer = Vehicle.DOOR_BLOCK
		_door_bar.collision_mask = 0
		add_child(_door_bar)
		_box(_door_bar, du - DOOR_W * 0.5, iv - 0.3, 0.0, du + DOOR_W * 0.5, iv + WALL_T + 0.3, DOOR_H)
	# slabs of floors 1..nfl and the roof (minus the stair hole)
	for k in range(1, _levels.size()):
		var y := _levels[k]
		var y0 := y - SLAB if k < _levels.size() - 1 else top
		for r in _minus_hole(-WALL_T, -WALL_T, iu + WALL_T, iv + WALL_T):
			_box(_body, r.position.x, r.position.y, y0, r.end.x, r.end.y, y)
	# the stairwell: inner long wall with a doorway on every level, end wall, lane divider, mid landings, flights
	for k in _levels.size() - 1:
		var y0 := _levels[k]
		var y1 := _levels[k + 1]
		var ym := (y0 + y1) * 0.5
		_box(_body, LAND, SHAFT_W, y0, SHAFT_L, SHAFT_W + SW_T, y1)
		_box(_body, 0.0, SHAFT_W, y0 + DOOR_H, LAND, SHAFT_W + SW_T, y1)
		_box(_body, LAND, LANE - 0.06, y0, LAND + RUN, LANE + 0.06, y1)
		_box(_body, LAND + RUN, 0.0, ym - SLAB, SHAFT_L, SHAFT_W, ym)
		_ramp(LAND - 0.05, y0, LAND + RUN + 0.05, ym, LANE, SHAFT_W)
		_ramp(LAND + RUN + 0.05, ym, LAND - 0.05, y1, 0.0, LANE)
	_box(_body, SHAFT_L, 0.0, 0.0, SHAFT_L + SW_T, SHAFT_W, top)
	_box(_body, LAND, 0.0, 0.0, LAND + RUN, LANE - 0.06, (_levels[0] + _levels[1]) * 0.5 - 0.25)      # street floor: solid under the second flight (no crawling under the stairs)
	# stair house on the roof: walls round the shaft, a door on the landing side, a lid
	_box(_body, -WALL_T, -WALL_T, H, 0.0, SHAFT_W + SW_T, H + HOUSE_H)
	_box(_body, -WALL_T, -WALL_T, H, SHAFT_L + SW_T, 0.0, H + HOUSE_H)
	_box(_body, SHAFT_L, 0.0, H, SHAFT_L + SW_T, SHAFT_W + SW_T, H + HOUSE_H)
	_box(_body, LAND, SHAFT_W, H, SHAFT_L + SW_T, SHAFT_W + SW_T, H + HOUSE_H)
	_box(_body, 0.0, SHAFT_W, H + DOOR_H, LAND, SHAFT_W + SW_T, H + HOUSE_H)
	_box(_body, -WALL_T, -WALL_T, H + HOUSE_H, SHAFT_L + SW_T, SHAFT_W + SW_T, H + HOUSE_H + 0.2)


## Rooms and furniture colliders of the floors the hero can see (his floor and the next ones).
func _build_rooms() -> void:
	if _room_body == null:
		return
	for c in _room_body.get_children():
		_room_body.remove_child(c)
		c.queue_free()
	_solid.clear()
	for k in _room_floors():
		for b: Array in _room_boxes(k):
			if b[6] and b[9] == &"steps":
				_wedge(b)
			elif b[6]:
				_box(_room_body, b[0], b[1], b[2], b[3], b[4], b[5])
				if w134 and float(b[5]) - float(b[2]) > 0.7:
					_solid.append([Rect2(b[0], b[1], b[3] - b[0], b[4] - b[1]).grow(0.05), b[2], b[5]])


## The feet go up the steps of a raised floor on a slope: full height at u0, nothing at u1.
func _wedge(b: Array) -> void:
	var pts := PackedVector3Array()
	for v in [b[1], b[4]]:
		pts.append(at(_cur, b[0], v, b[2]))
		pts.append(at(_cur, b[0], v, b[5]))
		pts.append(at(_cur, b[3], v, b[2]))
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	_room_body.add_child(cs)


func _room_floors() -> Array[int]:
	var out: Array[int] = []
	for k in [_floor - 1, _floor, _floor + 1]:
		if k >= 0 and k < _levels.size() - 1:
			out.append(k)
	return out


## Boxes of a floor's rooms and furniture: [u0, v0, y0, u1, v1, y1, solid, colour, glow, tag]. w122-rooms: furnished by kind (_room_boxes_w122); W122_OLD=1 the wave 121 boxes.
func _room_boxes(k: int) -> Array:
	if not rooms_on:
		return _room_boxes_old(k)
	var key := "%d:%d:%s:%s:%s:%s" % [(_cur["lot"] as CityLayout.Lot).index, k, w134, crit_on, TowerDress.enabled, plan_on]
	if _box_cache.has(key):
		return _box_cache[key]
	_seats = []
	var out := _room_boxes_w122(k)
	if TowerDress.enabled:
		_back_rooms(out, k)
	_box_cache[key] = out
	_seat_cache[k] = _seats
	return out


static var plan_on := OS.get_environment("W150P_OLD") != "1"      ## w150-rooms checker: corridors and rooms in what was one open hall (TowerRooms)
var _box_cache := {}
var _seat_cache := {}               ## floor -> TowerRooms.seats
var _seats: Array = []
var _crowd: InteriorPeople          ## the street's skinned people in the open building: its three people and those who use the rooms


## Is this floor laid out by TowerRooms?
func _planned(k: int) -> bool:
	return plan_on and TowerDress.enabled and w134 and rooms_on and not _cur.is_empty() and TowerRooms.MID.has(_cur["kind"]) and k < _levels.size() - 1 and not (k == 0 and _cur["kind"] == &"shopflat")


func _plan(out: Array, k: int) -> TowerRooms:
	var r := TowerRooms.new()
	r.out = out
	r.y = _levels[k] + (0.016 if k == 0 else 0.0)             # (the street floor's tiles lie 15 mm proud)
	r.cy = _levels[k + 1] - SLAB
	r.rng.seed = (_cur["lot"] as CityLayout.Lot).index * 7919 + k * 104729 + 5
	return r


## w150-rooms: every floor has its back rooms behind the stairs and lift: a tiled toilet, and where there is width a kitchen; each behind a door that opens. The lobby and
## the show floors also get columns, and the front corners are cut with an angled wall.
func _back_rooms(out: Array, k: int) -> void:
	var tw := _cur
	var kind: StringName = tw["kind"]
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var y := _levels[k]
	var ceil_y := _levels[k + 1] - SLAB
	var u_free := SHAFT_L + LIFT_BAY.size.x + SW_T + 0.6
	var free := iu - u_free
	var d := 2.7
	var paint := Color(0.66, 0.64, 0.58)
	if free >= 3.3:
		var wc := iu - 3.0
		var kit := free >= 6.6
		var left := iu - 6.4 if kit else wc
		var i := out.size() - 1
		while i >= 0:                                   # what stood there makes way
			var b: Array = out[i]
			if b[9] != &"wall" and float(b[3]) > left - 0.2 and float(b[1]) < d + 0.2:
				out.remove_at(i)
			i -= 1
		var rooms := [[wc, iu]]
		if kit:
			rooms.append([left, wc])
		for r: Array in rooms:
			var a: float = r[0]
			var b2: float = r[1]
			var gap := (a + b2) * 0.5
			_bx(out, a - 0.08, 0.0, y, a + 0.08, d, ceil_y, true, paint, &"wall")
			_bx(out, a + 0.08, d - 0.08, y, gap - 0.6, d + 0.08, ceil_y, true, paint, &"wall")
			_bx(out, gap + 0.6, d - 0.08, y, b2, d + 0.08, ceil_y, true, paint, &"wall")
			_bx(out, gap - 0.6, d - 0.08, y + DOOR_H - 0.6, gap + 0.6, d + 0.08, ceil_y, true, paint, &"wall")
			_bx(out, gap - 0.6, d - 0.08, y, gap + 0.6, d + 0.08, y + DOOR_H - 0.6, false, paint, &"door")
		# the toilet: tiles, a bowl, a basin with a mirror
		_bx(out, iu - 0.04, 0.02, y, iu - 0.01, d - 0.1, y + 1.9, false, Color(0.75, 0.86, 0.9), &"tilewall")
		_bx(out, wc + 0.09, 0.01, y, iu, 0.04, y + 1.9, false, Color(0.75, 0.86, 0.9), &"tilewall")
		_bx(out, iu - 0.85, 0.08, y, iu - 0.35, 0.75, y + 0.85, true, Color(0.9, 0.9, 0.92), &"toilet")
		_bx(out, wc + 0.25, 0.06, y, wc + 0.85, 0.5, y + 0.9, true, Color(0.9, 0.9, 0.92), &"sink")
		if kit:
			_bx(out, left + 0.12, 0.08, y, left + 0.74, 1.9, y + 0.9, true, Color(0.85, 0.84, 0.8), &"kitchen")
			_bx(out, wc - 0.85, 0.08, y, wc - 0.12, 0.75, y + 1.9, true, Color(0.9, 0.9, 0.92), &"fridge")
	if (k == 0 and kind != &"house" and kind != &"shopflat" and kind != &"warehouse") or kind == &"warehouse":
		var du := door_u(tw)
		for cu: float in [du - 2.6, du + (2.6 if kind == &"warehouse" else 5.3)]:          # (not at du + 2.6: there the customer stands before the desk)
			if cu > 1.5 and cu < iu - 1.5:
				var cvv := iv - 2.4
				if not _overlaps(out, cu - 0.35, cvv - 0.35, cu + 0.35, cvv + 0.35, y):
					_bx(out, cu - 0.28, cvv - 0.28, y, cu + 0.28, cvv + 0.28, ceil_y, true, Color(0.82, 0.78, 0.7), &"column")


static func _overlaps(out: Array, u0: float, v0: float, u1: float, v1: float, y: float) -> bool:
	for b: Array in out:
		if b[6] and float(b[0]) < u1 and float(b[3]) > u0 and float(b[1]) < v1 and float(b[4]) > v0 and float(b[2]) < y + 1.0:
			return true
	return false


static var _shadow_mat: ShaderMaterial


static func _shadow_material() -> ShaderMaterial:
	if _shadow_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, blend_mul, depth_draw_never, cull_disabled, fog_disabled;\nvoid fragment() { ALBEDO = COLOR.rgb; }\n"
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = sh
	return _shadow_mat


func _set_lamps() -> void:
	if _mat == null or _cur.is_empty():
		return
	var tw := _cur
	_mat.set_shader_parameter(&"lamp_o", at(tw, 3.0, SHAFT_W + 2.0, 0.0))
	_mat.set_shader_parameter(&"lamp_t", tw["t"])
	_mat.set_shader_parameter(&"lamp_n", tw["n"])
	var kind: StringName = tw["kind"]
	_mat.set_shader_parameter(&"floor_layer", 1.0 if kind == &"office" or kind == &"hotel" else (5.0 if kind == &"warehouse" else 0.0))
	_mat.set_shader_parameter(&"lamp_col", Color(0.92, 0.96, 1.0) if kind == &"office" or kind == &"warehouse" else Color(1.0, 0.92, 0.8))
	var n_lv := _levels.size()
	_mat.set_shader_parameter(&"storey", Vector4(_levels[1] - SLAB, _levels[2] - _levels[1] - SLAB if n_lv > 2 else 3.2, top_of(tw) - PARAPET_H, _levels[n_lv - 2]))
	var dead := PackedVector3Array()
	dead.resize(8)
	dead.fill(Vector3(0.0, 0.0, -1000.0))
	for i in mini(8, _dead.size()):
		dead[i] = _dead[_dead.size() - 1 - i]
	_mat.set_shader_parameter(&"dead", dead)


## Doors that open on the hero's floor (one node each; freed and made again when he changes floor).
func _build_doors() -> void:
	for d in _doors:
		if is_instance_valid(d):
			d.queue_free()
	_doors.clear()
	if not TowerDress.enabled or not rooms_on or _floor < 0 or _floor >= _levels.size() - 1:
		return
	var tw := _cur
	var t: Vector3 = tw["t"]
	var boxes := _room_boxes(_floor)
	var holes: Array = []                                    # [u0, v, width]
	for b: Array in boxes:
		if b[9] == &"door":
			holes.append([float(b[0]), (float(b[1]) + float(b[4])) * 0.5, float(b[3]) - float(b[0])])
		elif b[9] == &"wall" and absf(float(b[2]) - (_levels[_floor] + DOOR_H - 0.6)) < 0.02:
			holes.append([float(b[0]), (float(b[1]) + float(b[4])) * 0.5, float(b[3]) - float(b[0])])
	var done := {}
	for h: Array in holes:
		var key := Vector2i(roundi(float(h[0]) * 10.0), roundi(float(h[1]) * 10.0))
		if done.has(key):
			continue
		done[key] = true
		var door := RoomDoor.make(float(h[2]), DOOR_H - 0.62, {&"hotel": Color(0.1, 0.05, 0.03), &"office": Color(0.16, 0.2, 0.23), &"warehouse": Color(0.14, 0.2, 0.22)}.get(tw["kind"], Color(0.36, 0.34, 0.3)))
		door.position = at(tw, h[0], h[1], _levels[_floor] + 0.01)
		door.rotation.y = atan2(-t.z, t.x)
		add_child(door)
		_doors.append(door)


## REPAIR CITY while the hero stands in a building: everything in it is whole again.
func mend() -> void:
	_dead.clear()
	if not _cur.is_empty() and _mesh != null:
		_build_mesh()


func is_broken(floor_y: float, idx: int) -> bool:
	return not _cur.is_empty() and (broken.get((_cur["lot"] as CityLayout.Lot).index, {}) as Dictionary).has("%d:%d" % [roundi(floor_y * 10.0), idx])


## w150-rooms: a shot or a blast inside: the lamp near it goes out, the screens, bottles and plants near it break.
func damage_at(p: Vector3, r := 0.6) -> bool:
	if _cur.is_empty() or not TowerDress.enabled or not inside(p) or _floor < 0 or _floor >= _levels.size() - 1:
		return false
	var tw := _cur
	var k := clampi(floor_of(p.y - 0.3), 0, _levels.size() - 2)
	var y := _levels[k]
	var cy := _levels[k + 1] - SLAB
	var q := uv_of(tw, p)
	var hit := false
	if p.y > cy - 0.5 - r * 0.5:
		var c := Vector2(roundf((q.x - 3.0) / 5.0), roundf((q.y - SHAFT_W - 2.0) / 5.0))
		var lp := Vector2(3.0 + c.x * 5.0, SHAFT_W + 2.0 + c.y * 5.0)
		var v := Vector3(c.x, c.y, cy)
		if lp.distance_to(q) < r + 0.4 and lp.x < inner_u(tw) - 1.0 and lp.x > 2.0 and lp.y < inner_v(tw) - 1.0 and not _dead.has(v):
			_dead.append(v)
			DamageLedger.smash((tw["lot"] as CityLayout.Lot).index, "L%d:%d:%d" % [int(c.x), int(c.y), roundi(cy * 10.0)])
			hit = true
	var idx := 0
	var store: Dictionary = broken.get((tw["lot"] as CityLayout.Lot).index, {})
	for b: Array in _room_boxes(k):
		idx += 1
		if not [&"screen", &"tv", &"plant", &"table", &"nightstand"].has(b[9]):
			continue
		var key := "%d:%d" % [roundi(y * 10.0), idx]
		if store.has(key):
			continue
		var near := Vector3(clampf(q.x, b[0], b[3]), clampf(p.y, b[2], float(b[5]) + 0.35), clampf(q.y, b[1], b[4]))
		if near.distance_to(Vector3(q.x, p.y, q.y)) < r * 0.6:
			store[key] = true
			DamageLedger.smash((tw["lot"] as CityLayout.Lot).index, key)
			hit = true
	if hit:
		if not DamageLedger.on:
			broken[(tw["lot"] as CityLayout.Lot).index] = store
		Haptics.play(&"heavy_hit", 0.6)          # glass and wood give way: felt
		_build_mesh()
		Sfx.play(&"impact_glass", -6.0)
		if FX != null:
			FX.burst(p, Color(0.8, 0.9, 1.0), 14, 3.0, 0.5, 9.0, 0.5)
	return hit


func _room_boxes_old(k: int) -> Array:
	var tw := _cur
	var kind: StringName = tw["kind"]
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var y := _levels[k]
	var ceil_y := _levels[k + 1] - SLAB
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (tw["lot"] as CityLayout.Lot).index * 131 + k
	var wall_c := Color(0.62, 0.6, 0.56) if kind == &"office" else (Color(0.66, 0.55, 0.45) if kind == &"apartment" else Color(0.42, 0.4, 0.5))
	var wood := Color(0.42, 0.28, 0.17)
	if k == 0:
		# lobby: a reception desk beside the door, planters, a light bench
		var du := door_u(tw)
		out.append([du + 2.2, iv - 4.2, y, du + 4.6, iv - 3.4, y + 1.05, true, wood, false])
		out.append([du + 2.3, iv - 4.15, y + 1.05, du + 4.5, iv - 3.45, y + 1.12, false, Color(0.9, 0.85, 0.7), true])
		out.append([1.0, iv - 1.5, y, 1.8, iv - 0.7, y + 0.9, true, Color(0.18, 0.4, 0.2), false])
		out.append([iu - 1.8, iv - 1.5, y, iu - 1.0, iv - 0.7, y + 0.9, true, Color(0.18, 0.4, 0.2), false])
		out.append([du - 5.0, SHAFT_W + 3.5, y, du + 1.0, SHAFT_W + 4.1, y + 0.45, true, Color(0.25, 0.25, 0.3), false])
		return out
	# rooms along the street side: a corridor wall with a door gap per room, separators
	var band := minf(7.0, iv - SHAFT_W - 5.0)
	var cv := iv - band
	var nroom := clampi(int(iu / 6.5), 2, 5)
	var rw := iu / nroom
	for i in nroom:
		var u0 := i * rw
		var gap := u0 + rw * 0.5
		out.append([u0, cv - 0.08, y, gap - 0.6, cv + 0.08, ceil_y, true, wall_c, false])
		out.append([gap + 0.6, cv - 0.08, y, u0 + rw, cv + 0.08, ceil_y, true, wall_c, false])
		out.append([gap - 0.6, cv - 0.08, y + DOOR_H - 0.6, gap + 0.6, cv + 0.08, ceil_y, true, wall_c, false])
		if i > 0:
			out.append([u0 - 0.08, cv, y, u0 + 0.08, iv, ceil_y, true, wall_c, false])
		# room furniture against the street wall (away from the door gap)
		match kind:
			&"office":
				out.append([u0 + 0.6, iv - 1.4, y, u0 + rw - 0.6, iv - 0.6, y + 0.75, true, wood, false])
				out.append([u0 + rw * 0.5 - 0.4, iv - 1.2, y + 0.75, u0 + rw * 0.5 + 0.2, iv - 1.15, y + 1.2, false, Color(0.5, 0.8, 1.0), true])
			&"apartment":
				out.append([u0 + 0.5, iv - 2.4, y, u0 + 2.1, iv - 0.3, y + 0.55, true, Color(0.75, 0.72, 0.8), false])
				out.append([u0 + rw - 1.5, iv - 1.0, y, u0 + rw - 0.4, iv - 0.4, y + 1.9, true, wood, false])
			_:
				out.append([u0 + 0.6, iv - 2.2, y, u0 + 2.4, iv - 0.5, y + 0.5, true, Color(0.55, 0.15, 0.2), false])
				out.append([u0 + rw - 1.2, iv - 1.2, y, u0 + rw - 0.4, iv - 0.4, y + 0.75, true, wood, false])
	# the open floor between the stairwell and the rooms
	var v0 := SHAFT_W + 2.4
	var v1 := cv - 1.6
	var u_from := SHAFT_L + LIFT_BAY.size.x + 1.4
	var gu := u_from
	while gu + 1.6 < iu - 1.0 and v1 - v0 > 1.0:
		var gv := v0
		while gv + 0.8 < v1:
			match kind:
				&"office":
					out.append([gu, gv, y, gu + 1.6, gv + 0.8, y + 0.75, true, Color(0.75, 0.74, 0.7), false])
					out.append([gu + 0.5, gv + 0.15, y + 0.75, gu + 1.1, gv + 0.2, y + 1.15, false, Color(0.45, 0.75, 1.0), true])
				&"apartment":
					if rng.randf() < 0.5:
						out.append([gu, gv, y, gu + 2.0, gv + 0.8, y + 0.7, true, Color(0.3, 0.35, 0.5), false])
				_:
					out.append([gu + 0.3, gv, y, gu + 1.2, gv + 0.9, y + 0.72, true, Color(0.2, 0.18, 0.16), false])
			gv += 3.2
		gu += 3.6
	return out


# --- w122-rooms: people on the floors -------------------------------------------------------------------------------------
## While the hero is inside: up to ACTOR_MAX people at the desks / at home on his floor (pooled InteriorCivilian, standing, lit by the tower's own material), and in FOE_CHANCE of
## the towers two armed men on the top floor (EnemyManager operatives, unaware until they see him; they stand on that floor: TowerFloors.floor_under). All go when the tower closes.
func _people(in_now: bool) -> void:
	if not in_now:
		return
	if _peopled != _floor:
		_peopled = _floor
		_place_actors()
		if w134:
			_loot(_floor)
	var tw := _cur
	var lot: CityLayout.Lot = tw["lot"]
	if w134 and _foes.is_empty():
		_spawn_foes()                      # w134: the men on the lot's foe floor (any floor); the wave 122 top-floor group below comes on top of them
	if (_foes.is_empty() or (w134 and not _top_tried)) and tw["kind"] != &"house" and _levels.size() >= 4 and fposmod(sin(float(lot.index) * 12.9898 + 122.0 * 78.233) * 43758.5453, 1.0) < FOE_CHANCE and Game.enemies is EnemyManager:
		var top := _levels.size() - 2
		var iu := inner_u(tw)
		var iv := inner_v(tw)
		_foes.append(null)                 # tried once per opening (a full enemy cap does not retry every scan)
		_top_tried = true
		var tv := SHAFT_W + 1.6 + (iv - SHAFT_W - 9.0) * 0.5
		if critic134:
			tv = clampf(tv, SHAFT_W + SW_T + 1.0, maxf(iv - 1.5, SHAFT_W + SW_T + 1.0))     # w134-critic: a narrow building (iv < 11.6) put this group INSIDE the stairwell / lift block
		if _planned(top):
			tv = SHAFT_W + 1.55
		for f in ([] if w134 and foe_floor == top else [0.55, 0.85]):
			var slot := "t%d" % int(f * 100.0)
			if memory_on and _memo()["gone"].has(slot):
				continue                   # w137-world: killed (or gone after the hero) on an earlier visit
			var d := (Game.enemies as EnemyManager).spawn(&"operative", at(tw, iu * f, tv, _levels[top]), false)
			if d != null:
				_foes.append(d)
				_slots[d] = slot
	for c in _actors:
		if c.active:
			c.tick(0.2)


## w134: the floor the armed men of this building hold (-1: none): any floor above the street, chosen by the lot (owner: "enemies ... on any floor").
static func foe_floor_of(tw: Dictionary) -> int:
	var lot: CityLayout.Lot = tw["lot"]
	var lv := levels_of(lot, top_of(tw))
	var nfl := lv.size() - 2
	if nfl < 1 or _h01(lot.index, 134) >= FOE_CHANCE_W134:
		return -1
	return 1 + mini(nfl - 1, int(_h01(lot.index, 135) * nfl))


static func _h01(i: int, salt: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)


## w134: two or three armed men on the building's foe floor, in its open floor between the stairwell and the rooms (furniture and the room walls are their cover and the hero's).
func _spawn_foes() -> void:
	var tw := _cur
	_foes.append(null)                     # tried once per opening (a full enemy cap does not retry every scan)
	foe_floor = foe_floor_of(tw)
	if foe_floor < 0 or not (Game.enemies is EnemyManager):
		return
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var u_free := SHAFT_L + LIFT_BAY.size.x + SW_T + 1.2
	var v := clampf(SHAFT_W + 1.6 + (iv - SHAFT_W - 9.0) * 0.5, SHAFT_W + 1.3, iv - 2.0)
	if _planned(foe_floor):
		v = SHAFT_W + 1.55                 # the stair hall: the rooms beyond it have walls now
	var n := 3 if iu > 22.0 else 2
	for i in n:
		var u := lerpf(u_free, iu - 1.2, (i + 0.5) / n)
		if memory_on and _memo()["gone"].has("f%d" % i):
			continue                       # w137-world: killed (or gone after the hero) on an earlier visit
		var d := (Game.enemies as EnemyManager).spawn(&"operative", at(tw, u, v, _levels[foe_floor]), false)
		if d != null:
			_foes.append(d)
			_slots[d] = "f%d" % i


## w134: a health or energy pack in a room of floor k the first time the hero reaches it (about half the floors; the roof too).
func _loot(k: int) -> void:
	if _looted.has(k) or not (Game.missions is Missions):
		return
	_looted[k] = true
	var tw := _cur
	var lot: CityLayout.Lot = tw["lot"]
	if _h01(lot.index * 31 + k, 136) >= LOOT_CHANCE:
		return
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var y := _levels[clampi(k, 0, _levels.size() - 1)]
	var u := lerpf(SHAFT_L + LIFT_BAY.size.x + 2.0, iu - 1.5, _h01(lot.index + k, 137))
	var v := iv - minf(7.0, iv - SHAFT_W - 5.0) - 0.8 if k < _levels.size() - 1 else iv * 0.6     # the corridor in front of the room doors (kept clear on every kind)
	if _planned(k) and k > 0:                                # in a doorway's lane, not inside a sofa
		var nroom := clampi(int(iu / 6.5), 2, 5)
		u = (clampi(int(u / iu * nroom), 0, nroom - 1) + 0.5) * iu / nroom
	(Game.missions as Missions).drop(&"health" if _h01(lot.index + k, 138) < 0.6 else &"energy", at(tw, u, v, y + 0.4))
	loot_drops += 1


func _place_actors() -> void:
	var tw := _cur
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var y := _levels[clampi(_floor, 0, _levels.size() - 2)]
	if _floor >= _levels.size() - 1:
		for c in _actors:
			c.deactivate()
			_no_body(c)
		if _crowd != null:
			_crowd.visible = false
		return
	if _actor_mat == null:
		_actor_mat = ShaderMaterial.new()
		_actor_mat.shader = SHADER
		_actor_mat.set_shader_parameter(&"actors", 1.0)
	var spots: Array[Vector3] = []
	var u0 := SHAFT_L + LIFT_BAY.size.x + 2.0
	for i in ACTOR_MAX:
		var u := lerpf(u0, iu - 1.5, (i + 0.5) / ACTOR_MAX)
		spots.append(at(tw, u, (SHAFT_W + 2.1 if w134 else SHAFT_W + 1.4) + (0.15 if _planned(_floor) else float(i % 2) * 1.0), y))      # w134: off the walk line along the stairwell wall
	while _actors.size() < ACTOR_MAX:
		var c := InteriorCivilian.new()
		c.name = "TowerPerson%d" % _actors.size()
		add_child(c)
		_actors.append(c)
	var lot: CityLayout.Lot = tw["lot"]
	for i in _actors.size():
		var c := _actors[i]
		c.setup(lot.index * 7 + i)
		if i == 0 and _floor == 0 and tw.has("vendor"):
			# w137-world: the shopkeeper behind the counter / the desk, facing the customer (one of the floor's people: no extra body)
			var kd := buy_pos(tw) - keeper_pos(tw)
			c.activate(&"vendor", keeper_pos(tw), atan2(-kd.x, -kd.z), Color(1.0, 0.8, 0.35))
			_keeper = c
		else:
			if c == _keeper:
				_keeper = null
			c.activate(&"civilian", spots[i], float(i) * 2.1 + atan2((tw["n"] as Vector3).x, (tw["n"] as Vector3).z))
		c.light_with(null)
		for m in c.find_children("Body", "MeshInstance3D", false, false):
			(m as MeshInstance3D).material_override = _actor_mat
	_place_crowd(y)


## w150-rooms checker: the building's people are the street's skinned people (one draw call), and more of them sit, drink, work and watch where the plan has seats.
func _place_crowd(y: float) -> void:
	if not TowerDress.enabled or not InteriorPeople.available():
		return
	var warm: Color = Color(0.9, 0.95, 1.0) if _cur["kind"] == &"office" or _cur["kind"] == &"warehouse" else Color(1.0, 0.86, 0.68)
	if _crowd == null or _crowd_tier != Game.quality:
		if _crowd != null:
			_crowd.queue_free()
		_crowd = InteriorPeople.new()
		_crowd.name = "TowerCrowd"
		add_child(_crowd)
		_crowd.setup(Game.quality, warm * 2.2)
		_crowd_tier = Game.quality
	_crowd.visible = true
	_crowd.global_position = at(_cur, inner_u(_cur) * 0.5, inner_v(_cur) * 0.5, y)
	_crowd.actors.clear()
	_crowd.patrons.clear()
	for c in _actors:
		if c.active:
			_crowd.add_actor(c)
			_solid_person(c)
	_room_boxes(_floor)
	var ss: Array = _seat_cache.get(_floor, [])
	var cap: int = InteriorPeople.PATRONS_BY_TIER[clampi(Game.quality, 0, 2)]
	var order: Array = []
	var held := foe_floor == _floor                          # armed men hold this floor: nobody sits about
	for start in 3:
		for i in range(start, ss.size(), 3):
			order.append(ss[i])
	for i in mini(0 if held else cap, order.size()):
		var s: Array = order[i]
		var d := (_cur["t"] as Vector3) * (s[3] as Vector2).x + (_cur["n"] as Vector3) * (s[3] as Vector2).y
		_crowd.add_patron(at(_cur, s[0], s[1], y + float(s[2])), atan2(-d.x, -d.z), s[4], (_cur["lot"] as CityLayout.Lot).index * 31 + i)


var _crowd_tier := -1


## The hero does not walk through the people who stand in the building.
func _solid_person(c: InteriorCivilian) -> void:
	var b := c.get_node_or_null(^"Solid") as StaticBody3D
	if b == null:
		b = StaticBody3D.new()
		b.name = "Solid"
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.26
		cap.height = 1.7
		cs.shape = cap
		cs.position = Vector3(0.0, 0.87, 0.0)
		b.add_child(cs)
		c.add_child(b)
	b.collision_layer = FreedomData.RAMP_LAYER if FreedomData.solid_ramps else Game.L_WORLD          # the layer only the hero walks against: a bystander does not swallow the bullets meant for the gunman behind him


func _process(delta: float) -> void:
	_poll_job()
	if threaded and not InteriorFurniture.warmed() and InteriorFurniture.warm(4 if _again else 1) and _again and _job.is_empty():
		_build_mesh()
	if _crowd != null and _crowd.visible:
		_crowd.tick(delta)


## w137-world: the record of the open building (made on demand).
func _memo() -> Dictionary:
	var i := (_cur["lot"] as CityLayout.Lot).index
	if not memo.has(i):
		memo[i] = {"looted": {}, "gone": {}}
	return memo[i]


## w137-world: a man of this building who died (or was taken by the pool) is remembered: he is not there on the next visit.
func _track_foes() -> void:
	if not memory_on or _slots.is_empty():
		return
	for d in _slots.keys():
		if d == null or not is_instance_valid(d) or d.dead or not d.active:
			_memo()["gone"][_slots[d]] = true
			_slots.erase(d)


## w137-world: where the shopkeeper of a walk-in shop building stands (street floor): behind the counter of a SHOP AND FLATS (`_shop`), behind the reception desk of a
## tower's lobby; `buy_pos` is where the customer stands in front of him.
static func keeper_uv(tw: Dictionary) -> Vector2:
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var du := door_u(tw)
	if tw["kind"] == &"shopflat":
		var cu := du + 2.6 if du + 4.2 < iu else du - 3.3
		return Vector2(cu + 1.25 if cu > du else cu - 0.55, iv - 3.2)
	if tw["kind"] == &"house" or tw["kind"] == &"warehouse":
		return Vector2(clampf(du + 1.6, 1.0, iu - 1.0), iv - 2.6)
	return Vector2(du + 2.7, iv - 4.85)          # beside the reception chair


static func keeper_pos(tw: Dictionary) -> Vector3:
	var uv := keeper_uv(tw)
	return at(tw, uv.x, uv.y, 0.0)


static func buy_pos(tw: Dictionary) -> Vector3:
	var uv := keeper_uv(tw)
	var du := door_u(tw)
	if tw["kind"] == &"shopflat":
		var cu := du + 2.6 if du + 4.2 < inner_u(tw) else du - 3.3
		return at(tw, cu - 0.7 if cu > du else cu + 1.4, uv.y, 0.0)
	if tw["kind"] == &"house" or tw["kind"] == &"warehouse":
		return at(tw, uv.x - 1.6, uv.y, 0.0)
	return at(tw, uv.x, inner_v(tw) - 2.6, 0.0)


## w137-world: BUY beside the shopkeeper (every physics frame while he is there: a tap of the context button is one frame long).
func _shop_tick() -> void:
	shop_prompt = ""
	var p := Game.player
	if _keeper == null or not is_instance_valid(_keeper) or not _keeper.active or _cur.is_empty() or not _cur.has("vendor") or p == null or not is_instance_valid(p):
		return
	var kp := _keeper.global_position
	var pp: Vector3 = p.global_position
	if p.get(&"vehicle") != null or absf(pp.y - kp.y) > 1.5 or Vector2(pp.x - kp.x, pp.z - kp.z).length() > REACH_BUY:
		return
	var title := "%s %s" % [InteriorData.NAME_A[(_cur["lot"] as CityLayout.Lot).index % InteriorData.NAME_A.size()], InteriorData.title(_cur["vendor"])]
	shop_prompt = "BUY  %s" % title
	if Input.is_action_just_pressed(&"interact") and Game.state == &"play" and not InteriorGameplay.vendor_open:
		var ig := InteriorGameplay.instance
		if ig != null and is_instance_valid(ig.vendor_screen) and ig.vendor_screen.open(_cur["vendor"]):
			ig.vendor_screen.title_override = title


func _no_body(c: InteriorCivilian) -> void:
	var b := c.get_node_or_null(^"Solid") as StaticBody3D
	if b != null:
		b.collision_layer = 0


func _people_off(handoff := false) -> void:
	for c in _actors:
		if is_instance_valid(c):
			c.deactivate()
			_no_body(c)
	if _crowd != null:
		_crowd.visible = false
	_keeper = null
	shop_prompt = ""
	var mgr := Game.enemies as EnemyManager
	if memory_on and not _cur.is_empty():
		_track_foes()
		var m := _memo()
		for k in _looted:
			m["looted"][k] = true
		var out_n := 0
		for d in _slots.keys():
			if not handoff or mgr == null or not d.aware:
				continue                 # at his post: he goes with the building and is there again next time
			m["gone"][_slots[d]] = true  # after the hero: he leaves the building for good, an ordinary street enemy from here
			var tw := _cur
			if inside(d.global_position):
				var hp: float = d.hp
				var ty: StringName = d.type
				mgr.release(d)
				var e := mgr.spawn(ty, door_pos(tw, 1.6 + 1.2 * out_n) + (tw["t"] as Vector3) * (float(out_n % 2) * 2.0 - 1.0) * 0.9, true)
				if e != null:
					e.hp = minf(hp, e.max_hp)
				out_n += 1
			_foes.erase(d)               # (outside the walls already: he stays where he stands)
	_slots.clear()
	for d in _foes:
		if d != null and is_instance_valid(d) and mgr != null and d.active and not d.dead:
			mgr.release(d)
	_foes.clear()
	_peopled = -99
	_looted.clear()
	_top_tried = false
	foe_floor = -1


## The people this tower holds now (tests): {actors: Array of InteriorCivilian, foes: Array of Drone}.
func people() -> Dictionary:
	var a: Array = _actors.filter(func(c: InteriorCivilian) -> bool: return c.active)
	var f: Array = _foes.filter(func(d) -> bool: return d != null and is_instance_valid(d) and d.active and not d.dead)
	return {"actors": a, "foes": f}


# --- w122-rooms: furniture -------------------------------------------------------------------------------------------------
## Owner round 7: "buildings with interiors, stairs and detail". Every room is furnished by what the building is: OFFICE floors (desks with chairs and screens, meeting
## tables, filing shelves, plants), APARTMENTS / HOUSE (bedrooms with a bed, wardrobe and night stand; living rooms with a sofa, low table and TV; kitchens with a counter,
## stove, fridge, table and chairs), HOTEL rooms (bed, desk and chair, TV, armchair), STORAGE (shelf rows) and the LOBBY (reception desk with a chair and a screen, plants,
## benches, mail boxes). Own-made boxes in the tower's ONE merged mesh (no extra draw call: the HIGH death budget is at its limit), solid ones get a collider.
const WOOD := Color(0.42, 0.28, 0.17)
const DARK_WOOD := Color(0.28, 0.18, 0.11)
const METAL := Color(0.38, 0.4, 0.43)
const PLANT := Color(0.16, 0.42, 0.2)
const POT := Color(0.5, 0.3, 0.2)
const SCREEN := Color(0.45, 0.75, 1.0)


static func _bx(out: Array, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, solid: bool, col: Color, tag: StringName, glow := false) -> void:
	out.append([minf(u0, u1), minf(v0, v1), y0, maxf(u0, u1), maxf(v0, v1), y1, solid, col, glow, tag])


## A chair at (u, v) on floor y (seat solid, back facing +v when `back_plus`).
static func _chair(out: Array, u: float, v: float, y: float, back_plus: bool, col := Color(0.18, 0.2, 0.24)) -> void:
	_bx(out, u - 0.24, v - 0.24, y, u + 0.24, v + 0.24, y + 0.46, true, col, &"chair")
	var bv := v + 0.2 if back_plus else v - 0.2
	_bx(out, u - 0.24, bv - 0.04, y + 0.46, u + 0.24, bv + 0.04, y + 0.95, false, col * 0.85, &"chair")


static func _plant(out: Array, u: float, v: float, y: float) -> void:
	_bx(out, u - 0.25, v - 0.25, y, u + 0.25, v + 0.25, y + 0.45, true, POT, &"plant")
	_bx(out, u - 0.35, v - 0.35, y + 0.45, u + 0.35, v + 0.35, y + 1.3, false, PLANT, &"plant")


## A desk along u at (u0..u1, v0..v1) with a screen and a chair on the +v side when `chair_plus`.
static func _desk(out: Array, u0: float, v0: float, u1: float, v1: float, y: float, chair_plus: bool) -> void:
	_bx(out, u0, v0, y, u1, v1, y + 0.75, true, Color(0.74, 0.72, 0.68), &"desk")
	var um := (u0 + u1) * 0.5
	var sv := v0 + 0.12 if chair_plus else v1 - 0.12
	_bx(out, um - 0.3, sv - 0.03, y + 0.78, um + 0.3, sv + 0.03, y + 1.15, false, SCREEN, &"screen", true)
	_bx(out, um - 0.04, sv - 0.03, y + 0.75, um + 0.04, sv + 0.03, y + 0.8, false, METAL, &"screen")
	_chair(out, um, (v1 + 0.45) if chair_plus else (v0 - 0.45), y, chair_plus)


## Shelves along u (storage): uprights and three boards, boxes on them.
static func _shelf(out: Array, u0: float, u1: float, v0: float, v1: float, y: float, h := 2.0) -> void:
	_bx(out, u0, v0, y, u1, v1, y + 0.08, true, METAL, &"shelf")
	_bx(out, u0, v0, y, u0 + 0.06, v1, y + h, true, METAL, &"shelf")
	_bx(out, u1 - 0.06, v0, y, u1, v1, y + h, true, METAL, &"shelf")
	for i in 3:
		var yy := y + 0.6 + i * 0.6
		_bx(out, u0, v0, yy, u1, v1, yy + 0.04, true, METAL, &"shelf")
		var bu := u0 + 0.15
		while bu + 0.5 < u1 - 0.1:
			_bx(out, bu, v0 + 0.06, yy + 0.04, bu + 0.42, v1 - 0.06, yy + 0.34, false, Color(0.62, 0.48, 0.3) if int(bu * 3.0 + i) % 2 == 0 else Color(0.5, 0.42, 0.34), &"shelf")
			bu += 0.55


func _room_boxes_w122(k: int) -> Array:
	var tw := _cur
	var kind: StringName = tw["kind"]
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var y := _levels[k]
	var ceil_y := _levels[k + 1] - SLAB
	var out: Array = []
	var wall_c := Color(0.62, 0.6, 0.56) if kind == &"office" else (Color(0.66, 0.55, 0.45) if kind == &"apartment" or kind == &"house" or kind == &"shopflat" else Color(0.42, 0.4, 0.5))
	if plan_on and TowerDress.enabled:
		wall_c = {&"hotel": Color(0.46, 0.41, 0.33), &"office": Color(0.5, 0.52, 0.53), &"warehouse": Color(0.42, 0.42, 0.41)}.get(kind, Color(0.55, 0.5, 0.42))
	var du := door_u(tw)
	var lot_i := (tw["lot"] as CityLayout.Lot).index
	var u_free := SHAFT_L + LIFT_BAY.size.x + SW_T + 0.6          # beyond the stairwell and the lift bay
	if w134 and kind == &"warehouse":
		_hall(out, k, y, iu, iv, du, u_free)
		if plan_on and TowerDress.enabled and rooms_on:
			var hr := _plan(out, k)
			hr.hall(k, iu, iv, du)
			_seats = hr.seats
		return out
	if w134 and k == 0 and kind == &"shopflat":
		_shop(out, y, iu, iv, du, u_free)
		if plan_on and TowerDress.enabled and rooms_on:
			var sr := _plan(out, k)
			sr.shop(iu, iv, du)
			_seats = sr.seats
		return out
	if k == 0 and kind != &"house":
		# LOBBY: reception desk with a chair and a screen beside the door, plants by the door and the walls, benches, mail boxes on the stair wall
		_bx(out, du + 2.2, iv - 4.2, y, du + 4.6, iv - 3.4, y + 1.05, true, WOOD, &"desk")
		_bx(out, du + 2.3, iv - 4.15, y + 1.05, du + 4.5, iv - 3.45, y + 1.12, false, Color(0.9, 0.85, 0.7), &"desk", true)
		_bx(out, du + 3.1, iv - 4.05, y + 1.12, du + 3.7, iv - 4.0, y + 1.45, false, SCREEN, &"screen", true)
		_chair(out, du + 3.4, iv - 4.9, y, false)
		_plant(out, 1.4, iv - 1.1, y)
		_plant(out, iu - 1.4, iv - 1.1, y)
		_plant(out, maxf(u_free, du - 3.2), iv - 1.1, y)
		_bx(out, du - 5.0, SHAFT_W + 3.5, y, du + 1.0, SHAFT_W + 4.1, y + 0.45, true, Color(0.25, 0.25, 0.3), &"bench")
		_bx(out, u_free, 0.05, y, u_free + 2.4, 0.45, y + 1.6, true, METAL, &"mail")
		_bx(out, u_free + 0.1, 0.44, y + 0.2, u_free + 2.3, 0.47, y + 1.5, false, Color(0.55, 0.5, 0.35), &"mail")
		_plant(out, iu - 1.2, 1.2, y)
		if _planned(k):
			var i0 := out.size() - 1
			while i0 >= 0:                              # the bench stood across the way in, the plant where the raised lounge is
				if out[i0][9] == &"bench" or (out[i0][9] == &"plant" and float(out[i0][0]) < 2.2):
					out.remove_at(i0)
				i0 -= 1
			var lr := _plan(out, k)
			lr.lobby(kind, iu, iv, du, wall_c)
			_seats = lr.seats
		return out
	var plan: TowerRooms = _plan(out, k) if _planned(k) else null
	var gaps: Array = []
	# rooms along the street side: a corridor wall with a door gap per room, separators
	var band := minf(7.0, iv - SHAFT_W - 5.0)
	var cv := iv - band
	var nroom := clampi(int(iu / 6.5), 2, 5)
	var rw := iu / nroom
	var j := 0
	var bnd: Array[float] = []
	for i in nroom + 1:
		var bu := i * rw
		# w122-critic: a separator wall that fell on the street door (du = iu / 2 with an even room count) stood across the door path of every 2-room house
		if crit_on and k == 0 and i > 0 and i < nroom and absf(bu - du) < 1.5:
			bu = du + 1.5 if bu >= du else du - 1.5
		bnd.append(bu)
	for i in nroom:
		var u0 := bnd[i]
		var u1 := bnd[i + 1]
		var hall := k == 0 and du > u0 and du <= u1                 # the house's street door opens into a hall: kept clear, its inner doorway in line with the street door
		var gap := clampf(du, u0 + 0.8, u1 - 0.8) if hall else (u0 + u1) * 0.5
		_bx(out, u0, cv - 0.08, y, gap - 0.6, cv + 0.08, ceil_y, true, wall_c, &"wall")
		_bx(out, gap + 0.6, cv - 0.08, y, u1, cv + 0.08, ceil_y, true, wall_c, &"wall")
		_bx(out, gap - 0.6, cv - 0.08, y + DOOR_H - 0.6, gap + 0.6, cv + 0.08, ceil_y, true, wall_c, &"wall")
		if i > 0:
			_bx(out, u0 - 0.08, cv, y, u0 + 0.08, iv, ceil_y, true, wall_c, &"wall")
		var a := u0 + 0.12 + (0.08 if i > 0 else 0.0)         # inner corners of the room
		var b := u1 - 0.12 - (0.08 if i < nroom - 1 else 0.0)
		var what := &"hall" if hall else _room_kind(kind, k, j)
		gaps.append(gap)
		if not hall:
			j += 1
			if plan != null:
				var fr: Array = TowerRooms.FRONT[kind]
				plan._room(fr[(j - 1 + (k * 3 + lot_i) * (2 if kind == &"hotel" else 0)) % fr.size()] if kind == &"hotel" else fr[(j - 1 + (0 if k < 2 else k + lot_i)) % fr.size()], kind, u0 + (0.09 if i > 0 else 0.01), cv + 0.09, u1 - (0.09 if i < nroom - 1 else 0.01), iv - 0.02, gap)
				continue
		match what:
			&"hall":
				var far := a if du - a > b - du else b - 0.5                  # a shoe / coat shelf on the far side of the door path
				if absf(far + 0.25 - du) > 1.6:
					_shelf(out, far, far + 0.5, cv + 0.4, iv - 1.0, y, 1.6)
					_plant(out, far + 0.25, iv - 0.5, y)
			&"office":
				_desk(out, a + 0.3, iv - 1.3, b - 0.3, iv - 0.5, y, false)          # a long desk under the windows, chair toward the room
				_shelf(out, a, a + 1.6, cv + 0.12, cv + 0.55, y)
				_plant(out, b - 0.5, cv + 0.6, y)
			&"meeting":
				_bx(out, a + 0.9, cv + 1.6, y, b - 0.9, iv - 1.6, y + 0.74, true, DARK_WOOD, &"table")
				var cu := a + 1.2
				while cu < b - 1.1:
					_chair(out, cu, cv + 1.15, y, false)
					_chair(out, cu, iv - 1.15, y, true)
					cu += 0.9
				_bx(out, a + 0.02, cv + 1.4, y + 1.0, a + 0.06, iv - 1.4, y + 2.0, false, SCREEN * 0.6, &"screen", true)
			&"bedroom":
				_bx(out, a + 0.2, iv - 2.4, y, a + 1.8, iv - 0.25, y + 0.5, true, Color(0.75, 0.72, 0.8), &"bed")
				_bx(out, a + 0.2, iv - 0.45, y + 0.5, a + 1.8, iv - 0.25, y + 1.0, false, DARK_WOOD, &"bed")
				_bx(out, a + 0.35, iv - 0.95, y + 0.5, a + 1.65, iv - 0.5, y + 0.62, false, Color(0.92, 0.9, 0.86), &"bed")
				_bx(out, a + 1.95, iv - 0.75, y, a + 2.45, iv - 0.25, y + 0.55, true, WOOD, &"nightstand")
				_bx(out, b - 1.1, cv + 0.25, y, b - 0.1, cv + 1.6, y + 2.0, true, WOOD, &"wardrobe")
			&"living":
				_bx(out, a + 0.3, iv - 1.2, y, a + 2.5, iv - 0.3, y + 0.45, true, Color(0.3, 0.35, 0.5), &"sofa")
				_bx(out, a + 0.3, iv - 0.5, y + 0.45, a + 2.5, iv - 0.3, y + 0.9, true, Color(0.27, 0.31, 0.45), &"sofa")
				_bx(out, a + 0.8, iv - 2.3, y, a + 2.0, iv - 1.6, y + 0.4, true, DARK_WOOD, &"table")
				_bx(out, a + 0.6, cv + 0.2, y, a + 2.2, cv + 0.6, y + 0.55, true, DARK_WOOD, &"tv")
				_bx(out, a + 0.75, cv + 0.32, y + 0.6, a + 2.05, cv + 0.38, y + 1.35, false, SCREEN * 0.5, &"tv", true)
				_plant(out, b - 0.5, iv - 0.6, y)
			&"kitchen":
				_bx(out, a, cv + 1.4, y, a + 0.62, iv - 0.3, y + 0.9, true, Color(0.85, 0.84, 0.8), &"kitchen")
				_bx(out, a - 0.02, cv + 1.4, y + 0.9, a + 0.66, iv - 0.3, y + 0.94, false, Color(0.25, 0.25, 0.27), &"kitchen")
				_bx(out, a + 0.12, cv + 2.0, y + 0.94, a + 0.52, cv + 2.6, y + 0.97, false, Color(0.08, 0.08, 0.09), &"stove")
				_bx(out, a, cv + 0.25, y, a + 0.7, cv + 1.0, y + 1.9, true, Color(0.9, 0.9, 0.92), &"fridge")
				_bx(out, a + 1.6, iv - 2.6, y, b - 0.6, iv - 1.4, y + 0.74, true, WOOD, &"table")
				_chair(out, a + 2.0, iv - 2.95, y, false, WOOD)
				_chair(out, a + 2.0, iv - 1.05, y, true, WOOD)
			&"hotel":
				_bx(out, a + 0.3, iv - 2.4, y, a + 2.3, iv - 0.25, y + 0.55, true, Color(0.55, 0.15, 0.2), &"bed")
				_bx(out, a + 0.3, iv - 0.45, y + 0.55, a + 2.3, iv - 0.25, y + 1.1, false, DARK_WOOD, &"bed")
				_desk(out, b - 1.6, cv + 0.25, b - 0.2, cv + 0.85, y, true)
				_bx(out, b - 1.0, iv - 1.1, y, b - 0.3, iv - 0.4, y + 0.75, true, Color(0.45, 0.3, 0.2), &"armchair")
			_:
				_shelf(out, a + 0.2, b - 0.2, iv - 0.75, iv - 0.25, y)                  # storage
				_shelf(out, a + 0.2, b - 0.2, cv + 0.25, cv + 0.75, y)
	if plan != null:
		plan.middle(kind, k, iu, cv, du, gaps, wall_c)
		_seats = plan.seats
		return out
	# the open floor between the stairwell and the rooms
	var v0 := SHAFT_W + 2.4
	var v1 := cv - 1.6
	var gu := u_free + 0.8
	var row := 0
	while gu + 1.6 < iu - 1.0 and v1 - v0 > 1.6:
		var gv := v0 + 0.6
		while gv + 0.8 < v1 - 0.6:
			if w134 and gu < du + 1.5 and gu + 2.0 > du - 1.5:
				gv += 3.2
				continue                 # w134: the aisle from the street door / the floor's middle to the stair landing stays clear on every floor
			match kind:
				&"office":
					_desk(out, gu, gv, gu + 1.6, gv + 0.8, y, row % 2 == 0)
				&"hotel":
					_bx(out, gu + 0.2, gv, y, gu + 1.0, gv + 0.8, y + 0.72, true, Color(0.45, 0.3, 0.2), &"armchair")
					_bx(out, gu + 1.2, gv + 0.1, y, gu + 1.8, gv + 0.7, y + 0.45, true, DARK_WOOD, &"table")
				_:
					if (row + int(gv)) % 3 == 0:
						_plant(out, gu + 0.5, gv + 0.4, y)
					else:
						_bx(out, gu, gv, y, gu + 2.0, gv + 0.8, y + 0.45, true, Color(0.3, 0.35, 0.5), &"sofa")
			gv += 3.2
		gu += 3.6
		row += 1
	if kind == &"office" and iu - u_free > 4.0:
		_shelf(out, u_free, minf(iu - 0.5, u_free + 3.2), 0.05, 0.5, y)              # filing shelves on the back wall
	return out


## w134: a WAREHOUSE floor: rows of tall racks along u (an aisle at the street door's u and the corridor line kept clear), crates against the racks (cover in a fight).
func _hall(out: Array, k: int, y: float, iu: float, iv: float, du: float, u_free: float) -> void:
	var lot: CityLayout.Lot = _cur["lot"]
	var aisle := iv - minf(7.0, iv - SHAFT_W - 5.0) - 0.8
	var rv := SHAFT_W + 3.2
	var i := 0
	while rv + 0.9 < iv - 2.0:
		if rv < aisle + 1.0 and rv + 0.9 > aisle - 1.0:
			rv = aisle + 1.0
			continue
		var g0 := du - 1.5
		var g1 := du + 1.5
		if g0 - (u_free + 0.3) > 1.2:
			_shelf(out, u_free + 0.3, g0, rv, rv + 0.9, y, 2.4)
		if iu - 1.2 - g1 > 1.2:
			_shelf(out, g1, iu - 1.2, rv, rv + 0.9, y, 2.4)
		# a crate or two against the rack (1 m off it: the aisle stays 1.5 m wide)
		for j in 2:
			var cu := lerpf(u_free + 0.8, iu - 2.4, _h01(lot.index * 13 + k * 7 + i * 3 + j, 141))
			if absf(cu + 0.5 - du) < 2.2 or rv + 2.0 > iv - 0.5 or (rv + 0.9 < aisle + 1.0 and rv + 1.9 > aisle - 1.0):
				continue
			var tall := _h01(lot.index + k + i + j, 142) < 0.4
			_bx(out, cu, rv + 0.95, y, cu + 1.0, rv + 1.95, y + 1.05, true, Color(0.55, 0.4, 0.24), &"crate")
			if tall:
				_bx(out, cu + 0.1, rv + 1.05, y + 1.05, cu + 0.9, rv + 1.85, y + 1.9, true, Color(0.48, 0.36, 0.22), &"crate")
		rv += 3.4
		i += 1
	# pallets and a hazard stripe by the street door (street floor), a few barrels on the floors above
	if k == 0:
		_bx(out, du - 1.5, iv - 0.25, y, du - 1.1, iv - 0.05, y + 1.2, false, Color(0.9, 0.75, 0.1), &"stripe")
		_bx(out, du + 1.1, iv - 0.25, y, du + 1.5, iv - 0.05, y + 1.2, false, Color(0.9, 0.75, 0.1), &"stripe")
	else:
		_bx(out, iu - 1.0, iv - 1.6, y, iu - 0.3, iv - 0.9, y + 0.95, true, Color(0.25, 0.4, 0.55), &"barrel")


## w134: the SHOP on the street floor of a shop with flats above: a counter with a till by the door, shelves on the back wall, gondola rows (an aisle in line with the door),
## a lit cooler on the side wall.
func _shop(out: Array, y: float, iu: float, iv: float, du: float, u_free: float) -> void:
	var aisle := iv - minf(7.0, iv - SHAFT_W - 5.0) - 0.8
	var cu := du + 2.6 if du + 4.2 < iu else du - 3.3
	_bx(out, cu, iv - 4.6, y, cu + 0.7, iv - 1.8, y + 1.0, true, WOOD, &"counter")
	_bx(out, cu - 0.03, iv - 4.65, y + 1.0, cu + 0.73, iv - 1.75, y + 1.05, false, Color(0.85, 0.8, 0.7), &"counter")
	_bx(out, cu + 0.2, iv - 3.4, y + 1.05, cu + 0.5, iv - 3.1, y + 1.35, false, SCREEN, &"till", true)
	if iu - 0.4 - u_free > 1.5:
		_shelf(out, u_free + 0.2, iu - 0.4, 0.05, 0.55, y)
	var rv := SHAFT_W + 3.2
	var row := 0
	while rv + 0.8 < iv - 5.0:
		if rv < aisle + 1.0 and rv + 0.8 > aisle - 1.0:
			rv = aisle + 1.0
			continue
		var g0 := du - 1.5
		var g1 := du + 1.5
		if g0 - (u_free + 0.5) > 1.2:
			_shelf(out, u_free + 0.5, g0, rv, rv + 0.8, y, 1.5)
		if iu - 1.4 - g1 > 1.2 and not (cu > g1 and cu < iu):
			_shelf(out, g1, iu - 1.4, rv, rv + 0.8, y, 1.5)
		rv += 2.8
		row += 1
	_bx(out, iu - 0.75, SHAFT_W + 3.0, y, iu - 0.1, maxf(SHAFT_W + 4.5, iv - 5.2), y + 2.0, true, Color(0.75, 0.78, 0.8), &"cooler")
	_bx(out, iu - 0.78, SHAFT_W + 3.1, y + 0.2, iu - 0.74, maxf(SHAFT_W + 4.4, iv - 5.3), y + 1.9, false, Color(0.6, 0.9, 1.0), &"cooler", true)
	_plant(out, 1.2, iv - 1.0, y)


## What a room on floor k is (office floors mix offices and a meeting room; homes mix bedrooms, a living room and a kitchen; the house's street floor keeps a storage room).
static func _room_kind(kind: StringName, k: int, i: int) -> StringName:
	match kind:
		&"office":
			return &"meeting" if i % 3 == 1 else &"office"
		&"hotel":
			return &"hotel"
		&"warehouse":
			return &"storage"
		&"house", &"shopflat":
			return ([&"living", &"storage", &"kitchen", &"living", &"storage"] if k == 0 else [&"bedroom", &"kitchen", &"bedroom", &"storage", &"living"])[i % 5]
		_:
			return [&"bedroom", &"kitchen", &"living", &"bedroom", &"storage"][i % 5]


# --- mesh ----------------------------------------------------------------------------------------------------------------

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var nn := (b - a).cross(c - a).normalized()
	col.a = 1.0 if col.a > GLOW_A * 0.6 else 0.0      # only colours marked GLOW_A light up (Color() defaults to alpha 1)
	_v.append_array([a, c, b, a, d, c])          # Godot: clockwise is the front face
	for i in 6:
		_nm.append(nn)
		_c.append(col)
		_uv.append(Vector2(_cls, _cy))


## A face of the frame-aligned box, seen from outside (the six faces when `faces` is 63; bits: 1 -u, 2 +u, 4 -v, 8 +v, 16 bottom, 32 top).
func _mbox(u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, col: Color, faces := 63) -> void:
	var p := func(u: float, v: float, y: float) -> Vector3: return at(_cur, u, v, y)
	var flip := _flip()
	var q := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cc: Color) -> void:
		if flip:
			_quad(a, d, c, b, cc)
		else:
			_quad(a, b, c, d, cc)
	if faces & 32:
		q.call(p.call(u0, v0, y1), p.call(u0, v1, y1), p.call(u1, v1, y1), p.call(u1, v0, y1), col)
	if faces & 16:
		q.call(p.call(u0, v0, y0), p.call(u1, v0, y0), p.call(u1, v1, y0), p.call(u0, v1, y0), col * 0.7)
	if faces & 1:
		q.call(p.call(u0, v0, y0), p.call(u0, v1, y0), p.call(u0, v1, y1), p.call(u0, v0, y1), col * 0.85)
	if faces & 2:
		q.call(p.call(u1, v0, y0), p.call(u1, v0, y1), p.call(u1, v1, y1), p.call(u1, v1, y0), col * 0.85)
	if faces & 4:
		q.call(p.call(u0, v0, y0), p.call(u0, v0, y1), p.call(u1, v0, y1), p.call(u1, v0, y0), col * 0.92)
	if faces & 8:
		q.call(p.call(u0, v1, y0), p.call(u1, v1, y0), p.call(u1, v1, y1), p.call(u0, v1, y1), col * 0.92)


## The frame (t, n, up) is left-handed for half of the faces: then every quad winds the other way.
func _flip() -> bool:
	var t: Vector3 = _cur["t"]
	var n: Vector3 = _cur["n"]
	return t.cross(n).y > 0.0


## A wall plane at v = const (normal +v when `face_plus`) or u = const, with rectangular holes: cut into cells, holes left open. `holes`: Array of Rect2 (s, y) in the wall's own s.
func _wall(fixed_u: bool, at_c: float, s0: float, s1: float, y0: float, y1: float, holes: Array, plus: bool, col: Color) -> void:
	var ss := [s0, s1]
	var ys := [y0, y1]
	for h: Rect2 in holes:
		ss.append(clampf(h.position.x, s0, s1))
		ss.append(clampf(h.end.x, s0, s1))
		ys.append(clampf(h.position.y, y0, y1))
		ys.append(clampf(h.end.y, y0, y1))
	ss.sort()
	ys.sort()
	for i in ss.size() - 1:
		var a: float = ss[i]
		var b: float = ss[i + 1]
		if b - a < 0.005:
			continue
		for j in ys.size() - 1:
			var c: float = ys[j]
			var d: float = ys[j + 1]
			if d - c < 0.005:
				continue
			var m := Vector2((a + b) * 0.5, (c + d) * 0.5)
			var open := false
			for h: Rect2 in holes:
				if h.has_point(m):
					open = true
					break
			if open:
				continue
			if fixed_u:
				_mbox(at_c, a, c, at_c, b, d, col, 2 if plus else 1)
			else:
				_mbox(a, at_c, c, b, at_c, d, col, 8 if plus else 4)


## Window rects (s along this wall from its inner start, y) of the facade face whose inner plane is this wall, on the facade shader's grid.
func _windows(fw: float, s_off: float, k: int, style: int) -> Array:
	var out: Array = []
	var col_w := 2.4 if style == 4 else (1.5 if style == 3 else (1.7 if style == 2 else (2.1 if style == 1 else 2.6)))
	var w0: Vector2 = [Vector2(0.18, 0.22), Vector2(0.03, 0.26), Vector2(0.05, 0.10), Vector2(0.30, 0.08), Vector2(0.28, 0.24)][clampi(style, 0, 4)]
	var w1: Vector2 = [Vector2(0.82, 0.80), Vector2(0.97, 0.76), Vector2(0.95, 0.90), Vector2(0.70, 0.93), Vector2(0.72, 0.78)][clampi(style, 0, 4)]
	if _cur.has("b") and _cur["b"] != null:                                    # w150-city: the twelve building styles (arch_styles.gd): the holes sit behind the facade's new windows
		var st: Dictionary = ArchStyles.TABLE[_cur["b"].arch]
		col_w = float(st["col"])
		w0 = Vector2((st["win"] as Vector4).x, (st["win"] as Vector4).y)
		w1 = Vector2((st["win"] as Vector4).z, (st["win"] as Vector4).w)
	var ncol := maxf(2.0, floorf(fw / col_w + 0.5))
	var cw := fw / ncol
	var ya: float
	var yb: float
	if k == 0:
		ya = 0.9
		yb = _levels[1] - 1.3
	else:
		var fh := _levels[k + 1] - _levels[k] if k + 1 < _levels.size() - 1 else (_levels[k + 1] - PARAPET_H - _levels[k])
		ya = _levels[k] + fh * w0.y
		yb = _levels[k] + fh * w1.y
	for ci in int(ncol):
		out.append(Rect2(ci * cw + cw * w0.x - s_off, ya, cw * (w1.x - w0.x), yb - ya))
	return out


## w1242-street: one glass pane over a window hole of a wall plane (u = at_c when fixed_u, else v = at_c), clipped to the storey.
func _pane(fixed_u: bool, at_c: float, r: Rect2, y0: float, y1: float, framed := true) -> void:
	var a := clampf(r.position.y, y0, y1)
	var b := clampf(r.end.y, y0, y1)
	if b - a < 0.05 or r.size.x < 0.05:
		return
	var p := func(s: float, y: float) -> Vector3: return at(_cur, at_c, s, y) if fixed_u else at(_cur, s, at_c, y)
	var q0: Vector3 = p.call(r.position.x, a)
	var q1: Vector3 = p.call(r.end.x, a)
	var q2: Vector3 = p.call(r.end.x, b)
	var q3: Vector3 = p.call(r.position.x, b)
	_gl.append_array([q0, q2, q1, q0, q3, q2])
	glass_panes += 1
	if not framed:
		return
	# a slim dark frame and a transom bar on the inner wall face (the pane reads as a window, not a hole)
	var fc := Color(0.12, 0.12, 0.13)
	var cls := _cls
	_cls = 0.0
	var e := 0.06
	var m := (a + b) * 0.5 + 0.35
	for bar: Array in [[r.position.x, a, r.end.x, a + e], [r.position.x, b - e, r.end.x, b], [r.position.x, a, r.position.x + e, b], [r.end.x - e, a, r.end.x, b], [r.position.x, m - e * 0.5, r.end.x, m + e * 0.5]]:
		var c0: Vector3 = p.call(bar[0], bar[1])
		var c1: Vector3 = p.call(bar[2], bar[1])
		var c2: Vector3 = p.call(bar[2], bar[3])
		var c3: Vector3 = p.call(bar[0], bar[3])
		_quad(c0, c1, c2, c3, fc)
		_quad(c0, c3, c2, c1, fc)
	_cls = cls


static var threaded := DisplayServer.get_name() != "headless"       ## w150-rooms checker: the floor's mesh is made on a worker thread (half a second of work on a floor change was a stutter on the stairs)
var _job := {}                       ## {b: TowerFloors (only a bag of arrays, never in the tree), id: task, lot}
var _again := false
var _indoors := false                ## the hero is inside: only his own floor is furnished in the mesh (the others cannot be seen); from the street the floor above shows too
var _tier := 1                       ## LOW: plain boxes for small things, MED: bevels on what is big enough to show them
var jobs_done := 0


func _build_mesh() -> void:
	if _mesh == null:
		return
	_indoors = Game.player != null and is_instance_valid(Game.player) and inside((Game.player as Node3D).global_position)
	_tier = clampi(Game.quality, 0, 2)
	if not threaded:
		_compose()
		_apply(self)
		return
	if not InteriorFurniture.warmed():
		_again = true                  # (_process reads the last models first)
		return
	if not _job.is_empty():
		_again = true                  # one at a time: made again with the newest floor and damage when this one is done
		return
	_again = false
	for k in _room_floors():
		_room_boxes(k)                 # (made here once: the colliders use them too)
	var b := TowerFloors.new()
	b._cur = _cur
	b._levels = _levels.duplicate()
	b._floor = _floor
	b._indoors = _indoors
	b._tier = _tier
	b._ladders = _ladders.duplicate()
	b._box_cache = _box_cache.duplicate()
	b.broken = broken.duplicate(true)
	_job = {"b": b, "id": WorkerThreadPool.add_task(b._compose, true, "tower floor"), "lot": (_cur["lot"] as CityLayout.Lot).index}


func _poll_job(wait := false) -> void:
	if _job.is_empty() or not (wait or WorkerThreadPool.is_task_completed(_job["id"])):
		return
	WorkerThreadPool.wait_for_task_completion(_job["id"])
	var b: TowerFloors = _job["b"]
	var same: bool = _mesh != null and not _cur.is_empty() and (_cur["lot"] as CityLayout.Lot).index == int(_job["lot"])
	_job = {}
	if same and not wait:
		_apply(b)
		jobs_done += 1
	b.free()
	if not wait and _mesh != null and (_again or not same):
		_build_mesh()


## Everything the open tower shows, as arrays (no nodes touched: this runs on a worker thread).
func _compose() -> void:
	_gl.clear()
	glass_panes = 0
	_v.clear()
	_nm.clear()
	_c.clear()
	_uv.clear()
	_sh_v.clear()
	_sh_c.clear()
	_cls = 0.0
	var tw := _cur
	var lot: CityLayout.Lot = tw["lot"]
	var kind: StringName = tw["kind"]
	var style: int = tw["b"].style
	var iu := inner_u(tw)
	var iv := inner_v(tw)
	var top := top_of(tw) - PARAPET_H
	var fu := iu + 2.0 * IN               # facade widths along u and along v
	var fv := iv + 2.0 * IN
	var wall_c := Color(0.72, 0.7, 0.66) if kind == &"office" else (Color(0.74, 0.62, 0.5) if kind == &"apartment" else Color(0.48, 0.46, 0.58))
	if rooms_on:                          # w122-rooms: the office floors read near white on MED (post grade lifts them): warmer, darker walls; houses take the apartment palette
		wall_c = Color(0.56, 0.55, 0.52) if kind == &"office" else (Color(0.66, 0.55, 0.44) if kind == &"apartment" or kind == &"house" else wall_c)
		if plan_on and TowerDress.enabled:
			wall_c = {&"hotel": Color(0.46, 0.41, 0.33), &"office": Color(0.5, 0.52, 0.53)}.get(kind, Color(0.55, 0.5, 0.42))
	var floor_c := Color(0.36, 0.36, 0.38) if kind == &"office" else (Color(0.34, 0.27, 0.2) if kind == &"apartment" or (rooms_on and kind == &"house") else Color(0.3, 0.12, 0.14))
	if w134 and kind == &"warehouse":          # w134: bare concrete halls
		wall_c = Color(0.5, 0.5, 0.49)
		floor_c = Color(0.33, 0.33, 0.34)
	elif w134 and kind == &"shopflat":         # the flats' palette (the shop floor takes the lobby tiles)
		wall_c = Color(0.66, 0.55, 0.44)
		floor_c = Color(0.34, 0.27, 0.2)
	var ceil_c := Color(0.82, 0.82, 0.8)
	var shaft_c := Color(0.55, 0.56, 0.58)
	var step_c := Color(0.5, 0.5, 0.52)
	var du := door_u(tw)
	var near := _room_floors()
	for k in _levels.size() - 1:
		var y0 := _levels[k]
		var y1 := (_levels[k + 1] - SLAB) if k + 1 < _levels.size() - 1 else top
		var shown := near.has(k) and (not _indoors or k == _floor or not TowerDress.enabled)
		_cy = _levels[k + 1] - SLAB if k + 1 < _levels.size() - 1 else top
		# outer walls with the facade's windows (every floor: they enclose the stairwell too)
		var hz: Array = _windows(fu, IN, k, style)
		var hn: Array = _windows(fu, IN, k, style)
		var hs: Array = _windows(fv, IN, k, style)
		if k == 0:
			hn = hn.filter(func(r: Rect2) -> bool: return r.end.x < du - DOOR_W * 0.5 - 0.2 or r.position.x > du + DOOR_W * 0.5 + 0.2)
			hn.append(Rect2(du - DOOR_W * 0.5, 0.0, DOOR_W, DOOR_H))
		if rooms_on:
			# w122-rooms: the stairwell is closed: no facade window opens from the stairs onto the street (the back wall over the shaft, the side wall beside it)
			hz = hz.filter(func(r: Rect2) -> bool: return r.position.x > SHAFT_L + SW_T)
			hs = hs.filter(func(r: Rect2) -> bool: return r.position.x > SHAFT_W + SW_T)
		_cls = 2.0
		var he: Array = _windows(fv, IN, k, style)
		_wall(false, 0.0, 0.0, iu, y0, y1, hz, true, wall_c)                   # back wall (seen from +v)
		_wall(false, iv, 0.0, iu, y0, y1, hn, false, wall_c)                   # street wall
		_wall(true, 0.0, 0.0, iv, y0, y1, hs, true, wall_c)
		_wall(true, iu, 0.0, iv, y0, y1, he, false, wall_c)
		if StreetDetail.on:                                                    # w1242-street: glass in every window hole (not in the street door)
			for r: Rect2 in hz:
				_pane(false, 0.0, r, y0, y1, shown or k == 0)
			for r: Rect2 in hn:
				if not (k == 0 and absf(r.position.x - (du - DOOR_W * 0.5)) < 0.01 and r.position.y < 0.01):
					_pane(false, iv, r, y0, y1, shown or k == 0)
			for r: Rect2 in hs:
				_pane(true, 0.0, r, y0, y1, shown or k == 0)
			for r: Rect2 in he:
				_pane(true, iu, r, y0, y1, shown or k == 0)
		# floor and ceiling (minus the stair hole); the street floor is a lobby floor
		var y_top := _levels[k + 1] - SLAB if k + 1 < _levels.size() - 1 else top
		_cls = 1.0
		if TowerDress.enabled and k == 0 and kind != &"house" and kind != &"warehouse":
			_cls = TowerDress.MARBLE
		for r in (_minus_hole(0.0, 0.0, iu, iv) if k > 0 else [Rect2(0.0, 0.0, iu, iv)]):
			_mbox(r.position.x, r.position.y, y0 - 0.02, r.end.x, r.end.y, y0 + (0.015 if k == 0 else 0.0), floor_c if k > 0 else (Color(0.4, 0.38, 0.35) if rooms_on else Color(0.5, 0.48, 0.45)), 32)
		_cls = 3.0
		for r in _minus_hole(0.0, 0.0, iu, iv):
			_mbox(r.position.x, r.position.y, y_top, r.end.x, r.end.y, y_top + 0.02, ceil_c, 16)
		# light panels on the ceiling
		if shown:
			var gu := 3.0
			while gu < iu - 1.0:
				var gv := SHAFT_W + 2.0
				while gv < iv - 1.0:
					_mbox(gu - 0.6, gv - 0.3, y_top - 0.03, gu + 0.6, gv + 0.3, y_top - 0.01, Color(1.0, 0.95, 0.85, GLOW_A), 16)
					gv += 5.0
				gu += 5.0
			if TowerDress.enabled:
				TowerDress.furniture(self, _room_boxes(k), y0, k == _floor)
				TowerDress.shell(self, y0, y_top, iu, iv, du, k == 0, kind, k == _floor)
			for b: Array in (_room_boxes(k) if not TowerDress.enabled else []):
				var col: Color = b[7]
				col.a = GLOW_A if b[8] else 0.0
				_cls = 2.0 if b.size() > 9 and b[9] == &"wall" else 0.0
				_mbox(b[0], b[1], b[2], b[3], b[4], b[5], col)
		_cls = 0.0
		# the stairwell of this level: walls, lane divider, mid landing, steps (w136: painted block walls class 4, concrete steps and landings class 5; the room sides plaster class 2)
		var c_w := 4.0 if stair_tex else 0.0
		var c_s := 5.0 if stair_tex else 0.0
		var c_r := 2.0 if stair_tex else 0.0
		var yn := _levels[k + 1]
		var ym := (y0 + yn) * 0.5
		_cls = c_w
		_wall(false, SHAFT_W, LAND, SHAFT_L, y0, yn, [], false, shaft_c)            # inside of the long wall
		_cls = c_r
		_wall(false, SHAFT_W + SW_T, LAND, SHAFT_L, y0, yn, [], true, wall_c)       # its room side
		_cls = c_w
		_mbox(0.0, SHAFT_W, y0 + DOOR_H, LAND, SHAFT_W + SW_T, yn, shaft_c, 4 | 8 | 16)
		_mbox(LAND, LANE - 0.06, y0, LAND + RUN, LANE + 0.06, ym + 1.0, shaft_c, 4 | 8 | 1 | 32)
		_cls = c_s
		_mbox(LAND + RUN, 0.0, ym - SLAB, SHAFT_L, SHAFT_W, ym, step_c, 32 | 16 | 1)
		_cls = c_w
		_wall(true, SHAFT_L, 0.0, SHAFT_W, y0, yn, [], false, shaft_c)
		_cls = c_r
		_wall(true, SHAFT_L + SW_T, 0.0, SHAFT_W, y0, yn, [], true, wall_c)
		_cls = c_s
		_steps(LAND, y0, LAND + RUN, ym, LANE, SHAFT_W, step_c)
		_steps(LAND + RUN, ym, LAND, yn, 0.0, LANE, step_c)
		_cls = 0.0
		_mbox(0.2, SHAFT_W - 0.02, y0 + 2.2, 0.9, SHAFT_W, y0 + 2.45, Color(0.1, 1.0, 0.4, GLOW_A), 4)      # the green floor sign over the stair door
	_cls = 4.0 if stair_tex else 0.0
	_mbox(LAND, 0.0, 0.0, LAND + RUN, LANE - 0.06, (_levels[0] + _levels[1]) * 0.5 - 0.25, shaft_c, 1 | 2 | 4 | 8)
	_cls = 0.0
	# the roof: stair house (inside and outside) with its door; the street door outside: a dark doorway with a lit lintel
	var H := top_of(tw)
	_cy = H + HOUSE_H
	_wall(false, 0.0, 0.0, SHAFT_L, H, H + HOUSE_H, [], true, shaft_c)
	_wall(false, -WALL_T, -WALL_T, SHAFT_L + SW_T, H, H + HOUSE_H, [], false, Color(0.4, 0.4, 0.42))
	_wall(true, 0.0, 0.0, SHAFT_W, H, H + HOUSE_H, [], true, shaft_c)
	_wall(true, -WALL_T, -WALL_T, SHAFT_W + SW_T, H, H + HOUSE_H, [], false, Color(0.4, 0.4, 0.42))
	_wall(true, SHAFT_L + SW_T, -WALL_T, SHAFT_W + SW_T, H, H + HOUSE_H, [], true, Color(0.4, 0.4, 0.42))
	_wall(false, SHAFT_W + SW_T, -WALL_T, SHAFT_L + SW_T, H, H + HOUSE_H, [Rect2(0.0, H, LAND, DOOR_H)], true, Color(0.4, 0.4, 0.42))
	_wall(false, SHAFT_W, 0.0, SHAFT_L, H, H + HOUSE_H, [Rect2(0.0, H, LAND, DOOR_H)], false, shaft_c)
	_mbox(-WALL_T, -WALL_T, H + HOUSE_H, SHAFT_L + SW_T, SHAFT_W + SW_T, H + HOUSE_H + 0.2, Color(0.3, 0.3, 0.32), 32 | 16)
	_mbox(0.1, SHAFT_W + SW_T, H + DOOR_H + 0.05, LAND - 0.1, SHAFT_W + SW_T + 0.05, H + DOOR_H + 0.2, Color(0.1, 1.0, 0.4, GLOW_A), 8)
	var fo := iv + IN + 0.03
	_mbox(du - DOOR_W * 0.5 - 0.25, fo - 0.03, 0.0, du - DOOR_W * 0.5, fo + 0.06, DOOR_H + 0.25, Color(0.15, 0.15, 0.17), 63)
	_mbox(du + DOOR_W * 0.5, fo - 0.03, 0.0, du + DOOR_W * 0.5 + 0.25, fo + 0.06, DOOR_H + 0.25, Color(0.15, 0.15, 0.17), 63)
	_mbox(du - DOOR_W * 0.5 - 0.25, fo - 0.03, DOOR_H, du + DOOR_W * 0.5 + 0.25, fo + 0.08, DOOR_H + 0.3, Color(1.0, 0.75, 0.3, GLOW_A), 63)
	if w134:
		_ladder_mesh()


## The arrays of `src` (this object, or the worker's bag) become the tower's meshes.
func _apply(src: TowerFloors) -> void:
	glass_panes = src.glass_panes
	var _v := src._v
	var _nm := src._nm
	var _c := src._c
	var _uv := src._uv
	var _gl := src._gl
	var _sh_v := src._sh_v
	var _sh_c := src._sh_c
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _nm
	arr[Mesh.ARRAY_COLOR] = _c
	if rooms_on:
		arr[Mesh.ARRAY_TEX_UV] = _uv
	var am := ArrayMesh.new()
	if _v.size() > 0:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _sh_v.size() > 0:
		var sa := []
		sa.resize(Mesh.ARRAY_MAX)
		sa[Mesh.ARRAY_VERTEX] = _sh_v
		sa[Mesh.ARRAY_COLOR] = _sh_c
		var sm := ArrayMesh.new()
		sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
		var si := _mesh.get_node_or_null(^"TowerShadows") as MeshInstance3D
		if si == null:
			si = MeshInstance3D.new()
			si.name = "TowerShadows"
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			si.material_override = _shadow_material()
			_mesh.add_child(si)
		si.mesh = sm
	_mesh.mesh = am
	_set_lamps()
	_build_doors()
	var old_g := _mesh.get_node_or_null(^"TowerGlass")
	if old_g != null:
		old_g.free()
	if _gl.size() > 0:                                                     # w1242-street: the panes, one transparent mesh (the tower's own material_override would hide a surface material)
		var ga := []
		ga.resize(Mesh.ARRAY_MAX)
		ga[Mesh.ARRAY_VERTEX] = _gl
		var gm := ArrayMesh.new()
		gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ga)
		var gi := MeshInstance3D.new()
		gi.name = "TowerGlass"
		gi.set_meta(&"pop_same", true)
		if _mesh.transparency > 0.0:
			gi.transparency = _mesh.transparency
		gi.mesh = gm
		gi.material_override = StreetDetail.glass_material()
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh.add_child(gi)


## Visible steps of a flight along u (treads and risers as boxes from the flight's foot).
func _steps(u0: float, y0: float, u1: float, y1: float, v0: float, v1: float, col: Color) -> void:
	var n := maxi(1, int(ceilf(absf(y1 - y0) / STEP_MAX)))
	var dy := (y1 - y0) / n
	var du := (u1 - u0) / n
	var base := minf(y0, y1) - 0.25
	for i in n:
		var ua := u0 + du * i
		var ub := ua + du
		var yt := y0 + dy * (i + 1)
		var c := col if i % 2 == 0 else col * 0.93
		_mbox(minf(ua, ub), v0, maxf(base, yt - 0.6), maxf(ua, ub), v1, yt, c, 32 | (1 if du > 0.0 else 2) | 16)
