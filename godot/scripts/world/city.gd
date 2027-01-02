class_name City
extends Node3D
## The neon-noir megacity: 8x8 blocks, rain-soaked streets, towers with procedural facades, street furniture, sky and moon.
## Contract (ARCHITECTURE.md, world): intersections, random_road_point, road_point_near, building_rects, is_inside_building,
## sun, set_quality; sets Game.world.
##
## Everything is built in code from the deterministic CityLayout (ported from src/world.js) and drawn with MultiMeshes:
## the whole city is a few dozen draw calls. Wet reflections: a mirrored copy of the city lives under the (alpha blended) ground.
## The props and the far skyline are camera-centred windows over their MultiMeshes (city_stream.gd): a MultiMesh of the whole city
## has one bounding box and cannot be frustum culled, so only the instances near the camera are submitted.

const EDGE_WALL_LO := -300.0    ## w121-lifts: bottom of the invisible world-edge walls (under the deepest sea floor)
const EDGE_WALL_HI := 1600.0    ## w121-lifts: top of the walls, above the 1000 m plane ceiling and any snake flight
const MB := preload("res://scripts/world/mesh_builder.gd")
const BM := preload("res://scripts/world/building_meshes.gd")
const Arch := preload("res://scripts/world/arch_styles.gd")
const Env := preload("res://scripts/world/city_env.gd")
const Ground := preload("res://scripts/world/city_ground.gd")
const Buildings := preload("res://scripts/world/city_buildings.gd")
const Props := preload("res://scripts/world/city_props.gd")
const Skyline := preload("res://scripts/world/city_skyline.gd")
const PopFade := preload("res://scripts/common/pop_fade.gd")      # w133-popin
const Stream := preload("res://scripts/world/city_stream.gd")
const NEON_SPILL: Array[Color] = [Color(0.2, 0.85, 1.0), Color(1.0, 0.16, 0.62), Color(0.58, 0.36, 1.0), Color(0.2, 1.0, 0.66)]
const Misc := preload("res://scripts/world/city_misc.gd")
const Colliders := preload("res://scripts/world/city_colliders.gd")
const PROP_SHADER := preload("res://assets/shaders/prop.gdshader")
const PROP_MIRROR_SHADER := preload("res://assets/shaders/prop_mirror.gdshader")
const GLOW_SHADER := preload("res://assets/shaders/glow.gdshader")
const SHAFT_SHADER := preload("res://assets/shaders/shaft.gdshader")
const Ambient := preload("res://scripts/ambient/ambient_city.gd")
const Doors := preload("res://scripts/world/city_doors.gd")
const Districts := preload("res://scripts/world/city_districts.gd")
const KitWindow := preload("res://scripts/world/city_kit_window.gd")
const Landmarks := preload("res://scripts/world/city_landmarks.gd")
const KIT_SHADER := preload("res://assets/shaders/prop_kit.gdshader")
const Chunks := preload("res://scripts/world/city_chunks.gd")
const Skyway := preload("res://scripts/world/city_skyway.gd")
const LanternRow := preload("res://scripts/world/city_lantern_row.gd")

## Half extent of the bounding boxes of the whole-city MultiMeshes (the walkable square plus a margin).
const AABB_R := CityLayout.HALF + 100.0
## Distance at which a building has sunk into the ground (before the quality scale 0.65 / 0.85 / 1.0; see city_stream.gd). The fog hides it long before.
const RADIUS_BUILDINGS := 560.0
## The light sprites (street lamps, signs, flashers) and the steam plumes are windowed around the camera as well (the big city has 8,700 sprites and 3,000 puffs).
const RADIUS_GLOW := 320.0
const CONE_WINDOW := 200.0                ## lamp light cones are drawn for lamps this close to the camera
const CONE_STEP := 30.0                   ## ... and re-built when the camera has moved this far
const RADIUS_STEAM := 140.0

## Inner junctions of the CORE (y = 0), 7 x 7 = 49: where missions, shards and the original tables live (wave 84: the map is 16 x 16 blocks, `all_intersections` has all 225).
var intersections: Array[Vector3] = []
var all_intersections: Array[Vector3] = []
## Building footprints (x, z) for the minimap.
var building_rects: Array[Rect2] = []
## The moon light.
var sun: DirectionalLight3D
var layout: CityLayout
## Current quality tier, 0 low, 1 medium, 2 high.
var quality := 1
## Every MultiMeshInstance3D of the city (real ones; mirrored copies are listed separately), for tests and stats.
var multimesh_nodes: Array[MultiMeshInstance3D] = []
var mirror_nodes: Array[MultiMeshInstance3D] = []
var collision_body: StaticBody3D
## The living city (far traffic, crowd, patrols; scripts/ambient/ambient_city.gd), a child of the world.
var ambient: Node3D
var day_night: DayNight                       ## time of day (scripts/world/day_night.gd)
var building_data: Array = []      ## Buildings.Building per lot index
## Enterable doors (city_doors.gd): about one lot in five, see scripts/interiors_gameplay/. Each {id, type, name, wall, pos, normal, yaw, face_yaw, width}.
var doors: Array[Dictionary] = []
## Footprints (x, z) of the far-skyline towers (visual only; none reaches into the walkable square or the border walls).
var skyline_rects: Array[Rect2] = []
## When true the static prop and skyline families only draw the instances near the camera (see city_stream.gd).
var stream_enabled := true:
	set(v):
		stream_enabled = v
		if not v and _stream != null:
			_stream.show_all()

