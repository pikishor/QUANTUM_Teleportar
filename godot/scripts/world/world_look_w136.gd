class_name WorldLookW136
extends RefCounted
## w136-world (owner round 9 item 6: "the whole city and mountains and rivers and several things in map" not up to the mark). The look settings of this wave in one place,
## with the CPU mirrors of the shader rules the test (tests/test_world_look_w136.gd) measures on the real world. W136W_OLD=1 = the wave 135 look everywhere.
##  - terrain (assets/shaders/terrain.gdshader `look136`): LOW cliffs take the rock texture from the plane the face looks along (no smear), snow only on ledges and gentle
##    ground and in patches near the line (rock ribs show), macro variation on LOW too.

const SNOW_SLOPE := Vector2(0.16, 0.36)        ## slope (1 - n.y) where the snow thins out .. is gone (wave 135: 0.3 .. 0.6)
const SNOW_PATCH := 1.0
const OLD_SNOW_SLOPE := Vector2(0.3, 0.6)


static func old() -> bool:
	return OS.get_environment("W136W_OLD") == "1"


## The terrain material(s) of TerrainWorld (near chunks and far tiles).
static func terrain(m: ShaderMaterial) -> void:
	if m == null:
		return
	var o := old()
	m.set_shader_parameter(&"look136", 0.0 if o else 1.0)
	m.set_shader_parameter(&"snow_slope", OLD_SNOW_SLOPE if o else SNOW_SLOPE)
	m.set_shader_parameter(&"snow_patch", 0.0 if o else SNOW_PATCH)


static func _hash21(p: Vector2) -> float:
	p = Vector2(fposmod(p.x * 123.34, 1.0), fposmod(p.y * 456.21, 1.0))
	var d := p.dot(p + Vector2(45.32, 45.32))
	p += Vector2(d, d)
	return fposmod(p.x * p.y, 1.0)


## terrain.gdshader vnoise
static func vnoise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var a := lerpf(_hash21(i), _hash21(i + Vector2(1, 0)), f.x)
	var b := lerpf(_hash21(i + Vector2(0, 1)), _hash21(i + Vector2(1, 1)), f.x)
	return lerpf(a, b, f.y)


