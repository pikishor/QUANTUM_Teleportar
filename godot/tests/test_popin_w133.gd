extends RefCounted
## w133-popin (OWNER ROUND 8: "whenever I am roaming I see things popping up"). The real main scene at 844x390, Game.force_touch, reward cards on (CrateReveal._quiet = 0),
## LOW tier; the hero roams by REAL fingers only (InputEventScreenTouch / InputEventScreenDrag through Input.parse_input_event, tests/w116_fingers.gd): FLY chip, JUMP
## to climb, the stick forward. tests/popin_lib.gd counts every object of the world that appears, vanishes or swaps its mesh ON SCREEN (inside the view, within its
## visible range, not behind fog or something solid, at least 3 px on a 540 px screen) while roaming:
##   1. low flight over the city roofs (roof parapets, the walk-in towers' roofs, the facade lifts)
##   2. low flight out over the country past IRON HOLLOW (the town's near / far hand-over, terrain levels, rails, sites, wildlife)
## and checks the pops per minute against POPS_PER_MIN. Cars, aircraft and people are w133-identity's (their model swaps) and not counted here.
##   3. the terrain GEOMORPH: on a steep chunk a LOD0 chunk drawn at the distance where it is swapped for LOD1 has LOD1's very surface, and a LOD1 chunk where the
##      far tiles take over has the far tile's surface (a hand above it): the swaps cannot show.
## W133P_OLD=1 gives the old code (all three fail).
##   tools/test.sh tests/test_popin_w133.gd

const TIMEOUT_SECONDS := 140
const L := preload("res://tests/popin_lib.gd")
const F := preload("res://tests/w116_fingers.gd")
const POPS_PER_MIN := 6.0
## Families owned by other work (vehicle and people identity, w133-identity) or that are gameplay markers.
const NOT_MINE: Array[String] = ["vehicle", "car", "traffic", "crowd", "citizen", "npc", "people", "operative", "drone", "enemy", "hijack", "hunter", "pilot", "air_traffic", "boat"]

var host: Node
var tree: SceneTree
var fg
var lib
var p: Player


func _f(n: int) -> void:
	for i in n:
		await tree.physics_frame


func run(h: Node) -> void:
	TouchControls.all_forced = true                                  # w150: this test presses buttons of the wave 149 set (OPTIONS > CONTROLS > BUTTONS: ALL); the SIMPLE set has test_w150_moves and test_w150_touch_audit
	host = h
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await _f(10)
	var old_size := tree.root.size
	tree.root.size = Vector2i(844, 390)
	Game.set_quality(0)
	Game.state = &"play"
	CrateReveal._quiet = 0                                  # as on a phone: reward cards are allowed
	p = Game.player as Player
	(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	TestMode.set_weather("CLEAR")
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(12.0)
	WeaponDefs.hero_mode = true                             # set-up: the snake flight is open (HERO MODE)
	fg = F.new(host)
	if fg.tc != null:
		fg.tc.controls_on = true
	lib = L.new(tree.root)
	_geomorph()
	var city_pm: float = await _fly("city roofs", Vector3(CityLayout.road_center(12), 0.0, 600.0), 0.0, 25.0, 14.0)
	var land_pm: float = await _fly("country past IRON HOLLOW", Vector3(1000.0, 0.0, -470.0), -PI * 0.5, 30.0, 22.0)
	TestLib.check(city_pm <= POPS_PER_MIN, "[old fails] flying low over the city roofs, at most %.0f pops a minute in view (%.1f)" % [POPS_PER_MIN, city_pm])
	TestLib.check(land_pm <= POPS_PER_MIN, "[old fails] flying low over the country and a town, at most %.0f pops a minute in view (%.1f)" % [POPS_PER_MIN, land_pm])
	fg.up_all()
	WeaponDefs.hero_mode = false
	CrateReveal._quiet = -1
	tree.root.size = old_size
	Game.state = &"menu"
	main.queue_free()
	await _f(3)


## Fly by finger from `at` facing `yaw` at `alt` m over the ground for `secs` s; returns the world pops a minute on screen.
func _fly(tag: String, at: Vector3, yaw: float, alt: float, secs: float) -> float:
	at.y = TerrainHeight.height_at(at.x, at.z) + 1.0
	for i in 4:
		p.teleport_to(at)
		p.velocity = Vector3.ZERO
		await _f(8)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.1)
	await _f(60)
	var fly_ok := false
	for k in 3:
		fg.press(1, &"jump")
		for i in 40:
			await _f(1)
			if fg.button(&"fly") != Vector2.INF:
				break
		fg.up(1)
		fly_ok = fg.press(2, &"fly")
		if fly_ok:
			break
		await _f(40)
	await _f(6)
	fg.up(2)
	TestLib.check(fly_ok, "%s: a finger on FLY takes off" % tag)
	# climb to the height first (pops counted only once cruising)
	fg.press(1, &"jump")
	fg.stick(Vector2(0.0, -1.0))
	for i in 600:
		await _f(1)
		p.snake.energy = SnakePower.max_energy()
		if p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z) >= alt:
			break
	lib.events.clear()
	lib.state.clear()
	lib.scans = 0
	var t := 0.0
	var k := 0
	var start := p.global_position
	while t < secs:
		p.snake.energy = SnakePower.max_energy()
		var hh := p.global_position.y - TerrainHeight.height_at(p.global_position.x, p.global_position.z)
		if hh < alt and not fg.held.has(1):
			fg.press(1, &"jump")
		elif hh >= alt and fg.held.has(1):
			fg.up(1)
		fg.stick(Vector2(0.0, -1.0))
		await _f(1)
		t += 1.0 / float(Engine.physics_ticks_per_second)
		k += 1
		if k % 3 == 0:
			lib.scan(t)
	fg.up(1)
	fg.stick(Vector2.ZERO)
	var mine := 0
	for e in lib.events:
		var other := false
		for c in NOT_MINE:
			if String(e["cat"]).contains(c):
				other = true
		if not other:
			mine += 1
			print("  POP ", L.fmt(e))
	var dist := Vector2(start.x, start.z).distance_to(Vector2(p.global_position.x, p.global_position.z))
	TestLib.check(dist > secs * 20.0, "%s: the fingers flew the hero on (%.0f m in %.0f s)" % [tag, dist, secs])
	print("%s: %d world pops in %.0f s over %.0f m (%s)" % [tag, mine, secs, dist, str(lib.by_cat())])
	return float(mine) * 60.0 / secs