var _env := Env.new()
var _ground := Ground.new()
var _buildings := Buildings.new()
var _props := Props.new()
var _skyline := Skyline.new()
var _stream := Stream.new()
var _colliders := Colliders.new()
var _chunks := Chunks.new()         ## streamed building colliders of the outer districts (city_chunks.gd)
var _tri_cache := {}               ## Mesh -> triangle count (reading mesh arrays back is slow; stats() may be polled)
var _misc := Misc.new()
var _mirror_root: Node3D
var _real_root: Node3D
var _ground_node: MeshInstance3D
var _steam_node: MultiMeshInstance3D
var _steam_family: Stream.Family
var _building_mat: ShaderMaterial
var _prop_mats: Array[ShaderMaterial] = []    ## the lit (non-mirror) prop materials: they carry the surface taps (SurfaceTextures)
var _building_mirror_mat: ShaderMaterial
var _shadow_casters: Array[GeometryInstance3D] = []
var _cone_heads: Array = []             ## every lamp head of the city; the cone mesh only holds the ones near the camera (CONE_WINDOW)
var _cones_at := Vector2(1.0e9, 1.0e9)
var lamp_cones: MeshInstance3D          ## one merged additive mesh of street-lamp light cones (LightingPolish), MED and HIGH
var _tiered: Array = []            ## [GeometryInstance3D, min quality] pairs: families that only exist from a given tier up
var relief := FacadeRelief.new()   ## w150: the real relief of the facades near the camera (facade_relief.gd)
var arch_detail: ArchDetail        ## w150: entrances, shop fronts, cornices, balconies, bays ... on the nearest buildings (arch_detail.gd)
var _kit_window := KitWindow.new() ## the street kit: one merged mesh of the props around the camera (city_kit_window.gd)
var _landmarks := Landmarks.new()  ## the four district landmarks (city_landmarks.gd)
var _skyway := Skyway.new()        ## w145: the SKYWAY bridges over the core streets (city_skyway.gd), merged into the street-kit window
var _lantern_row := LanternRow.new()   ## w146: the LANTERN ROW night-market streets (city_lantern_row.gd), merged into the same window
var vegetation: VegetationWorld    ## forests, shrubs, grass and rocks of the outskirts (scripts/terrain/vegetation_world.gd, wave 105)
var wildlife: Node                 ## deer, wolves, goats, birds, fish, dolphins ... (WildlifeWorld, scripts/wildlife/wildlife_world.gd, wave 107)
var aliens: Node                   ## the alien world: fauna, camps, nests, crash sites, boss lairs (AlienWorld, scripts/aliens/alien_world.gd, wave 107b)
var sites: Node                    ## the mountain and outskirt sites (OutskirtsWorld, scripts/terrain/outskirts_world.gd, wave 105)
var landscape: Node                ## waterfalls, grass airstrips, turbines, pylons, masts (Landscape, scripts/landscape/landscape.gd, wave 112)
var towns: Node                    ## the seven towns of the outskirts: houses, gardens, doors, folk (SettlementWorld, scripts/settlements/settlement_world.gd, wave 112)
var terrain: TerrainWorld           ## the land outside the city (scripts/terrain/terrain_world.gd): 6 km of streamed heightmap terrain, roads, mountains, coast


func _ready() -> void:
	Game.world = self
	if not RenderingServer.frame_pre_draw.is_connected(_late_view):
		RenderingServer.frame_pre_draw.connect(_late_view)             # w149-speed: the windows follow the lens to the last moment before the frame is drawn
	layout = CityLayout.new()
	intersections = CityLayout.make_intersections()
	all_intersections = CityLayout.make_all_intersections()
	for lot in layout.lots:
		building_rects.append(lot.rect)

	_real_root = Node3D.new()
	_real_root.name = "Geometry"
	add_child(_real_root)
	_mirror_root = Node3D.new()
	_mirror_root.name = "Mirror"
	_mirror_root.scale = Vector3(1, -1, 1)               # the wet-ground reflection: the city mirrored under the plane
	add_child(_mirror_root)

	_env.build(self)
	sun = _env.sun

	_buildings.assign(layout)
	building_data = _buildings.buildings
	doors = Doors.compute(layout, building_data)
	_buildings.build_multimeshes()
	_build_ground()
	_build_buildings()
	_build_props()
	_build_kit()
	_build_skyline()
	_build_misc()
	_build_ambient()
	FloodZone.attach(self)                               # the flooded quarter: water over a block of streets south of the core (boats, see VehicleSpawns)
	if OS.get_environment("QT_NO_WATER") != "1":        # (the switch is for perf A/B runs: QT_NO_WATER=1 tools/perf_report.sh 0)
		WaterWorld.attach(self)                          # the ocean, rivers and lakes of the big world (TerrainHeight says where; wave 104)
	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.ambient = ambient
	day_night.setup(_env, quality)
	_build_collision()
	if OS.get_environment("QT_TERRAIN") != "0":                   # QT_TERRAIN=0 leaves the outskirts out (before / after captures, perf comparisons)
		terrain = TerrainWorld.new()
		add_child(terrain)
		if OS.get_environment("QT_NO_BRIDGES") != "1":                # the bridges over the rivers and the harbour gate (wave 105)
			BridgeWorld.attach(self)
		if OS.get_environment("QT_NO_HARBOUR") != "1":                # the harbour: docks, cranes, containers, the ferry (wave 105)
			HarbourWorld.attach(self)
		if OS.get_environment("QT_NO_RAIL") != "1":                   # the railway: tracks, stations, trains, level crossings (wave 106)
			RailWorld.attach(self)
		if OS.get_environment("QT_NO_LIFTS") != "1":                  # wave 121 (w121-lifts): the glass lift of the tall building nearest the hero
			TowerLift.attach(self)
		if OS.get_environment("QT_NO_AIRPORT") != "1":                # EASTFIELD AIRPORT on the east plain: runway, terminal, tower, hangars, pads, air traffic (wave 106)
			AirportWorld.attach(self)
		if OS.get_environment("QT_NO_SHIPS") != "1":                  # the big ships: destroyer, container ship, submarine, liners at sea (wave 106)
			ShipWorld.attach(self)
		if OS.get_environment("QT_NO_VEGETATION") != "1":             # forests, bushes, grass and rocks around the hero (wave 105, mountain sites and vegetation)
			vegetation = VegetationWorld.attach(self)
		if OS.get_environment("QT_NO_LANDSCAPE") != "1":              # waterfalls, grass airstrips, wind turbines, pylons and masts (wave 112, landscape)
			landscape = Landscape.attach(self)
		if OS.get_environment("QT_NO_SITES") != "1":                  # the mountain and outskirt sites: observatory, radio tower, mine, crash site, cave, cabins, villages, farms (wave 105)
			sites = OutskirtsWorld.attach(self)
			MountainWeather.attach(self)
		if OS.get_environment("QT_NO_TOWNS") != "1":                  # the seven towns of the outskirts (wave 112): farm village, harbour town, lodge hamlet, mine, outpost, estates, resort
			towns = SettlementWorld.attach(self)
		if OS.get_environment("QT_NO_WILDLIFE") != "1":               # the animals of the outskirts, the coast and the sea (wave 107)
			wildlife = WildlifeWorld.attach(self)
		if OS.get_environment("QT_NO_ALIENS") != "1":                 # alien fauna, camps, hive nests, crash sites and the five bosses of the outskirts (wave 107b)
			aliens = AlienWorld.attach(self)
		if OS.get_environment("QT_NO_TESTAREA") != "1":               # w131-testarea: the TEST GROUNDS island in the south-west sea (built only when the hero comes near)
			TestArea.attach(self)
	set_quality(quality)
	MachAnim.prewarm()                                   # w129-ci: the shared effect pools (BlastFx) are built with the world, not by the first car exhaust in play


