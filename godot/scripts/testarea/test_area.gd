class_name TestArea
extends Node3D
## THE TEST GROUNDS (wave 131, plan line 131): an island in the south-west sea (TestAreaData) with a station for every kind of play, each a KIOSK with a floor ring. Walk into the ring on foot and
## the station's panel opens (Buttons: a finger works through TouchButtons); LEAVE closes it and keeps it closed until the hero steps out of the ring. A run (a lap, a course, a range session)
## shows a strip at the top with its live numbers and an END button that ends it and brings the hero back to the kiosk on foot.
##   HUB          GO TO any station, HEAL AND AMMO, LEAVE THE GROUNDS (back to where the hero came from)
##   RANGE        targets at 10 / 25 / 50 / 100 / 200 m and two moving ones: hits, damage, crits per target, DPS, accuracy (PlayerWeapon._trace_pellet calls `note_pellet`)
##   BLAST        every entry of the blast table, set off on the pad; the readout says its radius and the damage at each dummy ring
##   TRACK        a stadium oval with two jumps: laps, lap timer, best lap (car, bike, truck, buggy, hover)
##   TANK         a tank, six flags in order over the mounds, hulks to shoot (hits counted from Game.exploded)
##   AIR          a helicopter on the pad or a plane on the strip: rings in order, then land on the strip (touchdown readout)
##   SNAKE        gates between lattice pylons (the snakes anchor on them): swing, zip or fly through in order
##   SPAWN        every vehicle, aircraft, enemy and animal, paged; they appear in the yard; CLEAR YARD
## Reach: the QUANTUM PAD of the hub (RoamData pad `testarea`, always a destination), the DEMO menu (TOOLS: TEST GROUNDS) and the TEST MENU's DEMO page. `TestAreaData.on` (W131T_OLD=1) = none of it.

const D := preload("res://scripts/testarea/test_area_data.gd")
const Art := preload("res://scripts/testarea/test_area_art.gd")
const BUILD_IN := 1500.0                  ## m from the centre: the grounds are built
const BUILD_OUT := 1900.0                 ## ... and freed again
const PAGE := 8                           ## buttons per page of a long list
const RUN_LEAVE := 260.0                  ## a run ends when its vehicle is this far off the course
const TRACK_KINDS: Array[StringName] = [&"sport", &"bike", &"truck", &"quad", &"hover", &"suv"]
## w131-critic: the least height of a panel / strip button in canvas px: 44 real px on an 844x390 phone (the touch rule of every other screen). W131C_OLD=1: 64 (34.7 px).
static var CRITIC_OLD := OS.get_environment("W131C_OLD") == "1"
static var TOUCH_H := 64.0 if CRITIC_OLD else 82.0
const BLAST_SAFE := 70.0                  ## a blast pad entry with a bigger radius is set off with this radius (the kiosk stands 62 m away)

static var instance: TestArea
var build_ms := 0.0                       ## how long the last build took, both halves (perf notes)
var install_ms := 0.0                     ## ... of it on the main thread
static var pellets := 0                   ## pellets seen by the range (tests)

var built := false
var station: StringName = &""            ## the station whose panel is open
var run: StringName = &""                ## the run in progress: &"range" &"track" &"tank" &"heli" &"plane" &"snake"
var page := 0
var spawn_tab := 0
var origin := Vector3.INF                ## where the hero came from (LEAVE THE GROUNDS takes him back)
var status := ""                         ## the panel's last action line
# run state
var run_t := 0.0
var run_vehicle: Vehicle
var next_i := 0                          ## next gate / flag / ring
var laps := 0
var lap_t := 0.0
var best_lap := INF
var last_lap := 0.0
var jumps := 0
var hulk_hits := 0
var landed := false
var touchdown := ""
var _was_air := false
var done_t := -1.0                       ## w131-critic: the time the last ring / gate was passed (-1: not yet); the strip shows it and the clock stops
var best_course := {}                    ## w131-critic: run kind -> best course time this session
## w139-snakes (audit_w137 snakes_spec row 7 / 3.6): THE SNAKE GATES. Each gate of the snake course is a coiled QUANTUM SNAKE biting its own tail (a body of the one SnakeSwarm draw: no
## draw call more), turning slowly; the NEXT gate opens its jaw and glows, a passed gate closes and dims. When the next gate is off the screen an edge arrow points at it. A finished run
## shows its medal against the par.
const SNAKE_PAR := 30.0
const SNAKE_MEDALS: Array = [[22.0, "GOLD"], [30.0, "SILVER"], [45.0, "BRONZE"]]
const GATE_COL := Color(0.72, 0.38, 1.0)
static var gates_on := OS.get_environment("W139_OLD") != "1"
var gate_snakes: Array = []              ## w139: SnakeSwarm.Body per gate while the snake course runs
var arrow_shown := false                 ## w139: the edge arrow to the next gate is up (tests)
var arrow_pos := Vector2.ZERO
var _arrow: Control
var _gate_spin := 0.0
var _lap_started := false
# range
var range_shots0 := 0
var range_t0 := -1.0
var range_dmg := 0.0
var range_hits := 0
var range_crits := 0
var range_pellets := 0
var _recent: Array[Vector2] = []         ## (time, damage) of the last hits: the live DPS
# blast pad
var blasts := 0
var last_blast: StringName = &""
var _blast_ids: Array[StringName] = []
# spawn yard
var spawned_vehicles: Array[Vehicle] = []
var spawned_enemies: Array[Node] = []
var spawned_animals := 0
var spawns := 0

var _root: Node3D
var _body: StaticBody3D
var _targets: Array[Dictionary] = []     ## {node, body, mat, d, x, mover, amp, speed, hits, dmg, crits, flash, label}
var _marker: MeshInstance3D
var _quiet: StringName = &""
var _tick := 0.0
var _clock := 0.0
var _air_car: Vehicle
var _air_t := 0.0
var _air_T := 1.0
var _lifted: Vehicle
# UI
var _layer: CanvasLayer
var _panel: PanelContainer
var _info: Label
var _strip: PanelContainer
var _strip_label: Label
var _end_btn: Button
var buttons: Dictionary = {}             ## id -> Button of the open panel (tests read where they are, then tap them)
var _info_t := 0.0


static func attach(parent: Node) -> void:
	if not D.on or is_instance_valid(instance) or parent == null:
		return
	instance = TestArea.new()
	instance.name = "TestArea"
	parent.add_child(instance)


func _ready() -> void:
	instance = self
	_layer = CanvasLayer.new()
	_layer.layer = 72
	_layer.name = "TestAreaLayer"
	add_child(_layer)
	Game.exploded.connect(_on_exploded)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if instance == self:
		instance = null


# --- reach --------------------------------------------------------------------------------------------------------------------------

## DEMO / TEST menu: the hero goes to the hub of the grounds (out of a vehicle first). Returns the menu's status line.
static func go_there() -> String:
	if not D.on or not is_instance_valid(instance) or not (Game.player is Player):
		return ""
	return instance.arrive()


func arrive() -> String:
	var p := Game.player as Player
	if p.vehicle != null and Game.vehicles is VehicleManager:
		(Game.vehicles as VehicleManager).exit_vehicle()
	if not D.inside(p.global_position.x, p.global_position.z, 200.0):
		origin = p.global_position
	_end_run(false)
	_quiet = &""
	_put_hero(D.HUB + D.kiosk_front(&"hub") * 2.6, D.kiosk_yaw(&"hub"))           # inside the hub's ring: the station list opens at once
	Game.say("TEST GROUNDS  WALK INTO A RING TO USE A STATION", 3.0)
	return "TEST GROUNDS"


## LEAVE THE GROUNDS: back to where the hero came from (the city hub when he came by pad).
func leave() -> bool:
	_end_run(false)
	_close_panel()
	var to := origin
	if not to.is_finite():
		var hub := RoamData.pad(&"hub")
		to = (hub["pos"] as Vector3) + Vector3(0.0, 1.0, 4.0) if not hub.is_empty() else Game.SPAWN
	var p := Game.player as Player
	if p == null:
		return false
	_clear_yard()
	p.teleport_to(to + Vector3(0.0, 0.5, 0.0))
	origin = Vector3.INF
	Game.say("LEFT THE TEST GROUNDS", 2.0)
	return true


func _put_hero(l: Vector2, yaw: float) -> void:
	var p := Game.player as Player
	if p == null:
		return
	if not built:
		_build(true)
	p.teleport_to(D.world(l, 1.0))
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.12)


