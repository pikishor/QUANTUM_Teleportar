class_name RoomsTex
extends RefCounted
## w150-rooms: binds the rooms' texture arrays (assets/textures/rooms, Poly Haven CC0) to a room material (shaders/rooms_tex.gdshaderinc).

const ALBEDO := "res://assets/textures/rooms/rooms_albedo.webp"
const NORMAL := "res://assets/textures/rooms/rooms_normal.webp"


static func bind(mat: ShaderMaterial) -> bool:
	if not ResourceLoader.exists(ALBEDO) or not ResourceLoader.exists(NORMAL):
		return false
	mat.set_shader_parameter(&"rt_alb", load(ALBEDO))
	mat.set_shader_parameter(&"rt_nor", load(NORMAL))
	return true