func _physics_process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_physics_process_body(delta)
	PerfTimers.stop(PerfTimers.WORLD, t0)


func _physics_process_body(delta: float) -> void:
	# the pooled prop colliders follow the player (or, without one, the camera) while the game runs
	if not Game.is_playing() and not Game.autostart:
		return
	var p := _follow_point()
	if p != Vector3.INF:
		_colliders.follow(p, delta)
		_chunks.follow(p, delta)


func _follow_point() -> Vector3:
	if is_instance_valid(Game.player):
		return (Game.player as Node3D).global_position
	if is_instance_valid(Game.camera):
		return Game.camera.global_position
	return Vector3.INF


## Re-centre the pooled prop colliders on `p` now (they follow the player by themselves; this is for tests, teleports and cutscenes).
func update_colliders(p: Vector3) -> void:
	_colliders.refill(p)
	_chunks.refill(p)
	if terrain != null:
		terrain.ensure_ground(p)


## The streamed building colliders of the outer districts (city_chunks.gd): blocks within 300 m of the player, pooled bodies.
func collision_chunks() -> Chunks:
	return _chunks


## The pooled prop colliders (city_colliders.gd): bodies, constant shape count, instances in use.
func prop_colliders() -> Colliders:
	return _colliders


func _process(_delta: float) -> void:
	var t0 := PerfTimers.start()
	_process_body(_delta)
	PerfTimers.stop(PerfTimers.WORLD, t0)


func _process_body(_delta: float) -> void:
	if not stream_enabled:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var p := cam.global_position
		_stream.cam_y = p.y
		_stream.eye_known = cam.projection == Camera3D.PROJECTION_PERSPECTIVE      # w149: the roof test casts lines from the eye; a flat projection has none
		_high_shadow(p, _delta)
		_set_view(cam)
		_stream.update(Vector2(p.x, p.z), false, true)
		_kit_window.update(Vector2(p.x, p.z))
		AirDraws.city_cull(self, p, _delta)                # w129-airdraws: empty families and the far mirror leave the layers
		if lamp_cones != null and lamp_cones.visible and Vector2(p.x, p.z).distance_to(_cones_at) > CONE_STEP:
			_refresh_cones(Vector2(p.x, p.z))


## w149-speed (city_stream.gd `view_on`): the horizontal wedge of the lens for the families' windows. The four corner rays of the frustum, laid flat: every point the
## camera can see lies between the two outermost of them. No wedge (the whole disc) when a corner ray points backwards (looking steeply down or up) or the camera
## is orthogonal.
static func view_of(cam: Camera3D) -> Array:
	if cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return [Vector2.ZERO, -1.0]
	var b := cam.global_transform.basis.orthonormalized()
	var fw := Vector2(-b.z.x, -b.z.z)
	if fw.length() < 0.15:
		return [Vector2.ZERO, -1.0]
	fw = fw.normalized()
	var size := Vector2(cam.get_viewport().get_visible_rect().size) if cam.is_inside_tree() else Vector2(844.0, 390.0)
	var aspect := size.x / maxf(size.y, 1.0)
	var t := tan(deg_to_rad(clampf(cam.fov, 1.0, 179.0)) * 0.5)
	var tx := t if cam.keep_aspect == Camera3D.KEEP_WIDTH else t * aspect
	var ty := t / aspect if cam.keep_aspect == Camera3D.KEEP_WIDTH else t
	var half := 0.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var w: Vector3 = b * Vector3(sx * tx, sy * ty, -1.0)
			var u := w.x * fw.x + w.z * fw.y
			if u <= 0.02:
				return [Vector2.ZERO, -1.0]
			half = maxf(half, atan2(absf(w.x * fw.y - w.z * fw.x), u))
	return [fw, half]


func _set_view(cam: Camera3D) -> void:
	var v := view_of(cam)
	_stream.view_dir = v[0]
	_stream.view_half = v[1]


## Just before the frame is drawn: the camera rig may have turned the lens after this node's _process; a window the view has left is built again now.
func _late_view() -> void:
	if not stream_enabled or not Stream.view_on or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_set_view(cam)
	var p := cam.global_position
	_stream.cam_y = p.y
	_stream.late_view(Vector2(p.x, p.z))
	_relief_tick(cam)


## w150: the real relief, the windows and the architecture near the camera (facade_relief.gd).
func _relief_tick(cam: Camera3D) -> void:
	if relief.node == null or relief.radius <= 0.0:
		return
	var v := view_of(cam)
	var mats: Array = [_building_mat]
	if ShopFronts.instance != null and is_instance_valid(ShopFronts.instance._facade):          # the building of the open walk-in shop is drawn by its own material
		mats.append(ShopFronts.instance._facade.material_override)
	relief.update(cam.global_position, v[0], v[1], mats)


## w1242-fps: high over the outskirts the sun's shadow range (MED 55 m, HIGH 130 m from the camera) ends in the air: no ground, tree or roof is inside it, yet its pass
## still drew the casters along the light (37 draws on MED at 83 m). Off while the camera is more than the range plus 30 m (trees, houses) over the terrain outside the
## city plateau; back on below. The picture is the same. W124_OLD=1: the old code.
static var high_shadow_on := OS.get_environment("W124_OLD") != "1"
var _hs_t := 0.0
var high_shadow_off := false                ## true while the sun's shadow is off for height (tests)


func _high_shadow(p: Vector3, delta: float) -> void:
	_hs_t -= delta
	if _hs_t > 0.0 or sun == null:
		return
	_hs_t = 0.25
	var base_on: bool = PostFx2.SHADOW[clampi(quality, 0, 2)]["on"]
	var off := false
	if high_shadow_on and base_on and (absf(p.x) > TerrainHeight.CITY_HALF + 60.0 or absf(p.z) > TerrainHeight.CITY_HALF + 60.0):
		off = p.y - TerrainHeight.height_at(p.x, p.z) > sun.directional_shadow_max_distance + 30.0
	if off != high_shadow_off or sun.shadow_enabled != (base_on and not off):
		high_shadow_off = off
		sun.shadow_enabled = base_on and not off