func on_island() -> bool:
	return is_instance_valid(Game.player) and D.inside(Game.player.global_position.x, Game.player.global_position.z, 80.0)


# --- frame --------------------------------------------------------------------------------------------------------------------------

static var W131CI_OLD := OS.get_environment("W131CI_OLD") == "1"     ## wave 131 CI: the old START aim (from the camera before the turn)
var _aim_first := 0                     ## w131-critic: frames until START's view is put on the 10 m plate


func _aim_at_first() -> void:
	_aim_first -= 1
	if _aim_first > 0 or _targets.is_empty() or run != &"range":
		return
	var p := Game.player as Player
	var t: Dictionary = _targets[0]
	var aim := (t["node"] as Node3D).global_position + Vector3(0.0, 1.1 + float(t["h"]) * 0.45, 0.0)
	var to := aim - p.camera_rig.camera.global_position
	p.yaw = atan2(-to.x, -to.z)
	p.camera_rig.reset_view(p.yaw, atan2(to.y, Vector2(to.x, to.z).length()))
	if not W131CI_OLD:
		# w131-ci-apk: the look angles above are taken from where the camera stood BEFORE the turn, but the camera orbits the hero (3.4 m behind, over the shoulder), so after
		# the turn its ray passed about 1 m beside the 10 m plate: 0 to 3 hits of 15, red on CI. CameraRig.aim_at solves the angles from the camera's rest place.
		p.camera_rig.aim_at(aim)
		p.yaw = p.camera_rig.yaw


func _process(delta: float) -> void:
	_sync_layer()
	if _aim_first > 0 and is_instance_valid(Game.player):
		_aim_at_first()
	if not is_instance_valid(Game.player):
		return
	var hp: Vector3 = Game.player.global_position
	var dc := Vector2(hp.x - D.CENTRE.x, hp.z - D.CENTRE.y).length()
	if not built and dc < BUILD_IN:
		_build()
		_poll_build()
	elif built and dc > BUILD_OUT:
		_unbuild()
	if not built:
		return
	_clock += delta
	_tick_movers(delta)
	_tick_jumps(delta)
	if Game.state != &"play":
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		if on_island() and Game.heat > 0.0:
			Game.heat = 0.0                                   # a place to test, not to be hunted: no wanted level on the grounds
		_tick_kiosks(hp)
	if run != &"":
		_tick_run(delta, hp)
	_info_t -= delta
	if _info_t <= 0.0:
		_info_t = 0.25
		_refresh_text()


func _on_foot() -> bool:
	var p := Game.player as Player
	return p != null and p.vehicle == null and not InteriorGameplay.active


func _tick_kiosks(hp: Vector3) -> void:
	if _quiet != &"":
		if _flat(hp, D.world(D.kiosk(_quiet))) > D.KIOSK_LEAVE:
			_quiet = &""
	if station != &"":
		if not _on_foot() or _flat(hp, D.world(D.kiosk(station))) > D.KIOSK_LEAVE:
			_close_panel()
		return
	if not _on_foot():
		return
	for id: StringName in D.STATIONS:
		if id == _quiet:
			continue
		if _flat(hp, D.world(D.kiosk(id))) < D.KIOSK_R and absf(hp.y - D.DECK_Y) < 4.0:
			open_panel(id)
			return


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- build --------------------------------------------------------------------------------------------------------------------------

## The grounds are made in two halves: the geometry (every mesh as surface arrays, the sign texts and the collider boxes as plain data; about 170 ms of work on a desktop) on a worker
## thread, then the nodes on the main thread when it is done (no node and no rendering call off the main thread). `sync` makes the geometry right here (a teleport onto the island needs
## the ground at once).
const GROUND_SHADER := preload("res://assets/shaders/testarea_ground.gdshader")
var _task := -1
var _data: Dictionary = {}


func _build(sync := false) -> void:
	if built:
		return
	if sync:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		else:
			_make()
		_install()
		return
	if _task < 0 and _data.is_empty():
		_task = WorkerThreadPool.add_task(_make, false, "test grounds")


func _poll_build() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _task < 0 and not _data.is_empty():
		_install()


## Worker thread: pure geometry and data.
func _make() -> void:
	var t0 := Time.get_ticks_usec()
	var d := {}
	d["ground"] = Art.ground()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var labels: Array = []
	var walls: Array = []
	Art.props(st, gl, labels, walls)
	d["props"] = st.commit_to_arrays()
	d["glow"] = gl.commit_to_arrays()
	d["labels"] = labels
	d["walls"] = walls
	var rings: Array = []
	for set_i in 2:
		var rs := SurfaceTool.new()
		rs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var list: Array[Vector4] = D.heli_rings() if set_i == 0 else D.plane_rings()
		var col := Color(0.25, 0.95, 0.45) if set_i == 0 else Color(1.0, 0.55, 0.15)
		for i in list.size():
			var r := list[i]
			var nx := list[(i + 1) % list.size()]
			Art.torus(rs, Vector3(r.x, D.DECK_Y + r.z, r.y), Vector3(nx.x - r.x, 0.0, nx.y - r.y), r.w, 0.4 if set_i == 0 else 0.9, col, 28, 5)
		rings.append(rs.commit_to_arrays())
	d["rings"] = rings
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	Art.torus(ms, Vector3.ZERO, Vector3.FORWARD, 1.0, 0.07, Color(1.0, 1.0, 0.4), 32, 5)
	d["marker"] = ms.commit_to_arrays()
	d["plate_near"] = Art.target_mesh(1.0, 1.6)
	d["plate_far"] = Art.target_mesh(1.6, 2.2)
	d["ms"] = float(Time.get_ticks_usec() - t0) / 1000.0
	_data = d


static func _mesh(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## Main thread: the nodes.
func _install() -> void:
	if _data.is_empty() or built:
		return
	var t0 := Time.get_ticks_usec()
	var d := _data
	_data = {}
	_root = Node3D.new()
	_root.name = "Grounds"
	_root.position = Vector3(D.CENTRE.x, 0.0, D.CENTRE.y)
	var hide_far := 1100.0
	var gm := MeshInstance3D.new()
	gm.name = "Ground"
	gm.mesh = _mesh(d["ground"])
	var gmat := ShaderMaterial.new()
	gmat.shader = GROUND_SHADER
	gm.material_override = gmat
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gm.visibility_range_end = hide_far
	_root.add_child(gm)
	_body = StaticBody3D.new()
	_body.name = "Colliders"
	_body.collision_layer = Game.L_WORLD
	_body.collision_mask = 0
	_root.add_child(_body)
	for w: Dictionary in d["walls"]:                         # one body, shape owners (no node per box)
		var sh := BoxShape3D.new()
		sh.size = w["size"]
		var o := _body.create_shape_owner(_body)
		_body.shape_owner_add_shape(o, sh)
		_body.shape_owner_set_transform(o, Transform3D(Basis(Vector3.UP, float(w["yaw"])), w["c"]))
	for l: Dictionary in d["labels"]:
		Art.label(_root, l["text"], l["at"], l["yaw"], l["size"], l["px"], l["col"], l["see"])
	var pm := MeshInstance3D.new()
	pm.name = "Props"
	pm.mesh = _mesh(d["props"])
	var pmat := StandardMaterial3D.new()
	pmat.vertex_color_use_as_albedo = true
	pmat.roughness = 0.7
	pmat.metallic = 0.15
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.material_override = pmat
	pm.visibility_range_end = hide_far
	_root.add_child(pm)
	var gmi := MeshInstance3D.new()
	gmi.name = "Lamps"
	gmi.mesh = _mesh(d["glow"])
	var lmat := StandardMaterial3D.new()
	lmat.vertex_color_use_as_albedo = true
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmi.material_override = lmat
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gmi.visibility_range_end = hide_far
	_root.add_child(gmi)
	for set_i in 2:
		var mi := MeshInstance3D.new()
		mi.name = "HeliRings" if set_i == 0 else "PlaneRings"
		mi.mesh = _mesh(d["rings"][set_i])
		mi.material_override = lmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 2600.0
		_root.add_child(mi)
	_marker = MeshInstance3D.new()
	_marker.name = "NextMarker"
	_marker.mesh = _mesh(d["marker"])
	_marker.material_override = lmat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	_root.add_child(_marker)
	_build_targets(_mesh(d["plate_near"]), _mesh(d["plate_far"]))
	if Game.quality >= 1:
		for l: Vector2 in [D.PAD + Vector2(0.0, -6.0), D.RANGE_LINE + Vector2(0.0, -4.0), D.BLAST_KIOSK]:
			var o := OmniLight3D.new()
			o.omni_range = 26.0
			o.light_energy = 1.4
			o.light_color = Color(1.0, 0.94, 0.82)
			o.distance_fade_enabled = true
			o.distance_fade_begin = 120.0
			o.distance_fade_length = 40.0
			o.position = Vector3(l.x, D.DECK_Y + 9.0, l.y)
			_root.add_child(o)
	add_child(_root)
	built = true
	build_ms = float(d["ms"]) + float(Time.get_ticks_usec() - t0) / 1000.0
	install_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func _build_targets(near_mesh: Mesh, far_mesh: Mesh) -> void:
	_targets.clear()
	var defs: Array[Dictionary] = []
	for i in D.RANGE_DISTS.size():
		defs.append({"d": D.RANGE_DISTS[i], "x": D.RANGE_OFFX[i], "mover": false, "amp": 0.0, "speed": 0.0})
	for m: Dictionary in D.MOVERS:
		defs.append({"d": m["d"], "x": 0.0, "mover": true, "amp": m["amp"], "speed": m["speed"]})
	for d: Dictionary in defs:
		var far := float(d["d"]) >= 100.0
		var w := 1.6 if far else 1.0
		var h := 2.2 if far else 1.6
		var l := D.RANGE_LINE + Vector2(float(d["x"]), float(d["d"]))
		var node := MeshInstance3D.new()
		node.mesh = far_mesh if far else near_mesh
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.6
		mat.emission_enabled = true
		mat.emission = Color(0.0, 0.0, 0.0)
		node.material_override = mat
		node.position = Vector3(l.x, D.DECK_Y, l.y)
		node.visibility_range_end = 700.0
		_root.add_child(node)
		var body := StaticBody3D.new()
		body.collision_layer = Game.L_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w, h, 0.12)
		cs.shape = sh
		cs.position = Vector3(0.0, 1.1 + h * 0.5, 0.0)
		body.add_child(cs)
		node.add_child(body)
		var lab := Art.label(node, "%d M" % int(d["d"]), Vector3(0.0, 1.5 + h, 0.0), PI, 80, 0.011 if not far else 0.03, Color(1, 1, 1), 300.0)
		var t := d.duplicate()
		t.merge({"node": node, "body": body, "mat": mat, "hits": 0, "dmg": 0.0, "crits": 0, "flash": 0.0, "label": lab, "h": h, "base": node.position})
		_targets.append(t)


