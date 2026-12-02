class_name CraftLookW135
extends RefCounted
## WAVE 135 VEHICLES (owner round 9 item 5: "the cars etc. are not up to mark ... some look like lego based"). The roster craft (tanks and the other armour, helicopters,
## aeroplanes, boats, bikes, quads, scooters, the older art cars) are procedural one-surface meshes whose dark parts are vertex colours under ONE paint material: they read as flat,
## clay-like blocks, and the paint's emissive floor (not multiplied by the vertex colour) painted every tyre, gun barrel and skid in the paint or glow colour (purple wheels, teal guns).
## apply(vis) gives every surface of such a model (no new draw call, no new material per draw, no UVs needed):
##   * an own-made tiling plate normal map (seams, rivet rows, hatches, rolled-steel grain; tools/textures/make_w135_craft.py) mapped TRIPLANAR in object space, 2 m a tile,
##     and the matching roughness variation (grime in the seams) on the parts that are not lacquer;
##   * a neutral fill glow instead of the glow colour on the non-paint surfaces, and a quarter of the paint's emissive floor on the one-surface craft (VehicleVisual.glow_k);
## after_paint(vis): armour gets a matte military finish (no clear coat, roughness 0.6+), aircraft a satin one; cars and bikes keep their lacquer.
## W135C_OLD=1: the wave 134 look. Checked by tests/test_vehicle_look_w135.gd (the detail bar).

const NORMAL_TEX := preload("res://assets/textures/craft_panel_normal.png")
const ROUGH_TEX := preload("res://assets/textures/craft_panel_rough.png")
const CAMO_TEX := preload("res://assets/textures/craft_camo.png")          ## armour: a three-tone disruptive pattern multiplied into the paint (detail layer)
const GRIME_TEX := preload("res://assets/textures/craft_grime.png")        ## other craft: soft mottling and dirt in the seams
const TILE_M := 2.0                              ## metres of hull per texture tile
const NORMAL_PAINT := 0.55                       ## normal map strength on the paint (the plates read at 4 m, a soft grain at 20 m)
const NORMAL_OTHER := 0.4
const CRAFT_GLOW_K := 0.25                       ## share of the paint's emissive floor kept on a one-surface craft
const NEUTRAL_GLOW := Color(0.55, 0.58, 0.62)
const SKIP := ["Glass", "Lamps", "Blur", "Headlights", "Taillights", "Underglow", "Eye", "Visor"]

const MILITARY: Array[Color] = [Color(0.30, 0.33, 0.20), Color(0.52, 0.46, 0.32), Color(0.34, 0.36, 0.35), Color(0.22, 0.27, 0.19)]      ## olive, sand, field grey, forest: what armour is painted (the street palettes gave white and navy tanks)

static var on := OS.get_environment("W135C_OLD") != "1"


static func is_target(vis: VehicleVisual) -> bool:
	return vis != null and vis.v2 == null and vis.model != null


## Dresses every MeshInstance3D surface of the model (the per-instance overrides DynamicFill made, or a copy of the mesh material). Idempotent.
static func apply(vis: VehicleVisual) -> void:
	if not is_target(vis) or vis.model.has_meta(&"w135_look"):
		return
	vis.model.set_meta(&"w135_look", true)
	var one_surface_craft := false
	var paint_mat := vis.get(&"_body_mat") as BaseMaterial3D
	for mi: MeshInstance3D in DynamicFill._meshes(vis.model):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s) as BaseMaterial3D
			if m == null:
				var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if src == null:
					continue
				m = src.duplicate() as BaseMaterial3D
				mi.set_surface_override_material(s, m)
			var nm := String(m.resource_name)
			if nm in SKIP or nm.contains("Glow") or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			dress(m, nm == "Body", vis.cls == &"tank")
			if nm == "Body" and m.vertex_color_use_as_albedo:
				one_surface_craft = true
			if m != paint_mat and m.emission_enabled:              # a gun, a rotor hub, a wheel: a neutral fill glow (it was the glow colour: teal barrels, purple skids)
				m.emission = NEUTRAL_GLOW
				m.emission_energy_multiplier = minf(m.emission_energy_multiplier, 0.05)
	if one_surface_craft or vis.cls != &"car":
		vis.glow_k = CRAFT_GLOW_K
		var bm := vis.get(&"_body_mat") as BaseMaterial3D
		if bm != null:
			bm.emission_energy_multiplier = VehicleVisual.paint_glow() * vis.glow_k


## One material: the triplanar plate normal map (object space), and on non-lacquer parts the roughness variation.
static func dress(m: BaseMaterial3D, paint: bool, armour := false) -> void:
	if m.albedo_texture != null and m.normal_texture != null and m.normal_enabled and VehicleSpecs.w136_on:
		return                                                    # w136-leftovers: a baked atlas (its own UVs, normal map and ORM): triplanar tiling would smear the atlas islands over the hull
	m.normal_enabled = true
	m.normal_texture = NORMAL_TEX
	m.normal_scale = NORMAL_PAINT if paint else NORMAL_OTHER
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_triplanar_sharpness = 6.0
	m.uv1_scale = Vector3.ONE / TILE_M
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.detail_enabled = armour or not paint                        # a lacquered aircraft / bike keeps a clean paint (the mottling read as gravel on a white airliner)
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	m.detail_albedo = CAMO_TEX if (armour and paint) else GRIME_TEX
	if not paint:
		m.roughness_texture = ROUGH_TEX
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = clampf(m.roughness * 1.9, 0.3, 1.0)          # the texture's mean is about 0.5


## The finish after a paint (and after rain / damage changed it): armour matte, aircraft satin.
static func after_paint(vis: VehicleVisual) -> void:
	if not is_target(vis):
		return
	var bm := vis.get(&"_body_mat") as BaseMaterial3D
	if bm == null:
		return
	if vis.cls == &"tank":
		if vis.model.get_node_or_null("Glow") == null:                # a sci-fi hover tank / walker keeps its own paint
			var base: Color = vis.get(&"_base_col")
			var mil: Color = MILITARY[absi(hash(base.to_html(false))) % MILITARY.size()]
			var lift: float = vis.get(&"_lift")
			var soot := 1.0 - 0.45 * vis.damage_look
			bm.albedo_color = Color(mil.r * lift * soot, mil.g * lift * soot, mil.b * lift * soot, 1.0)
			bm.emission = mil
		bm.roughness = maxf(bm.roughness, 0.62)
		bm.metallic = 0.28
		bm.clearcoat = minf(bm.clearcoat, 0.12)
	elif vis.cls == &"heli" or vis.cls == &"plane":
		bm.roughness = maxf(bm.roughness, 0.36)
		bm.clearcoat = minf(bm.clearcoat, 0.5)
	bm.emission_energy_multiplier = minf(bm.emission_energy_multiplier, VehicleVisual.paint_glow() * vis.glow_k * 4.0)