# --- API ---------------------------------------------------------------------------------------------------------------

## Move the instance windows of the prop and skyline families to a camera at (x, z) now (they follow the viewport's camera by
## themselves every frame; this is for tests, cutscenes and cameras that cut).
func update_streaming(cam_xz: Vector2, force := true) -> void:
	if stream_enabled:
		_stream.eye_known = false                          # w149: only x and z are given: without the height of the eye nothing on a roof can be called hidden
		_stream.update(cam_xz, force)
		_kit_window.update(cam_xz, force)
		if lamp_cones != null and (force or cam_xz.distance_to(_cones_at) > CONE_STEP):
			_refresh_cones(cam_xz)


## The light cones are ONE mesh; re-built from the lamps within CONE_WINDOW of the camera (a few hundred of the city's 1,700), so its vertex cost does not grow with the city.
func _refresh_cones(cam: Vector2) -> void:
	_cones_at = cam
	var near: Array = []
	var r2 := CONE_WINDOW * CONE_WINDOW
	for h in _cone_heads:
		var dx: float = (h as Vector3).x - cam.x
		var dz: float = (h as Vector3).z - cam.y
		if dx * dx + dz * dz < r2:
			near.append(h)
	lamp_cones.mesh = LightingPolish.build_cones(near)


func random_road_point() -> Vector3:
	return layout.random_road_point()


## A random road point inside the original core (|x|, |z| <= CORE_HALF): the first patrols and the mission tables of the original city.
func random_core_road_point() -> Vector3:
	return layout.random_core_road_point()


## A random road position whose XZ distance from `center` is within [rmin, rmax]; Vector3.INF when no road lies there.
func road_point_near(center: Vector3, rmin: float, rmax: float) -> Vector3:
	return layout.road_point_near(center, rmin, rmax)


## True when p is inside a building volume (footprint x height, following the stepped crowns).
func is_inside_building(p: Vector3) -> bool:
	if p.y < 0.0:
		return false
	var lot := layout.lot_at(p.x, p.z)
	if lot == null:
		return false
	if lot.index == ShopFronts.open_lot:
		return ShopFronts.blocks(p)                        # wave 122 (w122-shops): the open walk-in shop (its room is free to walk)
	if lot.index == TowerFloors.open_lot and p.y < TowerFloors.open_top:                  # w134: above a setback base's terrace its upper parts are solid as ever
		return TowerFloors.blocks(p) if TowerFloors.critic_on else false     # w121-floors: the walk-in tower is open (its own walls, floors and stairs stand there); w121-critic: its walls still stop walkers
	var b: Buildings.Building = building_data[lot.index]
	return BM.contains(b.cls, p.x - lot.cx, p.y, p.z - lot.cz, lot.w, lot.d, lot.h)


## Height of the walkable surface under (x, z) (0 on streets): the topmost building part below `from_y`.
func ground_height(x: float, z: float, from_y := 1.0e9) -> float:
	if absf(x) > TerrainHeight.CITY_HALF or absf(z) > TerrainHeight.CITY_HALF:
		return TerrainHeight.height_at(x, z)              # outside the city plateau: the terrain
	var lot := layout.lot_at(x, z)
	if lot == null:
		return 0.0
	var best := 0.0
	var skip0 := false
	if lot.index == TowerFloors.open_lot:
		var fy := TowerFloors.floor_under(x, z, from_y)        # w121-critic: the open walk-in tower's floors (enemies on floor 3 stand on floor 3)
		if not is_nan(fy):
			if TowerFloors.open_top == INF:
				return fy
			best = fy                                            # w134: a setback base: its floors, and the city's parts above its terrace
			skip0 = true
	var b: Buildings.Building = building_data[lot.index]
	var parts: Array = BM.CLASSES[b.cls]
	for pi in range(1 if skip0 else 0, parts.size()):
		var p: Array = parts[pi]
		var top: float = p[5] * lot.h
		if top <= from_y + 0.9 and top > best and x - lot.cx > p[0] * lot.w and x - lot.cx < p[1] * lot.w \
				and z - lot.cz > p[2] * lot.d and z - lot.cz < p[3] * lot.d and BM.in_plan(b.cls, pi, (x - lot.cx) / lot.w, (z - lot.cz) / lot.d):
			best = top
	return best


## 0 low, 1 medium, 2 high: shadows, MSAA, render scale, shader detail and the mirrored-reflection pass.
func set_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	if not is_inside_tree():
		return
	_env.apply_quality(quality, get_viewport())
	if terrain != null:
		terrain.set_quality(quality)
	if vegetation != null:
		vegetation.set_quality(quality)
	if landscape != null:
		(landscape as Landscape).set_quality(quality)
	if sites != null:
		(sites as OutskirtsWorld).set_quality(quality)
	if towns != null:
		(towns as SettlementWorld).set_quality(quality)
	if wildlife != null:
		(wildlife as WildlifeWorld).set_quality(quality)
	if aliens != null:
		(aliens as AlienWorld).set_quality(quality)
	if lamp_cones != null:
		lamp_cones.visible = quality >= 1
		if lamp_cones.visible:
			_refresh_cones(_cones_at if _cones_at.x < 1.0e8 else Vector2(Game.SPAWN.x, Game.SPAWN.z))
	if day_night != null:
		day_night.set_tier(quality)
	var win_k: float = Ultra.pick([0.65, 0.85, 1.0][quality], Ultra.STREAM_SCALE)        # w150: ULTRA sees the props further
	_stream.set_scale(win_k)
	_kit_window.scale = win_k
	if relief.node != null:
		Arch.apply(_building_mat, quality)
		Arch.apply(relief.material, quality)
		Arch.prune(quality)
		relief.set_tier(quality)
		_building_mat.set_shader_parameter(&"relief_eye", Vector4.ZERO)
	var shadows := quality >= 1
	for n in _shadow_casters:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for entry: Array in _tiered:
		(entry[0] as GeometryInstance3D).visible = quality >= int(entry[1])
	if _steam_node != null:
		var per_vent: int = [9, 16, Misc.PUFFS_PER_VENT][quality]
		if _steam_family != null:
			_stream.set_keep(_steam_family, 12, (float(per_vent) - 0.5) / float(Misc.PUFFS_PER_VENT))      # custom data r (float 12 of a record) = puff / PUFFS_PER_VENT
	if ambient != null:
		ambient.set_quality(quality)
	var mirror_on := quality >= 1
	_mirror_root.visible = mirror_on
	_ground_node.material_override = _ground.material if mirror_on else _ground.material_lite
	for m: ShaderMaterial in [_ground.material, _ground.material_lite]:
		m.set_shader_parameter(&"detail", 1.0 if quality >= 1 else 0.0)
	_building_mat.set_shader_parameter(&"detail", 1.0 if quality >= 1 else 0.0)
	_building_mat.set_shader_parameter(&"near_rooms", ShopFronts.near_rooms(quality))      # wave 122 (w122-shops): LOW / LOW+ windows near the street show the room behind the glass
	_building_mat.set_shader_parameter(&"shop_look", 0.0 if DaylightW149.old() else 1.0)      # w149: the shop fronts are rooms with depth
	_apply_surfaces()
	_building_mat.set_shader_parameter(&"far_fade_start", 240.0 if quality >= 1 else 110.0)
	_building_mat.set_shader_parameter(&"far_fade_end", 800.0 if quality >= 1 else 420.0)
	WorldLookW136.buildings(_building_mat)                          # w136-world: windows as floor bands from the air
	_apply_low_plus(quality == 0 and LowPlus.on())
	for m: ShaderMaterial in [_ground.material, _ground.material_lite, _building_mat] + _prop_mats:
		CitySunShadow.apply(m, quality, quality == 0 and LowPlus.on())     # w143: building shadows from the height map on the street, the facades and the furniture (LOW+ leaves them out)
	if arch_detail != null:
		arch_detail.set_tier(quality)
		_kit_window.old_facades = arch_detail.radius <= 0.0        # the small random facade pieces of the older kits give way to the modelled ones (they stay on LOW+)
		for n in multimesh_nodes:
			if n.name == &"FacadeKit":
				n.visible = arch_detail.radius <= 0.0
	for n in multimesh_nodes:
		_stream.set_drawn(n.multimesh, n.visible)
	relief.sync(_building_mat)                                    # w150: the boxes paint with every setting of the wall