func _unbuild() -> void:
	_end_run(false)
	_close_panel()
	if _root != null:
		_root.queue_free()
	_root = null
	_targets.clear()
	_marker = null
	built = false


func _tick_movers(delta: float) -> void:
	for t in _targets:
		var node := t["node"] as MeshInstance3D
		if not is_instance_valid(node):
			continue
		if bool(t["mover"]):
			var base: Vector3 = t["base"]
			node.position = base + Vector3(sin(_clock * float(t["speed"]) * TAU * 0.5) * float(t["amp"]), 0.0, 0.0)
		if float(t["flash"]) > 0.0:
			t["flash"] = maxf(0.0, float(t["flash"]) - delta)
			(t["mat"] as StandardMaterial3D).emission = Color(1.0, 0.25, 0.1) * (float(t["flash"]) / 0.25)


# --- the range ----------------------------------------------------------------------------------------------------------------------

## PlayerWeapon._trace_pellet, after every pellet: a pellet that ended on a target plate counts for it.
static func note_pellet(w: PlayerWeapon) -> void:
	if not is_instance_valid(instance) or instance.run != &"range":
		return
	instance._on_pellet(w)


func _on_pellet(w: PlayerWeapon) -> void:
	pellets += 1
	range_pellets += 1
	var col: Object = w.get(&"_last_collider")
	if col == null:
		return
	for t in _targets:
		if t["body"] != col:
			continue
		var hit: Vector3 = w.last_shot.get("hit", Vector3.ZERO)
		var node := t["node"] as Node3D
		var crit := hit.y > node.global_position.y + 1.1 + float(t["h"]) * 0.74
		var def: Dictionary = w.def
		var base := float(def["crit"]) if crit else float(def["damage"])
		var k := float(w.get(&"_alt_k")) * float(w.ammo_info()["dmg"])
		var amount := base * k * Upgrades.damage_mult() * HeroPower.f("dmg")
		t["hits"] = int(t["hits"]) + 1
		t["dmg"] = float(t["dmg"]) + amount
		t["crits"] = int(t["crits"]) + (1 if crit else 0)
		t["flash"] = 0.25
		range_hits += 1
		range_crits += 1 if crit else 0
		range_dmg += amount
		if range_t0 < 0.0:
			range_t0 = _clock
		_recent.append(Vector2(_clock, amount))
		(t["label"] as Label3D).text = "%d M\n%d HITS  %d DMG%s" % [int(t["d"]), int(t["hits"]), int(round(float(t["dmg"]))), ("  %d CRIT" % int(t["crits"])) if int(t["crits"]) > 0 else ""]
		return


func dps() -> float:
	if range_t0 < 0.0:
		return 0.0
	return range_dmg / maxf(_clock - range_t0, 1.0)


func dps_live() -> float:
	var s := 0.0
	var keep: Array[Vector2] = []
	for r in _recent:
		if _clock - r.x <= 3.0:
			keep.append(r)
			s += r.y
	_recent = keep
	return s / 3.0


func target_stats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in _targets:
		out.append({"d": t["d"], "mover": t["mover"], "hits": t["hits"], "dmg": t["dmg"], "crits": t["crits"]})
	return out


func _range_start() -> String:
	var p := Game.player as Player
	if p == null:
		return ""
	run = &"range"
	run_t = 0.0
	range_shots0 = p.weapon.shots_fired
	range_t0 = -1.0
	range_dmg = 0.0
	range_hits = 0
	range_crits = 0
	range_pellets = 0
	_recent.clear()
	for t in _targets:
		t["hits"] = 0
		t["dmg"] = 0.0
		t["crits"] = 0
		(t["label"] as Label3D).text = "%d M" % int(t["d"])
	_close_panel()
	_quiet = &"range"
	var at := D.RANGE_LINE + Vector2(0.0, -2.0)
	var first := D.RANGE_LINE + Vector2(D.RANGE_OFFX[0], D.RANGE_DISTS[0]) - at        # w131-critic: face the 10 m plate (PI faced the gap between the plates: FIRE at once hit nothing, ACC 0%)
	_put_hero(at, PI if CRITIC_OLD else atan2(-first.x, -first.y))
	_aim_first = 0 if CRITIC_OLD else 3                             # ... and once the camera has settled behind him, its crosshair on the plate
	return "RANGE OPEN  FIRE AT THE TARGETS"


# --- the blast pad -------------------------------------------------------------------------------------------------------------------

func blast_ids() -> Array[StringName]:
	if _blast_ids.is_empty():
		for id: StringName in BlastTable.ids():
			if StringName(BlastTable.entry(id).get("cat", &"")) != &"internal":
				_blast_ids.append(id)
	return _blast_ids


func set_off(id: StringName) -> String:
	var e := BlastTable.entry(id)
	if e.is_empty():
		return ""
	var at := D.world(D.BLAST_PAD, 0.3)
	var r := float(e["radius"])
	var opts := {"by_hero": true}
	if r > BLAST_SAFE:
		opts["radius_mult"] = BLAST_SAFE / r
	var was := BlastTable.hero_immune_option
	BlastTable.hero_immune_option = true                       # the hero at the kiosk is never hurt by the pad
	BlastTable.apply(id, at, Game.player, opts)
	BlastTable.hero_immune_option = was
	if not CRITIC_OLD:
		_face_pad()
	blasts += 1
	last_blast = id
	return "%s  RADIUS %.0f M" % [String(e["name"]), r]


## w131-critic: the view turns to the pad when a blast goes off out of view (GO: BLAST PAD left the hero facing the kiosk, the pad 62 m behind his back: no blast was ever seen).
func _face_pad() -> void:
	var p := Game.player as Player
	if p == null or p.vehicle != null:
		return
	var pad := D.world(D.BLAST_PAD, 2.0)
	var cam := p.camera_rig.camera
	if cam != null and cam.is_position_in_frustum(pad) and get_viewport().get_visible_rect().grow(-60.0).has_point(cam.unproject_position(pad)):
		return
	var to := pad - p.global_position
	p.yaw = atan2(-to.x, -to.z)
	p.camera_rig.reset_view(p.yaw, -0.08)


