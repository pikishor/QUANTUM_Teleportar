extends RefCounted
## w149-look: what a player sees in the first minutes, in the real main scene as a phone (844x390, LOW, real touch for the hero).
##  #1 day      noon is clear: the haze top is under 2 m (it was 8 m: a quarter of flat haze on every pixel), the sun is brighter, `day_look` is up; at night all of it is as before   [old fails]
##  #2 cars     the close traffic runs the mirror coat on LOW, over deeper paint                                                                                                    [old fails]
##  #3 props    near trees are leaf sprays, parasols are curved with a scalloped edge, chairs have a bent back; the far set keeps the light shapes                                [old fails]
##  #4 boots    the front of the boot hangs on the toe joint                                                                                                                        [old fails]
##  #4 shaft    the boot shaft follows the shin, so it does not stand off the calf like a flap when the foot points                                                                    [old fails]
##  #5 hero     he walks with the chest up; a stop from a run turns the shoulders 9 degrees or more (what reads from behind)                                                        [old fails]
##  #6 people   the standing and seated people look round and talk with their hands on every tier                                                                                   [old fails]
##  #7 shops    the shop fronts are rooms with depth on every tier                                                                                                                   [old fails]
##  #8 paint    (checker) at noon the asphalt is darkened under its road paint and the hero's skin has a soft fill (his face read as burnt orange): the two controls are in the shaders [fails on 7e959dd7]
## W149_OLD=1: the wave 148 look. Run: tools/test.sh tests/test_w149_look.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var p: Player


func ok(c: bool, msg: String) -> void:
	TestLib.check(c, msg)


func _tris(g: Dictionary) -> int:
	return int(g["count"]) / 3


func run(h: Node) -> void:
	_boots()
	_props()
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	p = L.p
	await _day()
	_ring()
	_paint()
	await _tiers()
	await _hero()
	await L.finish()


func _day() -> void:
	var dn := DayNight.current
	var own: Object = dn.env_owner
	var e := (own.get("environment") if own.get("environment") != null else own.get("env")) as Environment
	var sun := own.get("sun") as DirectionalLight3D
	var h0 := dn.hour
	var w0 := Weather.current
	Weather.current = &"clear"
	dn.set_hour(12.5)
	dn.apply()
	var noon_top := e.fog_height
	var noon_look := float(DaylightW149.now)
	var key := sun.light_color.srgb_to_linear().get_luminance()
	var root := L.main.get_tree().root
	var we := root.find_children("*", "Weather", true, false)[0] as Weather
	var ter := root.find_children("*", "TerrainWorld", true, false)[0] as TerrainWorld
	we._apply_env()
	ter.update_visibility()
	var haze_noon := we._env.fog_density
	var vis_noon := ter.vis_dist
	dn.set_hour(0.5)
	dn.apply()
	we._apply_env()
	ter.update_visibility()
	ok(haze_noon < we._env.fog_density * 0.7 and vis_noon < ter.vis_dist * 1.1, "#1 noon: thin air in the streets (haze %.4f, at night %.4f), but no more terrain is drawn for it (%.0f m, at night %.0f m)" % [haze_noon, we._env.fog_density, vis_noon, ter.vis_dist])
	ok(noon_top < 2.0 and noon_look > 0.6, "#1 noon: the haze is a film on the road (top %.1f m), day paint %.2f" % [noon_top, noon_look])
	ok(key > 1.0, "#1 noon: the sun is a key light (colour luminance %.2f)" % key)
	ok(is_equal_approx(e.fog_height, 8.0) and float(DaylightW149.now) == 0.0, "#1 night: the wave 148 haze (top %.1f m), day paint off" % e.fog_height)
	ok(is_equal_approx(DaylightW149.air(1.0, 0.0, 0.0), 1.0), "#1 night: the distance haze is untouched")
	Weather.current = w0
	dn.set_hour(h0)
	dn.apply()


## The round shapes and the bevels belong to the props in the ring round the camera, not to whole 40 m cells (that cost MED 6,000 triangles nobody could see).
func _ring() -> void:
	var sd := L.main.get_tree().root.find_children("*", "StreetDetail", true, false)[0] as StreetDetail
	var near := 0
	var cam := sd._built_at
	for k: int in sd.cells.keys():
		var arr: PackedFloat32Array = sd.cells[k]
		for o in range(0, arr.size(), 8):
			if Vector2(arr[o + 1], arr[o + 3]).distance_to(cam) < StreetShapesW149.PROP_R:
				near += 1
	ok(sd.rich_props == near and near > 0, "#3 the %d props within %.0f m wear the round shapes, and only they (%d)" % [near, StreetShapesW149.PROP_R, sd.rich_props])