## LOW+: the lean facade shader for every building (no shop floors, accents, screens or relief), no quantum surface layer on the ground and the facades, material v2 off (MaterialsV2).
func _apply_low_plus(on: bool) -> void:
	var want: Shader = Buildings.LEAN_SHADER if on else Buildings.BUILDING_SHADER
	if _building_mat.shader != want:
		_building_mat.shader = want
	var qs := 0.0 if on else 1.0
	for m: ShaderMaterial in [_ground.material, _ground.material_lite, _building_mat]:
		m.set_shader_parameter(&"qs_amount", qs)


## Tier-scaled PBR surface taps (SurfaceTextures): LOW none, MED one albedo+normal pair per surface at half size, HIGH two pairs, full size and the decal mask.
func _apply_surfaces() -> void:
	SurfaceTextures.apply(_ground.material, ["roadv", "walkv", "decal"], quality)
	if quality == 0:
		SurfaceTextures.apply(_ground.material_lite, ["roadv", "walkv"], 0)              # LOW: the lite ground gets the scanned albedo layers (512 px, one tap)
	else:
		_ground.material_lite.set_shader_parameter(&"srf_lo", 0.0)
		_ground.material_lite.set_shader_parameter(&"srf_roadv_a", null)                 # MED / HIGH never show the lite ground: nothing stays resident
		_ground.material_lite.set_shader_parameter(&"srf_walkv_a", null)
	SurfaceTextures.apply(_building_mat, ["brick", "wall", "roof", "sign"], quality)
	MaterialLib.apply_to(_ground.material, ["road", "walk"], quality)           # scanned sets win when imported; no-op otherwise
	MaterialLib.apply_to(_building_mat, ["brick", "wall"], quality)
	for m in _prop_mats:
		SurfaceTextures.apply(m, ["metal", "corr", "trim", "sign"], quality)


## The node that holds the mirrored copy of the city under the wet ground (scale (1, -1, 1), hidden on the LOW tier). Dynamic objects (the player,
## enemies, vehicles) add their own unshaded, mirrored meshes there to get a reflection: see MirrorProxy. Never hide, reparent or transform it.
func get_mirror_root() -> Node3D:
	return _mirror_root


## The stream itself (tests: view_rebuilds, view_dir).
func stream_object() -> Stream:
	return _stream


## The windowed families (city_stream.gd Family objects): name, mm, total, shown, radius, cells ... for tests and the budget report.
func stream_families() -> Array:
	return _stream.families


## Draw-call style stats for tests and the budget report.
func stats() -> Dictionary:
	var instances := 0
	for n in multimesh_nodes:
		instances += n.multimesh.instance_count
	var shapes := 0
	if collision_body:
		for c in collision_body.get_children():
			if c is CollisionShape3D:
				shapes += 1
	# what the camera pass submits: every real family's drawn instances x its triangles; the mirrored copies draw the same instances again
	var shown := 0
	var tris := 0
	var tris_mirror := 0
	var mirrored := {}
	for m in mirror_nodes:
		if m.is_visible_in_tree():
			mirrored[m.multimesh] = true
	for n in multimesh_nodes:
		if not n.is_visible_in_tree():
			continue
		var mm := n.multimesh
		var drawn := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
		if not _tri_cache.has(mm.mesh):
			_tri_cache[mm.mesh] = Stream.mesh_triangles(mm.mesh)
		var t: int = int(_tri_cache[mm.mesh]) * drawn
		shown += drawn
		tris += t
		if mirrored.has(mm):
			tris_mirror += t
	return {
		"buildings": building_data.size(),
		"multimeshes": multimesh_nodes.size(),
		"mirrored": mirror_nodes.size(),
		"instances": instances,
		"instances_drawn": shown,
		"triangles_drawn": tris,
		"triangles_drawn_mirror": tris_mirror,
		"colliders": shapes,
		"quality": quality,
	}


# --- construction ------------------------------------------------------------------------------------------------------

