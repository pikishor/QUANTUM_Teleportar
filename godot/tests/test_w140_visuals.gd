extends RefCounted
## w140-visuals (docs/sprint/score_w139.md, Visuals 4/10: "LOW is soft and flat-lit; the camera still ends up against untextured walls", the same look in every place).
## The real main scene as a phone (Game.force_touch, 844x390).
##  #1 tone curve      the world Environment uses the look's AgX curve (contrast, white, the brightness trim) [old fails: ACES]
##  #2 biome grade     the desert's day haze is warm, the mountains' cold; the mountain and desert exposures sit under the city's (no blown-out snow / sand); the grade
##                     moves the contrast and saturation; by night most of the city palette is back; a new biome eases in over seconds, never a cut [old fails: one haze everywhere]
##  #3 camera biome    ArtDirection.biome_at reads the city plateau and the terrain biomes at real points of the map
##  #4 low wall        a sedan with a LOW wall (not a facade) behind it, across the sight line and the spring arm: the lens keeps its arm and rises over the wall, nothing stands between the lens and the
##                     car, the car is in the picture, the lens is not pressed against the wall [old fails: the sight line runs into the wall's grey side]
##                     (on a sedan the spring arm runs under the sight line, so the wall cuts it too: old, the lens was pulled in to half a metre from the wall's side)
##  #6 LOW relief     LOW terrain (near chunks) gives the ground a luminance bump near the lens, none far away; the LOW mirror of terrain.gdshader reads it from the real material,
##                     and the shader source carries the LOW branch [old fails: LOW ground was flat-lit, no bump at all]
##  #5 car paint      the Cars v2 paint drops its own light floor by day and its clear coat shows a horizon line (car_paint.gdshader) [old fails: clay by day]
## W140V_OLD=1: the wave 139 look and chase lens. Run: tools/test.sh tests/test_w140_visuals.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var walls: Array[Node] = []


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	await L.f(4)
	var city := Game.world as City
	TestLib.check(city != null and city.day_night != null, "the city and its clock are up")
	if city != null and city.day_night != null:
		_tone(city)
		_grade(city)
	_biomes()
	if city != null:
		_relief(city)
	await _low_wall()
	if city != null and city.day_night != null:
		city.day_night.biome_override = &""
		city.day_night.frozen = false
	await L.finish()


# --- #6 --------------------------------------------------------------------------------------------------------------------------

func _relief(city: City) -> void:
	var tw := city.terrain
	TestLib.check(tw != null and tw._mat != null, "[#6] the terrain and its material are up")
	if tw == null or tw._mat == null:
		return
	var m := tw._mat
	TestLib.check(float(m.get_shader_parameter(&"detail")) < 0.5, "[#6] LOW: the terrain runs its LOW branch (detail %s)" % m.get_shader_parameter(&"detail"))
	var near := ArtDirection.relief_strength(m, 10.0)
	var mid := ArtDirection.relief_strength(m, 50.0)
	var far := ArtDirection.relief_strength(m, 150.0)
	TestLib.check(near > 0.08, "[#6] LOW ground under the lens has relief (bump %.3f per unit of luminance at 10 m) [old fails: 0]" % near)
	TestLib.check(mid > 0.0 and mid < near, "[#6] the relief fades with distance (%.3f at 50 m)" % mid)
	TestLib.check(far == 0.0, "[#6] none far away (%.3f at 150 m): far tiles keep the cheap path" % far)
	var src := (m.shader as Shader).code
	TestLib.check(src.contains("relief > 0.5") and src.contains("relief_near"), "[#6] terrain.gdshader carries the LOW relief branch")


# --- #1 --------------------------------------------------------------------------------------------------------------------------

func _tone(city: City) -> void:
	var e := city.day_night.env_owner.get("env") as Environment
	TestLib.check(e.tonemap_mode == Environment.TONE_MAPPER_AGX, "[#1] the world's tone curve is AgX (mode %d) [old fails: ACES]" % e.tonemap_mode)
	TestLib.check(absf(e.tonemap_agx_contrast - ArtDirection.AGX_CONTRAST) < 0.001 and absf(e.tonemap_agx_white - ArtDirection.AGX_WHITE) < 0.001,
		"[#1] AgX contrast %.2f white %.1f" % [e.tonemap_agx_contrast, e.tonemap_agx_white])
	TestLib.check(e.adjustment_brightness > 1.0, "[#1] the brightness trim after the curve keeps the street's mean luma (%.2f)" % e.adjustment_brightness)