func _on(m: ShaderMaterial, param: StringName) -> bool:
	var v: Variant = m.get_shader_parameter(param)
	if v == null:                                                    # never set: the default of the shader
		for u: Dictionary in m.shader.get_shader_uniform_list():
			if u["name"] == String(param):
				return not DaylightW149.old()
		return false
	return float(v) > 0.5


## The default of a uniform that the material's shader really declares (-1.0: it does not). The headless renderer keeps no defaults, so the number is read from the source file.
func _uni(m: ShaderMaterial, file: String, param: String) -> float:
	if m == null or m.shader == null or not m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u["name"] == param):
		return -1.0
	var rx := RegEx.create_from_string("uniform float %s = ([0-9.]+);" % param)
	var hit := rx.search(FileAccess.get_file_as_string("res://assets/shaders/" + file))
	return -1.0 if hit == null else float(hit.get_string(1))


## The checker's two: pale asphalt swallowed the crosswalks at noon and the hero's skin read as burnt orange. The frames are the proof; this keeps the controls in place.
func _paint() -> void:
	var city := L.main.get_tree().root.find_children("*", "City", true, false)[0] as City
	var road := (city.get(&"_ground_node") as MeshInstance3D).material_override as ShaderMaterial
	var a := _uni(road, "ground_core.gdshaderinc", "asphalt_day")
	ok(a > 0.0 and a <= 0.6, "#8 noon: the asphalt keeps %.2f of its night albedo, the paint on it all" % a)
	var skin: ShaderMaterial = null
	for mi in p.body.find_children("*", "MeshInstance3D", true, false):
		var me := (mi as MeshInstance3D).mesh
		var mm := ((mi as MeshInstance3D).material_override if (mi as MeshInstance3D).material_override != null else (me.surface_get_material(0) if me != null and me.get_surface_count() > 0 else null)) as ShaderMaterial
		if mm != null and mm.shader != null and mm.shader.resource_path.get_file() == "hero_body.gdshader" and float(mm.get_shader_parameter(&"hero_style")) > 0.5:
			skin = mm
	var fill := _uni(skin, "hero_body.gdshader", "skin_day_fill")
	var sat := _uni(skin, "hero_body.gdshader", "skin_day_sat")
	ok(fill >= 0.35 and sat > 0.0 and sat < 0.85, "#8 noon: the hero's skin has a soft fill (%.2f) and %.2f of its saturation" % [fill, sat])


func _tiers() -> void:
	var city := L.main.get_tree().root.find_children("*", "City", true, false)[0] as City
	for q in 3:
		Game.set_quality(q)
		await L.f(3)
		var nt := NearTraffic.instance
		ok(_on(nt.material, &"w149") and _on(nt.material_hi, &"w149"), "#2 tier %d: the close cars wear the mirror coat" % q)
		ok(_on(city._building_mat, &"shop_look"), "#7 tier %d: the shops are rooms with depth" % q)
		var cm: ShaderMaterial = null
		for mi in L.main.get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
			var m := (mi as MultiMeshInstance3D).material_override as ShaderMaterial
			if m != null and m.shader != null and m.shader.resource_path.get_file() == "prop_crowd_w147.gdshader":
				cm = m
		ok(cm != null and _on(cm, &"live_look"), "#6 tier %d: the people look round and talk with their hands" % q)
	Game.set_quality(0)


func _props() -> void:
	var rich := not DaylightW149.old()
	var tree := StreetDetail.make_geo(StreetDetail.TREE, 0, "", 0, true, rich)
	var tree0 := StreetDetail.make_geo(StreetDetail.TREE, 0, "", 0, true, false)
	ok(_tris(tree) > _tris(tree0) + 60, "#3 a near tree has leaves (%d triangles, the light one %d)" % [_tris(tree), _tris(tree0)])
	ok(_tris(tree) < 420, "#3 and stays inside its budget")
	var ter := StreetDetail.make_geo(StreetDetail.TERRACE, 0, "", 0, true, rich)
	var v: PackedVector3Array = ter["v"]
	var heights := {}
	var mid := 0
	for q in v:                                                      # the canopy: a ring between crown and rim that stands above the straight cone, and tongues below the rim
		var r := Vector2(q.x, q.z).length()
		if q.y > 2.0:
			heights[snappedf(q.y, 0.02)] = true
			if r > 0.5 and r < 1.0 and q.y > lerpf(2.72, 2.22, r / 1.32) + 0.03:
				mid += 1
	ok(mid >= 8 and heights.size() >= 6, "#3 the parasol is curved (%d points above the straight cone) with a scalloped edge (%d heights)" % [mid, heights.size()])
	var Kit := preload("res://scripts/world/city_kit.gd")
	for it: Array in [["wheelie bins", StreetDetail.make_geo(StreetDetail.CLUTTER, 0, "", 0, true, rich), StreetDetail.make_geo(StreetDetail.CLUTTER, 0, "", 0, true, false), 200],
			["slatted crates", StreetDetail.make_geo(StreetDetail.CLUTTER, 1, "", 0, true, rich), StreetDetail.make_geo(StreetDetail.CLUTTER, 1, "", 0, true, false), 420],
			["a market stall with fruit", Kit.make_geo(Kit.STALL, true, 0, 0, rich), Kit.make_geo(Kit.STALL, true, 0, 0), 520]]:
		ok(_tris(it[1]) > _tris(it[2]) + 25 and _tris(it[1]) < int(it[3]), "#3 %s near the camera: %d triangles (light %d)" % [it[0], _tris(it[1]), _tris(it[2])])
	ok(_tris(ter) < 900, "#3 a cafe set of %d triangles" % _tris(ter))


