shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, depth_draw_opaque, cull_disabled;
// The surfaces of the TEST GROUNDS (wave 131, scripts/testarea/test_area_art.gd): one mesh, one draw. UV.x = the surface (0 concrete slabs, 1 asphalt, 2 gravel, 3 dirt, 4 paint / markings,
// 5 rubber mat, 6 steel deck, 7 mown turf), COLOR = the tint (the paint colour for markings). Every surface is procedural from the world position: slab joints and stains, aggregate, tyre marks, pebbles,
// ruts; wet in the rain, a little darker at night.
#include "res://assets/shaders/land_common.gdshaderinc"

varying vec3 wpos;
varying flat float kind;

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(lc_hash12(i), lc_hash12(i + vec2(1.0, 0.0)), f.x), mix(lc_hash12(i + vec2(0.0, 1.0)), lc_hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vn(p) * 0.5 + vn(p * 2.03) * 0.3 + vn(p * 4.1) * 0.2;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = floor(UV.x + 0.5);
}

void fragment() {
	vec2 q = wpos.xz;
	vec3 tint = COLOR.rgb;
	vec3 col = tint;
	float rough = 0.9;
	float n = fbm(q * 0.12);
	float fine = vn(q * 9.0);
	if (kind < 0.5) {                                // concrete slabs, 5 m joints, stains, a few cracks
		vec2 cell = fract(q / 5.0);
		float joint = 1.0 - smoothstep(0.0, 0.012, min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y)));
		float slab = lc_hash12(floor(q / 5.0));
		col = tint * (0.88 + 0.16 * slab) * (0.86 + 0.22 * n) * (0.94 + 0.10 * fine);
		col *= 1.0 - joint * 0.45;
		float stain = smoothstep(0.62, 0.8, fbm(q * 0.05 + 7.0));
		col *= 1.0 - stain * 0.22;
		float crack = smoothstep(0.03, 0.0, abs(vn(q * 0.7 + slab * 13.0) - 0.5)) * step(0.7, slab);
		col *= 1.0 - crack * 0.35;
		rough = 0.82;
	} else if (kind < 1.5) {                         // asphalt: aggregate, tyre polish in the middle of the lane, patches
		float agg = step(0.86, lc_hash12(floor(q * 14.0)));
		col = tint * (0.80 + 0.30 * n) * (0.92 + 0.12 * fine) + vec3(0.05) * agg;
		float patch_m = smoothstep(0.66, 0.7, fbm(q * 0.03 + 3.0));
		col *= 1.0 - patch_m * 0.18;
		rough = 0.74 - 0.08 * n;
	} else if (kind < 2.5) {                         // gravel
		float peb = lc_hash12(floor(q * 6.0));
		col = tint * (0.70 + 0.50 * peb) * (0.85 + 0.25 * n);
		rough = 0.95;
	} else if (kind < 3.5) {                         // dirt with ruts
		float rut = smoothstep(0.6, 1.0, sin(q.x * 0.9 + n * 6.0) * sin(q.y * 0.21));
		col = tint * (0.78 + 0.36 * n) * (0.92 + 0.12 * fine) * (1.0 - rut * 0.18);
		rough = 0.97;
	} else if (kind < 4.5) {                         // paint: worn a little
		float wear = smoothstep(0.55, 0.85, fbm(q * 0.9));
		col = tint * (1.0 - wear * 0.35) * (0.95 + 0.08 * fine);
		rough = 0.6;
	} else if (kind < 5.5) {                         // rubber mat
		col = tint * (0.9 + 0.15 * fine);
		rough = 0.92;
	} else if (kind > 6.5) {                         // mown turf: light and dark stripes, clover patches, worn spots
		float stripe = step(0.5, fract(q.x / 8.0));
		float clover = smoothstep(0.55, 0.75, fbm(q * 0.08 + 11.0));
		col = tint * (0.86 + 0.16 * stripe) * (0.82 + 0.3 * n) * (0.92 + 0.14 * fine);
		col = mix(col, tint * vec3(0.85, 1.05, 0.7), clover * 0.35);
		float worn = smoothstep(0.7, 0.85, fbm(q * 0.02 + 5.0));
		col = mix(col, vec3(0.36, 0.3, 0.2), worn * 0.4);
		rough = 0.95;
	} else {                                         // steel deck plates: diamond tread
		vec2 d = fract(q * 3.0);
		float tread = smoothstep(0.08, 0.0, abs(d.x - d.y)) + smoothstep(0.08, 0.0, abs(d.x + d.y - 1.0));
		col = tint * (0.82 + 0.18 * n) * (1.0 + tread * 0.25);
		rough = 0.45;
		METALLIC = 0.6;
	}
	col *= 1.0 - 0.30 * wetness;
	col *= mix(vec3(1.0), vec3(0.62, 0.68, 0.86), night * 0.5);
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.2, wetness * 0.8);
	SPECULAR = 0.35;
}
