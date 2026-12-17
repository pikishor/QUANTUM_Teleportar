class_name CitySunShadow
extends RefCounted
## w143-visuals-world: building sun shadows on every tier from a baked height map (assets/shaders/city_sun_shadow.gdshaderinc).
## The LOW tier has no shadow map and MED's ends at 55 m, so streets, facades and the crossings were all in full sun: the "toy box" of the score.
## build() rasterises the roof of every building part (the top faces of its class mesh, scaled to the lot) into a 1104 x 1104 R8 image (2 m per texel,
## height / 2 m, the light map's rect). Ground and facade shaders march a few taps of it towards the sun. DayNight writes the global `city_sun`.
## Cost: 1.2 MB of texture, no draw call, no triangle. W143V_OLD=1 = the old look (no march).

const PARAM := &"city_sun"
const TEXELS := 1104
const SIZE := 2208.0                                ## metres (the light map's rect: -1104 .. 1104)
const H_SCALE := 2.0                                ## metres per height step (R8: up to 510 m)
## Taps per tier (LOW, MED, HIGH) and the metres the real shadow map covers there (the march fades in beyond).
const STEPS: Array[float] = [7.0, 9.0, 10.0]
const NEAR: Array[float] = [0.0, 55.0, 130.0]
const CANYON := 0.45                                ## how dark the floor of a deep street canyon gets (the sky it no longer sees)

static var old: bool = OS.get_environment("W143V_OLD") == "1"
static var texture: ImageTexture
static var last := Vector4(0.0, 1.0, 0.0, 0.0)          ## the value last written to the global (the dummy renderer of headless tests reads globals back as null)
static var _heights := PackedByteArray()


static func register() -> void:
	RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 1.0, 0.0, 0.0))


## Unit vector towards the sun and the strength of its shadow for a light direction and a night amount (0 day .. 1 night). The moon casts none.
static func sun_vec(to_light: Vector3, night: float, overcast := 0.0) -> Vector4:
	var s := clampf(1.0 - night * 1.25, 0.0, 1.0) * (1.0 - 0.85 * clampf(overcast, 0.0, 1.0))
	if old:
		s = 0.0
	return Vector4(to_light.x, to_light.y, to_light.z, s)


static func set_sun(to_light: Vector3, night: float, overcast := 0.0) -> void:
	last = sun_vec(to_light, night, overcast)
	RenderingServer.global_shader_parameter_set(PARAM, last)


## Roof rectangles (x0, z0, x1, z1 in the unit lot, y = roof height of that part / lot height) of a class mesh: every upward face's bounding box.
static func roof_rects(mesh: Mesh) -> Array:
	var out: Array = []
	var seen := {}
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx = arr[Mesh.ARRAY_INDEX]
		var tri := PackedInt32Array(idx) if idx != null else PackedInt32Array(range(v.size()))
		for t in range(0, tri.size() - 2, 3):
			var a := v[tri[t]]
			var b := v[tri[t + 1]]
			var c := v[tri[t + 2]]
			if n[tri[t]].y < 0.7 or absf(a.y - b.y) > 1e-3 or absf(a.y - c.y) > 1e-3 or a.y <= 0.01:
				continue
			var r := Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
			var key := "%.3f|%.3f|%.3f|%.3f|%.3f" % [r.position.x, r.position.y, r.end.x, r.end.y, a.y]
			if seen.has(key) or r.size.x < 1e-3 or r.size.y < 1e-3:
				continue
			seen[key] = true
			out.append([r, a.y])
	return out