## 3. The geomorph: a steep chunk's LOD0 surface at its swap distance equals LOD1's, LOD1's at the far tiles' hand-over equals the far tile's (+ the 0.25 m lift).
func _geomorph() -> void:
	var tw := tree.root.find_child("Terrain", true, false) as TerrainWorld
	TestLib.check(tw != null, "the terrain is in the scene")
	if tw == null:
		return
	# the steepest of a few chunks out in the hills
	var best := Rect2()
	var spread := -1.0
	for ci in range(2, 34, 3):
		for cj in range(2, 34, 5):
			var box := tw._chunk_box(ci, cj)
			if TerrainWorld._inside_plateau(box):
				continue
			var lo := 1.0e9
			var hi := -1.0e9
			for s in 5:
				for u in 5:
					var y := TerrainHeight.height_at(box.position.x + s * 60.0 + 5.0, box.position.y + u * 60.0 + 5.0)
					lo = minf(lo, y)
					hi = maxf(hi, y)
			if hi - lo > spread:
				spread = hi - lo
				best = box
	var q0 := tw.quality
	for tier in [0, 1]:                                  # LOW (the bands meet: both levels show the far shape at 250 m) and MED (LOD0 shows LOD1 at 250 m)
		tw.quality = tier
		var band: Vector4 = tw.morph_band()
		var sink := TerrainWorld.FAR_SINK - 0.25
		var d0 := TerrainMesher.build(best.position.x, best.position.y, TerrainWorld.CHUNK, TerrainWorld.LOD0_CELLS, 0.0, 0.0, false, TerrainWorld.morph_steps(0))
		var d1 := TerrainMesher.build(best.position.x, best.position.y, TerrainWorld.CHUNK, TerrainWorld.LOD1_CELLS, 0.0, 0.0, false, TerrainWorld.morph_steps(1))
		var fo := TerrainWorld._far_origin()
		var ti := int(floor((best.position.x + fo) / TerrainWorld.FAR_TILE))
		var tj := int(floor((best.position.y + fo) / TerrainWorld.FAR_TILE))
		var dfar := TerrainMesher.build(-fo + ti * TerrainWorld.FAR_TILE, -fo + tj * TerrainWorld.FAR_TILE, TerrainWorld.FAR_TILE, TerrainWorld.FAR_CELLS, 0.0, TerrainWorld.FAR_SINK, false)
		# the shader's vertex morph (assets/shaders/terrain.gdshader) at a Chebyshev distance `cd` from the hero
		var shown := func(d: Dictionary, i: int, cd: float) -> float:
			var v: Vector3 = (d["verts"] as PackedVector3Array)[i]
			if not d.has("morph"):
				return v.y
			var m: Vector2 = (d["morph"] as PackedVector2Array)[i]
			var k1 := smoothstep(band.x, band.y, cd)
			var k2 := smoothstep(band.z, band.w, cd)
			return lerpf(lerpf(v.y, m.x, k1), m.y - sink, k2)
		var worst01 := 0.0
		var worst1f := 0.0
		var n := 0
		var v0: PackedVector3Array = d0["verts"]
		var v1: PackedVector3Array = d1["verts"]
		for i in v0.size():
			var x := v0[i].x
			var z := v0[i].z
			var s1 := _surface(d1, x, z, func(k: int) -> float: return shown.call(d1, k, TerrainWorld.CHUNK))
			worst01 = maxf(worst01, absf(float(shown.call(d0, i, TerrainWorld.CHUNK)) - s1))
			n += 1
		var hand := float(tw.r1() - 1) * TerrainWorld.CHUNK
		var lifts := Vector2(1.0e9, -1.0e9)
		for i in v1.size():
			var sf := _surface(dfar, v1[i].x, v1[i].z, func(k: int) -> float: return (dfar["verts"] as PackedVector3Array)[k].y)
			var dy := float(shown.call(d1, i, hand)) - sf
			lifts = Vector2(minf(lifts.x, dy), maxf(lifts.y, dy))
			worst1f = maxf(worst1f, absf(dy - 0.25))
		print("geomorph tier %d: chunk %s (%.0f m of relief), LOD0 vs LOD1 at %.0f m: %.3f m, LOD1 vs far at %.0f m: %.3f m (lift %.2f..%.2f)" % [tier, best.position, spread, TerrainWorld.CHUNK, worst01, hand, worst1f, lifts.x, lifts.y])
		TestLib.check(spread > 20.0 and n > 1000, "a steep chunk to check (%.0f m of relief)" % spread)
		TestLib.check(worst01 < 0.05, "[old fails] a LOD0 chunk shows LOD1's surface where the streamer swaps it (tier %d: %.3f m apart)" % [tier, worst01])
		TestLib.check(worst1f < 0.05, "[old fails] a LOD1 chunk shows the far tile's surface (0.25 m above it) where the far tiles take over (tier %d: %.3f m off)" % [tier, worst1f])
	tw.quality = q0