static func _ss(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Mirror of the snow weight of terrain.gdshader for a ground point, read with the uniforms of material `m` (the real one). `detail` as the shader's.
static func snow_weight(m: ShaderMaterial, pos: Vector3, slope: float) -> float:
	var look := float(m.get_shader_parameter(&"look136")) if m.get_shader_parameter(&"look136") != null else 0.0
	var det := float(m.get_shader_parameter(&"detail")) if m.get_shader_parameter(&"detail") != null else 1.0
	var ss: Vector2 = m.get_shader_parameter(&"snow_slope") if m.get_shader_parameter(&"snow_slope") is Vector2 else OLD_SNOW_SLOPE
	var patch := float(m.get_shader_parameter(&"snow_patch")) if m.get_shader_parameter(&"snow_patch") != null else 0.0
	var line := float(m.get_shader_parameter(&"snow_line"))
	var xz := Vector2(pos.x, pos.z)
	var mac := det > 0.5 or look > 0.5
	var macro := vnoise(xz * 0.011) if mac else 0.5
	var macro2 := vnoise(xz * 0.043 + Vector2(17, 17)) if mac else 0.5
	var sl := line + (macro - 0.5) * 70.0 + (macro2 - 0.5) * 30.0
	var w := _ss(sl - 25.0, sl + 40.0, pos.y) * (1.0 - _ss(ss.x, ss.y, slope + (macro2 - 0.5) * 0.12 * look))
	if patch > 0.0 and w > 0.01:
		var pn := vnoise(xz * 0.021 + Vector2(31, 31)) * 0.65 + vnoise(xz * 0.083 + Vector2(5, 5)) * 0.35
		var up := clampf((pos.y - sl) / 220.0, 0.0, 1.0)
		w *= lerpf(1.0, _ss(0.62 - up * 0.55, 0.78 - up * 0.5, pn), patch)
	return w


## Texel stretch of the rock texture on a face of normal `n` (1 = square texels): the projection terrain.gdshader uses with material `m`'s uniforms.
## MED / HIGH: tri-planar on slopes above 0.2 (weights pow(|n|, 5)); LOW: top-down, or with look136 the dominant axis.
static func rock_stretch(m: ShaderMaterial, n: Vector3) -> float:
	var look := float(m.get_shader_parameter(&"look136")) if m.get_shader_parameter(&"look136") != null else 0.0
	var det := float(m.get_shader_parameter(&"detail")) if m.get_shader_parameter(&"detail") != null else 1.0
	n = n.normalized()
	var slope := 1.0 - n.y
	var an := n.abs()
	if det > 0.5 and slope > 0.2:
		var bw := Vector3(pow(an.x, 5.0), pow(an.y, 5.0), pow(an.z, 5.0))
		bw /= (bw.x + bw.y + bw.z + 0.0001)
		return bw.x / maxf(an.x, 0.02) + bw.y / maxf(an.y, 0.02) + bw.z / maxf(an.z, 0.02)
	if look > 0.5 and slope > 0.2:
		return 1.0 / maxf(maxf(an.x, an.y), maxf(an.z, 0.02))
	return 1.0 / maxf(an.y, 0.02)


## --- rivers and lakes (assets/shaders/water_inland.gdshader `look136`) ---------------------------------------------------------------------------------------

const RIVER_DEEP := Color(0.025, 0.15, 0.17)
const RIVER_SHALLOW := Color(0.15, 0.38, 0.34)
const OLD_SKY := Color(0.22, 0.36, 0.52)


## Once, when the water is built.
static func water_setup(m: ShaderMaterial) -> void:
	if m == null:
		return
	var o := old()
	m.set_shader_parameter(&"look136", 0.0 if o else 1.0)
	if not o:
		m.set_shader_parameter(&"deep_col", RIVER_DEEP)
		m.set_shader_parameter(&"shallow_col", RIVER_SHALLOW)


## The colour the inland water mirrors: the haze colour of the hour (what the low sky looks like), a little deeper. Every frame from WaterWorld._process.
static func water_sky(m: ShaderMaterial, env: Environment) -> void:
	if m == null or env == null or old():
		return
	var c := env.fog_light_color if env.fog_enabled else env.background_color
	var sky := c.lerp(Color(0.3, 0.45, 0.62), 0.25) * 0.85
	sky.a = 1.0
	m.set_shader_parameter(&"sky_col", sky)


## --- the city from the air (assets/shaders/building_core.gdshaderinc `far_bands`) ------------------------------------------------------------------------------

## Every building material that fades its windows with distance (City's own and the skyline's).
static func buildings(m: ShaderMaterial) -> void:
	if m != null:
		m.set_shader_parameter(&"far_bands", 0.0 if old() else 1.0)


## Mirror of the far window cover of building_core: the share of glass a pixel sees on a facade, `yv` / `cu` in floors / columns, `av` / `au` the pixel footprint in
## floors / columns, the window box w0..w1 of the style. far_bands 0 = the old flat 0.45.
static func far_cover(m: ShaderMaterial, yv: float, cu: float, av: float, au: float, w0: Vector2, w1: Vector2, nfl: float) -> float:
	var fb = m.get_shader_parameter(&"far_bands")
	if fb == null or float(fb) < 0.5:
		return 0.45
	var dy := w1.y - w0.y
	var dx := w1.x - w0.x
	var fy := func(x: float) -> float: return floorf(x) * dy + clampf(x - floorf(x) - w0.y, 0.0, dy)
	var fx := func(x: float) -> float: return floorf(x) * dx + clampf(x - floorf(x) - w0.x, 0.0, dx)
	var by: float = (fy.call(yv + av * 0.5) - fy.call(yv - av * 0.5)) / maxf(av, 0.001)
	var bx: float = (fx.call(cu + au * 0.5) - fx.call(cu - au * 0.5)) / maxf(au, 0.001)
	var inside := _ss(-av, 0.0, yv) * (1.0 - _ss(nfl - av, nfl, yv))
	return clampf(by * lerpf(bx, dx, 0.35), 0.0, 1.0) * inside


## The half widths (left = -normal side, right = +normal side) of the river water strip at a path point: out to where the ground rises above the water surface
## (the wet bank) plus BANK_PAD, never less than the old 1.12 x half width, never more than BANK_CAP x half width + 2 m (beyond that the ground falls away: a fall or a cut).
const BANK_PAD := 0.9
const BANK_CAP := 2.6
const BANK_STEP := 0.75
static var bank_fix := OS.get_environment("W136CR_OLD") != "1"     ## w136-critic: false = the strip reached the cap even where no bank was found


static func bank_widths(c: Vector2, nrm: Vector2, surface: float, hw: float) -> Vector2:
	var base := hw * 1.12
	if old():
		return Vector2(base, base)
	var cap := hw * BANK_CAP + 2.0
	var out := Vector2(base, base)
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var d := hw * 0.5
		while d < cap:
			var q := c + nrm * side * d
			if TerrainHeight.height_at(q.x, q.y) >= surface:
				break
			d += BANK_STEP
		var w := clampf(d + BANK_PAD, base, cap)
		if bank_fix:
			if d >= cap:
				w = base                               # w136-critic: no wet bank within reach (a perched stretch, a fall): the strip widened out to the cap hung over the falling ground
			else:
				var qp := c + nrm * side * (d + BANK_PAD)
				if TerrainHeight.height_at(qp.x, qp.y) < surface - 0.5:
					w = clampf(d, base, cap)           # a narrow crest (a levee): the pad would hang over its far side
		if k == 0:
			out.x = w
		else:
			out.y = w
	return out


## --- trees beside the roads (VegScatter) ----------------------------------------------------------------------------------------------------------------------

const CROWN_PER_SCALE := 3.6                  ## metres of crown radius per unit of tree scale (pine / fir / oak meshes: 3 - 4 m at scale 1)
const ROAD_CLEAR := 8.5                       ## a crown keeps this far from the road's centre line (a highway's half width 6 m and a margin)


## How far from the nearest road's centre line a tree of `scale` must stand (the wave 135 rule: 13 m for every tree).
static func tree_road_need(scale: float) -> float:
	if old():
		return 13.0
	return maxf(13.0, ROAD_CLEAR + CROWN_PER_SCALE * scale)