func blast_readout(id: StringName) -> String:
	var e := BlastTable.entry(id)
	if e.is_empty():
		return "TAP A BLAST: IT GOES OFF ON THE PAD"
	var parts: Array[String] = []
	for d: float in D.BLAST_DUMMIES:
		parts.append("%d M %d" % [int(d), int(round(BlastTable.damage_at(id, &"enemy", d)))])
	return "%s   RADIUS %.1f M   %s\nENEMY DAMAGE  %s" % [String(e["name"]), float(e["radius"]), String(e.get("element", "")).to_upper(), "   ".join(parts)]


func _on_exploded(pos: Vector3, radius: float) -> void:
	if run != &"tank" or not built:
		return
	for h: Vector2 in D.TANK_HULKS:
		if pos.distance_to(D.world(h, 1.0)) < maxf(radius, 2.0) + 3.0:
			hulk_hits += 1
			Game.say("HULK HIT  %d" % hulk_hits, 1.0)
			return


# --- runs: track, tank, air, snake ---------------------------------------------------------------------------------------------------

func _spawn_run_vehicle(kind: StringName, l: Vector2, heading: float) -> Vehicle:
	var vm := Game.vehicles as VehicleManager
	if vm == null or not VehicleSpecs.SPECS.has(kind):
		return null
	var p := Game.player as Player
	if p.vehicle != null:
		vm.exit_vehicle()
	var at := D.world(l)
	for v: Vehicle in vm.list.duplicate():                   # the start is cleared (a car of an earlier run, a spawn)
		if is_instance_valid(v) and v.active and _flat(v.global_position, at) < 14.0:
			v.remove_meta(&"hold")
			vm._release(v)
	vm._count_fixed()
	vm._fixed_n += 1
	var v2 := vm.spawn_parked(kind, at, heading)
	if v2 == null:
		vm._count_fixed()
		return null
	v2.set_meta(&"called", true)
	v2.set_meta(&"hold", true)
	v2.set_meta(&"testarea", true)
	vm._count_fixed()
	v2.update_lod(0.0)
	p.teleport_to(at + Vector3(3.0, 0.5, 0.0))
	vm.enter(v2)
	return v2


func start_run(kind: StringName, what: StringName) -> String:
	_end_run(false)
	_close_panel()
	run_t = 0.0
	next_i = 0
	laps = 0
	lap_t = 0.0
	best_lap = INF
	last_lap = 0.0
	jumps = 0
	hulk_hits = 0
	landed = false
	touchdown = ""
	done_t = -1.0
	_was_air = false
	_lap_started = false
	var v: Vehicle = null
	match what:
		&"track":
			var p0 := D.track_point(0.004)
			var p1 := D.track_point(0.009)
			v = _spawn_run_vehicle(kind, p0, _heading(p0, p1))
			_quiet = &"track"
		&"tank":
			v = _spawn_run_vehicle(kind, D.TANK_KIOSK + Vector2(-30.0, 14.0), _heading(Vector2.ZERO, D.TANK_FLAGS[0] - (D.TANK_KIOSK + Vector2(-30.0, 14.0))))
			_quiet = &"tank"
		&"heli":
			v = _spawn_run_vehicle(kind, D.HELI_PAD, PI * 0.5)
			_quiet = &"air"
		&"plane":
			v = _spawn_run_vehicle(kind, D.STRIP_C + Vector2(-D.STRIP_LEN * 0.5 + 40.0, 0.0), -PI * 0.5)
			_quiet = &"air"
		&"snake":
			_put_hero(D.SNAKE_START, -PI * 0.5)
			_quiet = &"snake"
			run = &"snake"
			_gate_snakes_spawn()
			return "SNAKE COURSE  GO THROUGH THE GATES  PAR %.0f S" % SNAKE_PAR if gates_on else "SNAKE COURSE  GO THROUGH THE GATES"
	if v == null:
		return "COULD NOT START"
	run_vehicle = v
	run = what
	return "%s  GO" % D.TITLES.get(&"air" if what == &"heli" or what == &"plane" else what, "RUN")


## Heading (Vehicle convention: forward = (-sin h, -cos h)) from a to b.
static func _heading(a: Vector2, b: Vector2) -> float:
	var d := b - a
	return atan2(-d.x, -d.y)


func end_run() -> void:
	_end_run(true)
	_refresh_text()


## Ends the run. `back`: the hero goes back to the station's kiosk on foot and the run's vehicle goes away; `keep`: the hero got out by himself, so the vehicle stays where he left it
## (an ordinary vehicle from now on: it does not vanish under his feet).
func _end_run(back: bool, keep := false) -> void:
	if run == &"":
		return
	var was := run
	run = &""
	_marker_hide()
	_gate_snakes_clear()
	if _air_car != null:
		_set_lift(_air_car, 0.0)
	_air_car = null
	if _lifted != null and is_instance_valid(_lifted):
		_set_lift(_lifted, 0.0)
	_lifted = null
	var vm := Game.vehicles as VehicleManager
	var p := Game.player as Player
	if run_vehicle != null and is_instance_valid(run_vehicle) and vm != null:
		if p != null and p.vehicle == run_vehicle:
			vm.exit_vehicle()
		run_vehicle.remove_meta(&"hold")
		if run_vehicle.active and not keep:
			vm._release(run_vehicle)
		vm._count_fixed()
	run_vehicle = null
	if back and p != null and built:
		var k: StringName = &"air" if was == &"heli" or was == &"plane" else was
		if D.STATIONS.has(k):
			_quiet = k if CRITIC_OLD else &""                       # w131-critic: he stands outside the ring already; the old quiet (cleared only past 7.5 m, where END put him) kept the panel shut when he walked straight back in
			_put_hero(D.kiosk(k) + D.kiosk_front(k) * (D.KIOSK_R + 2.5), D.kiosk_yaw(k))


func _tick_run(delta: float, hp: Vector3) -> void:
	run_t += delta
	match run:
		&"range":
			if _flat(hp, D.world(D.RANGE_LINE)) > 80.0:
				_end_run(false)
			return
		&"snake":
			_tick_gates(D.snake_gates(), hp, 2.0)
			_gate_snakes_tick(delta, hp)
			if _flat(hp, D.world(D.SNAKE_START)) > 420.0:
				_end_run(false)
			return
	var v := run_vehicle
	var p := Game.player as Player
	if v == null or not is_instance_valid(v) or v.dead or not v.active or p == null or p.vehicle != v:
		_end_run(false, v != null and is_instance_valid(v) and v.active and not v.dead)       # the hero got out or the vehicle is gone: the run is over (a vehicle he left stays)
		return
	var vp := v.global_position
	match run:
		&"track":
			_tick_track(v, delta)
		&"tank":
			if next_i < D.TANK_FLAGS.size():
				var f: Vector2 = D.TANK_FLAGS[next_i]
				_marker_at(D.world(f, 3.0), 4.0, Vector3(1.0, 0.0, 0.0))
				if _flat(vp, D.world(f)) < D.FLAG_R:
					next_i += 1
					Sfx.play(&"pickup", -4.0, 1.2)
					Game.say("FLAG %d / %d" % [next_i, D.TANK_FLAGS.size()], 1.0)
			else:
				_marker_hide()
		&"heli", &"plane":
			var rings: Array[Vector4] = D.heli_rings() if run == &"heli" else D.plane_rings()
			_tick_gates(rings, vp, 1.25)
			var air := v.craft != null and v.craft.airborne
			if air:
				_was_air = true
			var ls := D.local(vp)
			var on_strip := absf(ls.x - D.STRIP_C.x) < D.STRIP_LEN * 0.5 and absf(ls.y - D.STRIP_C.y) < D.STRIP_W * 0.5 + 4.0
			var on_pad := ls.distance_to(D.HELI_PAD) < 15.0
			if _was_air and not air and not landed and (on_strip or on_pad) and absf(v.speed) < 8.0:
				landed = true
				touchdown = "LANDED ON THE %s  %.1f S" % ["STRIP" if on_strip else "PAD", run_t]
				Game.say(touchdown, 2.0)
	if D.local(vp).length() > maxf(D.HX, D.HZ) + RUN_LEAVE + (900.0 if run == &"plane" else 0.0):
		_end_run(false)


