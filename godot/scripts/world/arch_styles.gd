extends RefCounted
## w150: the twelve building styles of the city (the facade shader had five, all painted on one flat wall). ONE table for the facade shader (uniform arrays, `apply`), for the relief boxes
## (facade_relief.gd) and for the architecture near the player (arch_detail.gd), so the painted wall, the real window recess and the cornice over it always agree.
##   win    the window opening in its bay (x0, y0, x1, y1), share of the bay and of the floor
##   col    bay width in metres (the shader fits whole bays into the wall)
##   every  a strong floor line every n floors;  pier: a pier every n bays;  pw: half width of a pier in metres
##   deep   how far the glass lies behind the wall (metres: the real recess near the player)
##   wall / base   layer of the wall texture array on the floors / on the ground floor (LAYERS);  m  metres one texture tile covers
##   span   colour of the spandrel between two windows one over the other (rgb, a = how much of it, 0 = plain wall)
##   trim   colour of sills, frames, cornices;   metal / rough  of the wall
##   out    how far the piers stand out of the wall (metres);  band: how far the strong floor lines stand out
##   arch   1 = round-headed windows;   sill  1 = a sill under every window

const LAYERS: Array[String] = ["arch_brick", "arch_darkbrick", "arch_ashlar", "arch_stonetile", "arch_concrete", "arch_plaster", "arch_metal", "arch_granite", "arch_wornplaster", "arch_rustic"]
const TILE: Array[float] = [1.4, 1.9, 3.0, 2.0, 2.0, 2.4, 2.0, 1.8, 2.6, 2.0]
const BRICK := 0
const DARK := 1
const ASHLAR := 2
const STONE := 3
const CONCRETE := 4
const PLASTER := 5
const METAL := 6
const GRANITE := 7
const WORN := 8
const RUSTIC := 9

const WALKUP := 0
const WAREHOUSE := 1
const PALACE := 2
const DECO := 3
const BRUTAL := 4
const MODERN := 5
const GLASS := 6
const FINS := 7
const FACTORY := 8
const TERRACE := 9
const TENEMENT := 10
const EXO := 11
const COUNT := 12

const TITLES: Array[String] = ["BRICK WALK-UP", "WAREHOUSE", "STONE PALACE", "ART DECO", "BRUTALIST", "MODERN RIBBON", "GLASS CURTAIN", "STEEL FINS", "METAL FACTORY", "TERRACE HOUSE", "OLD TENEMENT", "EXOSKELETON"]

