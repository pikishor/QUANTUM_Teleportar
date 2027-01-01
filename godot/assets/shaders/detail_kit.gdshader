shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// w150: ONE material for the modelled architecture near the player (arch_detail.gd), the stations (station_kit.gd) and the trains (train_art.gd). Merged meshes, no UVs: every surface is
// mapped from three sides in the mesh's own space (so nothing swims on a moving train). COLOR.rgb = paint (linear, day strength), COLOR.a = (code + 3) / 24:
//   0..9 the wall textures (arch_styles.gd LAYERS: brick, dark brick, ashlar, stone tile, concrete, plaster, metal sheet, granite, worn plaster, rustic stone)
//   10 painted metal  11 glass  12 lamp  13 cloth  14 rubber, ballast dirt  15 bare steel  16 glossy coach paint  17 glass into a lit room  18 screen with text rows  19 plants
// UV.x: brightness of a lamp / screen seed.  UV.y: extra dirt 0..1 (the foot of a train, a wheel).
#include "res://assets/shaders/common.gdshaderinc"
#include "res://assets/shaders/arch.gdshaderinc"
#include "res://assets/shaders/city_sun_shadow.gdshaderinc"
#include "res://assets/shaders/daylight.gdshaderinc"
global uniform float wetness;
global uniform float night;
uniform sampler2D metal_a : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float metal_k = 0.0;
uniform float night_dim = 0.34;              // the city's surfaces wear night paint; `1.0` for things outside that scheme
uniform float day_gain = 2.5;                // how much brighter the paint is by day
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_black;      // the lamps and neon of the street on the ground (city_ground.gd)
uniform vec4 light_rect = vec4(-1104.0, -1104.0, 2208.0, 2208.0);
uniform vec3 warm = vec3(1.0);               // the district's wall tint
uniform vec3 lot_half = vec3(0.0);           // arch_detail.gd: half size of the building's box (0 = no distance fade)
uniform vec3 lot_mid = vec3(0.0);
uniform float fade_out = 1.0;                // 0 .. 1 share of the mesh that shows (dither)
uniform vec3 cut_min = vec3(0.0);             // the open walk-in shop (shop_fronts.gd): its own front stands there
uniform vec3 cut_max = vec3(0.0);
uniform float tier = 1.0;                    // 0 LOW: no normal tap, no rooms

varying vec3 v_p;
varying vec3 v_n;
varying vec3 v_w;
varying vec2 v_lot;

void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_lot = UV2;
}