func _tick_gates(list: Array[Vector4], at: Vector3, slack: float) -> void:
	if next_i >= list.size():
		_marker_hide()
		return
	var g := list[next_i]
	var c := Vector3(D.CENTRE.x + g.x, D.DECK_Y + g.z, D.CENTRE.y + g.y)
	var nx := list[(next_i + 1) % list.size()]
	_marker_at(c, g.w * 1.12, Vector3(nx.x - g.x, 0.0, nx.y - g.y))
	if at.distance_to(c) < g.w * slack:
		next_i += 1
		if next_i == list.size() and not CRITIC_OLD:                # w131-critic: the course is done: the time stays on the strip with the best
			done_t = run_t
			best_course[run] = minf(float(best_course.get(run, INF)), done_t)
		Sfx.play(&"pickup", -4.0, 1.3)
		Game.say("%s %d / %d%s" % ["GATE" if run == &"snake" else "RING", next_i, list.size(), ("  %.1f S" % run_t) if next_i == list.size() else ""], 1.2)


## w139-snakes: the medal of a course time against the par.
static func medal_for(t: float) -> String:
	for m: Array in SNAKE_MEDALS:
		if t <= float(m[0]):
			return String(m[1])
	return "NO MEDAL"


func _gate_centre(g: Vector4) -> Vector3:
	return Vector3(D.CENTRE.x + g.x, D.DECK_Y + g.z, D.CENTRE.y + g.y)


## w139: one coiled snake per gate (a free body of the hero's SnakeSwarm: the gate's ring of points is written here every frame).
func _gate_snakes_spawn() -> void:
	_gate_snakes_clear()
	if not gates_on:
		return
	var sw := SnakeSwarm.get_swarm()
	if sw == null:
		return
	var list: Array[Vector4] = D.snake_gates()
	for i in list.size():
		var g := list[i]
		var b := sw.spawn(&"free", _gate_centre(g), {"color": GATE_COL, "thick": 0.42, "len": TAU * g.w * 0.93, "head": 1.0, "life": -1.0, "prio": 4, "stick": true,
			"pattern": 0, "user": {"gate": i}})
		if b == null:
			continue
		gate_snakes.append(b)
		_gate_ring(b, i, 0.0)


func _gate_snakes_clear() -> void:
	for b: SnakeSwarm.Body in gate_snakes:
		b.kill()
	gate_snakes.clear()
	arrow_shown = false
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.visible = false


## The ring of gate i: a circle across the course (it faces the way to the next gate) biting its own tail; it turns slowly and its head leans toward the hero as he nears.
func _gate_ring(b: SnakeSwarm.Body, i: int, _dt: float) -> void:
	var list: Array[Vector4] = D.snake_gates()
	var g := list[i]
	var c := _gate_centre(g)
	var nx := list[mini(i + 1, list.size() - 1)]
	var pv := list[maxi(i - 1, 0)]
	var f := Vector3(nx.x - pv.x, 0.0, nx.y - pv.y)
	f = f.normalized() if f.length() > 0.1 else Vector3.RIGHT
	var right := f.cross(Vector3.UP).normalized()
	var sw := SnakeSwarm.current
	var n := sw.points_per_body() if sw != null else 14
	if b.pts.size() != n:
		b.pts.resize(n)
	var last := float(n - 1)
	var spin := _gate_spin * (1.0 if i % 2 == 0 else -1.0) + float(i) * 1.1
	var hp := Game.player.global_position if is_instance_valid(Game.player) else Vector3.INF
	var lean := Vector3.ZERO
	if hp != Vector3.INF and hp.distance_to(c) < 40.0:
		lean = (hp - c).normalized() * 0.9 * (1.0 - hp.distance_to(c) / 40.0)
	for k in n:
		var u := float(k) / last
		var a := spin + u * TAU * 0.93
		var pt := c + (right * cos(a) + Vector3.UP * sin(a)) * g.w
		pt += lean * smoothstep(0.8, 1.0, u)
		b.pts[k] = pt
	b.pos = b.pts[n - 1]
	b.heading = (b.pts[n - 1] - b.pts[n - 2]).normalized()


func _gate_snakes_tick(dt: float, hp: Vector3) -> void:
	if gate_snakes.is_empty():
		return
	_gate_spin += dt * 0.22
	for b: SnakeSwarm.Body in gate_snakes:
		var i := int(b.user.get("gate", 0))
		_gate_ring(b, i, dt)
		if i == next_i:
			b.color = GATE_COL.lerp(Color.WHITE, 0.25 + 0.15 * sin(run_t * 6.0))       # the NEXT gate: open jaw, bright, pulsing
			b.hiss_t = 0.3
			b.head = 1.25
		elif i < next_i:
			b.color = GATE_COL * 0.22                                                     # passed: shut and dim
			b.hiss_t = 0.0
			b.head = 1.0
		else:
			b.color = GATE_COL * 0.6
			b.hiss_t = 0.0
			b.head = 1.0
	_gate_arrow_tick(hp)


## The edge arrow: when the next gate is behind the camera or off the frame, a chip at the screen edge points at it (one small Control, only while the snake course runs).
func _gate_arrow_tick(_hp: Vector3) -> void:
	var list: Array[Vector4] = D.snake_gates()
	var cam := get_viewport().get_camera_3d()
	if next_i >= list.size() or cam == null:
		arrow_shown = false
	else:
		var c := _gate_centre(list[next_i])
		var vr := get_viewport().get_visible_rect()
		var behind := cam.is_position_behind(c)
		var sp := cam.unproject_position(c)
		var inside := not behind and vr.grow(-vr.size.y * 0.06).has_point(sp)
		arrow_shown = not inside
		if arrow_shown:
			var mid := vr.size * 0.5
			var d := (sp - mid)
			if behind:
				d = -d
			if d.length() < 1.0:
				d = Vector2(0.0, 1.0)
			var half := mid - Vector2(52.0, 52.0)
			var k := minf(absf(half.x / d.x) if absf(d.x) > 0.001 else INF, absf(half.y / d.y) if absf(d.y) > 0.001 else INF)
			arrow_pos = mid + d * k
	if arrow_shown and (_arrow == null or not is_instance_valid(_arrow)) and _layer != null:
		_arrow = Control.new()
		_arrow.name = "GateArrow"
		_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
		_arrow.draw.connect(_draw_arrow)
		_layer.add_child(_arrow)
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.visible = arrow_shown
		if arrow_shown:
			_arrow.queue_redraw()


func _draw_arrow() -> void:
	var mid := _arrow.get_viewport_rect().size * 0.5
	var d := (arrow_pos - mid).normalized()
	var s := _s()
	var tip := arrow_pos + d * 22.0 * s
	var side := Vector2(-d.y, d.x) * 16.0 * s
	var back := arrow_pos - d * 8.0 * s
	_arrow.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(GATE_COL.lerp(Color.WHITE, 0.3), 0.95))
	_arrow.draw_string(ThemeDB.fallback_font, arrow_pos - d * 34.0 * s - Vector2(40.0 * s, -6.0 * s), "GATE %d" % (next_i + 1), HORIZONTAL_ALIGNMENT_CENTER, 80.0 * s, int(15.0 * s), Color(1, 1, 1, 0.95))


func _tick_track(v: Vehicle, delta: float) -> void:
	var gates: Array[float] = D.TRACK_GATES
	var vp := D.local(v.global_position)
	if _lap_started:
		lap_t += delta
	var g := D.track_point(gates[next_i % 4])
	_marker_at(D.world(g, 4.0), D.TRACK_W * 0.6, Vector3(1.0, 0.0, 0.0) if next_i % 2 == 0 else Vector3(0.0, 0.0, 1.0))
	if vp.distance_to(g) < D.TRACK_W * 0.5 + 5.0:
		if next_i % 4 == 0:
			if _lap_started and next_i >= 4:
				laps += 1
				last_lap = lap_t
				best_lap = minf(best_lap, lap_t)
				Game.say("LAP %d  %.2f S%s" % [laps, lap_t, "  BEST" if lap_t <= best_lap else ""], 1.6)
			_lap_started = true
			lap_t = 0.0
		next_i += 1
		if next_i >= 8:
			next_i = 4


