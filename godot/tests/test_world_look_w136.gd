extends RefCounted
## w136-world (OWNER ROUND 9 item 6: "the whole city and mountains and rivers and several things in map" not up to the mark). The real main scene, phone size 844x390,
## Game.force_touch, reward cards on (CrateReveal._quiet = 0), the map opened and zoomed by REAL fingers (InputEventScreenTouch through Input.parse_input_event: tests/touch_audit_lib.gd).
## Measured on the live world (its real materials, heights, water mesh and building data), on LOW and MED:
##   1. cliffs: the rock texture on every steep face of the real terrain (slope > 0.45) is stretched at most 1.8x (LOW used to project it top-down: 3-10x down a cliff)
##   2. terrain blend: above the snow line the mountains are snow AND rock (between 20 % and 85 % of the high ground under snow, rock ribs on the steep parts), not one white sheet
##   3. rivers: the water mirrors the sky of the hour (its sky colour follows the Environment from noon to dusk), its bank foam is lace (under half of the bank line white,
##      it was a solid kerb), and the water mesh reaches the wet bank everywhere along every river (no dry gap under the water line, no cut edge)
##   4. the city from the air: windows stay readable as floor bands at 150 m and 400 m (the window strip and the wall between differ in glass share by 0.25 or more; they melted
##      into one flat tone), and the facades vary (styles, classes, heights, tints of the buildings within 400 m)
##   4b. roads: no tree crown (3.6 m per unit of scale) reaches over a highway's carriageway (a 3.35x ancient fir hung over PASS ROAD), sampled along every road
##   5. the map: no place name is written twice beside itself (CITY ROOF PAD and WEST HILL PAD were), in the city view and the region view (ZOOM by finger)
## W136W_OLD=1 gives the wave 135 look: checks 1-5 fail (the bank coverage and facade variety are guards that pass on both).
## Run: tools/test.sh tests/test_world_look_w136.gd

const TIMEOUT_SECONDS := 240
const Audit := preload("res://tests/touch_audit_lib.gd")
var a


func run(h: Node) -> void:
	a = Audit.new()
	if not await a.boot(h, "w136"):
		TestLib.check(false, "the main scene booted in phone mode")
		return
	Game.state = &"play"
	if Game.enemies != null:
		(Game.enemies as EnemyManager).clear()
	if Encounters.current != null:
		Encounters.current.enabled = false
	var city := Game.world as City
	TestLib.check(city != null and city.terrain != null and WaterWorld.instance != null, "the world has terrain and water")
	if city == null or city.terrain == null or WaterWorld.instance == null:
		await a.shutdown()
		return
	for tier in [0, 1]:
		Game.set_quality(tier)
		await a.frames(4)
		_terrain(city, tier)
		_city_air(city, tier)
	await _water(city)
	_bank_coverage()
	_tree_crowns()
	_facades(city)
	await _map()
	Game.set_quality(1)
	await a.shutdown()


# --- 1 + 2: terrain ------------------------------------------------------------------------------------------------------------------

func _terrain(city: City, tier: int) -> void:
	var tw := city.terrain
	var mats: Array[ShaderMaterial] = [tw._mat, tw._mat_far]
	var worst := 0.0
	var steep := 0
	var stretch_sum := 0.0
	var high := 0
	var snowy := 0
	var steep_high := 0
	var steep_snowy := 0
	var line := float(tw._mat.get_shader_parameter(&"snow_line"))
	for x in range(-4200, 4201, 40):
		for z in range(-4200, 4201, 40):
			var hh := TerrainHeight.height_at(x, z)
			if hh < 20.0:
				continue
			var e := 2.0
			var n := Vector3(TerrainHeight.height_at(x - e, z) - TerrainHeight.height_at(x + e, z), 2.0 * e, TerrainHeight.height_at(x, z - e) - TerrainHeight.height_at(x, z + e)).normalized()
			var slope := 1.0 - n.y
			if slope > 0.45:
				for m in mats:
					var st := WorldLookW136.rock_stretch(m, n)
					worst = maxf(worst, st)
					stretch_sum += st
				steep += 1
			if hh > line + 60.0:
				high += 1
				var sw := WorldLookW136.snow_weight(tw._mat, Vector3(x, hh, z), slope)
				if sw >= 0.5:
					snowy += 1
				if slope > 0.3:
					steep_high += 1
					if sw >= 0.5:
						steep_snowy += 1
	var mean := stretch_sum / maxf(float(steep * mats.size()), 1.0)
	TestLib.check(steep > 50 and worst <= 1.8, "tier %d: the rock on %d steep faces is stretched at most 1.8x (worst %.2f, mean %.2f)" % [tier, steep, worst, mean])
	var share := float(snowy) / maxf(float(high), 1.0)
	TestLib.check(high > 100 and share >= 0.2 and share <= 0.85, "tier %d: snow AND rock above the snow line: %.0f %% of %d high points under snow (20-85 %%)" % [tier, share * 100.0, high])
	var ss := float(steep_snowy) / maxf(float(steep_high), 1.0)
	TestLib.check(steep_high > 20 and ss <= 0.25, "tier %d: the steep high faces are bare rock (%.0f %% of %d under snow, at most 25 %%)" % [tier, ss * 100.0, steep_high])