float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (fade_out < 0.995 && ign(FRAGCOORD.xy) > fade_out) {
		discard;
	}
	if (all(greaterThan(v_w, cut_min)) && all(lessThan(v_w, cut_max))) {
		discard;
	}
	int code = int(floor(COLOR.a * 24.0 - 3.0 + 0.5));
	vec3 n = normalize(v_n);
	vec3 an = abs(n);
	float dist = length(VERTEX);
	// the face's own plane coordinates: along the wall and up, or across the floor
	vec2 uv = an.y > 0.7 ? v_p.xz : (an.x > an.z ? vec2(-v_p.z * sign(n.x), v_p.y) : vec2(v_p.x * sign(n.z), v_p.y));
	vec3 col = COLOR.rgb * warm;
	float rough = 0.7;
	float metal = 0.0;
	float spec = 0.5;
	vec3 emit = vec3(0.0);
	float day = day_look;
	float wet = clamp(wetness, 0.0, 1.0);
	float ng = vnoise(uv * 0.9 + 3.0) * 0.6 + vnoise(uv * 4.3) * 0.4;
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float nv = clamp(-dot(vw, nw), 0.0, 1.0);
	float k_paint = mix(night_dim, night_dim * day_gain, day);
	if (code <= 9) {
		float layer = float(code);
		vec2 tuv = uv / arch_tile[code];
		if (arch_tex > 0.5) {
			vec4 ta = texture(arch_a, vec3(tuv, layer));
			col *= 2.0 * ta.rgb * (0.82 + 0.36 * ng);
			rough = ta.a;
			if (arch_nrm > 0.5 && dist < 60.0) {
				vec4 tn = texture(arch_n, vec3(tuv, layer));
				col *= mix(1.0, tn.b, 0.7);
				vec3 tx = an.y > 0.7 ? vec3(1.0, 0.0, 0.0) : (an.x > an.z ? vec3(0.0, 0.0, -sign(n.x)) : vec3(sign(n.z), 0.0, 0.0));
				vec3 ty = an.y > 0.7 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
				vec3 dn = (tx * (tn.r - 0.5) + ty * (tn.g - 0.5)) * 1.6 * (1.0 - smoothstep(35.0, 60.0, dist));
				NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(dn, 0.0)).xyz);
			}
		}
		metal = code == 6 ? 0.35 : 0.0;
		col *= 1.0 - 0.35 * smoothstep(0.55, 0.9, vnoise(vec2(uv.x * 2.1, uv.y * 0.18) + 7.0)) * step(an.y, 0.7);      // rain streaks
		rough = mix(rough, 0.35, wet * 0.5);
	} else if (code == 10 || code == 16) {
		float chip = smoothstep(0.72, 0.80, vnoise(uv * 9.0) * 0.6 + vnoise(uv * 31.0) * 0.4);
		if (metal_k > 0.5) {
			col *= mix(vec3(1.0), 2.0 * texture(metal_a, uv * 0.8).rgb, code == 16 ? 0.12 : 0.4);
		}
		col = mix(col * (0.88 + 0.22 * ng), vec3(0.16, 0.12, 0.10), code == 16 ? 0.0 : chip * 0.25);
		rough = code == 16 ? 0.24 + 0.18 * ng : 0.48 + 0.2 * ng;
		metal = code == 16 ? 0.10 : 0.35;
		if (code == 16) {                       // coach paint mirrors the sky
			emit += day_reflection(reflect(vw, nw), 0.5, 0.3, 0.0) * (0.05 + 0.55 * pow(1.0 - nv, 4.0)) * day;
		}
	} else if (code == 11 || code == 17) {
		float fr = 0.06 + 0.94 * pow(1.0 - nv, 4.0);
		vec3 sky = mix(vec3(0.03, 0.045, 0.065), day_reflection(reflect(vw, nw), 0.5, 0.2, 1.0), day);
		vec3 room = vec3(1.0, 0.72, 0.42) * (0.05 + 0.25 * night) * (0.6 + 0.5 * ng);
		emit = sky * (0.16 + 0.84 * fr) + (code == 17 ? room * (1.0 - fr) : vec3(0.0));
		col = col * 0.06;
		rough = 0.06;
		metal = 0.0;
	} else if (code == 12) {
		emit = col * (0.55 + 1.9 * max(night, UV.x));
		col *= 0.4;
		rough = 0.4;
	} else if (code == 13) {
		float weave = 0.9 + 0.1 * sin(uv.x * 140.0) * sin(uv.y * 140.0) * (1.0 - smoothstep(2.0, 6.0, dist));
		col *= weave * (0.85 + 0.3 * ng);
		rough = 0.95;
	} else if (code == 14) {
		col *= 0.7 + 0.5 * ng;
		rough = 0.9;
	} else if (code == 15) {
		float brushed = vnoise(vec2(uv.x * 3.0, uv.y * 60.0));
		col *= 0.8 + 0.3 * brushed;
		rough = 0.32 + 0.2 * ng;
		metal = 0.75;
		emit += day_reflection(reflect(vw, nw), 0.5, 0.3, 0.0) * 0.12 * day * col;
	} else if (code == 18) {
		vec2 g = uv * vec2(22.0, 15.0);
		float row = floor(g.y);
		float ch = step(0.35, hash12(floor(g) + row * 3.1 + UV.x * 13.0)) * step(0.18, fract(g.y)) * step(fract(g.y), 0.8) * step(0.15, fract(g.x)) * step(0.3, hash11(row * 1.7 + UV.x));
		emit = mix(vec3(0.01, 0.014, 0.02), col, ch) * 1.5;
		col = vec3(0.01);
		rough = 0.2;
	} else {
		col *= 0.55 + 0.9 * vnoise(uv * 7.0);
		rough = 0.85;
	}
	if (UV.x > 0.001 && code != 12 && code != 18 && code != 11 && code != 17) {          // lit by its own room (the inside of a train, the underside of a station roof)
		emit += col * UV.x;
	}
	if (UV.y > 0.001) {                                  // brake dust and road dirt at the foot of things
		float d = clamp(UV.y * (0.6 + 0.8 * ng), 0.0, 1.0);
		col = mix(col, vec3(0.11, 0.085, 0.065), d * 0.8);
		rough = mix(rough, 0.95, d);
		metal *= 1.0 - d;
	}
	{                                                    // street light climbs the lower storeys
		vec3 pool = texture(light_map, (v_w.xz + nw.xz * 1.5 - light_rect.xy) / light_rect.zw).rgb;
		emit += col * pool * 0.75 * exp(-max(v_w.y, 0.0) / 6.0) * (code == 11 || code == 12 ? 0.0 : 1.0);
	}
	float occ = 0.0;
	vec3 hk = vec3(1.0);
	if (hs_steps > 0.5) {
		float ndl = dot(nw, city_sun.xyz);
		if (ndl > 0.0) {
			occ = hs_occlusion(v_w + nw * 0.35, 2.4, dist) * smoothstep(0.0, 0.25, ndl);
		}
		hk = hs_light(occ, ndl) * (1.0 - hs_canyon_k * hs_canyon(v_w, nw) * step(an.y, 0.5));
	}
	ALBEDO = min(col * k_paint, vec3(0.7)) * hk;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec * (1.0 - 0.7 * occ);
	EMISSION = emit;
}
