extends RefCounted
## w143-visuals-world (docs/sprint/score_w142.md, Visuals 4 and World 5: "the city still reads as the same flat toy-box"). The real main scene as a phone (844x390).
##  #1 height map     every building's roof is in the shadow height map (CitySunShadow, 2 m per texel): lot centres hold the lot's roof, road centres hold nothing [old fails: no map]
##  #2 materials      LOW: the ground (lite) and the facades march the map (hs_steps > 0, the map bound); MED keeps its real shadow map near the lens and the march takes over
##                    beyond 55 m; LOW+ leaves it out [old fails: no march on any tier]
##  #3 the sun        DayNight writes the global `city_sun` (towards the sun + strength): full by day, none at night, weak under an overcast sky [old fails: strength 0]
##  #4 street shade   at 16:30 (low sun) the street on the far side of a tall building is in its shade, the street on its sun side is not, and a street with no
##                    building towards the sun is lit: the shader's march re-run on the CPU with the material's own settings [old fails: nothing is shaded]
##  #5 furniture      the street furniture and the traffic cars run the same march on LOW, so a car or a bench in a building's shade is not lit like the sunny street [old fails]
##  #6 canyon          a facade's street floor that faces a building of its own height across the street sees less sky than the same facade's top floor (hs_canyon) [old fails: no canyon]
## W143V_OLD=1: the wave 142 look. Run: tools/test.sh tests/test_w143_visuals.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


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
		city.day_night.frozen = true
		_map(city)
		_materials(city)
		_sun(city)
		_shade(city)
		_props(city)
		_canyon(city)
		city.day_night.frozen = false
	Game.set_quality(0)
	await L.finish()


# --- #1 ---------------------------------------------------------------------------------------------------------------------------

func _map(city: City) -> void:
	TestLib.check(CitySunShadow.texture != null, "[#1] the shadow height map was built [old fails]")
	var good := 0
	var n := 0
	for b in city._buildings.buildings:
		var lot: CityLayout.Lot = b.lot
		if n >= 200:
			break
		n += 1
		if absf(CitySunShadow.height_at(lot.cx, lot.cz) - lot.h) <= 2.0 or CitySunShadow.height_at(lot.cx, lot.cz) > lot.h * 0.3:
			good += 1
	TestLib.check(n > 0 and good == n, "[#1] %d of %d lot centres hold a roof (the lot's height, or a setback tier of it) [old fails]" % [good, n])
	var road := 0.0
	for i in range(3, 20):
		road = maxf(road, CitySunShadow.height_at(CityLayout.road_center(i), CityLayout.road_center(i)))
	TestLib.check(road == 0.0, "[#1] the crossings hold no roof (highest %.1f m)" % road)


# --- #2 ---------------------------------------------------------------------------------------------------------------------------

func _materials(city: City) -> void:
	var gl: ShaderMaterial = city._ground.material_lite
	var bm: ShaderMaterial = city._building_mat
	TestLib.check(float(gl.get_shader_parameter(&"hs_steps")) >= 6.0 and gl.get_shader_parameter(&"hs_map") != null, "[#2] LOW: the street (lite ground) marches the map (%s taps) [old fails]" % gl.get_shader_parameter(&"hs_steps"))
	TestLib.check(float(bm.get_shader_parameter(&"hs_steps")) >= 6.0 and bm.get_shader_parameter(&"hs_map") != null, "[#2] LOW: the facades march the map [old fails]")
	TestLib.check(float(bm.get_shader_parameter(&"hs_near")) == 0.0, "[#2] LOW has no shadow map: the march covers the view from the lens on")
	for path in ["res://assets/shaders/ground_core.gdshaderinc", "res://assets/shaders/building_core.gdshaderinc"]:
		var src := FileAccess.get_file_as_string(path)
		TestLib.check(src.contains("city_sun_shadow.gdshaderinc") and src.contains("hs_occlusion("), "[#2] %s runs the march" % path.get_file())
	Game.set_quality(1)
	TestLib.check(float(city._ground.material.get_shader_parameter(&"hs_steps")) >= 6.0 and float(city._ground.material.get_shader_parameter(&"hs_near")) == 55.0,
			"[#2] MED: the real shadow map near the lens, the march beyond 55 m [old fails]")
	Game.set_quality(0)
	Game.low_plus = true
	city.set_quality(0)
	TestLib.check(float(bm.get_shader_parameter(&"hs_steps")) == 0.0, "[#2] LOW+ leaves the march out (its lean shader)")
	Game.low_plus = false
	city.set_quality(0)


# --- #3 ---------------------------------------------------------------------------------------------------------------------------

func _sun(city: City) -> void:
	var dn := city.day_night
	Weather.current = &"clear"
	dn.set_hour(12.0)
	var noon: Vector4 = CitySunShadow.last
	TestLib.check(noon.w > 0.9 and noon.y > 0.5, "[#3] noon: the sun is high and its shadows are full (strength %.2f) [old fails]" % noon.w)
	dn.set_hour(22.0)
	var night: Vector4 = CitySunShadow.last
	TestLib.check(night.w == 0.0, "[#3] night: no sun shadow (strength %.2f)" % night.w)
	Weather.current = &"overcast"
	dn.set_hour(12.0)
	var oc: Vector4 = CitySunShadow.last
	TestLib.check(oc.w < noon.w * 0.5, "[#3] overcast noon: the shadows are weak (%.2f)" % oc.w)
	Weather.current = &"clear"


# --- #4 ---------------------------------------------------------------------------------------------------------------------------