# --- #2 --------------------------------------------------------------------------------------------------------------------------

func _look(dn: DayNight, biome: StringName, hour: float) -> Dictionary:
	dn.biome_override = biome
	dn.set_hour(hour)                       # a jump: the grade lands at once
	var e := dn.env_owner.get("env") as Environment
	var sun := dn.env_owner.get("sun") as DirectionalLight3D
	return {"fog": e.fog_light_color, "exp": float(e.get_meta(&"base_exposure", 1.0)), "con": e.adjustment_contrast, "sat": e.adjustment_saturation, "sun": sun.light_color}


func _grade(city: City) -> void:
	var dn := city.day_night
	dn.frozen = true
	var c := _look(dn, &"city", 12.0)
	var d := _look(dn, &"desert", 12.0)
	var m := _look(dn, &"mountain", 12.0)
	var f := _look(dn, &"forest", 12.0)
	var warm := func(col: Color) -> float: return col.r - col.b
	TestLib.check(warm.call(d["fog"]) > warm.call(c["fog"]) + 0.2, "[#2] the desert's day haze is warm: %s vs the city's %s [old fails]" % [(d["fog"] as Color).to_html(false), (c["fog"] as Color).to_html(false)])
	TestLib.check(warm.call(m["fog"]) < warm.call(c["fog"]) - 0.0 and (m["fog"] as Color).b > (c["fog"] as Color).b + 0.05, "[#2] the mountain haze is cold and clear: %s [old fails]" % (m["fog"] as Color).to_html(false))
	TestLib.check((f["fog"] as Color).g > (f["fog"] as Color).b, "[#2] the forest haze leans green: %s [old fails]" % (f["fog"] as Color).to_html(false))
	TestLib.check(float(m["exp"]) < float(c["exp"]) * 0.9 and float(d["exp"]) < float(c["exp"]) * 0.95, "[#2] snow and sand get a lower exposure: mountain %.2f desert %.2f city %.2f [old fails]" % [m["exp"], d["exp"], c["exp"]])
	TestLib.check(float(m["con"]) > float(c["con"]) + 0.03 and float(f["sat"]) > float(c["sat"]) + 0.03, "[#2] the grade moves contrast (mountain %.3f, city %.3f) and saturation (forest %.3f, city %.3f) [old fails]" % [m["con"], c["con"], f["sat"], c["sat"]])
	TestLib.check(warm.call(d["sun"]) > warm.call(c["sun"]) + 0.02, "[#2] the desert sun is warmer (%s vs %s) [old fails]" % [(d["sun"] as Color).to_html(false), (c["sun"] as Color).to_html(false)])
	# the city keeps its own day haze (DayNight.FOG_DAY): the streets look as they did
	var was_old := ArtDirection.old
	ArtDirection.old = true
	var c_old := _look(dn, &"city", 12.0)
	ArtDirection.old = was_old
	TestLib.check((c["fog"] as Color).is_equal_approx(c_old["fog"]) and absf(float(c["exp"]) - float(c_old["exp"])) < 0.001, "[#2] the city's noon haze and exposure are the wave 139 ones (%s / %s)" % [(c["fog"] as Color).to_html(false), (c_old["fog"] as Color).to_html(false)])
	# night: most of the city palette is back everywhere
	var cn := _look(dn, &"city", 0.5)
	var dnn := _look(dn, &"desert", 0.5)
	var day_gap: float = absf(warm.call(d["fog"]) - warm.call(c["fog"]))
	var night_gap: float = absf(warm.call(dnn["fog"]) - warm.call(cn["fog"]))
	TestLib.check(night_gap < day_gap * 0.6, "[#2] by night the desert is close to the city's palette (warmth gap %.3f by night, %.3f by day)" % [night_gap, day_gap])
	# easing on LOW (the clock ticks once a second there): after the camera's biome changes the grade is on its way after a second, there after six,
	# and no single frame moves it far (checker: one 1 s tick used to move it 59 % in one frame, a visible cut)
	_look(dn, &"city", 12.0)
	var e := dn.env_owner.get("env") as Environment
	var c0: Color = e.fog_light_color
	var dfog: Color = d["fog"]
	var full: float = warm.call(dfog) - warm.call(c0)
	dn.biome_override = &"desert"
	dn.tier = 0
	dn._acc = 0.0
	var was_frozen := dn.frozen
	dn.frozen = true
	var prev: float = warm.call(c0)
	var worst_step := 0.0
	var at_1s := 0.0
	var first_move := -1
	for i in 420:
		dn._process_body(1.0 / 60.0)
		var wnow: float = warm.call(e.fog_light_color)
		worst_step = maxf(worst_step, absf(wnow - prev))
		if first_move < 0 and absf(wnow - prev) > 0.0001:
			first_move = i
		prev = wnow
		if i == first_move + 60 and first_move >= 0:
			at_1s = wnow - warm.call(c0)
	var moved: float = prev - warm.call(c0)
	dn.frozen = was_frozen
	TestLib.check(full > 0.1 and at_1s > full * 0.15 and at_1s < full * 0.85, "[#2] a new biome eases in (1 s after it starts: %.0f %% of the way), never a cut [old fails]" % (100.0 * at_1s / maxf(full, 0.0001)))
	TestLib.check(full > 0.1 and worst_step < full * 0.12, "[#2] on LOW no frame moves the grade far (largest step %.0f %% of the way) [old fails: 59 %% in one frame]" % (100.0 * worst_step / maxf(full, 0.0001)))
	TestLib.check(full > 0.1 and moved > full * 0.97 and dn.get(&"grade_moving") == false, "[#2] ... and it arrives (%.0f %% after 7 s, the fast tick is off again) [old fails]" % (100.0 * moved / maxf(full, 0.0001)))
	dn.biome_override = &"city"
	dn.set_hour(12.0)