## Height at (x, z) of the triangle surface of a mesher square (its own index buffer; `h` gives the drawn height of a vertex).
func _surface(d: Dictionary, x: float, z: float, h: Callable) -> float:
	var verts: PackedVector3Array = d["verts"]
	var idx: PackedInt32Array = d["idx"]
	var cell: float = d["cell"]
	var x0 := verts[0].x
	var z0 := verts[0].z
	var cells := int(sqrt(float(idx.size() / 6)))
	var ci := clampi(int(floor((x - x0) / cell)), 0, cells - 1)
	var cj := clampi(int(floor((z - z0) / cell)), 0, cells - 1)
	var t0 := (cj * cells + ci) * 6
	for tri in 2:
		var a := idx[t0 + tri * 3]
		var b := idx[t0 + tri * 3 + 1]
		var c := idx[t0 + tri * 3 + 2]
		var pa := Vector2(verts[a].x, verts[a].z)
		var pb := Vector2(verts[b].x, verts[b].z)
		var pc := Vector2(verts[c].x, verts[c].z)
		var q := Vector2(x, z)
		var den := (pb.y - pc.y) * (pa.x - pc.x) + (pc.x - pb.x) * (pa.y - pc.y)
		var wa := ((pb.y - pc.y) * (q.x - pc.x) + (pc.x - pb.x) * (q.y - pc.y)) / den
		var wb := ((pc.y - pa.y) * (q.x - pc.x) + (pa.x - pc.x) * (q.y - pc.y)) / den
		var wc := 1.0 - wa - wb
		if wa >= -1.0e-4 and wb >= -1.0e-4 and wc >= -1.0e-4:
			return wa * float(h.call(a)) + wb * float(h.call(b)) + wc * float(h.call(c))
	return float(h.call(idx[t0]))