## The height image of the city's buildings. `buildings` = CityBuildings.buildings, `meshes` = class -> unit mesh.
static func build(buildings: Array, meshes: Dictionary) -> ImageTexture:
	_heights = PackedByteArray()
	_heights.resize(TEXELS * TEXELS)
	var rects := {}
	for cls in meshes:
		rects[cls] = roof_rects(meshes[cls])
	var inv := float(TEXELS) / SIZE
	for b in buildings:
		var lot: CityLayout.Lot = b.lot
		var list: Array = rects.get(b.cls, [])
		if list.is_empty():
			list = [[Rect2(-0.5, -0.5, 1.0, 1.0), 1.0]]
		for e: Array in list:
			var r: Rect2 = e[0]
			var hv := clampi(int(round(float(e[1]) * lot.h / H_SCALE)), 0, 255)
			var x0 := lot.cx + r.position.x * lot.w
			var x1 := lot.cx + r.end.x * lot.w
			var z0 := lot.cz + r.position.y * lot.d
			var z1 := lot.cz + r.end.y * lot.d
			var tx0 := clampi(int(round((x0 + SIZE * 0.5) * inv)), 0, TEXELS - 1)
			var tx1 := clampi(int(round((x1 + SIZE * 0.5) * inv)) - 1, 0, TEXELS - 1)
			var tz0 := clampi(int(round((z0 + SIZE * 0.5) * inv)), 0, TEXELS - 1)
			var tz1 := clampi(int(round((z1 + SIZE * 0.5) * inv)) - 1, 0, TEXELS - 1)
			for tz in range(tz0, tz1 + 1):
				var row := tz * TEXELS
				for tx in range(tx0, tx1 + 1):
					if _heights[row + tx] < hv:
						_heights[row + tx] = hv
	var img := Image.create_from_data(TEXELS, TEXELS, false, Image.FORMAT_R8, _heights)
	texture = ImageTexture.create_from_image(img)
	return texture


## Building height (metres) the map holds at world (x, z): tests and the CPU side.
static func height_at(x: float, z: float) -> float:
	if _heights.is_empty():
		return 0.0
	var tx := clampi(int(floor((x + SIZE * 0.5) * float(TEXELS) / SIZE)), 0, TEXELS - 1)
	var tz := clampi(int(floor((z + SIZE * 0.5) * float(TEXELS) / SIZE)), 0, TEXELS - 1)
	return float(_heights[tz * TEXELS + tx]) * H_SCALE


## The shader's march on the CPU (same taps and soft edge): 0 in the sun, 1 in a building's shade. For tests.
static func occlusion(wp: Vector3, to_light: Vector3, steps: float, t0 := 0.0) -> float:
	var hl := maxf(Vector2(to_light.x, to_light.z).length(), 1e-3)
	if to_light.y < 0.03 or steps < 0.5:
		return 0.0
	var s := Vector2(to_light.x, to_light.z) / hl
	var k := to_light.y / hl
	var reach := clampf((130.0 - wp.y) / k, 8.0, 220.0)
	var occ := 0.0
	for i in range(1, int(steps) + 1):
		var f := float(i) / steps
		var t := t0 + reach * f * f
		var p := Vector2(wp.x, wp.z) + s * t
		var above := height_at(p.x, p.y) - (wp.y + t * k)
		occ = maxf(occ, smoothstep(-0.5, 1.5 + 0.035 * t, above))
	return occ


## The shader's street canyon on the CPU (hs_canyon): 0 = open sky in front of the wall, towards 1 = the far side towers over it. For tests.
static func canyon(wp: Vector3, wn: Vector3) -> float:
	if absf(wn.y) > 0.5:
		return 0.0
	var d := Vector2(wn.x, wn.z).normalized()
	var a := (height_at(wp.x + d.x * 14.0, wp.z + d.y * 14.0) - wp.y) / 14.0
	var b := (height_at(wp.x + d.x * 30.0, wp.z + d.y * 30.0) - wp.y) / 30.0
	var sl := maxf(maxf(a, b), 0.0)
	return clampf(sl / (1.0 + sl), 0.0, 1.0)


## Per-tier uniforms on a ground or facade material. `lean` = LOW+ (the march is left out there).
static func apply(m: ShaderMaterial, tier: int, lean := false) -> void:
	if m == null:
		return
	tier = clampi(tier, 0, 2)
	m.set_shader_parameter(&"hs_map", texture)
	m.set_shader_parameter(&"hs_rect", Vector4(-SIZE * 0.5, -SIZE * 0.5, SIZE, SIZE))
	m.set_shader_parameter(&"hs_steps", 0.0 if (old or lean or texture == null) else STEPS[tier])
	m.set_shader_parameter(&"hs_near", NEAR[tier])
	m.set_shader_parameter(&"hs_canyon_k", CANYON)