# the jumps on the track: the car rides up the ramp and flies JUMP_DIST (the body keeps rolling on the ground under it, the model goes up: the same lift as the stunt ramps)
func _tick_jumps(delta: float) -> void:
	if _air_car != null:
		if not is_instance_valid(_air_car) or _air_car.dead or not _air_car.active:
			_air_car = null
			return
		_air_t += delta
		var k := clampf(_air_t / _air_T, 0.0, 1.0)
		_set_lift(_air_car, D.RAMP_H + 4.0 * D.JUMP_APEX * k * (1.0 - k) - D.RAMP_H * k)
		if k >= 1.0:
			_set_lift(_air_car, 0.0)
			FX.shake(0.25)
			Sfx.crash_at(_air_car.global_position, 0.25)
			_air_car = null
		return
	var car := run_vehicle if run == &"track" else null
	if car == null or not is_instance_valid(car):
		if _lifted != null and is_instance_valid(_lifted):
			_set_lift(_lifted, 0.0)
		_lifted = null
		return
	var q := D.local(car.global_position)
	var on_any := false
	for u: float in D.TRACK_JUMPS:
		var p0 := D.track_point(u)
		var dir := (D.track_point(u + 0.004) - p0).normalized()
		var lo := q - p0
		var along := lo.dot(dir)
		var across := absf(lo.dot(Vector2(-dir.y, dir.x)))
		if along < 0.0 or along > D.RAMP_LEN or across > D.RAMP_W * 0.5 + 0.6:
			continue
		on_any = true
		_set_lift(car, D.RAMP_H * along / D.RAMP_LEN)
		_lifted = car
		var fw := Vector2(car.forward().x, car.forward().z)
		if along >= D.RAMP_LEN - 1.4 and car.speed >= D.JUMP_MIN_SPEED and fw.dot(dir) > 0.6:
			_air_car = car
			_air_t = 0.0
			_air_T = clampf(D.JUMP_DIST / maxf(car.speed, 1.0), 0.8, 2.0)
			jumps += 1
			Game.say("JUMP  %d" % jumps, 0.8)
		break
	if not on_any and _lifted != null:
		if is_instance_valid(_lifted):
			_set_lift(_lifted, 0.0)
		_lifted = null


func _set_lift(car: Vehicle, h: float) -> void:
	if car == null or not is_instance_valid(car) or car.visual == null or car.visual.model == null:
		return
	car.visual.model.position.y = h + (car.bob if car.cls == &"hover" else 0.0)


func _marker_at(c: Vector3, r: float, dir: Vector3) -> void:
	if _marker == null:
		return
	_marker.visible = true
	_marker.global_position = c
	var f := Vector3(dir.x, 0.0, dir.z).normalized()
	if f.length_squared() < 0.5:
		f = Vector3.FORWARD
	_marker.global_basis = Basis.looking_at(f, Vector3.UP).scaled(Vector3(r, r, r))


func _marker_hide() -> void:
	if _marker != null:
		_marker.visible = false


# --- the spawn yard ------------------------------------------------------------------------------------------------------------------

const SPAWN_TABS: Array[String] = ["VEHICLES", "AIRCRAFT", "ENEMIES", "ANIMALS"]