func _boots() -> void:
	var bones := {"foot_l": 0, "foot_r": 1, "ball_l": 2, "ball_r": 3}
	var toe := 0
	var heel_bad := 0
	for pc: Dictionary in HeroSuit.pieces(&"vanguard", bones):
		if not String(pc["name"]).begins_with("sole"):
			continue
		var v: PackedVector3Array = pc["v"]
		var bn: PackedInt32Array = pc["bones"]
		var wt: PackedFloat32Array = pc["weights"]
		for i in v.size():
			var w := 0.0
			for k in 4:
				if bn[i * 4 + k] >= 2:
					w += wt[i * 4 + k]
			if v[i].z > 0.12 and w > 0.95:
				toe += 1
			if v[i].z < 0.0 and w > 0.01:
				heel_bad += 1
	var hi := 0
	var hi_n := 0
	for pc: Dictionary in HeroSuit.pieces(&"vanguard", {"foot_l": 0, "ball_l": 1, "calf_l": 2}):
		if not String(pc["name"]).begins_with("boot_shaft"):
			continue
		var v2: PackedVector3Array = pc["v"]
		for i in v2.size():
			if v2[i].y < 0.22:
				continue
			hi_n += 1
			for k in 4:
				if (pc["bones"] as PackedInt32Array)[i * 4 + k] == 2 and (pc["weights"] as PackedFloat32Array)[i * 4 + k] > 0.95:
					hi += 1
	ok(hi_n > 20 and hi == hi_n, "#4 the boot shaft follows the shin (%d of %d points)" % [hi, hi_n])
	ok(toe > 20 and heel_bad == 0, "#4 the toe of the sole bends with the toe joint (%d points), the heel does not (%d)" % [toe, heel_bad])


func _hero() -> void:
	await L.tp(Vector3(3.0, 0.5, 60.0), 0.0)
	await L.secs(0.8)
	await L.secs(1.0)
	var sk := (p.body.get(&"rig") as CharacterRig).skeleton
	var fl := sk.get_bone_global_pose(sk.find_bone("foot_l") if sk.find_bone("foot_l") >= 0 else sk.find_bone("FootL")).origin
	var fr := sk.get_bone_global_pose(sk.find_bone("foot_r") if sk.find_bone("foot_r") >= 0 else sk.find_bone("FootR")).origin
	var feet := Vector2(fl.x - fr.x, fl.z - fr.z).length()
	ok(feet < 0.42 and absf(fl.y - fr.y) < 0.05, "#5 he stands tall: the feet %.2f m apart, both on the ground (%.3f m)" % [feet, absf(fl.y - fr.y)])
	var key := p.body.get_node("KeyLight") as DirectionalLight3D
	var was := DaylightW149.now
	DaylightW149.now = 0.0
	p.body.call(&"update_character_lights")
	var kn := key.light_energy
	DaylightW149.now = 1.0
	p.body.call(&"update_character_lights")
	ok(kn > 1.5 and key.light_energy < kn * 0.5, "#5 the light he carries steps back at noon (%.2f, at night %.2f): his face does not burn out" % [key.light_energy, kn])
	DaylightW149.now = was
	L.fg.stick(Vector2(0.0, -0.3))
	await L.secs(1.6)
	var hw: Object = p.body.get(&"weight")
	var up: float = (hw.get(&"carriage") as Vector3).x if hw != null and hw.get(&"carriage") != null else 0.0
	ok(up > 0.05, "#5 a stroll with the chest up (%.3f rad at %.1f m/s)" % [up, Vector2(p.velocity.x, p.velocity.z).length()])
	L.fg.stick(Vector2(0.0, -1.0))
	await L.secs(1.2)
	L.fg.stick(Vector2.ZERO)
	var turn := 0.0
	var t := 0.0
	while t < 0.7:
		await L.f(1)
		t += p.get_process_delta_time()
		turn = maxf(turn, absf(hw.torso.y))
	ok(turn > 0.16, "#5 a stop turns the shoulders (%.2f rad)" % turn)
	await L.secs(1.4)
	ok(absf(hw.torso.y) < 0.05, "#5 and they come back (%.2f rad)" % absf(hw.torso.y))