## Add a MultiMesh to the real city and, optionally, a mirrored copy (cheap material) under the ground.
func add_multimesh(node_name: String, mm: MultiMesh, material: Material, mirror_material: Material = null, casts_shadow := false,
		min_quality := 0, mirror_min_quality := 1) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-AABB_R, -4.0, -AABB_R), Vector3(2.0 * AABB_R, 140.0, 2.0 * AABB_R))
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_real_root.add_child(mi)
	multimesh_nodes.append(mi)
	if min_quality > 0:
		_tiered.append([mi, min_quality])
	if casts_shadow:
		_shadow_casters.append(mi)
	if mirror_material != null:
		var mr := MultiMeshInstance3D.new()
		mr.name = node_name + "_mirror"
		mr.multimesh = mm
		mr.material_override = mirror_material
		mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mr.custom_aabb = mi.custom_aabb
		mr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_mirror_root.add_child(mr)
		mirror_nodes.append(mr)
		if mirror_min_quality > 1 or min_quality > 1:
			_tiered.append([mr, maxi(mirror_min_quality, min_quality)])
	return mi


func _build_ground() -> void:
	_ground.make_lot_map(layout)
	_ground.begin_light_map()
	var cone_heads: Array = []
	for lamp in Props.lamp_list():
		cone_heads.append(Vector3(lamp.x + lamp.z * 2.4, 7.0, lamp.y + lamp.w * 2.4))
	_cone_heads = cone_heads
	lamp_cones = LightingPolish.make_cone_node([])
	lamp_cones.custom_aabb = AABB(Vector3(-AABB_R, 0.0, -AABB_R), Vector3(2.0 * AABB_R, 8.0, 2.0 * AABB_R))
	_refresh_cones(Vector2(Game.SPAWN.x, Game.SPAWN.z))
	lamp_cones.visible = quality >= 1
	add_child(lamp_cones)
	for lamp in Props.lamp_list():
		# pool centre sits under the lamp head, a couple of metres out along the arm
		var head := Vector2(lamp.x, lamp.y) + Vector2(lamp.z, lamp.w) * 2.4
		_ground.add_pool(head.x, head.y, 17.0, Color(1.0, 0.64, 0.32), 0.9)
		_ground.add_glare(head.x, head.y, 4.0, 3.0)
	# recessed LED kerb strips around some blocks spill coloured light onto the road
	for bi in CityLayout.N:
		for bj in CityLayout.N:
			if Ground.has_curb_strip(bi, bj):
				var bx := -CityLayout.HALF + (bi + 0.5) * CityLayout.PITCH
				var bz := -CityLayout.HALF + (bj + 0.5) * CityLayout.PITCH
				var e := CityLayout.BLOCK * 0.5 - 0.2
				var col: Color = NEON_SPILL[(bi + bj) % NEON_SPILL.size()]
				for k in 2:
					var s := -e if k == 0 else e
					_ground.add_strip(Vector2(bx - e, bz + s), Vector2(bx + e, bz + s), 4.5, col, 0.55)
					_ground.add_strip(Vector2(bx + s, bz - e), Vector2(bx + s, bz + e), 4.5, col, 0.55)
	# neon and shop-window light spilling onto the sidewalk in front of every street-facing wall
	for b in building_data:
		var lot: CityLayout.Lot = b.lot
		var bx := -CityLayout.HALF + (lot.block_i + 0.5) * CityLayout.PITCH
		var bz := -CityLayout.HALF + (lot.block_j + 0.5) * CityLayout.PITCH
		var sxs := 1.0 if lot.cx > bx else -1.0
		var szs := 1.0 if lot.cz > bz else -1.0
		var neon: Color = NEON_SPILL[lot.neon % NEON_SPILL.size()]
		var zf := lot.cz + szs * (lot.d * 0.5 + 1.6)
		var xf := lot.cx + sxs * (lot.w * 0.5 + 1.6)
		_ground.add_strip(Vector2(lot.cx - lot.w * 0.5, zf), Vector2(lot.cx + lot.w * 0.5, zf), 6.0, neon, 0.32)
		_ground.add_strip(Vector2(xf, lot.cz - lot.d * 0.5), Vector2(xf, lot.cz + lot.d * 0.5), 6.0, Color(1.0, 0.72, 0.45), 0.3)
		# contact pools: shop windows (warm tungsten) and the sign band (neon) cast a tighter, brighter patch right at the wall foot
		var zc := lot.cz + szs * (lot.d * 0.5 + 0.9)
		var xc := lot.cx + sxs * (lot.w * 0.5 + 0.9)
		_ground.add_strip(Vector2(lot.cx - lot.w * 0.5, zc), Vector2(lot.cx + lot.w * 0.5, zc), 3.2, Color(1.0, 0.62, 0.30), 0.38)
		_ground.add_strip(Vector2(xc, lot.cz - lot.d * 0.5), Vector2(xc, lot.cz + lot.d * 0.5), 3.2, Color(0.9, 0.6, 0.35), 0.30)
		_ground.add_strip(Vector2(lot.cx - lot.w * 0.5, zf + szs * 0.8), Vector2(lot.cx + lot.w * 0.5, zf + szs * 0.8), 2.6, neon, 0.22)
	_ground.finish_light_map()
	_ground.make_material()
	_ground_node = _ground.make_node(2.0 * TerrainHeight.CITY_HALF)      # the plane stops at the plateau edge: the terrain takes over beyond it
	add_child(_ground_node)


func _build_buildings() -> void:
	CitySunShadow.build(_buildings.buildings, _buildings.meshes)      # w143: the height map of every roof for the building shadows (every tier)
	_building_mat = _buildings.make_material(false)
	_building_mirror_mat = _buildings.make_material(true)
	_building_mat.set_shader_parameter(&"light_map", _ground.light_texture)
	for cls: StringName in BM.ORDER:
		var mm: MultiMesh = _buildings.multimeshes[cls]
		if mm.instance_count == 0:
			continue
		add_multimesh("Buildings_" + String(cls), mm, _building_mat, _building_mirror_mat, true)
		# the big city: only the buildings around the camera are submitted (the families' windows, city_stream.gd), so triangles and shadow casters stay flat
		var bmats: Array[ShaderMaterial] = [_building_mat, _building_mirror_mat]
		var bf := _stream.add("Buildings_" + String(cls), mm, RADIUS_BUILDINGS, Stream.mesh_triangles(mm.mesh), bmats, Stream.CITY_ORIGIN, Stream.CITY_CELL, Stream.CITY_CELLS)
		bf.air = true                                                    # w134-world: the whole city from the air (city_stream.gd AIR_GROW)


	Arch.apply(_building_mirror_mat, 0)                                 # w150: the same styles in the wet ground (colours and window grid, no textures)
	_building_mirror_mat.set_shader_parameter(&"arch_tex", 0.0)
	_building_mirror_mat.set_shader_parameter(&"arch_a", null)
	relief.setup(self, _real_root, _building_mat)
	arch_detail = ArchDetail.attach(self, relief)