func spawn_list(tab: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match tab:
		0, 1:
			for g: Dictionary in DemoMode.vehicle_groups(tab == 1):
				for k: StringName in g["kinds"]:
					out.append({"id": k, "label": VehicleSpecs.name_of(k), "kind": &"vehicle"})
		2:
			for t: Variant in EnemyTypes.TYPES:
				out.append({"id": t, "label": String(t).to_upper().replace("_", " ") + (" (BOSS)" if bool((EnemyTypes.TYPES[t] as Dictionary).get("boss", false)) else ""), "kind": &"enemy"})
		3:
			for a: Variant in AnimalSpecies.TABLE:
				out.append({"id": a, "label": String((AnimalSpecies.TABLE[a] as Dictionary)["name"]), "kind": &"animal"})
	return out


func spawn_one(kind: StringName, id: StringName) -> String:
	spawns += 1
	match kind:
		&"vehicle":
			return _spawn_vehicle(id)
		&"enemy":
			var mgr := Game.enemies as EnemyManager
			if mgr == null:
				return ""
			if mgr.alive_count() >= mgr.cap():
				for e: Drone in mgr.list:
					if is_instance_valid(e):
						mgr.release(e)
						break
			var l := D.SPAWN_YARD + Vector2(randf_range(-20.0, 20.0), 14.0)
			var dr := mgr.spawn(id, D.world(l, 0.6), false)
			if dr == null:
				return ""
			spawned_enemies.append(dr)
			return "SPAWNED  %s" % String(id).to_upper()
		&"animal":
			var city := Game.world as City
			var ww: WildlifeWorld = city.wildlife as WildlifeWorld if city != null else null
			if ww == null:
				return ""
			var spec := AnimalSpecies.data(id)
			var at := D.world(D.SPAWN_YARD + Vector2(randf_range(-18.0, 18.0), 6.0))
			if StringName(spec.get("cls", &"")) == AnimalSpecies.WATER:
				at = Vector3(D.CENTRE.x, TerrainHeight.SEA_LEVEL, D.CENTRE.y - D.HZ - 90.0)
			var n := ww.spawn_group(id, at, 1)
			spawned_animals += n
			return "SPAWNED  %s" % String(spec.get("name", id)) if n > 0 else "NO ROOM FOR %s" % String(spec.get("name", id))
	return ""


func _spawn_vehicle(kind: StringName) -> String:
	var vm := Game.vehicles as VehicleManager
	if vm == null or not VehicleSpecs.SPECS.has(kind):
		return ""
	var live: Array[Vehicle] = []
	for v in spawned_vehicles:
		if is_instance_valid(v) and v.active:
			live.append(v)
	spawned_vehicles = live
	if spawned_vehicles.size() >= 4:                                 # four in the yard at most: the oldest goes
		var old := spawned_vehicles.pop_front() as Vehicle
		old.remove_meta(&"hold")
		if (Game.player as Player).vehicle != old:
			vm._release(old)
	vm._count_fixed()
	var cls := String(VehicleSpecs.SPECS[kind].get("cls", "car"))
	var slot := spawned_vehicles.size()
	var l := D.SPAWN_YARD + Vector2(-24.0 + 16.0 * float(slot), -6.0)
	var heading := PI
	if cls == "plane":
		l = D.STRIP_C + Vector2(-D.STRIP_LEN * 0.5 + 120.0 + 70.0 * float(slot), 0.0)
		heading = -PI * 0.5
	elif cls == "heli":
		l = D.HELI_PAD
	elif cls == "boat" or cls == "jetski":
		var at0 := Vector3(D.CENTRE.x - 60.0 + 25.0 * float(slot), TerrainHeight.SEA_LEVEL, D.CENTRE.y - D.HZ - 70.0)
		return _place(vm, kind, at0, heading)
	return _place(vm, kind, D.world(l), heading)


func _place(vm: VehicleManager, kind: StringName, at: Vector3, heading: float) -> String:
	for v: Vehicle in vm.list.duplicate():
		if is_instance_valid(v) and v.active and _flat(v.global_position, at) < 8.0 and v != (Game.player as Player).vehicle:
			v.remove_meta(&"hold")
			vm._release(v)
			spawned_vehicles.erase(v)
	vm._count_fixed()
	vm._fixed_n += 1
	var nv := vm.spawn_parked(kind, at, heading)
	if nv == null:
		vm._count_fixed()
		return ""
	nv.set_meta(&"called", true)
	nv.set_meta(&"hold", true)
	nv.set_meta(&"spawned", true)
	nv.set_meta(&"testarea", true)
	vm._count_fixed()
	nv.update_lod(0.0)
	spawned_vehicles.append(nv)
	return "SPAWNED  %s" % VehicleSpecs.name_of(kind)


func _clear_yard() -> String:
	var vm := Game.vehicles as VehicleManager
	var n := 0
	if vm != null:
		for v in spawned_vehicles:
			if is_instance_valid(v) and v.active and (Game.player as Player).vehicle != v:
				v.remove_meta(&"hold")
				vm._release(v)
				n += 1
		vm._count_fixed()
	spawned_vehicles.clear()
	var mgr := Game.enemies as EnemyManager
	if mgr != null:
		for e in spawned_enemies:
			if is_instance_valid(e) and e is Drone:
				mgr.release(e as Drone)
				n += 1
	spawned_enemies.clear()
	return "YARD CLEARED  %d" % n


# --- the panels -----------------------------------------------------------------------------------------------------------------------

func open_panel(id: StringName) -> void:
	if station != id:
		page = 0
	station = id
	_rebuild_panel()


func _close_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	_info = null
	buttons.clear()
	station = &""


## LEAVE on a panel: it closes and stays closed until the hero steps out of the ring.
func leave_panel() -> void:
	_quiet = station
	_close_panel()


func _items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match station:
		&"hub":
			for id: StringName in D.STATIONS:
				if id != &"hub":
					out.append({"id": "go_" + String(id), "label": "GO: " + String(D.TITLES[id]), "fn": go_station.bind(id)})
			out.append({"id": "heal", "label": "HEAL AND AMMO", "fn": _heal})
			out.append({"id": "leave_grounds", "label": "LEAVE THE GROUNDS", "fn": func() -> String: return "BYE" if leave() else ""})
		&"range":
			out.append({"id": "range_start", "label": "START  (RESET)", "fn": _range_start})
			out.append({"id": "ammo", "label": "FILL AMMO", "fn": TestMode.fill_ammo})
			out.append({"id": "god", "label": "GOD MODE " + ("ON" if TestMode.god else "OFF"), "fn": _toggle_god})
		&"blast":
			var ids := blast_ids()
			for i in range(page * PAGE, mini(ids.size(), (page + 1) * PAGE)):
				var bid: StringName = ids[i]
				out.append({"id": "blast_" + String(bid), "label": String(BlastTable.entry(bid)["name"]), "fn": set_off.bind(bid)})
		&"track":
			for k: StringName in TRACK_KINDS:
				if VehicleSpecs.SPECS.has(k):
					out.append({"id": "track_" + String(k), "label": "LAP IN A " + VehicleSpecs.name_of(k), "fn": start_run.bind(k, &"track")})
		&"tank":
			for k: StringName in [&"tank", &"ltank", &"apc"]:
				if VehicleSpecs.SPECS.has(k):
					out.append({"id": "tank_" + String(k), "label": "DRIVE A " + VehicleSpecs.name_of(k), "fn": start_run.bind(k, &"tank")})
		&"air":
			for k: StringName in [&"heli", &"gunship"]:
				if VehicleSpecs.SPECS.has(k):
					out.append({"id": "heli_" + String(k), "label": "RINGS: " + VehicleSpecs.name_of(k), "fn": start_run.bind(k, &"heli")})
			for k: StringName in [&"plane", &"jet"]:
				if VehicleSpecs.SPECS.has(k):
					out.append({"id": "plane_" + String(k), "label": "RINGS: " + VehicleSpecs.name_of(k), "fn": start_run.bind(k, &"plane")})
		&"snake":
			out.append({"id": "snake_start", "label": "START THE COURSE", "fn": start_run.bind(&"", &"snake")})
		&"spawn":
			for t in SPAWN_TABS.size():
				out.append({"id": "tab_%d" % t, "label": ("> " if t == spawn_tab else "") + SPAWN_TABS[t], "fn": _set_tab.bind(t), "tab": true})
			var list := spawn_list(spawn_tab)
			var pg := _page_n()
			for i in range(page * pg, mini(list.size(), (page + 1) * pg)):
				var it: Dictionary = list[i]
				out.append({"id": "spawn_" + String(it["id"]), "label": String(it["label"]), "fn": spawn_one.bind(it["kind"], it["id"])})
			out.append({"id": "clear_yard", "label": "CLEAR YARD", "fn": _clear_yard})
	return out


func page_count() -> int:
	var n := 0
	match station:
		&"blast":
			n = blast_ids().size()
		&"spawn":
			n = spawn_list(spawn_tab).size()
		_:
			return 1
	return maxi(1, ceili(float(n) / float(_page_n())))


## Buttons per page: the spawn yard's tab row takes a row of the grid (w131-critic: with 44 px buttons its 8 a page ran off a 390 px tall phone).
func _page_n() -> int:
	return PAGE - 2 if station == &"spawn" and not CRITIC_OLD else PAGE


func _set_tab(t: int) -> String:
	spawn_tab = t
	page = 0
	_rebuild_panel.call_deferred()
	return SPAWN_TABS[t]


func go_station(id: StringName) -> String:
	_end_run(false)
	_close_panel()
	_quiet = &""
	_put_hero(D.kiosk(id) + D.kiosk_front(id) * 2.6, D.kiosk_yaw(id) + (PI if id == &"blast" and not CRITIC_OLD else 0.0))     # w131-critic: at the blast pad he faces the pad
	return String(D.TITLES[id])


func _toggle_god() -> String:
	TestMode.toggle(&"god")
	_rebuild_panel.call_deferred()
	return "GOD MODE " + ("ON" if TestMode.god else "OFF")


func _heal() -> String:
	var p := Game.player as Player
	if p == null:
		return ""
	p.hp = p.max_hp
	p.energy = p.max_energy
	TestMode.fill_ammo()
	return "HEALED  AMMO FULL"


func _s() -> float:
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	return clampf(vp.y / 720.0, 0.75, 2.2)


func _rebuild_panel() -> void:
	if station == &"":
		return
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	buttons.clear()
	var s := _s()
	var vp := get_viewport().get_visible_rect().size
	var h := maxf(TOUCH_H, 60.0 * s)                                # w131-critic: 44 px at 844x390 (64 was 34.7 px, tabs 31 px)
	var panel := PanelContainer.new()
	panel.name = "TestAreaPanel"
	_panel = panel
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_right = -16.0 * s - UiUtil.insets(vp).x
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	if not CRITIC_OLD:                                              # w131-critic: under the top-right row (weapon, MORE, PAUSE): the panel and its touch shield lay over them, PAUSE was dead at a kiosk
		panel.anchor_top = 0.0
		panel.anchor_bottom = 0.0
		panel.offset_top = top_free(vp)
		panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.add_theme_stylebox_override(&"panel", _box(Color(0.02, 0.05, 0.08, 0.94), Color(0.3, 0.94, 1.0, 0.9), s))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_to_group(&"touch_shield")                         # a finger between the buttons is the panel's (TouchButtons), not the FIRE button under it
	_layer.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", int(8.0 * s))
	panel.add_child(col)
	var title := Label.new()
	title.text = String(D.TITLES.get(station, "TEST GROUNDS"))
	title.add_theme_font_size_override(&"font_size", int(26.0 * s))
	title.add_theme_color_override(&"font_color", Color(0.3, 0.94, 1.0))
	col.add_child(title)
	_info = Label.new()
	_info.add_theme_font_size_override(&"font_size", int(17.0 * s))
	_info.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.88))
	_info.custom_minimum_size = Vector2(minf(560.0 * s, vp.x * 0.5), 0.0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_info)
	var items := _items()
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", int(6.0 * s))
	var grid := GridContainer.new()
	grid.columns = 2 if CRITIC_OLD else 3                           # w131-critic: three narrower columns, so the panel fits under the top row
	grid.add_theme_constant_override(&"h_separation", int(8.0 * s))
	grid.add_theme_constant_override(&"v_separation", int(8.0 * s))
	var bw := minf(276.0 * s, vp.x * 0.245) if CRITIC_OLD else minf(236.0 * s, vp.x * 0.16)
	for it in items:
		if it.get("tab", false):
			var tb := _button(String(it["label"]), Vector2(bw * 0.49, h * 0.9) if CRITIC_OLD else Vector2(bw * 0.6, h), s, Color(1.0, 0.85, 0.3))
			tb.pressed.connect(_do.bind(it["fn"]))
			tabs.add_child(tb)
			buttons[it["id"]] = tb
			continue
		var b := _button(String(it["label"]), Vector2(bw, h), s, Color(0.3, 0.94, 1.0))
		b.pressed.connect(_do.bind(it["fn"]))
		grid.add_child(b)
		buttons[it["id"]] = b
	if tabs.get_child_count() > 0:
		col.add_child(tabs)
		if not CRITIC_OLD:                                          # w131-critic: the tabs share the title's row (one row less: the spawn yard fits under the top HUD row)
			col.remove_child(title)
			title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tabs.add_child(title)
			tabs.move_child(title, 0)
			col.move_child(tabs, 0)
	col.add_child(grid)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override(&"separation", int(8.0 * s))
	var half := Vector2(bw * 0.5 - 4.0 * s, h)
	if page_count() > 1:
		var pv := _button("< PREV", half, s, Color(1, 1, 1))
		pv.pressed.connect(_turn.bind(-1))
		nav.add_child(pv)
		buttons["prev"] = pv
		var nx := _button("NEXT >", half, s, Color(1, 1, 1))
		nx.pressed.connect(_turn.bind(1))
		nav.add_child(nx)
		buttons["next"] = nx
	if station != &"hub":
		var hb := _button("HUB", half, s, Color(0.3, 0.94, 1.0))
		hb.pressed.connect(func() -> void: status = go_station(&"hub"))
		nav.add_child(hb)
		buttons["hub"] = hb
	var lv := _button("LEAVE", half, s, Color(1.0, 0.72, 0.25))
	lv.pressed.connect(leave_panel)
	nav.add_child(lv)
	buttons["leave"] = lv
	col.add_child(nav)
	_refresh_text()