const TABLE: Array[Dictionary] = [
	{"win": Vector4(0.26, 0.20, 0.74, 0.80), "col": 2.7, "every": 9.0, "pier": 50.0, "pw": 0.18, "deep": 0.34, "wall": BRICK, "base": RUSTIC, "span": Color(0, 0, 0, 0), "trim": Color(0.60, 0.56, 0.48), "metal": 0.0, "rough": 0.9, "out": 0.0, "band": 0.14, "arch": 0.0, "sill": 1.0},
	{"win": Vector4(0.13, 0.12, 0.87, 0.88), "col": 4.2, "every": 3.0, "pier": 1.0, "pw": 0.30, "deep": 0.46, "wall": DARK, "base": DARK, "span": Color(0, 0, 0, 0), "trim": Color(0.50, 0.46, 0.40), "metal": 0.0, "rough": 0.9, "out": 0.22, "band": 0.16, "arch": 1.0, "sill": 1.0},
	{"win": Vector4(0.27, 0.13, 0.73, 0.85), "col": 3.0, "every": 4.0, "pier": 50.0, "pw": 0.30, "deep": 0.40, "wall": ASHLAR, "base": RUSTIC, "span": Color(0, 0, 0, 0), "trim": Color(0.74, 0.68, 0.56), "metal": 0.0, "rough": 0.85, "out": 0.16, "band": 0.26, "arch": 1.0, "sill": 1.0},
	{"win": Vector4(0.22, 0.16, 0.78, 0.90), "col": 2.4, "every": 50.0, "pier": 1.0, "pw": 0.26, "deep": 0.42, "wall": STONE, "base": GRANITE, "span": Color(0.10, 0.13, 0.14, 0.92), "trim": Color(0.72, 0.58, 0.30), "metal": 0.0, "rough": 0.7, "out": 0.34, "band": 0.10, "arch": 0.0, "sill": 0.0},
	{"win": Vector4(0.12, 0.18, 0.88, 0.86), "col": 3.6, "every": 1.0, "pier": 1.0, "pw": 0.34, "deep": 0.78, "wall": CONCRETE, "base": CONCRETE, "span": Color(0, 0, 0, 0), "trim": Color(0.42, 0.42, 0.42), "metal": 0.0, "rough": 0.92, "out": 0.20, "band": 0.20, "arch": 0.0, "sill": 0.0},
	{"win": Vector4(0.0, 0.30, 1.0, 0.82), "col": 2.2, "every": 1.0, "pier": 50.0, "pw": 0.2, "deep": 0.38, "wall": PLASTER, "base": STONE, "span": Color(0, 0, 0, 0), "trim": Color(0.72, 0.72, 0.72), "metal": 0.0, "rough": 0.75, "out": 0.05, "band": 0.16, "arch": 0.0, "sill": 0.0},
	{"win": Vector4(0.035, 0.13, 0.965, 0.985), "col": 1.75, "every": 6.0, "pier": 1.0, "pw": 0.055, "deep": 0.16, "wall": METAL, "base": GRANITE, "span": Color(0.05, 0.075, 0.095, 0.9), "trim": Color(0.34, 0.37, 0.40), "metal": 0.7, "rough": 0.35, "out": 0.10, "band": 0.16, "arch": 0.0, "sill": 0.0},
	{"win": Vector4(0.16, 0.10, 0.84, 0.95), "col": 1.7, "every": 8.0, "pier": 1.0, "pw": 0.11, "deep": 0.22, "wall": METAL, "base": STONE, "span": Color(0.16, 0.17, 0.18, 0.85), "trim": Color(0.62, 0.64, 0.66), "metal": 0.75, "rough": 0.38, "out": 0.55, "band": 0.20, "arch": 0.0, "sill": 0.0},
	{"win": Vector4(0.05, 0.42, 0.95, 0.84), "col": 5.0, "every": 50.0, "pier": 1.0, "pw": 0.16, "deep": 0.20, "wall": METAL, "base": DARK, "span": Color(0, 0, 0, 0), "trim": Color(0.28, 0.30, 0.30), "metal": 0.35, "rough": 0.55, "out": 0.14, "band": 0.10, "arch": 0.0, "sill": 1.0},
	{"win": Vector4(0.16, 0.05, 0.84, 0.76), "col": 3.3, "every": 1.0, "pier": 50.0, "pw": 0.2, "deep": 0.36, "wall": PLASTER, "base": ASHLAR, "span": Color(0, 0, 0, 0), "trim": Color(0.78, 0.74, 0.66), "metal": 0.0, "rough": 0.88, "out": 0.10, "band": 0.14, "arch": 0.0, "sill": 0.0},
	{"win": Vector4(0.24, 0.24, 0.76, 0.78), "col": 2.9, "every": 50.0, "pier": 3.0, "pw": 0.22, "deep": 0.28, "wall": WORN, "base": WORN, "span": Color(0, 0, 0, 0), "trim": Color(0.40, 0.42, 0.38), "metal": 0.0, "rough": 0.95, "out": 0.12, "band": 0.10, "arch": 0.0, "sill": 1.0},
	{"win": Vector4(0.03, 0.08, 0.97, 0.97), "col": 2.0, "every": 4.0, "pier": 4.0, "pw": 0.34, "deep": 0.50, "wall": METAL, "base": GRANITE, "span": Color(0.03, 0.04, 0.05, 0.9), "trim": Color(0.20, 0.22, 0.25), "metal": 0.6, "rough": 0.42, "out": 0.38, "band": 0.38, "arch": 0.0, "sill": 0.0},
]

