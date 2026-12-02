shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
// RIVERS and LAKES (WaterWorld): one mesh for all inland water. UV = river-space metres (along the river, across it from the centre line; lakes: world x, z), UV2 = (current
// speed / 5 m/s (0 on lakes), distance across the water: 0 on the centre line or the middle of a lake, 1 on the bank), TANGENT = the flow direction. Ripples are noise in river
// space advected along the river, so they run downstream, stretch along the flow and bend with the bends. Two ripple layers are advected along the flow, so the surface
// visibly runs downstream, fast water gets white streaks, the banks get a foam edge and shallows turn turquoise. No textures.

uniform vec4 deep_col : source_color = vec4(0.02, 0.17, 0.26, 1.0);
uniform vec4 shallow_col : source_color = vec4(0.11, 0.42, 0.45, 1.0);
uniform vec4 foam_col : source_color = vec4(0.88, 0.94, 1.0, 1.0);
uniform vec4 sky_col : source_color = vec4(0.22, 0.36, 0.52, 1.0);
uniform float wtime = 0.0;
uniform int detail = 2;
// w136-world (WorldLookW136.water): 1 = the river no longer reads as a road: the bank foam is broken lace (not a white kerb line), the white streaks only on real rapids,
// a depth gradient across the whole width (teal shallows, a dark green-blue channel), the sky of the hour (sky_col set from the Environment every frame) mirrored by a fresnel
// that grows at grazing views, and the edge clear enough to show the bed. 0 = the wave 135 look (W136W_OLD=1).
uniform float look136 = 0.0;
varying vec3 wp;
varying vec2 vrs;        // river-space coordinates in metres
varying vec2 vsb;        // speed / 5, bank
varying vec2 vtan;       // flow direction in world xz

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);          // Hoskins hash12: stays precise for world coordinates in the thousands
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vrs = UV;
	vsb = UV2;
	vtan = TANGENT.xz;
}

void fragment() {
	float t = wtime;
	float spd = vsb.x * 5.0;
	float bank = clamp(vsb.y, 0.0, 1.0);
	bool still = spd < 0.05;
	vec2 p = vrs;
	vec2 T = normalize(vtan + vec2(0.0001, 0.0));
	vec2 B = vec2(-T.y, T.x);
	float rip_fade = 1.0 - smoothstep(30.0, 200.0, length(VERTEX));
	// wave 112: the surface is a sum of five travelling sine waves (a Gerstner-lite normal): directions, wavelengths 0.7 .. 6 m, slopes 2 .. 6 %. The first version (value-noise gradients) read as
	// dark round dimples with bright rims, the second as a quilt; waves have no blobs. On a river the wave vectors lie in river space (x along, y across) and ride the current downstream.
	float adv = still ? 0.0 : spd;
	vec2 g = vec2(0.0);
	vec2 pw = p + vec2(vnoise(p * 0.045) - 0.5, vnoise(p * 0.045 + 7.3) - 0.5) * 11.0;           // warped, so the waves never line up into a grid
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float ang = (still ? 0.35 : 0.0) + fi * 1.27 + (still ? 0.0 : (mod(fi, 2.0) < 0.5 ? 0.45 : -0.55));
		vec2 dv = vec2(cos(ang), sin(ang));
		float wl = (still ? 6.0 : 4.2) / (1.0 + fi * (still ? 1.2 : 1.05));
		float kk = 6.2831853 / wl;
		float sl = (still ? 0.060 : 0.050) / (1.0 + fi * 0.32);
		float sp_i = (still ? 0.9 : 0.6) + fi * 0.32;
		float ph = dot(pw, dv * kk) - t * (sp_i + adv * kk * dv.x);                 // advected by the current: K.U + omega
		float fade_i = (i >= 3) ? (1.0 - smoothstep(10.0, 55.0, length(VERTEX))) : (1.0 - smoothstep(20.0, 150.0, length(VERTEX)));
		float am = 0.55 + 0.9 * vnoise(p * 0.11 + fi * 3.7);                          // patches of calm and of chop
		g += dv * (sl * 0.8 * am * cos(ph + fi * 2.3)) * fade_i;
	}
	float n1 = vnoise(p * vec2(still ? 0.22 : 0.16, 0.34) - vec2(t * (still ? 0.12 : spd) * 0.1, 0.0));
	float n2 = vnoise(p * vec2(still ? 1.1 : 0.55, 1.5) - vec2(t * (still ? 0.12 : spd) * 0.9, 0.0) + 9.0);
	vec2 gw = T * g.x + B * g.y;
	vec3 n = normalize(vec3(-gw.x, 1.0, -gw.y));
	float inner = 1.0 - bank;
	vec3 col = mix(shallow_col.rgb, deep_col.rgb, smoothstep(0.0, 0.8, inner));
	float foam = smoothstep(0.80, 0.97, bank) * (0.45 + 0.7 * n1);
	foam = max(foam, smoothstep(2.4, 4.5, spd) * smoothstep(0.62, 0.9, n1 * 0.55 + n2 * 0.55) * 0.55);
	if (look136 > 0.5) {
		// depth across the whole width (the bed shelves to a channel), patches of weed-dark water, lace foam where the water meets the bank and only on rapids
		float ch = smoothstep(0.0, 1.0, inner);
		col = mix(shallow_col.rgb * vec3(0.95, 1.05, 0.9), deep_col.rgb * vec3(0.8, 1.05, 0.95), ch);
		col *= 0.9 + 0.2 * vnoise(p * vec2(0.035, 0.09) + 3.0);
		float lace = smoothstep(0.6, 0.85, n2 * 0.6 + n1 * 0.5) * smoothstep(0.9, 0.985, bank) * (1.0 - smoothstep(0.985, 1.0, bank));
		foam = lace * 0.5 + smoothstep(3.6, 5.5, spd) * smoothstep(0.8, 0.97, n1 * 0.55 + n2 * 0.55) * 0.22;
	}
	foam = clamp(foam, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, sky_col.rgb, fres * mix(0.3, 0.75, look136));
	col = mix(col, foam_col.rgb, foam);
	if (!FRONT_FACING) {
		col = deep_col.rgb * 1.5 + vec3(0.02, 0.07, 0.09);
	}
	ALBEDO = col;
	ALPHA = clamp(mix(mix(0.55, 0.3, look136), 0.93, mix(inner, smoothstep(0.0, 0.7, inner), look136)) * (1.0 - smoothstep(0.93, 1.0, bank)) + foam * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(0.08, 0.55, foam);
	SPECULAR = 0.7;
	EMISSION = col * 0.09 + foam * foam_col.rgb * 0.1;
}