# --- 4: the city from the air ----------------------------------------------------------------------------------------------------------

func _city_air(city: City, tier: int) -> void:
	var m: ShaderMaterial = city._building_mat
	var fov := deg_to_rad(70.0)
	var px := 2.0 * tan(fov * 0.5) / 390.0                                  # radians per pixel at the phone's 390 px height
	for dist: float in [150.0, 400.0]:
		var fh := 3.5
		var col_w := 2.1
		var foot := dist * px * 1.4                                         # metres a pixel covers on a facade seen at 45 degrees
		var av := foot / fh
		var au := foot / col_w
		var w0 := Vector2(0.18, 0.22)
		var w1 := Vector2(0.82, 0.80)
		var mid := WorldLookW136.far_cover(m, 5.0 + 0.51, 3.5, av, au, w0, w1, 12.0)
		var gap := WorldLookW136.far_cover(m, 5.0 + 0.01, 3.5, av, au, w0, w1, 12.0)
		TestLib.check(mid - gap >= 0.25, "tier %d, %d m: the window strip and the wall between differ in glass share by %.2f (at least 0.25: floors readable from the air)" % [tier, int(dist), mid - gap])


func _facades(city: City) -> void:
	var p := Game.player.global_position
	var styles := {}
	var classes := {}
	var heights := {}
	var tints := {}
	var n := 0
	for b in city._buildings.buildings:
		if Vector2(b.lot.cx - p.x, b.lot.cz - p.z).length() > 400.0:
			continue
		n += 1
		styles[b.style] = true
		classes[b.cls] = true
		heights[int(b.lot.h)] = true
		tints[Color(b.tint.r, b.tint.g, b.tint.b).to_html(false)] = true
	TestLib.check(n > 40 and styles.size() >= 4 and classes.size() >= 3 and heights.size() >= 4 and tints.size() >= 6, "the facades within 400 m vary: %d buildings, %d styles, %d classes, %d heights, %d tints" % [n, styles.size(), classes.size(), heights.size(), tints.size()])


# --- 3: rivers -----------------------------------------------------------------------------------------------------------------------

func _water(city: City) -> void:
	var m: ShaderMaterial = WaterWorld.instance.inland_mat
	city.day_night.frozen = true
	city.day_night.set_hour(12.0)
	await a.frames(8)
	var noon: Color = _col(m.get_shader_parameter(&"sky_col"))
	city.day_night.set_hour(18.6)
	await a.frames(8)
	var dusk: Color = _col(m.get_shader_parameter(&"sky_col"))
	var env := Game.player.get_viewport().get_camera_3d().get_world_3d().environment
	var fog: Color = env.fog_light_color if env != null else Color.BLACK
	var dn := Vector3(noon.r - dusk.r, noon.g - dusk.g, noon.b - dusk.b).length()
	var warm_d := (dusk.r - dusk.b) - (noon.r - noon.b)
	TestLib.check(dn >= 0.05 and warm_d > 0.0, "the river mirrors the sky of the hour: noon %s, dusk %s (haze %s): apart %.3f, dusk warmer %.3f" % [noon.to_html(false), dusk.to_html(false), fog.to_html(false), dn, warm_d])
	city.day_night.set_hour(12.0)
	# the bank foam: the shader's own rule, sampled along a bank line (bank 0.9 .. 0.99) with its value noise (lace vs a solid line)
	var look := float(m.get_shader_parameter(&"look136")) if m.get_shader_parameter(&"look136") != null else 0.0
	var white := 0
	var tot := 0
	for i in 400:
		var pp := Vector2(i * 1.7, 3.0)
		var t := 0.0
		var n1 := _wnoise(pp * Vector2(0.16, 0.34) - Vector2(t, 0.0))
		var n2 := _wnoise(pp * Vector2(0.55, 1.5) + Vector2(9.0, 9.0))
		for bank in [0.9, 0.95, 0.99]:
			var foam := _ss(0.80, 0.97, bank) * (0.45 + 0.7 * n1)
			if look > 0.5:
				foam = smoothstep(0.6, 0.85, n2 * 0.6 + n1 * 0.5) * _ss(0.9, 0.985, bank) * (1.0 - _ss(0.985, 1.0, bank)) * 0.5
			tot += 1
			if foam > 0.4:
				white += 1
	var wshare := float(white) / float(tot)
	TestLib.check(wshare < 0.5, "the bank foam is lace, not a white kerb: %.0f %% of the bank line is white (under 50 %%)" % [wshare * 100.0])


