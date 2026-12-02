class_name RosterLookW135
extends RefCounted
## WAVE 135 (w135-enemies, owner round 9 item 5: "some of them look lego based"): the ten roster-2 enemies and the four titan bosses whose bodies were procedural primitives (RosterKit: 4-6 sided tubes, boxes,
## ellipsoids, flat vertex colour) now wear skinned Blender bodies (tools/blender/creaturekit/species_w135.py -> assets/models/foes/r135_<id>.glb: rounded armour plates, joints, pistons,
## glowing details, clips idle walk run attack hit dead) with real materials (assets/shaders/foe_creature_w135.gdshader: metallic / roughness per piece, detail normal maps).
## Same sizes, palettes and weak-point places as the old bodies, so hit spheres, muzzles, telegraphs and role colours are unchanged. Mesh LODs: the glb import (generate_lods).
## W135_OLD=1 (or `on = false`): the old procedural bodies.

static var on := OS.get_environment("W135_OLD") != "1"

const BODY := {
	&"hiveling": &"r135_hiveling", &"shield_bearer": &"r135_shield_bearer", &"jet_elite": &"r135_jet_elite", &"veil_stalker": &"r135_veil_stalker",
	&"plate_brute": &"r135_plate_brute", &"beam_sniper": &"r135_beam_sniper", &"strider": &"r135_strider", &"crawler": &"r135_crawler",
	&"wasp_drone": &"r135_wasp_drone", &"auto_turret": &"r135_auto_turret",
	&"mountain_titan": &"r135_mountain_titan", &"mech_colossus": &"r135_mech_colossus", &"sea_leviathan": &"r135_sea_leviathan", &"air_gunship": &"r135_air_gunship",
}
const SHADER := preload("res://assets/shaders/foe_creature_w135.gdshader")
const DETAIL_HARD := preload("res://assets/textures/foe_w135_detail_hard.png")
const DETAIL_SKIN := preload("res://assets/textures/foe_w135_detail_skin.png")


## The Blender body id of a roster species (&"" = none: the species keeps what it had).
static func gltf_for(sid: StringName) -> StringName:
	if on and EmLookW136.on and EmLookW136.ROSTER.has(sid):          # w136-leftovers: the shield bearer's real tower shield, the mountain titan's second pass
		return EmLookW136.ROSTER[sid]
	return BODY.get(sid, &"") if on else &""


static func is_w135(gid: StringName) -> bool:
	return String(gid).begins_with("r135_") or String(gid).begins_with("r136_")


## The material of a rebuilt body: the creature look rules (glow mask, dissolve, cloak, shield, damage states) plus metallic / roughness and the detail normal maps.
static func material(glow: Color, shell := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.resource_name = "FoeCreatureW135"
	m.set_shader_parameter(&"glow", Vector3(glow.r, glow.g, glow.b))
	m.set_shader_parameter(&"shell", shell)
	m.set_shader_parameter(&"detail_hard", DETAIL_HARD)
	m.set_shader_parameter(&"detail_skin", DETAIL_SKIN)
	m.set_shader_parameter(&"detail_k", 1.0 if Game.quality >= 1 else 0.6)
	return m


## The plate brute's breakable plate of `side` (front / left / right) when its body is the rebuilt one: the glb node Plate_<side> (skinned on the same skeleton), shown again
## for a reused body. null = none (the caller builds the old RosterKit plate).
static func plate_node(c: Node3D, side: StringName) -> MeshInstance3D:
	var model := c.get(&"model") as Node3D
	if model == null:
		return null
	var n := model.find_child("Plate_" + String(side) + "*", true, false) as MeshInstance3D
	if n != null:
		n.visible = true
	return n
