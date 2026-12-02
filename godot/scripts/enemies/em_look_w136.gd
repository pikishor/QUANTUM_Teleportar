class_name EmLookW136
extends RefCounted
## WAVE 136 (w136-leftovers, wave 135 "found, not fixed"): the classic EnemyManager monsters wore a third-party cartoon pack (googly eyes, horns, a halo and pitchfork devil: the toy
## look beside the realistic city) and the overseer and the four verb bosses (smelter, bulwark, hound, skimmer) were ONE model, the operative trooper, only tinted and scaled
## (critic w135: "five bosses on one model, same body, different colour", grade C). Each now has its own skinned Blender body made with the wave 135 enemy kit
## (tools/blender/creaturekit/species_w136.py -> assets/models/foes/em136_<type>.glb: rounded armour plates, joints, pistons, glow details, metallic / roughness per piece,
## detail normal maps, mesh LODs from the import) and the clips idle walk run attack hit dead, which Operative plays by what the AI does (Operative._animate_clips).
## Same cfg scale as before, so the hit capsules, speeds and attacks are unchanged; the muzzle is where each body's own gun / maw / staff is.
## W136E_OLD=1 (or `on = false`): the old cartoon bodies and the shared trooper, the flat shield card and the blobby titan (wave 135).

static var on := OS.get_environment("W136E_OLD") != "1"

const FOE_DIR := "res://assets/models/foes/"
const BODY := {
	&"brute": &"em136_brute", &"stalker": &"em136_stalker", &"walker": &"em136_walker", &"pouncer": &"em136_pouncer", &"mender": &"em136_mender",
	&"overseer": &"em136_overseer", &"smelter": &"em136_smelter", &"bulwark": &"em136_bulwark", &"hound": &"em136_hound", &"skimmer": &"em136_skimmer",
	&"phasewright": &"em136_phasewright",
}
## Where the shots leave each body (model space at scale 1, x right, y up, -z forward; printed by tools/blender/model_foes_w136.py).
const MUZZLE := {
	&"em136_brute": Vector3(0.621, 1.287, -1.521), &"em136_stalker": Vector3(0.44, 1.26, -1.398), &"em136_walker": Vector3(0.0, 2.16, 0.2),
	&"em136_pouncer": Vector3(0.0, 1.5, -0.5), &"em136_mender": Vector3(0.44, 1.936, -0.753), &"em136_overseer": Vector3(0.49, 1.407, -1.684),
	&"em136_smelter": Vector3(0.725, 1.14, -1.423), &"em136_bulwark": Vector3(0.42, 1.8, -0.54), &"em136_hound": Vector3(0.0, 1.139, -1.615),
	&"em136_skimmer": Vector3(0.0, 0.27, -1.55), &"em136_phasewright": Vector3(0.0, 1.42, -0.3),
}
## Roster species rebuilt again in wave 136 (RosterLookW135.gltf_for takes these first): the shield bearer with a real curved tower shield (its own skinned "Shield" node) instead of
## the flat hex card, the mountain titan as faceted stone strata instead of smooth blobs.
const ROSTER := {&"shield_bearer": &"r136_shield_bearer", &"mountain_titan": &"r136_mountain_titan"}
## Bodies whose attack is a lunge / strike (the attack clip plays at each attack); the gunners keep their aim pose and only walk / idle / flinch.
const MELEE: Array[StringName] = [&"em136_stalker", &"em136_pouncer", &"em136_hound", &"em136_brute"]

## Mesh LOD bias of the wave 136 bodies (and the r136 roster bodies, RosterHuman.attach_creature): < 1 steps to the importer's lower LODs sooner. The bodies are 4-6k
## triangles up close; at the 15-25 m of a street fight their halves read the same (the perf scene's roster group: MED 282 121 total triangles at bias 1, 280 063 at 0.5, budget 280 000; 0.25 takes about 1-2k more per body off).
const LOD_BIAS := 0.25

static var _scenes := {}
static var _looped := {}


## The Blender body of an EnemyManager type (&"" = none: the type keeps what it had).
static func body_for(type: StringName) -> StringName:
	return BODY.get(type, &"") if on else &""


## The body of `type`, ready to add (material, looping clips, a Muzzle node); null when the type has none or the file is missing.
static func make(type: StringName, tint: Color) -> Node3D:
	var gid := body_for(type)
	if gid == &"":
		return null
	var path := FOE_DIR + String(gid) + ".glb"
	if not _scenes.has(gid):
		_scenes[gid] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[gid]
	if ps == null:
		return null
	var root := ps.instantiate() as Node3D
	root.name = "EmBody"
	root.set_meta(&"em136", gid)
	var mat := RosterLookW135.material(tint, 0.5)
	mat.set_shader_parameter(&"body_h", 2.2)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = mat
		mi.extra_cull_margin = 2.0
		mi.lod_bias = LOD_BIAS
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # as the roster bodies: no shadow pass per foe
	var ap := player_of(root)
	if ap != null:
		for clip: StringName in [&"idle", &"walk", &"run"]:
			var key := StringName("%s/%s" % [gid, clip])
			if ap.has_animation(clip) and not _looped.has(key):
				ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				_looped[key] = true
		if ap.has_animation(&"idle"):
			ap.play(&"idle")
	var mz := Node3D.new()
	mz.name = "Muzzle"
	mz.position = MUZZLE.get(gid, Vector3(0.0, 1.3, -0.6))
	root.add_child(mz)
	return root


static func player_of(root: Node) -> AnimationPlayer:
	if root == null or not root.has_meta(&"em136"):
		return null
	for n in root.find_children("*", "AnimationPlayer", true, false):
		return n as AnimationPlayer
	return null


static func is_melee(root: Node) -> bool:
	return root != null and root.has_meta(&"em136") and MELEE.has(StringName(root.get_meta(&"em136")))


static func material_of(root: Node) -> ShaderMaterial:
	if root == null:
		return null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		return (n as MeshInstance3D).material_override as ShaderMaterial
	return null
