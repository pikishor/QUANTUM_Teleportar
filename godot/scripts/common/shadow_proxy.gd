class_name ShadowProxy
extends RefCounted
## Cheaper shadow casters. Every shadow-casting surface costs one draw call and its triangles in EVERY shadow cascade, so a model that is lit with five surfaces
## (a car body: paint, trim, headlight glow, taillight glow, underglow) or a 15k-triangle skinned hero pays much more in the shadow pass than it shows on screen.
## A proxy is a second MeshInstance3D that is drawn ONLY into shadow maps (`SHADOWS_ONLY`, never into the camera pass), while the visible mesh stops casting:
##   * `static_proxy(mesh_instance)`: a mesh of the casting surfaces only (the glow / lamp / eye surfaces are skipped), built once per source mesh and shared.
##   * `skinned_proxy(mesh_instance)`: the same skinned mesh and skin on the same skeleton (so it follows the pose), asking the renderer for a coarse LOD (`lod_bias`):
##     the silhouette of a shadow does not need the 15k triangles of the hero.
## `set_enabled(proxy, on)` turns the shadow of a model on or off by distance (LOD hook): the proxy's `visible` flag, which the shadow pass respects.
## Nodes created here carry the group-free name "ShadowProxy"; tests that count meshes skip `cast_shadow == SHADOWS_ONLY`.

const PROXY_NAME := "ShadowProxy"
const NO_SHADOW := [&"Headlights", &"Taillights", &"Underglow", &"Lamps", &"Glow", &"Eye", &"Visor"]
const SKINNED_LOD_BIAS := 0.25
## w145-city-world: the skinned bodies carry 6 LOD levels (16.4k triangles down to 86 for the hero), but at bias 0.25 the shadow pass still took fine levels: the six skinned
## casters of the staged MED view cost about 10k triangles (bot_perf BOT_HIDE="Skeleton3D/ShadowProxy": 283.2k -> 272.9k). A shadow in a 55 m, 1024 px cascade needs only
## the silhouette, so the proxy asks for a much coarser level. This pays for the SKYWAY set-piece (city_skyway.gd). W145L_OLD=1: the wave 144 bias.
const SKINNED_LOD_BIAS_W145 := 0.04
static var lod_w145 := OS.get_environment("W145L_OLD") != "1"

static var _meshes := {}                      ## source mesh key (its resource_path, see _shadow_mesh) -> ArrayMesh of the shadow surfaces (or null when no surface can be dropped)


## The casting surfaces of `mi` as one SHADOWS_ONLY child (identity transform), or null when all surfaces cast anyway (then `mi` simply keeps casting).
static func static_proxy(mi: MeshInstance3D) -> MeshInstance3D:
	if mi == null or mi.mesh == null:
		return null
	var sm := _shadow_mesh(mi.mesh)
	if sm == null:
		return null
	var p := MeshInstance3D.new()
	p.name = PROXY_NAME
	p.mesh = sm
	var keep := kept_surfaces(mi.mesh)
	for j in mini(keep.size(), sm.get_surface_count()):       # w137 integration: the caster wears the body's own (dressed) materials, not the raw ones of the source mesh
		var ov := mi.get_surface_override_material(int(keep[j]))
		if ov != null:
			p.set_surface_override_material(j, ov)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.layers = mi.layers
	mi.add_child(p)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## A coarse-LOD shadow caster that shares the skeleton of the skinned `body` (a sibling of it): the body itself stops casting.
static func skinned_proxy(body: MeshInstance3D, lod_bias := -1.0) -> MeshInstance3D:
	if lod_bias < 0.0:
		lod_bias = SKINNED_LOD_BIAS_W145 if lod_w145 else SKINNED_LOD_BIAS
	if body == null or body.mesh == null or body.get_parent() == null or body.skin == null:
		return null
	var p := MeshInstance3D.new()
	p.name = PROXY_NAME
	p.mesh = body.mesh
	p.skin = body.skin
	p.skeleton = body.skeleton                      # same parent, same relative path
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.lod_bias = lod_bias
	p.layers = body.layers
	p.extra_cull_margin = body.extra_cull_margin
	body.get_parent().add_child(p)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Shadow on / off for a model whose caster is `proxy` (or `mi` itself when it has no proxy).
static func set_enabled(mi: MeshInstance3D, proxy: MeshInstance3D, on: bool) -> void:
	if proxy != null:
		proxy.visible = on
	elif mi != null:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Indices (in the source mesh) of the surfaces that the shadow mesh of `src` holds, in order; every surface when nothing is dropped.
static func kept_surfaces(src: Mesh) -> Array[int]:
	var keep: Array[int] = []
	for s in src.get_surface_count():
		var mat := src.surface_get_material(s)
		if mat == null or not (StringName(mat.resource_name) in NO_SHADOW):
			keep.append(s)
	return keep


static func _shadow_mesh(src: Mesh) -> ArrayMesh:
	# Key by the resource path ("res://assets/models/car_sedan.glb::ArrayMesh_x"): a model that is instantiated again after its PackedScene was dropped comes back with NEW mesh
	# objects (new instance ids), so an instance-id key never hit and the cache grew by one mesh per car that was built (found by tests/bot_soak.gd). Code-made meshes have no path.
	var key: Variant = src.resource_path if src.resource_path != "" else src.get_instance_id()
	if src.has_meta(&"merge_key"):                          # w137 integration: built-per-spawn bodies (lamp surfaces merged in) share one caster per model
		key = "merge:%s" % src.get_meta(&"merge_key")
	if _meshes.has(key):
		return _meshes[key]
	var keep := kept_surfaces(src)
	var out: ArrayMesh = null
	if keep.size() > 1 and keep.size() < src.get_surface_count() and src.has_meta(&"merge_key"):
		out = _one_surface(src, keep)                       # w137 integration: a shadow / mirror pass needs no per-surface material: one draw instead of one per surface
	elif keep.size() > 0 and keep.size() < src.get_surface_count():
		out = ArrayMesh.new()
		for s in keep:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
			var mat := src.surface_get_material(s)
			out.surface_set_material(out.get_surface_count() - 1, mat)
	_meshes[key] = out
	return out


## The kept surfaces of `src` as ONE surface (the arrays every kept surface has, indices offset), wearing the first kept surface's material.
static func _one_surface(src: Mesh, keep: Array[int]) -> ArrayMesh:
	var parts := []
	for k in keep:
		parts.append(src.surface_get_arrays(k))
	var merged := []
	merged.resize(Mesh.ARRAY_MAX)
	for a in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		var all_have := true
		for p in parts:
			if p[a] == null or (p[a] as Variant).size() == 0:
				all_have = false
		if not all_have and a != Mesh.ARRAY_VERTEX:
			continue
		var acc: Variant = (parts[0][a] as Variant).duplicate()
		for i in range(1, parts.size()):
			acc.append_array(parts[i][a])
		merged[a] = acc
	var idx := PackedInt32Array()
	var base := 0
	for p in parts:
		var v: PackedVector3Array = p[Mesh.ARRAY_VERTEX]
		var ii: PackedInt32Array = p[Mesh.ARRAY_INDEX] if p[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		if ii.is_empty():
			for i in v.size():
				idx.append(base + i)
		else:
			for i in ii.size():
				idx.append(base + ii[i])
		base += v.size()
	merged[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged)
	out.surface_set_material(0, src.surface_get_material(keep[0]))
	return out
