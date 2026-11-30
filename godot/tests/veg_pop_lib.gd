extends RefCounted
## w134-world: a per-PLANT pop detector for the vegetation (VegetationWorld's MultiMeshes: trees LOD0 / LOD1 / impostors, bushes, ferns, grass, flowers, reeds, rocks, logs,
## driftwood, pebbles). tests/popin_lib.gd sees nodes only; here every instance of every slot is followed by its place: each `scan` reads the buffers the renderer draws and works out,
## with the shaders' own rule (VegetationWorld.shown: the old static dissolve or the w134 live band against the eye the shaders get), the share of the plant's pixels drawn NOW.
## A POP is a plant piece whose drawn share jumps by POP or more between two scans (made, freed, its band skipped by a refill, a hard LOD swap) while it is ON SCREEN: inside the view,
## at least MIN_PX tall on a 540 px screen, not behind more than (1 - MIN_CLEAR) of fog, not behind the ground (one ray). Turning the view never makes one.
## Each event: {t, kind (appear / vanish / jump), slot, d (m), px, from, to, pos}.

const L := preload("res://tests/popin_lib.gd")
const MIN_PX := 3.0
const POP := 0.5

var root: Node
var lib
var vw: VegetationWorld
var prev := {}                       ## Vector3i(slot index, x * 10, z * 10) -> drawn share
var events: Array[Dictionary] = []
var scans := 0
var plants := 0                      ## pieces followed in the last scan
var on_view := 0                     ## of them on screen in the last scan
var _slot_ix := {}
var _h := {}                         ## slot -> mesh height (m, at scale 1)


func _init(scene_root: Node) -> void:
	root = scene_root
	lib = L.new(scene_root)


func reset() -> void:
	prev.clear()
	events.clear()
	scans = 0


func _height(nm: String, mm: MultiMesh) -> float:
	if not _h.has(nm):
		_h[nm] = mm.mesh.get_aabb().end.y if mm.mesh != null else 1.0
	return _h[nm]


func scan(t: float) -> void:
	vw = VegetationWorld.instance
	var cam := root.get_viewport().get_camera_3d()
	if vw == null or cam == null:
		return
	lib.cam = cam
	if lib.space == null and cam.get_world_3d() != null:
		lib.space = cam.get_world_3d().direct_space_state
	var eye: Vector3 = vw.eye if vw.eye.is_finite() else vw.focus
	var now := {}
	var meta := {}
	plants = 0
	on_view = 0
	for nm: String in vw._slots.keys():
		var s: Dictionary = vw._slots[nm]
		var n := int(s["n"])
		if n == 0 or not (s["mi"] as MultiMeshInstance3D).visible:
			continue
		if not _slot_ix.has(nm):
			_slot_ix[nm] = _slot_ix.size()
		var si: int = _slot_ix[nm]
		var mm: MultiMesh = s["mm"]
		var buf := mm.buffer
		var mh := _height(nm, mm)
		var imp := nm == "imp"
		var grow := 0.0
		var grow_at := 0.0
		var keep := 0.0
		var air_k := 0.0
		var air_max := 0.0
		if imp:
			var im := (s["mi"] as MultiMeshInstance3D).material_override as ShaderMaterial
			grow = float(im.get_shader_parameter(&"grow"))
			grow_at = float(im.get_shader_parameter(&"grow_at"))
			keep = float(im.get_shader_parameter(&"grow_keep"))
			air_k = float(im.get_shader_parameter(&"air_k"))
			air_max = float(im.get_shader_parameter(&"air_max"))
		for i in n:
			var o := i * 16
			var x := buf[o + 3]
			var y := buf[o + 7]
			var z := buf[o + 11]
			var d := Vector2(x - eye.x, z - eye.z).length()
			if not VegetationWorld.OLD_W134:
				d = sqrt(d * d + vw.eye_alt * vw.eye_alt)            # the shaders' veg_dist: the eye's height over the ground counts
			var shift := 0.0
			if imp and air_k > 0.0 and buf[o + 12] <= keep:
				shift = minf(vw.eye_alt * air_k, air_max) * (1.0 - buf[o + 12] / keep)
			var v := VegetationWorld.shown(buf[o + 13], d, buf[o + 15], shift)
			var hgt := buf[o + 5] * mh
			if imp and grow > 0.0 and buf[o + 12] <= keep:
				hgt *= 1.0 + grow * smoothstep(grow_at, grow_at + 60.0, d)
			var key := Vector3i(si, roundi(x * 10.0), roundi(z * 10.0))
			now[key] = float(now.get(key, 0.0)) + v
			meta[key] = [nm, Vector3(x, y + hgt * 0.5, z), maxf(hgt * 0.5, 0.2)]
			plants += 1
	if scans > 0:
		for key in now.keys():
			var a := float(prev.get(key, 0.0))
			var b: float = now[key]
			if absf(b - a) >= POP:
				_event(t, "appear" if not prev.has(key) else "jump", meta[key], a, b, cam)
		for key in prev.keys():
			if not now.has(key) and float(prev[key]) >= POP:
				_event(t, "vanish", _gone_meta.get(key, ["?", Vector3.ZERO, 0.0]), float(prev[key]), 0.0, cam)
	prev = now
	_gone_meta = meta
	scans += 1


var _gone_meta := {}


func _event(t: float, kind: String, m: Array, a: float, b: float, cam: Camera3D) -> void:
	var c: Vector3 = m[1]
	var r: float = m[2]
	if not lib.on_screen(c, r):
		return
	var d := cam.global_position.distance_to(c)
	if lib.px_of(r, d) < MIN_PX or lib.clear_of_fog(maxf(d - r * 0.5, 0.0)) < L.MIN_CLEAR:
		return
	if lib.occluded(c, r, null):
		return
	events.append({"t": t, "kind": kind, "slot": m[0], "d": d, "px": lib.px_of(r, d), "from": a, "to": b, "pos": c})


func by_slot() -> Dictionary:
	var out := {}
	for e in events:
		out[e["slot"]] = int(out.get(e["slot"], 0)) + 1
	return out


static func fmt(e: Dictionary) -> String:
	return "%6.2fs %-6s %-12s d=%5.0f px=%5.1f %.2f->%.2f at %s" % [e["t"], e["kind"], e["slot"], e["d"], e["px"], e["from"], e["to"], e["pos"]]