func _build_misc() -> void:
	_misc.build(layout, building_data, _props.vents, _props.rng)
	var cable_mat := Misc.make_material(Misc.CABLE_SHADER) if not _misc.cable_chunks.is_empty() else null
	for ch: Dictionary in _misc.cable_chunks:                     # the wires: one mesh per 320 m square, drawn only in the frustum and within 400 m
		var mi := MeshInstance3D.new()
		mi.name = "Cables"
		mi.mesh = ch["mesh"]
		mi.material_override = cable_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = ch["aabb"]
		mi.visibility_range_end = 400.0
		mi.visibility_range_end_margin = 20.0
		_real_root.add_child(mi)
		PopFade.distance_fade(mi, 400.0, 70.0)      # w133-popin: dissolves over the last metres of its range (a one-frame cut before)
	if _misc.steam_mm != null:
		var steam_mat := Misc.make_material(Misc.STEAM_SHADER)
		_steam_node = add_multimesh("Steam", _misc.steam_mm, steam_mat, null, false)
		var smats: Array[ShaderMaterial] = [steam_mat]
		_steam_family = _stream.add("Steam", _misc.steam_mm, RADIUS_STEAM, Stream.mesh_triangles(_misc.steam_mm.mesh), smats)
	if _misc.hologram_mm != null:
		add_multimesh("Holograms", _misc.hologram_mm, Misc.make_material(Misc.HOLO_SHADER), Misc.make_material(Misc.HOLO_SHADER, -120), false, 1, 2)


func _build_ambient() -> void:
	ambient = Ambient.new()
	add_child(ambient)
	ambient.setup(self, _ground.light_texture)


func _build_skyline() -> void:
	_skyline.build()
	skyline_rects = _skyline.rects
	var mat := Skyline.make_material(false)
	var mirror := Skyline.make_material(true)
	var mats: Array[ShaderMaterial] = [mat, mirror]
	for cls: StringName in Skyline.CLASSES:
		var mm: MultiMesh = _skyline.multimeshes[cls]
		if mm.instance_count > 0:
			add_multimesh("Skyline_" + String(cls), mm, mat, mirror, false, 0, 2)       # the far reflections are a HIGH-tier luxury
			var sf := _stream.add("Skyline_" + String(cls), mm, Skyline.RADIUS, Stream.mesh_triangles(mm.mesh), mats, Skyline.GRID_ORIGIN, 80.0, Skyline.GRID_CELLS)
			sf.air = true                                                # w134-world: the megacity's towers from the air too