func _bank_coverage() -> void:
	var mesh := WaterWorld.instance.inland.mesh as ArrayMesh
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var short := 0
	var floating := 0
	var n := 0
	var worst := 0.0
	for path: Dictionary in WaterLayout.paths:
		var pos: PackedVector2Array = path["pos"]
		var surf: PackedFloat32Array = path["surface"]
		var hw: PackedFloat32Array = path["hw"]
		var dir: PackedVector2Array = path["dir"]
		for i in range(2, pos.size() - 2, 2):                                 # MED builds every second path point: these are its cross-sections
			var nrm := Vector2(-dir[i].y, dir[i].x)
			for side: float in [-1.0, 1.0]:
				n += 1
				# where the real water mesh ends on this side (the farthest of its vertices at this surface height near the line)
				var d := 0.0
				var cap := hw[i] * WorldLookW136.BANK_CAP + 2.0
				while d < cap:
					var q: Vector2 = pos[i] + nrm * side * d
					if TerrainHeight.height_at(q.x, q.y) >= surf[i]:
						break
					d += 0.75
				var edge := _edge_at(v, pos[i], nrm * side, surf[i], hw[i] * 3.0)
				if d > edge + 0.5 and d < cap:                                     # (no bank within the cap: the ground falls away beside a fall, not a bank)
					short += 1
					worst = maxf(worst, d - edge)
					if OS.get_environment("W136_DEBUG") == "1":
						var g: Vector2 = pos[i] + nrm * side * (hw[i] * 1.12 + 1.0)
						print("GAP edge %.1f river %s i %d/%d at %s hw %.1f wet %.1f lake %s surf %.1f ground %.1f" % [edge, path["name"], i, pos.size(), str(g), hw[i], d, str(WaterLayout.body_at(g.x, g.y)), surf[i], TerrainHeight.height_at(g.x, g.y)])
	TestLib.check(n > 100 and float(short) / float(n) <= 0.02, "the river water reaches the wet bank: %d of %d bank samples have a dry gap under the water line (worst %.1f m)" % [short, n, worst])


## The farthest distance along `dirn` from `c` at which the real water mesh has a vertex (within 7 m of the line, at the surface height): its edge on that side.
static func _edge_at(v: PackedVector3Array, c: Vector2, dirn: Vector2, surface: float, reach: float) -> float:
	var best := 0.0
	for p3 in v:
		if absf(p3.y - surface) > 0.6:
			continue
		var r := Vector2(p3.x - c.x, p3.z - c.y)
		var along := r.dot(dirn)
		if along <= 0.0 or along > reach:
			continue
		if absf(r.dot(Vector2(-dirn.y, dirn.x))) > 7.0:
			continue
		best = maxf(best, along)
	return best