## Wall colours per style (the texture carries the pattern; brick keeps its own red under a near-neutral colour). 0..1, the shader darkens them for the night.
const TINTS: Array = [
	[Color(0.58, 0.46, 0.42), Color(0.52, 0.42, 0.36), Color(0.62, 0.52, 0.44), Color(0.46, 0.34, 0.32)],
	[Color(0.58, 0.42, 0.36), Color(0.44, 0.38, 0.38), Color(0.62, 0.48, 0.34)],
	[Color(0.66, 0.58, 0.44), Color(0.60, 0.56, 0.50), Color(0.62, 0.50, 0.42)],
	[Color(0.62, 0.56, 0.44), Color(0.50, 0.48, 0.46), Color(0.42, 0.50, 0.48)],
	[Color(0.44, 0.43, 0.41), Color(0.50, 0.47, 0.42), Color(0.36, 0.38, 0.40)],
	[Color(0.66, 0.66, 0.64), Color(0.62, 0.56, 0.48), Color(0.50, 0.58, 0.62)],
	[Color(0.30, 0.34, 0.38), Color(0.24, 0.30, 0.30), Color(0.36, 0.34, 0.30)],
	[Color(0.52, 0.54, 0.56), Color(0.40, 0.34, 0.28), Color(0.30, 0.34, 0.40)],
	[Color(0.30, 0.44, 0.44), Color(0.56, 0.30, 0.20), Color(0.58, 0.50, 0.30), Color(0.44, 0.46, 0.48)],
	[Color(0.72, 0.46, 0.30), Color(0.72, 0.60, 0.36), Color(0.42, 0.58, 0.56), Color(0.68, 0.42, 0.40), Color(0.70, 0.66, 0.56)],
	[Color(0.50, 0.50, 0.42), Color(0.44, 0.50, 0.46), Color(0.54, 0.46, 0.38)],
	[Color(0.26, 0.28, 0.32), Color(0.40, 0.24, 0.16), Color(0.22, 0.30, 0.30)],
]

## The mix of every zone (city_districts.gd ZONE order): [low (under 20 m), middle (under 50 m), tall].
const MIX: Array = [
	[[TERRACE, WALKUP, TERRACE, PALACE], [PALACE, TERRACE, WALKUP, MODERN], [DECO, MODERN, DECO, GLASS]],                       # NEON MARKET
	[[FACTORY, WAREHOUSE, FACTORY], [WAREHOUSE, WAREHOUSE, WALKUP, BRUTAL], [BRUTAL, EXO, WAREHOUSE, DECO]],                     # FOUNDRY ROW
	[[TENEMENT, WALKUP, TENEMENT], [TENEMENT, WALKUP, TERRACE, BRUTAL], [BRUTAL, TENEMENT, MODERN]],                          # RAIN SLUMS
	[[MODERN, PALACE, GLASS], [GLASS, FINS, DECO, MODERN], [GLASS, EXO, FINS, DECO, GLASS]],                                 # GLASS TOWERS
	[[FACTORY, WAREHOUSE, FACTORY, FACTORY], [WAREHOUSE, FACTORY, BRUTAL], [EXO, WAREHOUSE]],                                  # DOCKYARDS
	[[TERRACE, PALACE, TERRACE, MODERN], [PALACE, TERRACE, WALKUP, TERRACE], [DECO, TERRACE]],                                               # AMBER TERRACES
	[[MODERN, TENEMENT, TERRACE], [BRUTAL, MODERN, TENEMENT], [BRUTAL, MODERN]],                                              # GROW FIELDS
	[[MODERN, GLASS, DECO], [FINS, EXO, GLASS, DECO], [EXO, FINS, GLASS]],                                                  # OUTER SPIRES
]


static func pick(zone: int, h: float, roll: float) -> int:
	var row: Array = MIX[clampi(zone, 0, MIX.size() - 1)][0 if h < 20.0 else (1 if h < 50.0 else 2)]
	return int(row[mini(int(roll * float(row.size())), row.size() - 1)])


static func tint(style: int, roll: float) -> Color:
	var row: Array = TINTS[style]
	return row[mini(int(roll * float(row.size())), row.size() - 1)]


## Curtain walls, fins and the exoskeleton: no balconies, no cornices, no masonry.
static func is_glass(style: int) -> bool:
	return style == GLASS or style == FINS or style == EXO


const GROUND_H := 5.0
const FLOOR_H := 3.5
const PARAPET_H := 1.2