# --- #3 --------------------------------------------------------------------------------------------------------------------------

func _biomes() -> void:
	TestLib.check(ArtDirection.biome_at(Vector3(12.0, 0.5, 40.0)) == &"city", "[#3] a street of the city reads as the city")
	var seen := {}
	for r in range(1400, 4300, 300):
		for a in 24:
			var x := cos(TAU * a / 24.0) * r
			var z := sin(TAU * a / 24.0) * r
			var b := ArtDirection.biome_at(Vector3(x, 0.0, z))
			seen[b] = true
			if not ArtDirection.GRADES.has(b):
				TestLib.check(false, "[#3] biome %s at (%.0f, %.0f) has a grade" % [b, x, z])
	TestLib.check(seen.has(&"desert") and seen.has(&"forest") and seen.has(&"mountain"), "[#3] the map's desert, forest and mountains are found from the camera's position (%s)" % str(seen.keys()))


# --- #4 --------------------------------------------------------------------------------------------------------------------------

func _wall(center: Vector3, size: Vector3, yaw: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "W140Wall"
	b.collision_layer = Game.L_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "Slab"                        # not a building facade: a road barrier / median slab
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	L.main.add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, yaw), center)
	walls.append(b)
	return b


func _low_wall() -> void:
	var vm := Game.vehicles as VehicleManager
	var p := L.p
	var spot := Vector3(12.0, 0.5, 40.0)
	await L.tp(spot + Vector3(4.0, 0.0, 0.0), 0.0)
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	var car := vm.spawn_parked(&"sedan", spot, 0.0)
	TestLib.check(car != null, "[#4] a sedan on the street")
	if car == null:
		return
	var v2: CarV2 = car.visual.v2 if car.visual != null else null
	# an unset uniform reads null (the wave 139 paint never sets these): the shader's defaults are 1.0 / 0.0
	var dg_v: Variant = v2.paint_mat.get_shader_parameter(&"day_glow") if v2 != null else null
	var hl_v: Variant = v2.paint_mat.get_shader_parameter(&"horizon_line") if v2 != null else null
	var dg := float(dg_v) if dg_v != null else 1.0
	var hl := float(hl_v) if hl_v != null else 0.0
	TestLib.check(v2 != null and dg < 0.6 and hl > 0.5,
		"[#5] the sedan's paint is lacquer by day: its light floor drops by day, the coat shows a horizon line (day_glow %.2f, horizon %.2f) [old fails]" % [dg, hl])
	vm.enter(car)                                          # set-up: seated (ENTER by finger is covered by the vehicle tests)
	await L.secs(1.5)
	var rig := p.camera_rig
	var cam := rig.camera
	var spec: Variant = car.get(&"spec")
	var hg := float((spec as Dictionary).get("hgt", 1.4)) if spec is Dictionary else 1.4
	var tgt := car.global_position + Vector3(0.0, hg * 0.6, 0.0)
	var c0 := cam.global_position
	var piv := rig.get_pivot_position()
	# the wall stands 70 % of the way from the car to the lens, its top between the sight line (car body -> lens) and the arm line (pivot -> lens): the arm clears it, the sight line does not
	var flat := Vector2(c0.x - tgt.x, c0.z - tgt.z)
	var w := 0.7
	var at := Vector3(tgt.x + flat.x * w, 0.0, tgt.z + flat.y * w)
	var sight_y := lerpf(tgt.y, c0.y, w)
	var arm_t := clampf((Vector2(at.x - piv.x, at.z - piv.z).length()) / maxf(Vector2(c0.x - piv.x, c0.z - piv.z).length(), 0.01), 0.0, 1.0)
	var arm_y := lerpf(piv.y, c0.y, arm_t)
	var top := sight_y + 0.3                 # a little over the line from the car body to the lens: the wall cuts the sight line (and the spring arm, which runs lower on a sedan)
	var yaw := atan2(flat.x, flat.y)
	_wall(Vector3(at.x, top * 0.5, at.z), Vector3(9.0, top, 0.5), yaw)
	print("W140 lens %s pivot %s target %s wall top %.2f (sight %.2f arm %.2f)" % [c0.snapped(Vector3.ONE * 0.01), piv.snapped(Vector3.ONE * 0.01), tgt.snapped(Vector3.ONE * 0.01), top, sight_y, arm_y])
	var l0 := rig.lifts
	var worst_block := 0
	var worst_gap := 99.0
	for i in 30:
		await L.f(1)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, tgt, Game.L_WORLD)
		var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] is Node and (hit["collider"] as Node).name == &"W140Wall":
			worst_block += 1
		var lp := cam.global_position
		var d_wall := absf(Vector2(lp.x - at.x, lp.z - at.z).dot(flat.normalized()))
		if lp.y < top + 0.1:
			worst_gap = minf(worst_gap, d_wall)
	var sp := cam.unproject_position(tgt)
	var vps := cam.get_viewport().get_visible_rect().size
	var arm_kept := cam.global_position.distance_to(tgt) / maxf(c0.distance_to(tgt), 0.01)
	var on_screen := not cam.is_position_behind(tgt) and sp.x > 0.0 and sp.x < vps.x and sp.y > 0.0 and sp.y < vps.y * 0.92
	TestLib.check(worst_block == 0, "[#4] nothing stands between the chase lens and the car over a low wall (%d of 30 frames blocked; lens %s, %d lift frames)" % [worst_block, cam.global_position.snapped(Vector3.ONE * 0.01), rig.lifts - l0])
	TestLib.check(on_screen, "[#4] the car is in the picture (screen %s of %s, tilt %.2f)" % [sp.snapped(Vector2.ONE), vps, rig._los_tilt])
	TestLib.check(worst_gap > 0.6, "[#4] a lens below the wall's top is never pressed against it (closest %.2f m) [old fails]" % worst_gap)
	TestLib.check(arm_kept > 0.85 and rig.over_rest, "[#4] the lens keeps its chase distance and looks over the wall (%.0f %% of the open-street distance) [old fails]" % (arm_kept * 100.0))
	vm.exit_vehicle()
	for wl in walls:
		if is_instance_valid(wl):
			wl.queue_free()
	walls.clear()
	await L.f(4)
