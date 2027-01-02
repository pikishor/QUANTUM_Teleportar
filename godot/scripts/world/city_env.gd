extends RefCounted
## WorldEnvironment + moon light for the cyber-noir city: procedural night sky (ambient and reflections come from it),
## exponential fog plus a ground haze layer, glow/bloom, the AgX tone curve of ArtDirection (w140; ACES with W140V_OLD=1) and a restrained grade. Quality tiers scale shadows, MSAA,
## render scale and the sky radiance size.

const SKY_SHADER := preload("res://assets/shaders/sky.gdshader")
## Compatibility renderer constants (no sky radiance map, weaker bloom): tuned so one MED frame has about the luma of the Mobile renderer (see docs/HANDOFF.md).
const COMPAT_AMBIENT := Color(0.30, 0.40, 0.55)
const COMPAT_AMBIENT_ENERGY := 2.6
const COMPAT_EXPOSURE := 1.95
const COMPAT_GLOW_THRESHOLD := 0.9
const COMPAT_GLOW_STRENGTH := 1.05
const COMPAT_GLOW_ADD := 0.1

var world_env: WorldEnvironment
var env: Environment
var sky: Sky
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var moon_dir := Vector3(-0.43, 0.46, -0.78).normalized()


func build(parent: Node3D) -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter(&"moon_dir", moon_dir)
	for pair in [["probe_dusk", "dusk"], ["probe_night", "night"], ["probe_over", "overcast"]]:
		var pp := "res://assets/textures/sky_probe_%s.png" % pair[1]
		if OS.get_environment("QT_SCANNED") != "0" and ResourceLoader.exists(pp):
			sky_mat.set_shader_parameter(StringName(pair[0]), load(pp))
	sky = Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY          # the radiance map is generated once; clouds animate in the visible pass only
	sky.radiance_size = Sky.RADIANCE_SIZE_64

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# cool teal shadows, soft filmic shoulder so neon rolls off instead of clipping
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.0
	env.set_meta(&"contrast_base", env.adjustment_contrast)
	env.set_meta(&"sat_base", env.adjustment_saturation)
	# bloom: windows, signs and lamps carry HDR emission
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.9
	env.glow_hdr_scale = 2.0
	env.glow_hdr_luminance_cap = 12.0
	var levels := [0.35, 0.55, 0.8, 0.65, 0.4, 0.2, 0.0]
	for i in levels.size():
		env.set_glow_level(i, levels[i])
	# haze: distance fog in the colour of wet night air, thicker near the ground
	env.fog_enabled = true
	# Environment colours and `source_color` shader uniforms are both sRGB: the same value as the sky horizon (sky.gdshader), so ground haze and sky meet seamlessly
	env.fog_light_color = Color(0.20, 0.27, 0.34)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0042 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0052
	env.fog_aerial_perspective = 0.2
	env.fog_sky_affect = 0.2
	env.fog_height = 8.0
	env.fog_height_density = 0.03

	# The Compatibility renderer (automatic fallback for devices without Vulkan 1.1 / Metal) gets little from the sky radiance map:
	# give it a flat teal ambient and a small exposure lift so the city still reads.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = COMPAT_AMBIENT
		env.ambient_light_energy = COMPAT_AMBIENT_ENERGY
		env.tonemap_exposure = COMPAT_EXPOSURE
		env.fog_density = 0.0042
		env.glow_hdr_threshold = COMPAT_GLOW_THRESHOLD
		env.glow_strength = COMPAT_GLOW_STRENGTH
	ArtDirection.apply_tone(env, env.tonemap_exposure)    # w140-visuals: the one tone curve of the look (AgX), on top of the Compatibility lift

	world_env = WorldEnvironment.new()
	world_env.name = "Environment"
	world_env.environment = env
	parent.add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Moon"
	sun.light_color = Color(0.58, 0.72, 1.0)
	sun.light_energy = 0.9
	sun.light_angular_distance = 1.2
	sun.light_specular = 1.0
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		sun.light_cull_mask = 0xFFFFF & ~(1 << 19)       # Compat: the unshadowed moon plus the exposure lift lit the hero to white; he keeps his own key light (player_body.gd, layer 20)
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = true
	sun.transform = Transform3D(Basis.looking_at(-moon_dir, Vector3.UP), Vector3.ZERO)
	parent.add_child(sun)


## level 0 low, 1 medium, 2 high. `vp` is the viewport the world renders into (MSAA / render scale live there).
func apply_quality(level: int, vp: Viewport) -> void:
	level = clampi(level, 0, 2)
	PostFx2.apply_shadow(sun, level)                     # shadow quality per tier (distance, blur, bias, opacity)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Ultra.on() else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS      # w150: ULTRA: sharp near the hero, far down the street
	sun.directional_shadow_split_1 = 0.07 if Ultra.on() else 0.22
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.48
	sky.radiance_size = Sky.RADIANCE_SIZE_32 if level == 0 else (Sky.RADIANCE_SIZE_256 if Ultra.on() else Sky.RADIANCE_SIZE_64)
	if vp != null:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
		RenderRes.apply(vp, level)
	env.glow_intensity = [0.8, 0.9, 1.0][level] + (COMPAT_GLOW_ADD if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0)
	# LOW: a short bloom (four levels, no wide halo) and smaller shadow atlases (nothing casts positional shadows there, the sun has none): fewer passes and less texture memory
	var glow_levels := [0.5, 0.75, 0.7, 0.35, 0.0, 0.0, 0.0] if level == 0 else [0.35, 0.55, 0.8, 0.65, 0.4, 0.2, 0.0]
	for gi in glow_levels.size():
		env.set_glow_level(gi, glow_levels[gi])
	if vp != null:
		vp.positional_shadow_atlas_size = [512, 2048, 4096][level]
	RenderingServer.directional_shadow_atlas_set_size(Ultra.SHADOW_ATLAS if Ultra.on() else [1024, 2048, 2048][level], true)
	# LOW: bloom starts higher and is capped lower, so a bright, rim-lit character (the hero's gear) can never bloom into one white blob on a bright phone panel
	var compat_gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var tame := level == 0 or compat_gl                  # the Compatibility renderer (a phone without Vulkan) shows the hero as a white blob at MED too: same limits there
	env.glow_hdr_threshold = (COMPAT_GLOW_THRESHOLD if compat_gl else 0.9) + (0.3 if tame else 0.0)
	env.set_meta(&"glow_thr_base", env.glow_hdr_threshold)   # DayNight (PostFx2.apply_env) raises it by day from this base
	env.glow_hdr_luminance_cap = 3.5 if tame else 12.0
	env.adjustment_contrast = [1.14, 1.08, 1.06][level]       # LOW: a light 'sharpen' (the post-process filter is off there)
	env.set_meta(&"contrast_base", env.adjustment_contrast)  # w140-visuals: DayNight multiplies the biome grade's contrast onto this
	env.fog_density = 0.0042 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0052
	# LOW+: no bloom (the glow chain is several full-screen passes), no colour adjustment pass, no height fog layer and no aerial perspective; plain distance fog stays (it hides the pop-in)
	var lowplus := level == 0 and LowPlus.on()
	env.glow_enabled = not lowplus
	env.adjustment_enabled = not lowplus
	env.fog_height_density = 0.0 if lowplus else 0.03
	env.fog_aerial_perspective = 0.0 if lowplus else 0.2
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_DISABLED if lowplus else vp.msaa_3d
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
