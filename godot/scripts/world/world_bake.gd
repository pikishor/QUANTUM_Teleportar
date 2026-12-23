class_name WorldBake
extends RefCounted
## w148: the world's ground is the same in every game, yet every start searched the roads and rails across the hills, looked for the waterfall cliffs and airstrips, sampled the coast and drew the
## picture of the world map again: 6 s of a fast core before the first frame, then a worker thread at full load for another half minute (minutes on a phone, on the same few cores as the game).
## The results are stored once: tools/bake_world.sh writes assets/world/world_bake.res, the same functions ask here first and compute only what is missing. Nothing in the world changes:
## tests/test_w148_world_bake.gd computes everything again and compares it value for value.
## A bake that does not belong to the sources is not used: in the project folder the fingerprint of SOURCES is compared (an exported game has only the pair it was built with).
## Old behaviour: W148B_OLD=1.

const PATH := "res://assets/world/world_bake.res"
const SOURCES := ["res://scripts/terrain/terrain_roads.gd", "res://scripts/terrain/terrain_base.gd", "res://scripts/terrain/terrain_map.gd", "res://scripts/terrain/outskirts_sites.gd",
	"res://scripts/world/terrain_height.gd", "res://scripts/world/water_layout.gd", "res://scripts/world/world_extent.gd", "res://scripts/world/airport.gd", "res://scripts/world/harbour.gd",
	"res://scripts/world/water_world.gd", "res://scripts/landscape/landscape_sites.gd", "res://scripts/rail/rail_net.gd", "res://scripts/testarea/test_area_data.gd"]

static var enabled := OS.get_environment("W148B_OLD") != "1"
static var recording := false              ## tools/bake: every result is computed and kept in `store`
static var store := {}
static var hits := 0
static var _loaded := false
static var _data := {}
static var _mutex := Mutex.new()


## The code of the sources without comments and blank lines (a changed comment keeps the bake).
static func fingerprint() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for p: String in SOURCES:
		var out := PackedStringArray()
		for line in FileAccess.get_file_as_string(p).split("\n"):
			var s := line.strip_edges()
			if s != "" and not s.begins_with("#"):
				out.append(s.get_slice("  ##", 0).get_slice("  #", 0).get_slice("\t#", 0).strip_edges())
		ctx.update(("\n".join(out) + "\n").to_utf8_buffer())
	return ctx.finish().hex_encode()


static func _load() -> void:
	_mutex.lock()
	if not _loaded:
		_loaded = true
		if ResourceLoader.exists(PATH):
			var r := load(PATH) as WorldBakeData
			if r != null and (not FileAccess.file_exists(SOURCES[0]) or not OS.has_feature("editor") or r.fingerprint == fingerprint()):
				_data = r.data
			elif r != null:
				push_warning("WorldBake: the ground's code changed, the bake is not used (run tools/bake_world.sh)")
	_mutex.unlock()


## Whether the switches that change the ground stand as they do in the game.
static func usable() -> bool:
	return enabled and not recording and WaterLayout.w137 and WaterLayout.river_bed_kept and TestAreaData.on and not LandscapeSites.ignore_hints


## The stored result for `key`, null when there is none (compute it, then `keep` it).
static func get_value(key: String) -> Variant:
	if not usable():
		return null
	_load()
	var v: Variant = _data.get(key)
	if v == null:
		return null
	hits += 1
	return v.duplicate(true) if v is Dictionary else v


static func keep(key: String, value: Variant) -> void:
	if recording:
		store[key] = value


static func image(key: String) -> Image:
	var v: Variant = get_value(key)
	if not (v is PackedByteArray):
		return null
	var img := Image.new()
	return img if img.load_webp_from_buffer(v) == OK else null


static func keep_image(key: String, img: Image) -> void:
	if recording:
		store[key] = img.save_webp_to_buffer(false)


static func reset() -> void:
	_loaded = false
	_data = {}
	hits = 0
