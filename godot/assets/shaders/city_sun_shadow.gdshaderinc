// w143-visuals-world: sun shadows of the city's buildings from a baked height map (CitySunShadow, 2 m per texel), every tier.
// LOW has no shadow maps at all and MED's end at 55 m, so the whole city was lit like a toy box: every street in full sun, no canyon.
// A few taps of a tiny R8 texture march from the pixel towards the sun; a building taller than the ray at that distance shades the pixel.
// No draw, no triangle. Where a real shadow map already covers the view (MED within 55 m, HIGH within 130 m) the march fades out.
uniform sampler2D hs_map : filter_linear, repeat_disable, hint_default_black;     // r = building height / 510 m
uniform vec4 hs_rect = vec4(-1104.0, -1104.0, 2208.0, 2208.0);                    // x0, z0, width, depth of the height map
uniform float hs_steps = 0.0;                                                      // taps along the ray (0 = off)
uniform float hs_near = 0.0;                                                       // metres covered by the real shadow map: the march fades in beyond (0 = no shadow map, LOW)
uniform vec3 hs_tint : source_color = vec3(0.34, 0.40, 0.54);                     // what is left of a sunlit surface in the shade (cool: the sky fills it)
uniform vec3 hs_sun : source_color = vec3(1.24, 1.13, 0.97);                       // a surface the sun reaches head-on: warm key light against the cool shade
uniform float hs_canyon_k = 0.45;                                                  // how dark the bottom of a deep street canyon gets (sky light it no longer sees)
global uniform vec4 city_sun;                                                      // xyz towards the sun, w = strength (0 at night, DayNight)

float hs_height(vec2 xz) {
	return texture(hs_map, (xz - hs_rect.xy) / hs_rect.zw).r * 510.0;
}

// 0 = in the sun, 1 = in a building's shade. `wp` world position, `t0` first tap (metres, clears the pixel's own wall), `dist` metres to the camera.
float hs_occlusion(vec3 wp, float t0, float dist) {
	if (hs_steps < 0.5 || city_sun.w < 0.002 || city_sun.y < 0.03) {
		return 0.0;
	}
	float fade = hs_near > 0.0 ? smoothstep(hs_near * 0.7, hs_near, dist) : 1.0;
	if (fade <= 0.0) {
		return 0.0;
	}
	float hl = max(length(city_sun.xz), 1e-3);
	vec2 s = city_sun.xz / hl;
	float k = city_sun.y / hl;                                   // metres of height the ray gains per metre along the ground
	float reach = clamp((130.0 - wp.y) / k, 8.0, 220.0);         // no building is taller than 130 m: the ray is clear past that
	float occ = 0.0;
	for (int i = 1; i <= 12; i++) {
		if (float(i) > hs_steps) {
			break;
		}
		float f = float(i) / hs_steps;
		float t = t0 + reach * f * f;
		float above = hs_height(wp.xz + s * t) - (wp.y + t * k);
		occ = max(occ, smoothstep(-0.5, 1.5 + 0.035 * t, above));  // the penumbra widens with the distance to the caster
	}
	return occ * city_sun.w * fade;
}

// Albedo multiplier: the cool shade where occluded, the warm key where the sun reaches the surface (`ndl` = cosine to the sun, 0 for a wall facing away).
vec3 hs_light(float occ, float ndl) {
	float key = (1.0 - occ) * clamp(ndl, 0.0, 1.0) * city_sun.w * step(0.5, hs_steps);
	return mix(vec3(1.0), hs_tint, occ) * mix(vec3(1.0), hs_sun, key);
}

// Street canyon: how much of the sky a wall point sees past the buildings across the street (taps 14 m and 30 m out along the wall's normal).
// 0 = open sky, up to 1 = the far side towers over it. The lower floors of a narrow street sit in the dim, the tops catch the light: day and night.
float hs_canyon(vec3 wp, vec3 wn) {
	if (hs_steps < 0.5 || abs(wn.y) > 0.5) {
		return 0.0;
	}
	vec2 d = normalize(wn.xz + vec2(1e-5));
	float a = (hs_height(wp.xz + d * 14.0) - wp.y) / 14.0;      // slope up to the roof line across the street
	float b = (hs_height(wp.xz + d * 30.0) - wp.y) / 30.0;
	float sl = max(max(a, b), 0.0);
	return clamp(sl / (1.0 + sl), 0.0, 1.0);                    // sine of the elevation of the far roof line: the share of the half sky it hides
}

// The ground between buildings: the foot of a wall (the map's own filter spreads a roof about one texel, 2 m, past the wall: contact shade where the
// building meets the pavement) and the sky the street sees between the blocks (four taps 16 m out). 0 = open, towards 1 = a deep dim canyon floor.
float hs_ground_ao(vec2 xz) {
	if (hs_steps < 0.5) {
		return 0.0;
	}
	float foot = smoothstep(0.0, 8.0, hs_height(xz));
	float sky = 0.0;
	sky += hs_height(xz + vec2(16.0, 0.0));
	sky += hs_height(xz - vec2(16.0, 0.0));
	sky += hs_height(xz + vec2(0.0, 16.0));
	sky += hs_height(xz - vec2(0.0, 16.0));
	float sl = sky * 0.25 / 16.0;
	return max(0.75 * foot, clamp(sl / (1.0 + sl), 0.0, 1.0) * hs_canyon_k);
}
