// w150-rooms: the real surface textures of rooms (Poly Haven, CC0, docs/THIRD_PARTY.md), two texture arrays shared by the room shaders.
// Layers: 0 wood floor, 1 carpet, 2 floor tile, 3 plaster, 4 marble, 5 concrete, 6 wall tile, 7 furniture wood, 8 leather, 9 plywood.
// The albedo is neutral detail around mid grey (multiply by 2): the room's own colour tints it. World-space planar mapping on the face's dominant axis.
uniform sampler2DArray rt_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rt_nor : hint_normal, filter_linear_mipmap, repeat_enable;

// returns the albedo multiplier; n (world) is bent by the normal map
vec3 rooms_surf(vec3 p, inout vec3 n, float layer, float scale, float strength) {
	vec3 an = abs(n);
	vec2 uv;
	vec3 tx;
	vec3 ty;
	if (an.y > an.x && an.y > an.z) {
		uv = p.xz;
		tx = vec3(1.0, 0.0, 0.0);
		ty = vec3(0.0, 0.0, -1.0);
	} else if (an.x > an.z) {
		uv = vec2(-p.z * sign(n.x), -p.y);
		tx = vec3(0.0, 0.0, -sign(n.x));
		ty = vec3(0.0, 1.0, 0.0);
	} else {
		uv = vec2(p.x * sign(n.z), -p.y);
		tx = vec3(sign(n.z), 0.0, 0.0);
		ty = vec3(0.0, 1.0, 0.0);
	}
	uv /= scale;
	vec3 nm = texture(rt_nor, vec3(uv, layer)).rgb * 2.0 - 1.0;
	n = normalize(n + (tx * nm.x + ty * nm.y) * strength);
	vec3 a = texture(rt_alb, vec3(uv, layer)).rgb;
	// source_color linearised mid grey (0.5 srgb) is 0.214
	return a / 0.214;
}

// the mean of a layer's detail (its smallest mip)
vec3 rooms_mean(float layer) {
	return textureLod(rt_alb, vec3(0.5, 0.5, layer), 12.0).rgb / 0.214;
}