func _tree_crowns() -> void:
	var seen := {}
	var over := 0
	var near := 0
	var worst := ""
	for r: Dictionary in TerrainRoads.roads():
		if String(r["kind"]) != "highway":
			continue
		var half := float(r["w"]) * 0.5
		var pos: PackedVector2Array = r["pos"]
		for i in range(0, pos.size(), 2):
			var ci := int(floor(pos[i].x / VegScatter.CELL))
			var cj := int(floor(pos[i].y / VegScatter.CELL))
			for di in range(-1, 2):
				for dj in range(-1, 2):
					var key := Vector2i(ci + di, cj + dj)
					if seen.has(key):
						continue
					seen[key] = true
					var arr := VegScatter.cell(VegScatter.T_TREES, key.x, key.y)
					for k in arr.size() / VegScatter.STRIDE:
						var x: float = arr[k * VegScatter.STRIDE]
						var z: float = arr[k * VegScatter.STRIDE + 2]
						var sc: float = arr[k * VegScatter.STRIDE + 4]
						var nr: Array = TerrainRoads.nearest(x, z)
						if int(nr[1]) < 0 or float(nr[0]) > 30.0:
							continue
						near += 1
						var reach := float(nr[0]) - sc * WorldLookW136.CROWN_PER_SCALE
						if reach < half + 0.5:
							over += 1
							if worst == "":
								worst = "scale %.2f at %.0f, %.0f, %.1f m from the centre line" % [sc, x, z, float(nr[0])]
	TestLib.check(near > 200 and over == 0, "no tree crown reaches over a highway: %d of %d roadside trees do (%s)" % [over, near, worst])


static func _hash(p: Vector2) -> float:
	var p3 := Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1031, 1.0), fposmod(p.x * 0.1031, 1.0))
	var dd := p3.dot(Vector3(p3.y, p3.z, p3.x) + Vector3(33.33, 33.33, 33.33))
	p3 += Vector3(dd, dd, dd)
	return fposmod((p3.x + p3.y) * p3.z, 1.0)


## water_inland.gdshader vnoise (Hoskins hash)
static func _wnoise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	return lerpf(lerpf(_hash(i), _hash(i + Vector2(1, 0)), f.x), lerpf(_hash(i + Vector2(0, 1)), _hash(i + Vector2(1, 1)), f.x), f.y)


## A shader colour uniform never set reads null: the shader's default sky (water_inland.gdshader).
static func _col(v: Variant) -> Color:
	return v if v is Color else WorldLookW136.OLD_SKY


static func _ss(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# --- 5: the map ----------------------------------------------------------------------------------------------------------------------

func _dupes(ms: MapScreen) -> Array[String]:
	var out: Array[String] = []
	var log: Array = ms.scan_log.duplicate()
	for i in log.size():
		for j in range(i + 1, log.size()):
			var ti := String(log[i]["text"])
			if ti.length() < 4 or ti != String(log[j]["text"]) or ti.is_valid_int():
				continue
			if (log[i]["rect"] as Rect2).get_center().distance_to((log[j]["rect"] as Rect2).get_center()) < 150.0 * UiUtil.ui_scale(ms._map.size):
				out.append(ti)
	return out


func _map() -> void:
	var ms := a.root.find_child("MapScreen", true, false) as MapScreen
	# the hero by the core so the roof pads are in the first view, every cell charted
	Game.player.global_position = Vector3(14.0, 1.0, 120.0)
	Game.player.velocity = Vector3.ZERO
	await a.frames(4)
	var opened: bool = await a.tap_hud("minimap")
	await a.frames(10)
	TestLib.check(opened and MapScreen.up, "a finger on the minimap opens the map")
	if not MapScreen.up:
		return
	for x in range(-1100, 1101, 120):
		for z in range(-1100, 1101, 120):
			ms.discover(Vector3(x, 0, z), 200.0)
	ms.scan_on = true
	var views := 0
	var region := false
	for step in 6:
		ms._map.queue_redraw()
		await a.frames(4)
		var d := _dupes(ms)
		TestLib.check(ms.scan_log.size() > 3 and d.is_empty(), "map view %d (zoom %.2f%s): no place name written twice beside itself (%d names, twice: %s)" % [step, ms.zoom_f, " region" if ms.zoom_f < 1.0 else "", ms.scan_log.size(), ", ".join(d)])
		views += 1
		region = region or ms.zoom_f < 1.0 or ms.world_mode
		var zb := ms.find_child("Zoom", true, false) as Button
		if zb == null:
			break
		await a.tap(zb.get_global_rect().get_center())
		await a.frames(4)
	ms.scan_on = false
	TestLib.check(views >= 4, "the map was read at %d zoom levels by finger (region view reached: %s)" % [views, str(region)])
	var cls := ms.find_child("Close", true, false) as Button
	await a.tap(cls.get_global_rect().get_center())
	await a.frames(4)
	TestLib.check(not MapScreen.up, "a finger on CLOSE closes the map")
