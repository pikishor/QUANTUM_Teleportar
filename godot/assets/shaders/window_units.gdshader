shader_type spatial;
render_mode cull_back;
// w150: the joinery of every window near the player (window_units.gd): frame, mullions, transoms, sill and head, or the stone ring of a round-headed window. One mesh for every size:
// VERTEX.xy is a share of the opening, UV an offset in metres, so a bar keeps its thickness whatever the window. Instance: transform = the centre of the opening on the old wall plane
// (x along the wall, z out), COLOR = (width, height, style, roll), INSTANCE_CUSTOM.x = building index.
#include "res://assets/shaders/common.gdshaderinc"
#include "res://assets/shaders/arch.gdshaderinc"
#include "res://assets/shaders/daylight.gdshaderinc"
#include "res://assets/shaders/city_sun_shadow.gdshaderinc"
uniform sampler2D relief_data : filter_nearest, repeat_disable;
uniform vec4 frame_col[12];
uniform vec2 bars[12];              // mullions per 1.1 m (or fixed, negative), transoms
uniform bool ring = false;
varying flat vec3 v_col;
varying flat float v_part;
varying flat vec2 v_mr;
varying vec3 v_w;

void vertex() {
	int bi = int(INSTANCE_CUSTOM.x + 0.5);
	ivec2 tc = ivec2((bi % 64) * 4, bi / 64);
	vec4 d0 = texelFetch(relief_data, tc, 0);
	vec4 d1 = texelFetch(relief_data, tc + ivec2(1, 0), 0);
	vec4 d2 = texelFetch(relief_data, tc + ivec2(2, 0), 0);
	float rk = relief_k(vec3(d0.x, d1.x * 0.5, d0.y), vec3(d0.z, d1.x, d0.w) * 0.5);
	int st = int(clamp(COLOR.b, 0.0, 11.0) + 0.5);
	vec2 sz = COLOR.rg;
	float deep = arch_mat2[st].x;
	float part = UV2.x;
	vec3 p = vec3(VERTEX.xy * sz + UV, 0.0);
	float show = 1.0;
	v_col = frame_col[st].rgb;
	v_mr = vec2(0.1, 0.5);
	if (ring) {
		float rise = min(sz.x * 0.425, sz.y * 0.42);
		float r = UV.x;
		p.x = VERTEX.x * (sz.x * 0.5 + r);
		p.y = sz.y * 0.5 - rise + VERTEX.y * (rise + r);
		p.z = mix(-deep, 0.07, VERTEX.z);
		v_col = arch_trim[st].rgb * 0.9;
		v_mr = vec2(0.0, 0.8);
	} else if (part < 0.5) {
		p.z = -deep + VERTEX.z;
	} else if (part < 1.5) {                         // mullion number UV2.y of n
		float n = bars[st].x < 0.0 ? -bars[st].x : floor(sz.x / 1.1);
		n = min(n, 3.0);
		show = step(UV2.y + 0.5, n);
		p.x = ((UV2.y + 1.0) / (n + 1.0) - 0.5) * sz.x + UV.x;
		p.z = -deep + VERTEX.z;
	} else if (part < 2.5) {
		float n = bars[st].y;
		show = step(UV2.y + 0.5, n);
		p.y = (n < 1.5 ? 0.22 : (UV2.y + 1.0) / (n + 1.0) - 0.5) * sz.y + UV.y;
		p.z = -deep + VERTEX.z;
	} else {
		float front = part < 3.5 ? 0.13 : 0.07;
		p.z = mix(-deep, front, VERTEX.z);
		show = arch_trim[st].a * (part > 3.5 ? 1.0 - arch_mat2[st].w : 1.0);
		v_col = arch_trim[st].rgb * (0.8 + 0.2 * COLOR.a);
		v_mr = vec2(0.0, 0.85);
	}
	p.z *= rk;
	VERTEX = (show < 0.5 || rk < 0.02) ? vec3(0.0) : p;
	v_part = part;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (show < 0.5 || rk < 0.02) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float n = vnoise(v_w.xy * 3.0 + v_w.z * 2.0);
	vec3 col = v_col * (0.75 + 0.4 * n);
	float day = day_look;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float occ = 0.0;
	vec3 hk = vec3(1.0);
	if (hs_steps > 0.5) {
		float ndl = dot(nw, city_sun.xyz);
		if (ndl > 0.0) {
			occ = hs_occlusion(v_w + nw * 0.3, 2.4, length(VERTEX)) * smoothstep(0.0, 0.25, ndl);
		}
		hk = hs_light(occ, ndl) * (1.0 - hs_canyon_k * hs_canyon(v_w, nw));
	}
	ALBEDO = min(col * mix(0.34, 0.72, day), vec3(0.7)) * hk;
	METALLIC = v_mr.x;
	ROUGHNESS = v_mr.y;
}