## The ground shader's shade at a street point: the material's own taps, the global sun (as the shader reads them).
func _street_shade(m: ShaderMaterial, p: Vector3) -> float:
	var sun: Vector4 = CitySunShadow.last
	var steps := float(m.get_shader_parameter(&"hs_steps"))
	if steps < 0.5:
		return 0.0
	return CitySunShadow.occlusion(p, Vector3(sun.x, sun.y, sun.z), steps) * sun.w


func _shade(city: City) -> void:
	var dn := city.day_night
	dn.set_hour(16.5)
	var sun: Vector4 = CitySunShadow.last
	var s2 := Vector2(sun.x, sun.z).normalized()
	var m: ShaderMaterial = city._ground.material_lite
	var tested := 0
	var shaded := 0
	var lit_side := 0
	for b in city._buildings.buildings:
		var lot: CityLayout.Lot = b.lot
		if lot.h < 44.0 or not CityLayout.is_core_block(lot.block_i, lot.block_j):
			continue
		# a point 6 m past the footprint on the side away from the sun, and one 6 m past it on the sun side
		var half := maxf(lot.w, lot.d) * 0.5
		var away := Vector3(lot.cx - s2.x * (half + 6.0), 0.0, lot.cz - s2.y * (half + 6.0))
		var toward := Vector3(lot.cx + s2.x * (half + 6.0), 0.0, lot.cz + s2.y * (half + 6.0))
		if CitySunShadow.height_at(away.x, away.z) > 0.0 or CitySunShadow.height_at(toward.x, toward.z) > 0.0:
			continue
		tested += 1
		if _street_shade(m, away) > 0.8:
			shaded += 1
		# the sun side is lit unless another building stands between it and the sun: check that ray on the map itself
		var blocked := false
		for t in range(2, 200, 2):
			var q := Vector2(toward.x, toward.z) + s2 * float(t)
			if CitySunShadow.height_at(q.x, q.y) > float(t) * sun.y / Vector2(sun.x, sun.z).length() + 2.0:
				blocked = true
				break
		if not blocked and _street_shade(m, toward) < 0.1:
			lit_side += 1
		elif blocked:
			lit_side += 1
		if tested >= 30:
			break
	TestLib.check(tested >= 10, "[#4] %d tall core buildings with open street on both sides" % tested)
	TestLib.check(shaded == tested, "[#4] 16:30: the street behind each tall building is in its shade (%d of %d) [old fails]" % [shaded, tested])
	TestLib.check(lit_side == tested, "[#4] the street on the sun side is lit where nothing stands towards the sun (%d of %d)" % [lit_side, tested])
	var open := Vector3(CityLayout.road_center(13), 0.0, CityLayout.road_center(13))
	dn.set_hour(12.0)
	TestLib.check(_street_shade(m, open) < 0.95, "[#4] noon: the middle of a crossing is not one solid shade (%.2f)" % _street_shade(m, open))


# --- #5 ---------------------------------------------------------------------------------------------------------------------------

func _props(city: City) -> void:
	var on := 0
	for m: ShaderMaterial in city._prop_mats:
		if float(m.get_shader_parameter(&"hs_steps")) > 0.5 and m.get_shader_parameter(&"hs_map") != null:
			on += 1
	TestLib.check(city._prop_mats.size() > 0 and on == city._prop_mats.size(), "[#5] LOW: %d of %d street furniture materials march the map [old fails]" % [on, city._prop_mats.size()])
	var nt := NearTraffic.instance
	TestLib.check(nt != null and float(nt.material.get_shader_parameter(&"hs_steps")) > 0.5 and float(nt.material_hi.get_shader_parameter(&"hs_steps")) > 0.5,
			"[#5] LOW: the traffic cars (far and near meshes) march the map [old fails]")
	for path in ["res://assets/shaders/prop_core.gdshaderinc", "res://assets/shaders/prop_nearcar.gdshader", "res://assets/shaders/prop_nearcar_hi.gdshader", "res://assets/shaders/prop_nearcar_kind.gdshader"]:
		TestLib.check(FileAccess.get_file_as_string(path).contains("hs_occlusion("), "[#5] %s runs the march" % path.get_file())


# --- #6 ---------------------------------------------------------------------------------------------------------------------------

func _canyon(city: City) -> void:
	var m: ShaderMaterial = city._building_mat
	var on := float(m.get_shader_parameter(&"hs_steps")) > 0.5 and float(m.get_shader_parameter(&"hs_canyon_k")) > 0.2
	var deeper := 0
	var tested := 0
	for b in city._buildings.buildings:
		var lot: CityLayout.Lot = b.lot
		if lot.h < 20.0 or lot.h > 40.0:
			continue
		for face in 4:
			var n := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][face] as Vector3
			var half := lot.w * 0.5 if face < 2 else lot.d * 0.5
			var foot := Vector3(lot.cx, 1.5, lot.cz) + n * (half + 0.3)
			var across := maxf(CitySunShadow.height_at(foot.x + n.x * 14.0, foot.z + n.z * 14.0), CitySunShadow.height_at(foot.x + n.x * 30.0, foot.z + n.z * 30.0))
			if across < lot.h * 0.8 or across > lot.h + 6.0:
				continue
			tested += 1
			var low := CitySunShadow.canyon(foot, n) if on else 0.0
			var top := CitySunShadow.canyon(foot + Vector3(0.0, lot.h - 3.0, 0.0), n) if on else 0.0
			if low > top + 0.2 and low > 0.3:
				deeper += 1
			elif tested <= 3:
				print("canyon low %.2f top %.2f (lot h %.0f, across %.0f)" % [low, top, lot.h, across])
		if tested >= 20:
			break
	TestLib.check(tested >= 10, "[#6] %d facades face a building of about their own height across the street" % tested)
	TestLib.check(deeper == tested, "[#6] their street floor sees less sky than their top floor (%d of %d) [old fails]" % [deeper, tested])