func _shader_mat(shader: Shader, priority := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	return m


const ROOF_FAMILIES: Array[String] = ["RoofAC", "RoofVents", "RoofPipes", "RoofSkylights", "RoofCover", "RoofTanks", "RoofMasts", "RoofHouses"]


## The roof plate under (x, z): [x0, x1, z0, z1] of the topmost part of the building there, or [] (no building, or one of the open walk-in ones).
func _roof_edges(x: float, z: float) -> Array:
	var lot := layout.lot_at(x, z)
	if lot == null or lot.index == ShopFronts.open_lot or lot.index == TowerFloors.open_lot:
		return []
	var tp: Array = BM.top_part((building_data[lot.index] as Buildings.Building).cls)
	return [lot.cx + float(tp[0]) * lot.w, lot.cx + float(tp[1]) * lot.w, lot.cz + float(tp[2]) * lot.d, lot.cz + float(tp[3]) * lot.d]


func _build_props() -> void:
	_props.doors = doors                                 # w123-clutter: props keep the door lanes clear (StreetClutter)
	_props.build(layout, building_data)
	_colliders.build(self, _props.parts, _props.kit.collider_sources())
	_colliders.on_knock = _knock_prop                   # w128-open: a tank knocks street furniture down (city_colliders.gd knock)
	var prop_mat := _shader_mat(PROP_SHADER)
	_prop_mats.append(prop_mat)
	var prop_mirror := _shader_mat(PROP_MIRROR_SHADER)
	var glow_mat := _shader_mat(GLOW_SHADER)
	var glow_mirror := _shader_mat(GLOW_SHADER, -120)     # transparent copies must be in the screen copy the ground reads
	var shaft_mat := _shader_mat(SHAFT_SHADER)
	for part in _props.parts:
		var mirror: bool = part["mirror"]
		var radius: float = part.get("radius", 0.0)
		var mm: MultiMesh = part["mm"]
		match part["kind"]:
			&"prop":
				# windowed families own their materials: the distance LOD range is a per-family uniform
				var mat := _shader_mat(PROP_SHADER) if radius > 0.0 else prop_mat
				if radius > 0.0:
					_prop_mats.append(mat)
				var mmat := _shader_mat(PROP_MIRROR_SHADER) if radius > 0.0 else prop_mirror
				add_multimesh(part["name"], mm, mat, mmat if mirror else null, part["shadow"], part.get("min", 0))
				if radius > 0.0:
					var mats: Array[ShaderMaterial] = [mat]
					if mirror:
						mats.append(mmat)
					var fam := _stream.add(part["name"], mm, radius, Stream.mesh_triangles(mm.mesh), mats)
					fam.height_fade = true                   # prop_core fades by the camera's height over a prop too (w1242-fps)
					if part["name"] in ROOF_FAMILIES:            # w149-look: what stands behind its own roof edge is not drawn from the street
						var bb := mm.mesh.get_aabb()
						var reach := Vector2(maxf(absf(bb.position.x), absf(bb.end.x)), maxf(absf(bb.position.z), absf(bb.end.z))).length()
						_stream.roof_info(fam, _roof_edges, bb.end.y, reach)
			&"glow":
				add_multimesh(part["name"], mm, glow_mat, glow_mirror if mirror else null, false)
				var gmats: Array[ShaderMaterial] = [glow_mat]
				if mirror:
					gmats.append(glow_mirror)
				_stream.add(part["name"], mm, RADIUS_GLOW, Stream.mesh_triangles(mm.mesh), gmats)
			&"shaft":
				add_multimesh(part["name"], mm, shaft_mat, null, false, part.get("min", 0))
				if radius > 0.0:
					var mats: Array[ShaderMaterial] = [shaft_mat]
					_stream.add(part["name"], mm, radius, Stream.mesh_triangles(mm.mesh), mats)


## w128-open: hide (or bring back) the drawn instance of a knocked prop: the windowed family through the stream, a family that is not windowed straight in its buffer.
var _knock_saved := {}

func _knock_prop(fam: String, origin: Vector3, hide: bool, kit := false) -> void:
	if kit:
		_kit_window.hide_at(origin, hide)
		return
	_stream.hide_near(fam, origin, hide)
	if _stream.families.any(func(f) -> bool: return f.name == fam):
		return
	for part in _props.parts:
		if String(part.get("name", "")) != fam:
			continue
		var mm: MultiMesh = part["mm"]
		var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
		var buf := mm.buffer
		var key := "%s@%.2f,%.2f" % [fam, origin.x, origin.z]
		for i in mm.instance_count:
			var o := i * stride
			if absf(buf[o + 3] - origin.x) > 0.06 or absf(buf[o + 11] - origin.z) > 0.06:
				continue
			if hide:
				_knock_saved[key] = buf.slice(o, o + 12)
				for q: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
					buf[o + q] *= 0.0001
			elif _knock_saved.has(key):
				var sv: PackedFloat32Array = _knock_saved[key]
				for q in 12:
					buf[o + q] = sv[q]
				_knock_saved.erase(key)
		mm.buffer = buf


## The street kit window and the district landmarks (city_kit.gd, city_landmarks.gd): ONE mesh, ONE draw call, merged around the camera.
func _build_kit() -> void:
	var mat := _shader_mat(KIT_SHADER)
	_prop_mats.append(mat)
	_kit_window.setup(_real_root, _props.kit, mat)
	var sd: StreetDetail = null
	if StreetDetail.on:
		sd = StreetDetail.attach(self, _real_root, mat)        # w1242-street: street signs, trees, meters, storefront depth, town clutter (one more merged mesh)
	_landmarks.build(layout)
	_landmarks.build_outer(layout)                       # w150: the four outer zones have a landmark each too
	var marks: Array = _landmarks.items.duplicate()
	marks.append_array(_landmarks.outer)
	_kit_window.landmarks = marks
	if sd != null:                                        # w145: the SKYWAY bridges ride in the street-detail mesh (no draw call of their own): no layer, no bridges
		_skyway.build(layout, building_data)
		sd.setpieces = _skyway.items
		_lantern_row.build(layout, building_data)                # w146: lantern rows over the market streets (W146L_OLD=1: none)
		sd.lanterns = _lantern_row.items


## The street kit builder (placements per kind and district, geometry cache): for tests and gameplay queries.
func street_kit() -> RefCounted:
	return _props.kit


## The camera-centred window mesh of the street kit (city_kit_window.gd).
func kit_window() -> RefCounted:
	return _kit_window


## The four district landmarks (city_landmarks.gd).
func landmarks() -> RefCounted:
	return _landmarks


## w146: the LANTERN ROW set-piece (city_lantern_row.gd): its rows of lantern strings.
func lantern_row() -> RefCounted:
	return _lantern_row


## w145: the SKYWAY set-piece (city_skyway.gd): its bridges, their collision boxes.
func skyway() -> RefCounted:
	return _skyway


func _build_collision() -> void:
	collision_body = StaticBody3D.new()
	collision_body.name = "Collision"
	collision_body.collision_layer = Game.L_WORLD
	collision_body.collision_mask = 0
	add_child(collision_body)
	# ground
	var gh := TerrainHeight.CITY_HALF + 6.0                          # the city ground ends at the plateau edge, the terrain colliders carry on from there
	_add_box(Vector3(0.0, -2.0, 0.0), Vector3(2.0 * gh, 4.0, 2.0 * gh), "Ground")
	# every part of every building (stepped crowns are separate boxes, so roofs and ledges are where you see them)
	for b in building_data:
		var lot: CityLayout.Lot = b.lot
		if not CityLayout.is_core_block(lot.block_i, lot.block_j):
			continue                                              # the outer districts are streamed (city_chunks.gd)
		var boxes := BM.collision_boxes(b.cls, lot.cx, lot.cz, lot.w, lot.d, lot.h)
		for k in boxes.size():
			_add_box(boxes[k][0], boxes[k][1], "Building%d_%d" % [lot.index, k], boxes[k][2] if (boxes[k] as Array).size() > 2 else PackedVector3Array())
	_chunks.build(self, layout, building_data)
	var fp := _follow_point()
	_chunks.refill(fp if fp != Vector3.INF else Game.SPAWN)
	# the district landmarks: a solid core column each (the crowns are overhead)
	for box: Array in _landmarks.collision_boxes():
		_add_box(box[0], box[1], box[2])
	for box: Array in _skyway.collision_boxes():         # w145: the sky bridges are solid (deck to roof)
		_add_box(box[0], box[1], box[2])
	# invisible walls at the edge of the 6 km world (the city's border walls are gone: the highways lead out of the city)
	var e := CityLayout.PLAY_HALF
	var t := CityLayout.WALL_T
	var len := 2.0 * (e + t)
	# w121-lifts: the walls reach from under the sea floor to above every flight ceiling (were 0 .. 400 m: a plane at 1000 m or a snake flight over 400 m left the world there)
	var old_walls := OS.get_environment("W121_EDGE_OLD") == "1"      # the old 0 .. 400 m walls, for the check's fail run
	var wy := 200.0 if old_walls else 0.5 * (EDGE_WALL_LO + EDGE_WALL_HI)
	var wh := 400.0 if old_walls else EDGE_WALL_HI - EDGE_WALL_LO
	_add_box(Vector3(e + t * 0.5, wy, 0.0), Vector3(t, wh, len), "WallE")
	_add_box(Vector3(-e - t * 0.5, wy, 0.0), Vector3(t, wh, len), "WallW")
	_add_box(Vector3(0.0, wy, e + t * 0.5), Vector3(len, wh, t), "WallS")
	_add_box(Vector3(0.0, wy, -e - t * 0.5), Vector3(len, wh, t), "WallN")


func _add_box(center: Vector3, size: Vector3, shape_name: String, hull := PackedVector3Array()) -> void:
	var shape: Shape3D
	if hull.is_empty():
		shape = BoxShape3D.new()
		(shape as BoxShape3D).size = size
	else:                                                     # w150: a part with cut or rounded corners
		shape = ConvexPolygonShape3D.new()
		(shape as ConvexPolygonShape3D).points = hull
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	cs.shape = shape
	cs.position = center
	collision_body.add_child(cs)