## The window grid of a wall `width` x `height` metres (the same arithmetic as the facade shader): {gh, nfl, fh, ncol, cw}.
static func grid(style: int, width: float, height: float, grounded: bool) -> Dictionary:
	var gh := (4.6 if height < 20.0 else GROUND_H) if grounded else 0.0
	var body := maxf(height - gh - PARAPET_H, FLOOR_H)
	var nfl := maxf(1.0, floorf(body / FLOOR_H + 0.5))
	var ncol := maxf(1.0 if width < 3.4 else 2.0, floorf(width / float(TABLE[style]["col"]) + 0.5))
	return {"gh": gh, "nfl": int(nfl), "fh": body / nfl, "ncol": int(ncol), "cw": width / ncol}


## Shop bays of a grounded wall (the facade shader's 4.8 m bays).
static func bays(width: float) -> int:
	return int(maxf(2.0, floorf(width / 4.8 + 0.5)))


static var _arr_cache := {}


## The wall texture array (`part` "a" albedo + roughness, "n" normal + cavity) at the tier's size: LOW 512 px albedo only, MED 1024 albedo / 512 normal, HIGH 1024. Null without pixel data (headless).
static func array(part: String, tier: int) -> Texture2DArray:
	if tier == 0 and part == "n":
		return null
	var half := tier == 0 or (tier == 1 and part == "n")
	var key := "%s|%s" % [part, half]
	if _arr_cache.has(key):
		return _arr_cache[key]
	var images: Array[Image] = []
	for stem in LAYERS:
		var path := "res://assets/textures/world_%s_%s.webp" % [stem, part]
		var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		var img: Image = t.get_image() if t != null else null
		if img == null or img.is_empty() or img.get_mipmap_count() < 1:
			_arr_cache[key] = null
			return null
		if half:
			img = Image.create_from_data(img.get_width() / 2, img.get_height() / 2, img.get_mipmap_count() > 1, img.get_format(), img.get_data().slice(img.get_mipmap_offset(1)))
		images.append(img)
	var arr := Texture2DArray.new()
	_arr_cache[key] = arr if arr.create_from_images(images) == OK else null
	return _arr_cache[key]


## Forget the arrays the tier does not use (the materials were bound again before).
static func prune(tier: int) -> void:
	for key: String in _arr_cache.keys():
		var half := key.ends_with("true")
		var a := key.begins_with("a")
		var keep := (a and half and tier == 0) or (a and not half and tier >= 1) or (not a and half and tier == 1) or (not a and not half and tier >= 2)
		if not keep:
			_arr_cache.erase(key)


## The table as uniforms of a facade or architecture material.
static func apply(m: ShaderMaterial, tier: int) -> void:
	var win: Array[Vector4] = []
	var geo: Array[Vector4] = []
	var mat: Array[Vector4] = []
	var mat2: Array[Vector4] = []
	var span: Array[Vector4] = []
	var trim: Array[Vector4] = []
	for t in TABLE:
		win.append(t["win"])
		geo.append(Vector4(t["col"], t["every"], t["pier"], t["pw"]))
		mat.append(Vector4(float(t["wall"]), float(t["base"]), t["metal"], t["rough"]))
		mat2.append(Vector4(t["deep"], t["out"], t["band"], t["arch"]))
		var s: Color = t["span"]
		span.append(Vector4(s.r, s.g, s.b, s.a))
		var tr: Color = t["trim"]
		trim.append(Vector4(tr.r, tr.g, tr.b, t["sill"]))
	m.set_shader_parameter(&"arch_win", win)
	m.set_shader_parameter(&"arch_geo", geo)
	m.set_shader_parameter(&"arch_mat", mat)
	m.set_shader_parameter(&"arch_mat2", mat2)
	m.set_shader_parameter(&"arch_span", span)
	m.set_shader_parameter(&"arch_trim", trim)
	m.set_shader_parameter(&"arch_tile", PackedFloat32Array(TILE))
	apply_textures(m, tier)


static func apply_textures(m: ShaderMaterial, tier: int) -> void:
	var a := array("a", tier)
	var n := array("n", tier)
	m.set_shader_parameter(&"arch_a", a)
	m.set_shader_parameter(&"arch_n", n)
	m.set_shader_parameter(&"arch_tex", (1.0 if a != null else 0.0))
	m.set_shader_parameter(&"arch_nrm", (1.0 if n != null else 0.0))