## w131-critic: the first canvas y under the touch HUD's top-right row (PAUSE and the buttons beside it), where a panel may start.
static func top_free(vp: Vector2) -> float:
	var s := UiUtil.ui_scale(vp)
	return TouchControls.pause_at(vp).y + TouchControls.PAUSE_R * s * 1.3 + 6.0 * s


## w131-critic: the panel and the run strip show only in play (no map, no photo): on layer 72 they were drawn over the pause menu (layer 10) and the map, and a finger on a
## pause card under them pressed a station button.
func _sync_layer() -> void:
	if _layer == null or CRITIC_OLD:
		return
	var want := Game.state == &"play" and not MapScreen.up
	if _layer.visible != want:
		_layer.visible = want


func _do(fn: Callable) -> void:
	var r: Variant = fn.call()
	status = str(r) if r != null else ""
	_refresh_text()                                                 # the strip of a run that just started is there at once


func _turn(d: int) -> void:
	page = posmod(page + d, page_count())
	_rebuild_panel.call_deferred()


func _button(text: String, size: Vector2, s: float, tint: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_font_size_override(&"font_size", int(19.0 * s))
	for stn: StringName in [&"normal", &"hover", &"pressed"]:
		var sb := _box(Color(0.05, 0.12, 0.17, 0.95) if stn == &"normal" else Color(tint.r * 0.35, tint.g * 0.35, tint.b * 0.35, 0.98), tint, s * 0.8)
		b.add_theme_stylebox_override(stn, sb)
	return b


static func _box(bg: Color, edge: Color, s: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(maxi(int(2.0 * s), 2))
	sb.set_content_margin_all(10.0 * s)
	sb.corner_radius_top_left = int(8.0 * s)
	sb.corner_radius_bottom_right = int(8.0 * s)
	return sb


## The text of the open panel and of the run strip.
func panel_text() -> String:
	match station:
		&"hub":
			return "GO TO A STATION, OR WALK: EVERY KIOSK HAS A RING. LEAVE THE GROUNDS TAKES YOU BACK.\n" + status
		&"range":
			return "TARGETS AT 10 25 50 100 200 M AND TWO MOVING ONES. START, THEN FIRE: HITS, DAMAGE, CRITS AND DPS SHOW ON THE TARGETS AND AT THE TOP.\n" + status
		&"blast":
			return "%d BLASTS  PAGE %d / %d\n%s" % [blast_ids().size(), page + 1, page_count(), blast_readout(last_blast)]
		&"track":
			return "A %.0f M OVAL, TWO JUMPS. LAP TIMES AND THE BEST LAP SHOW AT THE TOP.%s" % [D.track_length(), ("\nBEST LAP %.2f S" % best_lap) if best_lap < INF else ""]
		&"tank":
			return "SIX FLAGS IN ORDER OVER THE MOUNDS, THREE HULKS TO SHOOT."
		&"air":
			return "HELICOPTERS: 10 LOW RINGS ROUND THE ISLAND. PLANES: 10 HIGH RINGS OVER THE SEA. THEN LAND ON THE STRIP OR THE PAD.\n" + touchdown
		&"snake":
			return "SIX GATES BETWEEN THE PYLONS: SWING, ZIP OR FLY THROUGH THEM IN ORDER."
		&"spawn":
			return "%s  PAGE %d / %d  (%d SPAWNED)\n%s" % [SPAWN_TABS[spawn_tab], page + 1, page_count(), spawns, status]
	return status


func run_text() -> String:
	match run:
		&"range":
			var p := Game.player as Player
			var shots := (p.weapon.shots_fired - range_shots0) if p != null else 0
			return "RANGE  %s\nHITS %d  CRITS %d  DMG %d  DPS %d (LIVE %d)  SHOTS %d  ACC %d%%" % [WeaponDefs.title(p.weapon.current) if p != null else "", range_hits, range_crits, int(range_dmg), int(dps()), int(dps_live()), shots, int(100.0 * float(range_hits) / float(maxi(range_pellets, 1)))]
		&"track":
			return "TRACK  LAP %d   %.1f S\nLAST %s   BEST %s   JUMPS %d" % [laps + 1, lap_t, ("%.2f" % last_lap) if last_lap > 0.0 else "-", ("%.2f" % best_lap) if best_lap < INF else "-", jumps]
		&"tank":
			return "TANK COURSE   %.1f S\nFLAGS %d / %d   HULK HITS %d" % [run_t, next_i, D.TANK_FLAGS.size(), hulk_hits]
		&"heli", &"plane":
			if done_t >= 0.0:
				return "AIR COURSE  DONE %.1f S  BEST %.1f S\n%s" % [done_t, float(best_course.get(run, done_t)), touchdown if landed else "NOW LAND ON THE STRIP OR THE PAD"]
			return "AIR COURSE   RINGS %d / %d   %.1f S\n%s" % [next_i, 10, run_t, touchdown if landed else "THEN LAND ON THE STRIP OR THE PAD"]
		&"snake":
			if done_t >= 0.0:
				if gates_on:
					return "SNAKE COURSE  DONE %.1f S  %s  PAR %.0f S\nBEST %.1f S  ALL %d GATES  TAP END" % [done_t, medal_for(done_t), SNAKE_PAR, float(best_course.get(run, done_t)), D.snake_gates().size()]
				return "SNAKE COURSE  DONE %.1f S  BEST %.1f S\nALL %d GATES  TAP END" % [done_t, float(best_course.get(run, done_t)), D.snake_gates().size()]
			if gates_on:
				return "SNAKE COURSE   %.1f S   PAR %.0f S\nGATES %d / %d" % [run_t, SNAKE_PAR, next_i, D.snake_gates().size()]
			return "SNAKE COURSE   %.1f S\nGATES %d / %d" % [run_t, next_i, D.snake_gates().size()]
	return ""


func _refresh_text() -> void:
	if _info != null and is_instance_valid(_info):
		_info.text = panel_text()
	var want := run != &""
	if want and (_strip == null or not is_instance_valid(_strip)):
		_build_strip()
	elif not want and _strip != null and is_instance_valid(_strip):
		_strip.queue_free()
		_strip = null
		_end_btn = null
	if _strip_label != null and is_instance_valid(_strip_label):
		_strip_label.text = run_text()


func _build_strip() -> void:
	var s := _s()
	_strip = PanelContainer.new()
	_strip.name = "TestAreaRun"
	_strip.anchor_left = 0.5                                          # bottom centre: between the stick and the action buttons, under the hero's feet (the top holds the compass and the objective)
	_strip.anchor_right = 0.5
	_strip.anchor_top = 1.0
	_strip.anchor_bottom = 1.0
	_strip.offset_bottom = -10.0 * s - UiUtil.insets_v(get_viewport().get_visible_rect().size).y
	if not CRITIC_OLD and (run == &"heli" or run == &"plane"):
		_strip.offset_bottom -= 175.0 * s                           # w131-critic: in the air the bottom centre holds DOWN and the flight plate: END sat on DOWN's hit area
	_strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_strip.add_theme_stylebox_override(&"panel", _box(Color(0.02, 0.05, 0.08, 0.85), Color(1.0, 0.72, 0.25, 0.9), s * 0.8))
	_strip.add_to_group(&"touch_shield")
	_layer.add_child(_strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", int(12.0 * s))
	_strip.add_child(row)
	_strip_label = Label.new()
	_strip_label.add_theme_font_size_override(&"font_size", int(17.0 * s))
	_strip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_strip_label)
	_end_btn = _button("END", Vector2(maxf(110.0 * s, TOUCH_H * 1.4), maxf(TOUCH_H, 56.0 * s)), s, Color(1.0, 0.72, 0.25))      # w131-critic: 44 px or more (was 34.7 px)
	_end_btn.pressed.connect(end_run)
	row.add_child(_end_btn)


func end_button() -> Button:
	return _end_btn if _end_btn != null and is_instance_valid(_end_btn) else null
