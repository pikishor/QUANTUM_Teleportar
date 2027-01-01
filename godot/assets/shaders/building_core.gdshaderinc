// Facade core shared by building.gdshader (lit) and building_mirror.gdshader (unshaded copy drawn under the wet ground).
//
// Geometry: every building is one or more "parts" of a unit mesh (x,z in [-0.5,0.5], y in [0,1]) scaled by the instance
// transform to (width, height, depth) metres. Vertex attributes describe the wall frame, so a stepped crown gets its own
// window grid:
//   walls (|NORMAL.y| < 0.5): UV  = (start, end) of the wall along its horizontal axis, in the signed coordinate used below
//                             UV2 = (y0, y1) vertical extent of the part (unit)
//   roofs / ledges (up faces): UV  = (xmin, zmin), UV2 = (xmax, zmax) of the face rectangle (unit); a ledge (the roof of a
//                              lower part around a setback) stores xmin - 100.
// Instance data: INSTANCE_CUSTOM = (seed 0..1, neon index 0..3, building style 0..11 (w150: arch_styles.gd), flag bits)
//                COLOR           = (wall tint rgb, probability that a window is lit)
// flag bits: 1 vertical corner light strips, 2 horizontal accent bands, 4 roof edge neon, 8 big LED screen, 16 rooftop beacon.
// The facade is laid out in metres (about 3.4 m bays, 3.6 m floors, a taller shop floor and a parapet), so windows always
// fit the wall exactly. Lit windows emit HDR colour (glow/bloom turns them into light).

#include "res://assets/shaders/common.gdshaderinc"
#include "res://assets/shaders/signage.gdshaderinc"

global uniform float wetness;
global uniform vec4 window_mood;                         // rgb tint of lit windows by hour, a = share still lit (LightingPolish)
global uniform float night;                             // 0 day .. 1 night (DayNight)

uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_black;     // lamp + neon pools baked on the ground
uniform vec4 light_rect = vec4(-1104.0, -1104.0, 2208.0, 2208.0);

#if defined(MIRROR) || defined(FAR)
const float detail = 0.0;
#else
uniform float detail : hint_range(0.0, 1.0) = 1.0;      // 0 = cheap (no relief, no interiors), 1 = full
#endif
uniform float emission_scale = 1.0;
#if !defined(MIRROR) && !defined(FAR)
#define SRF 1
#include "res://assets/shaders/surface_tex.gdshaderinc"
uniform sampler2D srf_brick_a : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;     // brick, 8 x 8 bricks of 0.46 x 0.22 m per tile
uniform sampler2D srf_brick_n : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D srf_wall_a : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;      // wall concrete, 2 m tile
uniform sampler2D srf_wall_n : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float srf_lo : hint_range(0.0, 1.0) = 0.0;       // LOW tier scanned facades (wave 99): the brick / wall ALBEDO tap only (512 px, no normal tap), fades with distance
uniform sampler2D srf_roof_a : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;      // roof gravel and tar, 2 m tile
uniform sampler2D srf_roof_n : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#endif
#include "res://assets/shaders/arch.gdshaderinc"
uniform float far_fade_start = 240.0;                   // windows melt into an average colour beyond this distance
uniform float far_fade_end = 800.0;
uniform float far_bands = 0.0;                          // w136-world (WorldLookW136): beyond far_fade_start the windows stay as box-filtered floor bands and columns (no shimmer: the average of a pixel's footprint), not one flat tone
#ifdef FAR
uniform vec2 lod_range = vec2(100000.0, 110000.0);      // distance LOD: a far tower sinks into the ground between these distances (ground plane)
#endif
// wave 122 (w122-shops): the building of the open walk-in shop is drawn by ShopFronts (one instance, the SHOP_CUT variant with the shop front cut out); here it is collapsed
uniform vec2 shop_hide = vec2(1e9, 1e9);                // lot centre (x, z) of that building
uniform float near_rooms = 0.0;                         // wave 122 (w122-shops): metres within which LOW / LOW+ (detail 0) still draw the room parallax of a window (interior mapping)
#if defined(SHOP_CUT) || defined(RELIEF)
uniform vec3 cut_min = vec3(0.0);                        // world box of the shop front opening (the glass and the door)
uniform vec3 cut_max = vec3(0.0);
#endif

const float FLOOR_H = 3.5;
const float GROUND_H = 5.0;
const float PARAPET_H = 1.2;
const float SIGN_Y0 = 3.9;                 // bottom of the shop sign band (0.8 m tall, above the awnings' top edge at 3.9 m)


varying flat vec3 v_scale;
varying flat vec4 v_wall;
varying flat vec4 v_data;
varying flat vec4 v_tint;
varying flat vec3 v_nrm;
varying flat float v_ledge;
varying flat vec3 v_cam;
varying vec3 v_loc;
varying vec2 v_wxz;
varying flat vec3 v_tan;              // w150: along the wall (u grows that way); walls may stand at a slant
varying float v_u;                    // metres from the wall's left end
varying flat float v_rk;              // w150: 1 = this building wears its real relief (the glass lies behind the wall for real)
#ifdef RELIEF
// The boxes of the real relief (facade_relief.gd): piers, floor bands, lintels in front of the glass. They carry no data of their own but the building they belong to, so they paint
// exactly what the flat wall would show at their place. Instance: transform = the box, COLOR = the wall frame (start, width, y0, height in metres),
// INSTANCE_CUSTOM = (building index, face 0..3 + 10 x code, distance of the wall plane from the building's axis, 0). code 1 = the full facade (a door bay, the sign band, a screen), 0 = wall.
uniform sampler2D relief_data : filter_nearest, repeat_disable;      // 4 texels per building: (cx, cz, w, d) (h, seed, neon, style) (tint, lit) (flags, 0, 0, 0); 64 buildings per row
varying flat vec2 v_code;             // code, side face
varying float v_dn;                   // metres in front of the wall plane (negative: inside the recess)
#endif

#ifdef RELIEF
void vertex() {
	int bi = int(INSTANCE_CUSTOM.x + 0.5);
	ivec2 tc = ivec2((bi % 64) * 4, bi / 64);
	vec4 d0 = texelFetch(relief_data, tc, 0);
	vec4 d1 = texelFetch(relief_data, tc + ivec2(1, 0), 0);
	vec4 d2 = texelFetch(relief_data, tc + ivec2(2, 0), 0);
	vec4 d3 = texelFetch(relief_data, tc + ivec2(3, 0), 0);
	float fc = mod(INSTANCE_CUSTOM.y, 10.0);
	vec3 wn = fc < 0.5 ? vec3(1.0, 0.0, 0.0) : (fc < 1.5 ? vec3(-1.0, 0.0, 0.0) : (fc < 2.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 0.0, -1.0)));
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cen = vec3(d0.x, 0.0, d0.y);
	float rk = relief_k(cen + vec3(0.0, d1.x * 0.5, 0.0), vec3(d0.z, d1.x, d0.w) * 0.5);
	float dn = dot(wp - cen, wn) - INSTANCE_CUSTOM.z;
	wp += wn * (dn * rk + 0.012 - dn);                   // the relief grows out of the flat wall
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	if (rk <= 0.004) {
		VERTEX = vec3(0.0);
	}
	v_rk = rk;
	v_dn = dn;
	v_code = vec2(floor(INSTANCE_CUSTOM.y / 10.0), 1.0 - step(0.5, NORMAL.z));
	v_scale = vec3(d0.z, d1.x, d0.w);
	v_loc = wp - cen;
	v_cam = CAMERA_POSITION_WORLD - cen;
	v_wxz = wp.xz;
	v_nrm = wn;
	v_data = vec4(d1.y, d1.z, d1.w, d3.x);
	v_tint = d2;
	v_ledge = 0.0;
	v_wall = COLOR;
	v_tan = vec3(wn.z, 0.0, -wn.x);
	v_u = dot(v_loc, v_tan) - COLOR.r;
}
#else
void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_scale = sc;
	v_loc = VERTEX * sc;
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * sc;
	v_wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	v_nrm = NORMAL;
	v_data = INSTANCE_CUSTOM;
	v_tint = COLOR;
	v_rk = 0.0;
	if (abs(NORMAL.y) > 0.5) {
		float ledge = UV.x < -50.0 ? 1.0 : 0.0;
		v_ledge = ledge;
		v_wall = vec4((UV.x + 100.0 * ledge) * sc.x, UV.y * sc.z, UV2.x * sc.x, UV2.y * sc.z);
	} else {
		v_ledge = 0.0;
		vec2 wa = CUSTOM0.xy * sc.xz;
		vec2 we = CUSTOM0.zw * sc.xz;
		vec2 wd = we - wa;
		float wl = max(length(wd), 0.01);
		v_tan = vec3(wd.x, 0.0, wd.y) / wl;
		v_nrm = vec3(-v_tan.z, 0.0, v_tan.x);
		v_wall = vec4(dot(wa, v_tan.xz), wl, UV2.x * sc.y, (UV2.y - UV2.x) * sc.y);
		v_u = UV.x * wl;
#if !defined(MIRROR) && !defined(FAR)
		// w150: near the player the glass lies behind the wall for real (the boxes of facade_relief.gd stand where the wall was)
		v_rk = relief_k(vec3(MODEL_MATRIX[3].x, sc.y * 0.5, MODEL_MATRIX[3].z), sc * 0.5);
		if (v_rk > 0.0) {
			float inset = arch_mat2[int(clamp(INSTANCE_CUSTOM.z, 0.0, 11.0) + 0.5)].x * v_rk;
			VERTEX -= v_nrm * inset / sc;
			v_loc = VERTEX * sc;
		}
#endif
	}
#ifdef FAR
	VERTEX *= 1.0 - smoothstep(lod_range.x, lod_range.y, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz));
#endif
#ifndef SHOP_CUT
	if (distance(MODEL_MATRIX[3].xz, shop_hide) < 0.05) {
		VERTEX = vec3(0.0);
	}
#endif
}
#endif

float line_aa_b(float d, float w, float a) {
	return (1.0 - smoothstep(w - a, w + a, abs(d))) * min(1.0, w / max(a, 1e-4));
}

vec3 lit_color(float r, float pal) {
	vec3 warm = vec3(1.0, 0.68, 0.36);
	vec3 amber = vec3(1.0, 0.52, 0.20);
	vec3 white = vec3(0.64, 0.74, 0.88);
	vec3 tv = vec3(0.36, 0.55, 1.0);
	vec3 pink = vec3(1.0, 0.30, 0.60);
	vec3 teal = vec3(0.30, 0.90, 0.78);
	if (pal < 0.5) {            // residential: tungsten
		return r < 0.62 ? warm : (r < 0.84 ? amber : (r < 0.94 ? white : (r < 0.98 ? tv : pink)));
	} else if (pal < 1.5) {     // offices: fluorescent white
		return r < 0.60 ? white : (r < 0.82 ? warm : (r < 0.94 ? teal : (r < 0.98 ? tv : amber)));
	} else if (pal < 2.5) {     // nightlife
		return r < 0.18 ? pink : (r < 0.55 ? warm : (r < 0.75 ? teal : (r < 0.92 ? white : tv)));
	}
	return r < 0.50 ? warm : (r < 0.76 ? white : (r < 0.90 ? amber : (r < 0.97 ? teal : pink)));
}

// A room behind a window (interior mapping): the view ray into a box cw x fh x depth; returns how bright the surface it hits is.
// p = position of the window point inside its cell (metres), rd = view direction in the wall frame (x along, y up, z into the building).
float room_shade(vec2 p, vec3 rd, float cw, float fh, float depth, float rs) {
	float sx = rd.x > 0.0 ? (cw - p.x) / rd.x : (rd.x < 0.0 ? -p.x / rd.x : 1e4);
	float sy = rd.y > 0.0 ? (fh - p.y) / rd.y : (rd.y < 0.0 ? -p.y / rd.y : 1e4);
	float sz = depth / max(rd.z, 1e-3);
	float t = min(min(sx, sy), sz);
	vec3 hp = vec3(p, 0.0) + rd * t;
	if (t == sz) {                       // back wall, with a piece of furniture and a picture
		vec2 bw = vec2(hp.x / cw, hp.y / fh);
		float furn = band(bw.x, 0.10 + 0.5 * hash11(rs * 3.1), 0.45 + 0.5 * hash11(rs * 3.1), 0.03) * band(bw.y, 0.0, 0.30 + 0.25 * hash11(rs * 5.7), 0.03);
		float pic = band(bw.x, 0.55, 0.8, 0.02) * band(bw.y, 0.55, 0.8, 0.02) * step(0.5, hash11(rs * 9.3));
		return (0.78 - 0.45 * furn - 0.25 * pic) * (0.85 + 0.3 * smoothstep(0.0, 1.0, bw.y));
	} else if (t == sy) {
		if (rd.y > 0.0) {                // ceiling with a lamp
			vec2 lp = vec2(hp.x / cw - 0.5, hp.z / depth - 0.45);
			return 0.45 + 1.35 * exp(-dot(lp, lp) * 22.0);
		}
		return 0.22 + 0.16 * (1.0 - hp.z / depth);
	}
	return 0.38 + 0.4 * (1.0 - hp.z / depth);
}

#include "res://assets/shaders/material_v2.gdshaderinc"
#ifndef MIRROR
#include "res://assets/shaders/city_sun_shadow.gdshaderinc"
#endif
#include "res://assets/shaders/quantum_surface.gdshaderinc"
#ifndef MIRROR
#include "res://assets/shaders/daylight.gdshaderinc"
uniform float shop_look = 1.0;                          // w149: 1 = the shop fronts near the camera are rooms with depth (interior mapping), 0 = the wave 148 light patches
#endif

void fragment() {
#if defined(SHOP_CUT) || defined(RELIEF)
	vec3 cut_p = vec3(v_wxz.x, v_loc.y, v_wxz.y);
	if (all(greaterThan(cut_p, cut_min)) && all(lessThan(cut_p, cut_max))) {
		discard;
	}
#endif
#ifdef MIRROR
	const float day = 0.0;
#else
	float day = day_look;                                       // w149: 0 at night .. 1 at a clear noon
#endif
	vec3 nrm = v_nrm;
	float bseed = v_data.x * 91.7;
	int ai = int(clamp(v_data.z, 0.0, 11.0) + 0.5);               // w150: the building style
	vec4 a_win = arch_win[ai];
	vec4 a_geo = arch_geo[ai];
	vec4 a_mat = arch_mat[ai];
	vec4 a_mat2 = arch_mat2[ai];
	vec4 a_span = arch_span[ai];
	vec4 a_trim = arch_trim[ai];
#ifdef RELIEF
	float plain = v_code.x > 0.5 && v_code.x < 1.5 ? v_code.y : 1.0;                  // a pier, a band, the side of a box: wall, never glass
	float side_f = v_code.y;
	float dn = v_dn;
#else
	const float plain = 0.0;
	const float side_f = 0.0;
	const float dn = 0.0;
#endif
	float flags = v_data.w;
	vec3 neon = NEON[int(clamp(v_data.y, 0.0, 3.0) + 0.5)];
	vec3 tint = v_tint.rgb;
	float lit_p = v_tint.a;
	float dist = length(VERTEX);
	float far_k = smoothstep(far_fade_start, far_fade_end, dist);
	float wet = clamp(wetness, 0.0, 1.0);
	float pr = hash11(bseed * 3.71 + 0.5);
	float pal = pr < 0.45 ? 0.0 : (pr < 0.70 ? 1.0 : (pr < 0.85 ? 2.0 : 3.0));
	// per-building window groups (a few hashes, every tier): a brightness mood, a mono-hue minority and a dark-floor habit
	float bmood = 0.62 + 0.95 * hash11(bseed * 5.3 + 1.1);
	float hgrp = hash11(bseed * 7.9 + 3.3);
		float dark_habit = hash11(bseed * 2.9 + 8.1);
	float wv = hash11(bseed * 4.7 + 2.2);                       // weathering: 0 = kept clean, 1 = neglected (grime, fade, streaks)

#ifdef SRF
	vec3 gdx3 = dFdx(v_loc);
	vec3 gdy3 = dFdy(v_loc);
	vec3 srf_n = vec3(0.0);                                  // surface-tap normal offset in the instance's local axes
	float srf_wk = srf_k * (1.0 - smoothstep(45.0, 130.0, dist));
	float wk_all = srf_wk + srf_lo * (1.0 - smoothstep(30.0, 90.0, dist));        // LOW: the albedo-only scanned tap
#endif
	vec3 albedo = vec3(0.05);
	float rough = 0.8;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float hf = 0.0;

	if (abs(nrm.y) > 0.5) {
		// ---- roof / ledge ----------------------------------------------------------------------------------------------
		vec2 p = v_loc.xz;
		float gr = hash12(floor(p * 7.0) + bseed);
		float tone = vnoise(p * 0.3 + bseed);
		float rv = hash11(bseed * 6.1 + 0.7);                            // w150: tar, gravel, red clay, green sheet, pale membrane: the roofs of a city are not one grey
		vec3 rcol = rv < 0.34 ? vec3(0.070, 0.072, 0.080) : (rv < 0.56 ? vec3(0.125, 0.115, 0.100) : (rv < 0.72 ? vec3(0.135, 0.066, 0.045) : (rv < 0.84 ? vec3(0.055, 0.088, 0.070) : vec3(0.150, 0.150, 0.148))));
		vec3 tar = rcol * (0.7 + 0.6 * tone) * (0.85 + 0.3 * gr);
		float pn = vnoise(p * 0.21 + bseed * 3.1) * 0.65 + vnoise(p * 0.8 + 4.0) * 0.35;
		float pud = smoothstep(0.64 - 0.24 * wet, 0.70 - 0.24 * wet, pn) * wet;
		vec2 dd = min(p - vec2(v_wall.x, v_wall.y), vec2(v_wall.z, v_wall.w) - p);
		float ed = min(dd.x, dd.y);
		float lip = 1.0 - smoothstep(0.22, 0.30, ed);
		vec3 conc = mix(tint, a_trim.rgb, 0.4) * 0.20 * (0.8 + 0.4 * tone);
		albedo = mix(tar, conc, max(lip, v_ledge));
		albedo *= 1.0 - 0.55 * pud;
		rough = mix(0.88, 0.04, pud);
		rough = mix(rough, 0.7, lip);
#ifdef SRF
		{
			float rk = srf_k * (1.0 - smoothstep(30.0, 100.0, dist)) * (1.0 - max(lip, v_ledge));
			if (rk > 0.002) {
				vec2 ru = p / 2.0 + bseed * 0.37;
				vec4 ta = srf_tap(srf_roof_a, ru, gdx3.xz / 2.0, gdy3.xz / 2.0);
				vec4 tn = srf_tap(srf_roof_n, ru, gdx3.xz / 2.0, gdy3.xz / 2.0);
				albedo *= mix(vec3(1.0), 2.0 * ta.rgb, rk) * mix(1.0, tn.b, 0.6 * rk);
				vec2 sl = srf_slope(tn);
				srf_n += vec3(sl.x, 0.0, sl.y) * 0.9 * rk * (1.0 - pud);
				rough = mix(rough, mix(ta.a, 0.04 + 0.9 * tn.a, wet), 0.6 * rk * (1.0 - pud));
			}
		}
#endif
		hf = 0.05 * lip + 0.01 * gr;
		float seam_x = 1.0 - band(abs(fract((p.x + bseed) / 3.0) - 0.5), 0.0, 0.49, 0.008);
		float seam_z = 1.0 - band(abs(fract((p.y + bseed * 1.7) / 5.0) - 0.5), 0.0, 0.49, 0.008);
		float seams = max(seam_x, seam_z);
		albedo *= 1.0 - 0.45 * seams * (1.0 - pud);
		albedo *= 0.8 + 0.4 * vnoise(p * 1.7 + bseed);
		// helipad on tall roofs: painted ring and H, amber perimeter lights
		if (v_ledge < 0.5 && mod(floor(flags / 16.0), 2.0) > 0.5 && hash11(bseed * 1.7) < 0.6 && min(v_wall.z - v_wall.x, v_wall.w - v_wall.y) > 11.0) {
			vec2 hc = vec2((v_wall.x + v_wall.z) * 0.5, (v_wall.y + v_wall.w) * 0.5);
			vec2 hp = p - hc;
			float rr = length(hp);
			float aam = max(fwidth(rr), 0.01);
			float ringp = band(rr, 3.7, 4.05, aam);
			float h_bar = band(abs(hp.x), 0.9, 1.2, aam) * band(hp.y, -1.6, 1.6, aam);
			float h_cross = band(hp.x, -1.0, 1.0, aam) * band(hp.y, -0.15, 0.15, aam);
			float mark = max(ringp, max(h_bar, h_cross));
			albedo = mix(albedo, vec3(0.5, 0.48, 0.4), mark * 0.85);
			rough = mix(rough, 0.6, mark);
			float ang = atan(hp.y, hp.x);
			float lamp = band(rr, 4.45, 4.7, aam) * step(0.72, fract(ang * 18.0 / 6.2831853 + 0.5)) * 0.0
					+ exp(-pow((rr - 4.6) * 8.0, 2.0)) * smoothstep(0.82, 0.95, fract(ang * 16.0 / 6.2831853));
			emit += vec3(1.0, 0.6, 0.15) * lamp * (1.2 + 0.8 * sin(TIME * 3.0 + rr * 2.0));
		}
		// roof edge light strip on selected buildings
		if (v_ledge < 0.5 && mod(floor(flags / 4.0), 2.0) > 0.5) {
			float strip = band(ed, 0.34, 0.50, max(fwidth(ed), 0.01));
			emit += neon * strip * 1.5;
		}
		// roof edge catches the street glow
		emit += neon * 0.015 * lip;
		// the roof catches the glow of the city haze: a cool lift so low roofs are not flat black
		emit += (albedo + vec3(0.02, 0.026, 0.034)) * vec3(0.5, 0.68, 1.0) * (0.12 + 0.05 * tone) * (1.0 - 0.85 * day);
	} else {
		// ---- wall ------------------------------------------------------------------------------------------------------
		bool xf = abs(nrm.x) > 0.5;
		float along = v_wall.x + v_u;
		float fid = abs(nrm.x) > 0.999 ? (nrm.x > 0.0 ? 0.0 : 1.0) : (abs(nrm.z) > 0.999 ? (nrm.z > 0.0 ? 2.0 : 3.0) : 4.0 + floor(dot(nrm.xz, vec2(3.0, 1.0)) * 4.0));
		float u = along - v_wall.x;
		float fw = v_wall.y;
		float y = v_loc.y - v_wall.z;
		float ph = v_wall.w;
		float gy = v_loc.y;
		bool grounded = v_wall.z < 0.5;
		float fseed = bseed + fid * 17.31 + v_wall.z * 0.13;

		float gh = grounded ? (ph < 20.0 ? 4.6 : GROUND_H) : 0.0;
		float body = max(ph - gh - PARAPET_H, FLOOR_H);
		float nfl = max(1.0, floor(body / FLOOR_H + 0.5));
		float fh = body / nfl;
		float yv = (y - gh) / fh;
		float fi = floor(yv);
		float ff = yv - fi;
		float col_w = a_geo.x;
		float ncol = max(fw < 3.4 ? 1.0 : 2.0, floor(fw / col_w + 0.5));          // w150: the facet of a rounded corner is one window wide
		float cw = fw / ncol;
		float cu = u / cw;
		float ci = floor(cu);
		float cf = cu - ci;
		float au = max(fwidth(cu), 0.002);
		float av = max(fwidth(yv), 0.002);
		float am = max(fwidth(u), 0.002);
#ifdef MIRROR
		// reflections in rough wet asphalt: the higher the reflected point, the softer (and smeared more vertically)
		float rblur = 1.0 + gy * 0.10;
		au *= rblur * 0.8;
		av *= rblur * 1.6;
		am *= rblur * 0.8;
#endif

		// ---- window rectangle per style -------------------------------------------------------------------------------
		vec2 w0 = a_win.xy;
		vec2 w1 = a_win.zw;
		float pil_w = a_geo.w;
		float pil_k = a_geo.z;
		float ledge_k = a_geo.y;
		float fr = 0.07 / max(cw, 0.5);
		float win_open = band(cf, w0.x, w1.x, au) * band(ff, w0.y, w1.y, av);
		if (a_mat2.w > 0.5) {                                   // round-headed windows
			float hw = (w1.x - w0.x) * 0.5;
			float rise = min(hw * cw * 0.85, (w1.y - w0.y) * fh * 0.42) / fh;
			vec2 q = vec2((cf - (w0.x + w1.x) * 0.5) / hw, max(ff - (w1.y - rise), 0.0) / rise);
			float ql = length(q);
			win_open *= 1.0 - smoothstep(1.0 - au * 2.5, 1.0 + au * 2.5, ql);
		}
#ifdef RELIEF
		if (v_code.x > 1.5) {                                   // the wall over a round window head: cut to the arch
			float hw2 = (w1.x - w0.x) * 0.5;
			float rise2 = min(hw2 * cw * 0.85, (w1.y - w0.y) * fh * 0.42) / fh;
			if (v_code.y > 0.5 || length(vec2((cf - (w0.x + w1.x) * 0.5) / hw2, max(ff - (w1.y - rise2), 0.0) / rise2)) < 1.0) {
				discard;
			}
		}
#endif
		win_open *= 1.0 - plain;
		float win = win_open;
		vec3 rd = vec3(0.0, 0.0, 1.0);
		vec2 gc = vec2(cf, ff);                          // coordinates of the glass plane, recessed behind the wall
		if (detail > 0.5 || dist < near_rooms) {      // wave 122: LOW / LOW+ get the room behind the glass too, near the street
			vec3 vd = normalize(v_loc - v_cam);
			vec3 axv = v_tan;
			rd = vec3(dot(vd, axv), vd.y, dot(vd, -nrm));
			// fake parallax: the glass sits 0.3 m behind the wall face, so the reveal (the wall thickness) shows on one side and the mullions slide
			vec2 ps = rd.xy / max(rd.z, 0.22) * a_mat2.x * (1.0 - v_rk) * (1.0 - smoothstep(70.0, 120.0, dist));      // w150: with the real relief near the player nothing is faked
			gc = vec2(cf + ps.x / cw, ff + ps.y / fh);
			win = win_open * band(gc.x, w0.x - 0.002, w1.x + 0.002, au) * band(gc.y, w0.y, w1.y, av);
		}
		float reveal = win_open - win;
		float outer = band(cf, w0.x - fr, w1.x + fr, au) * band(ff, w0.y - fr * 1.5, w1.y + fr * 1.5, av) * (1.0 - plain);
		float frame = clamp(outer - win, 0.0, 1.0);

		// ---- which windows are lit ------------------------------------------------------------------------------------
		vec2 cid = vec2(ci, fi);
		float rc = hash12(cid + vec2(fseed, fseed * 0.37));
		float rf = hash12(vec2(fi * 3.17, fseed) + 5.3);
		float pf = clamp(lit_p + (rf - 0.5) * 0.8, 0.0, 1.0);
		pf = rf > 0.93 ? 0.97 : (rf < 0.06 ? 0.02 : pf);
		float blk = hash12(vec2(floor(fi / 3.0), fseed * 1.7) + 7.7);       // bands of three floors: an office after hours (dark) or a party (bright)
		pf = blk < 0.10 + 0.22 * dark_habit ? pf * 0.10 : (blk > 0.90 ? max(pf, 0.88) : pf);
		float lit = step(rc, pf);
		float rt = hash12(cid + fseed + 21.0);
		if (rt > 0.965) {            // a few windows switch on and off over time
			lit = step(0.5, fract(TIME * (0.03 + 0.05 * hash12(cid + 5.0)) + rt * 10.0));
		}
		// small hours thin the lit windows out (nightlife districts stay up later)
		float up_late = (pal > 1.5 && pal < 2.5) ? 0.5 : 0.0;
		lit *= step(hash12(cid * 1.9 + vec2(fseed, 31.0)), clamp(window_mood.a + up_late, 0.0, 1.0));
		float cr = hash12(cid * 0.77 + vec2(fseed, 3.1));
		cr = mix(cr, hash12(vec2(fi, fseed) + 9.9), step(0.5, rf));   // half of the floors share one hue
		if (hgrp > 0.74) {                                   // a mono-hue building: one lamp colour (never the rare pink / tv blue) with a little spread
			cr = clamp(fract(hgrp * 31.0) * 0.9 + (cr - 0.5) * 0.06, 0.0, 0.93);
		}
		vec3 wc = lit_color(cr, pal) * window_mood.rgb;
		float wint = (0.75 + 0.95 * hash12(cid + fseed + 13.0)) * bmood * (0.8 + 0.4 * hash12(vec2(fi, fseed) + 2.2));
		// television glow flickers
		float is_tv = (wc.b > 0.9 && wc.r < 0.5) ? 1.0 : 0.0;
		wint *= 1.0 - is_tv * 0.5 * (0.5 + 0.5 * sin(TIME * 7.0 + rc * 40.0) * sin(TIME * 2.3 + rt * 20.0));

		// ---- interior of a lit window ---------------------------------------------------------------------------------
		vec2 wf = vec2((gc.x - w0.x) / (w1.x - w0.x), (gc.y - w0.y) / (w1.y - w0.y));
		float inter = 0.8 + 0.4 * wf.y;
				float ac_unit = 0.0;
		float mull = 1.0;
		float ra = 0.0;
		float lintel = 1.0;
		if (detail > 0.5 || dist < near_rooms) {      // wave 122: LOW / LOW+ get the room behind the glass too, near the street
			float rs = hash12(cid + fseed * 0.7);
			inter = room_shade(clamp(gc + mv2_pane_wobble(gc, hash12(cid + fseed + 77.0), dist), vec2(0.0), vec2(1.0)) * vec2(cw, fh), rd, cw, fh, 3.2 + 2.2 * hash12(cid + fseed + 17.0), rs) * 1.15;
			// mullions: a centre post in wide windows, a transom near the top of tall ones
			float cwin = (w1.x - w0.x) * cw;
			float mv = cwin > 1.7 ? band(abs(wf.x - 0.5), 0.0, 0.022, 0.012) : 0.0;
			float mt = band(wf.y, 0.80, 0.84, 0.02) * step(2.6, (w1.y - w0.y) * fh);
			mull = 1.0 - max(mv, mt);
			float rb = hash12(cid + fseed + 33.0);
			if (rb > 0.62) {          // curtain: a vertical fold
				float px = 0.3 + 0.4 * hash12(cid + fseed + 44.0);
				inter *= 1.0 - 0.75 * band(wf.x, px - 0.035, px + 0.035, 0.03);
			} else if (rb < 0.33) {   // blinds: horizontal slats over part of the window
				float cov = 0.25 + 0.6 * hash12(cid + fseed + 55.0);
				float slat = 0.3 + 0.7 * step(0.5, fract(wf.y * 11.0));
				inter *= mix(1.0, slat, step(1.0 - cov, wf.y));
			}
			inter *= 0.78 + 0.22 * smoothstep(0.0, 0.3, min(wf.x, 1.0 - wf.x));
			// window air-conditioner boxes
			ra = hash12(cid + fseed + 61.0);
			// inner shadow: the lintel shades the top of the pane, the reveal shades the left side
			lintel = 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.24, 1.0 - clamp(wf.y, 0.0, 1.0))) - 0.22 * (1.0 - smoothstep(0.0, 0.10, clamp(wf.x, 0.0, 1.0)));
			inter *= lintel;
			ac_unit = step(0.90, ra) * band(wf.x, 0.12, 0.62, 0.03) * band(wf.y, 0.06, 0.46, 0.03);
		} else {
			// LOW tier: no room parallax, but a lit window is still a room: a curtain fold, half-drawn blinds, a lamp near the ceiling or a glow from the floor, and the lintel shadow, all from a few hashes
			float rb = hash12(cid + fseed + 33.0);
			if (rb > 0.62) {
				float px = 0.3 + 0.4 * hash12(cid + fseed + 44.0);
				inter *= 1.0 - 0.7 * band(wf.x, px - 0.05, px + 0.05, 0.04);
			} else if (rb < 0.33) {
				float cov = 0.25 + 0.6 * hash12(cid + fseed + 55.0);
				inter *= mix(1.0, 0.3 + 0.7 * step(0.5, fract(wf.y * 9.0)), step(1.0 - cov, wf.y));
			}
			float lampk = hash12(cid + fseed + 88.0);
			inter *= mix(0.55 + 0.7 * (1.0 - wf.y), 0.5 + 0.9 * wf.y, step(0.5, lampk));
			inter *= 0.75 + 0.25 * smoothstep(0.0, 0.3, min(wf.x, 1.0 - wf.x));
			lintel = 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.2, 1.0 - clamp(wf.y, 0.0, 1.0)));
			inter *= lintel;
		}

		// ---- walls (w150): a scanned texture per style and storey, piers, floor lines, spandrels, weathering ------------------
		float bi = floor(cu + 0.5);
		float bd = abs(cu - bi) * cw;
		float is_corner = (bi < 0.5 || bi > ncol - 0.5) ? 1.0 : 0.0;
		float pw = pil_w * (1.0 + is_corner);
		float pil = ((mod(bi, pil_k) < 0.5 || is_corner > 0.5) ? 1.0 - smoothstep(pw - am, pw + am, bd) : 0.0);
		float fdist = min(ff, 1.0 - ff) * fh;
		float fl_n = ff > 0.5 ? fi + 1.0 : fi;
		float big_ledge = (mod(fl_n, ledge_k) < 0.5) ? 1.0 : 0.0;
		float led = big_ledge * (1.0 - smoothstep(0.17 - am, 0.17 + am, fdist));
		float panel = hash12(vec2(ci, fi) + fseed * 0.1);
		bool on_base = grounded && y < gh;
		float layer = on_base ? a_mat.y : a_mat.x;
		vec3 wcol = on_base && a_mat.y != a_mat.x ? mix(tint, a_trim.rgb, 0.55) : tint;
		vec3 wall = wcol * 0.34;
		float wrough = a_mat.w;
		float wmetal = a_mat.z * (on_base && a_mat.y != a_mat.x ? 0.0 : 1.0);
		float streak = vnoise(vec2(u * 1.3 + bseed, gy * 0.06));
		// the spandrel between two windows one over the other: dark bronze, black glass
		float t_sp = ff - w1.y;
		t_sp += t_sp < 0.0 ? 1.0 : 0.0;
		float in_sp = band(cf, w0.x, w1.x, au) * (1.0 - win_open) * (1.0 - pil) * (on_base ? 0.0 : 1.0) * (1.0 - side_f);
		float spand = in_sp * a_span.a * (1.0 - led);
		{
			float tm = arch_tile[int(layer + 0.5)];
			vec2 tuv = (vec2(u + dn, gy + dn * step(0.5, side_f) * 0.31) + vec2(bseed * 3.1, 0.0)) / tm;
			if (arch_tex > 0.5) {
				vec4 ta = texture(arch_a, vec3(tuv, layer));
				vec3 tone = 2.0 * ta.rgb;
				// a second, larger reading breaks the repeat up (every tile of 1.4 to 3 m would show on a 60 m wall)
				float mac = vnoise(vec2(u, gy) * 0.23 + fseed) * 0.6 + vnoise(vec2(u, gy) * 0.071 + fseed * 1.7) * 0.4;
				tone *= 0.78 + 0.44 * mac;
				wall *= mix(tone, vec3(1.0), spand);
				wrough = clamp(mix(wrough, ta.a, 0.6), 0.05, 1.0);
			}
#ifdef SRF
			if (arch_nrm > 0.5 && dist < 110.0) {
				vec3 ad = v_tan;
				vec4 tn = texture(arch_n, vec3(tuv, layer));
				float wk = (1.0 - smoothstep(60.0, 110.0, dist)) * (1.0 - win) * (1.0 - spand);
				vec2 sl = srf_slope(tn);
				srf_n += (ad * sl.x * (1.0 - side_f) + vec3(0.0, 1.0, 0.0) * sl.y) * 1.25 * wk;
				wall *= mix(1.0, tn.b, 0.75 * wk);
			}
#endif
		}
		wall = mix(wall, a_span.rgb * (0.55 + 0.35 * panel), spand);
		wrough = mix(wrough, 0.32, spand);
		wmetal = mix(wmetal, 0.55, spand);
		// trim: floor lines and piers in the cut stone / steel of the style
		float tr_k = max(led, pil * step(0.05, a_mat2.y)) * (1.0 - spand);
		wall = mix(wall, wall * (a_trim.rgb / max(dot(a_trim.rgb, vec3(0.333)), 0.05)) * 1.25 + a_trim.rgb * 0.03, tr_k * 0.8);
		// the painted sill and lintel (the real ones stand there near the player)
		float sill = a_trim.a * band(ff, w0.y - 0.055, w0.y, av) * band(cf, w0.x - 0.05, w1.x + 0.05, au) * (1.0 - side_f);
		float lint = a_trim.a * (1.0 - a_mat2.w) * band(ff, w1.y, w1.y + 0.065, av) * band(cf, w0.x - 0.05, w1.x + 0.05, au) * (1.0 - side_f);
		wall = mix(wall, a_trim.rgb * 0.30 * (0.8 + 0.4 * streak), max(sill, lint * 0.8) * (on_base ? 0.0 : 1.0));
		hf += 0.05 * sill;
		if (detail > 0.5 && dist < 140.0) {
			float stain = smoothstep(0.55, 0.85, vnoise(vec2(u * 0.35 + fseed * 3.0, gy * 0.09))) * smoothstep(40.0, 0.0, gy);
			wall *= 1.0 - 0.28 * stain * (0.4 + wv);
			// grime: streaks hang from the floor lines and drip from the window sills and air-conditioners
			float colm = smoothstep(0.50, 0.85, vnoise(vec2(u * 3.1 + fseed * 1.3, 4.4)));
			float below = ff * fh;
			float slen = fh * (0.45 + 0.9 * hash12(vec2(floor(u * 3.1 + fseed * 1.3), fi) + 6.0));
			float lstreak = colm * (1.0 - smoothstep(0.0, slen, below)) * (0.3 + 0.7 * big_ledge) * (1.0 - win);
			float sillv = step(ff, w0.y) * smoothstep(w0.y - 0.42, w0.y, ff);
			float cor = band(cf, w0.x - 0.02, w0.x + 0.09, au) + band(cf, w1.x - 0.09, w1.x + 0.02, au);
			float acd = step(0.90, ra) * band(cf, 0.3, 0.7, au);
			float drip = (cor * 0.55 + acd) * sillv * colm * (1.0 - win_open);
			float nbv = 0.35 + 0.9 * wv;
			wall *= 1.0 - clamp(0.42 * lstreak * nbv + 0.5 * drip * nbv, 0.0, 0.7) * (1.0 - smoothstep(60.0, 140.0, dist)) * (1.0 - side_f);
			wall = mix(wall, vec3(dot(wall, vec3(0.33))) * 1.08, 0.30 * smoothstep(0.55, 1.0, wv));
		}
		wall *= mix(0.72, 1.1, streak);
		float wbase = detail > 0.5 ? wet * (1.0 - smoothstep(0.0, 0.9 + 1.7 * streak, gy)) : 0.0;
		wall *= 1.0 - 0.38 * wbase;
		wall *= 1.0 - 0.6 * reveal;
		// the depth of a recess: darker towards the glass (the sky no longer reaches it), on the sides of the boxes and on the wall left behind them
		wall *= mix(1.0, mix(0.42, 1.0, clamp(1.0 + dn / max(a_mat2.x, 0.05), 0.0, 1.0)), side_f);
#ifndef RELIEF
		wall *= 1.0 - 0.45 * v_rk;
#endif
		// dirt gathers at the base, soot under ledges, wet runnels
		wall *= mix(mix(0.55, 0.86, day), 1.0, smoothstep(0.0, 9.0, gy));
		if (detail > 0.5) {
			vec2 mc = mv2_macro(vec2(v_wxz.x + v_wxz.y, gy * 0.55) + bseed, dist);
			wall = mv2_tint(wall, mc);
			wall = mix(wall, wall * vec3(1.10, 1.07, 1.0) + 0.006, clamp(smoothstep(18.0, 70.0, gy) * 0.5 * mv2_amount, 0.0, 0.5));
			float edge_w = clamp(max(pil, led) * (1.0 - smoothstep(60.0, 140.0, dist)), 0.0, 1.0);
			float chip = smoothstep(0.55, 0.8, vnoise(vec2(u, gy) * 6.0 + fseed));
			wall = mix(wall, wall * 1.35 + 0.008, edge_w * chip * 0.5 * mv2_amount * (1.0 - win));
			float gd = mv2_tri(vec3(v_wxz.x, gy, v_wxz.y), nrm, gy, bseed, dist);
			wall *= 1.0 - 0.34 * gd * (1.0 - win);
		}
		float under = (1.0 - smoothstep(0.0, 1.1, ff * fh)) * (1.0 - win) * step(0.5, big_ledge);
		wall *= 1.0 - 0.28 * under * (1.0 - side_f);
		float runnel = vnoise(vec2(u * 2.4 + fseed, gy * 0.045)) * smoothstep(0.55, 0.85, vnoise(vec2(u * 0.9 + fseed * 2.0, 1.7)));
		runnel *= (1.0 - win);
		wall *= 1.0 - 0.28 * runnel * wet;
		wall *= mix(1.0, 0.68, wet);
		float wallmask = 1.0 - win;
#ifndef MIRROR
		{
			vec3 pool = texture(light_map, (v_wxz - light_rect.xy) / light_rect.zw).rgb;
			emit += wall * pool * 2.2 * exp(-y / 5.0) * wallmask + pool * 0.05 * exp(-y / 3.0) * win;
		}
#endif

		vec3 glass = vec3(0.010, 0.014, 0.030);
		albedo = mix(wall, glass, win);
		albedo = mix(albedo, a_trim.rgb * 0.22, frame * (1.0 - 0.6 * v_rk) * 0.85);
		albedo = mix(albedo, vec3(0.10, 0.11, 0.12), ac_unit);
		rough = mix(mix(wrough, 0.30, wet * (0.3 + 0.7 * runnel)), 0.07, win);
		rough = mix(rough, 0.22, wbase * (1.0 - win));
		metal = mix(wmetal, 0.6, win);
		float height_field = (-0.10 * win_open + 0.07 * pil + 0.06 * led - 0.04 * frame) * (1.0 - v_rk) + 0.08 * ac_unit;
		if (detail > 0.5) {
			height_field += (0.08 * pil * (1.0 - smoothstep(0.0, pw, bd)) + 0.05 * led) * (1.0 - v_rk);
		}
		hf = height_field + hf;

		// lit window emission + the glow it spills onto the wall around it
		float spill = 0.0;
		if (detail > 0.5) {
			spill = band(cf, w0.x - 0.16, w1.x + 0.16, au * 2.0) * band(ff, w0.y - 0.2, w1.y + 0.2, av * 2.0) * (1.0 - win);
		}
		float wl = lit * mix(0.12, 1.0, night);
		emit += wc * wint * inter * win * wl * (1.0 - ac_unit) * mull;
		emit += wc * 0.07 * spill * wl;
		// unlit glass reflects the hazy night sky and the street glow: per-pane tone, brighter at grazing angles and near the street
		{
			float pane = 0.55 + 0.9 * hash12(cid * 1.31 + fseed);
			float nvv = abs(dot(normalize(NORMAL), normalize(VIEW)));
			float graze = 0.35 + 0.65 * pow(1.0 - nvv, 2.0);
			float grad = 0.55 + 0.45 * smoothstep(0.0, 1.0, ff) + 0.5 * exp(-gy * 0.06);
			vec3 sky_r = mix(vec3(0.035, 0.060, 0.085), vec3(0.075, 0.095, 0.120), hash12(cid + 2.7));
			emit += (sky_r * pane * graze * grad + neon * 0.025 * exp(-gy * 0.08)) * lintel * win * (1.0 - lit);
			// materials v2: the pane also mirrors the skyline and the haze (world-space reflection vector), a little over lit panes too
			vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
			vec3 nw = normalize((MODEL_MATRIX * vec4(nrm, 0.0)).xyz);
			vec3 gr_ = mv2_glass(reflect(vw, nw), hash12(cid * 0.61 + fseed), exp(-gy * 0.05));
			emit += gr_ * (0.35 + 0.65 * graze) * lintel * win * (1.0 - 0.7 * lit) * (1.0 - smoothstep(120.0, 260.0, dist));
#ifndef MIRROR
			if (day > 0.01) {                                    // w149: the sky, the clouds and the sunlit houses across the street stand in every pane
				vec3 dr = day_reflection(reflect(vw, nw), hash12(cid * 0.43 + fseed), smoothstep(0.0, 60.0, gy), 1.0);
				float dfr = 0.30 + 0.70 * pow(1.0 - nvv, 3.0);
				emit = mix(emit, dr * dfr + emit * (0.35 + 0.65 * lit), day * win * (1.0 - ac_unit)) * mix(1.0, 0.75 + 0.25 * lintel, day * win);
				// w150: the head and the jamb of the recess throw their shadow across the pane (from the sun's own direction: no shadow map needed, every tier)
				float sn_ = dot(city_sun.xyz, nrm);
				if (sn_ > 0.03 && city_sun.w > 0.01) {
					vec2 sq = gc + vec2(dot(city_sun.xyz, v_tan), city_sun.y) / sn_ * a_mat2.x / vec2(cw, fh);
					float sunin = band(sq.x, w0.x, w1.x, 0.015 + au) * band(sq.y, w0.y, w1.y, 0.015 + av);
					emit *= mix(1.0, mix(0.48, 1.06, sunin), day * win * city_sun.w * (1.0 - smoothstep(90.0, 180.0, dist)));
				}
			}
#endif
		}

#ifndef FAR
		// ---- ground floor: dark shop glass with a street reflection, mullions, riser, recessed door, a few small lit features -------
		if (grounded && y < gh && plain < 0.5) {
			float nb = max(2.0, floor(fw / 4.8 + 0.5));
			float bw = fw / nb;
			float bu = u / bw;
			float bidx = floor(bu);
			float bf = bu - bidx;
			float abu = max(fwidth(bu), 0.002);
			float abv = max(fwidth(y), 0.002);
			float amu = abu * bw;
			vec2 bid = vec2(bidx, fseed);
			float rb0 = hash12(bid + 71.0);
			float door_i = floor(hash11(fseed + 5.5) * nb);
			float is_door = bidx == door_i ? 1.0 : 0.0;
			float shut = step(0.70, rb0) * (1.0 - is_door);
			float xm = bf * bw;                                        // metres from the bay's left edge
			float riser_h = 0.65;
			float shop = band(xm, 0.16, bw - 0.16, amu) * band(y, riser_h, 3.3, abv);
			float door = is_door * band(bf, 0.20, 0.80, abu) * band(y, 0.0, 3.05, abv);
			float signb = band(bf, 0.08, 0.92, abu) * band(y, SIGN_Y0, SIGN_Y0 + 0.8, abv);
			float sn = max(vnoise(vec2(u * 0.9 + fseed, y * 1.3)), 0.0);
			vec3 sc = lit_color(hash12(bid + 12.0), pal);
			// frame: edge posts, a centre post in wide bays, a kick plate
			float post = (1.0 - band(xm, 0.16, bw - 0.16, amu)) * band(y, 0.0, 3.5, abv);
			float cpost = (bw > 3.6 && is_door < 0.5) ? band(abs(xm - bw * 0.5), 0.0, 0.04, amu) * band(y, riser_h, 3.3, abv) : 0.0;
			float frame_m = max(post, cpost);
			vec3 base_a = wall * mix(0.7, 1.0, smoothstep(0.0, 2.5, y));                          // w150: the stone of the ground floor
			albedo = base_a;
			rough = mix(wrough, 0.4, wet);
			metal = wmetal;
			emit = vec3(0.0);
			hf = 0.0;
			// riser: dark stone / tile with grime
			float riser = band(y, 0.0, riser_h, abv) * (1.0 - door);
			albedo = mix(albedo, vec3(0.045, 0.05, 0.055) * (0.6 + 0.8 * sn), riser);
			rough = mix(rough, 0.35, riser * wet);
			float open_shop = shop * (1.0 - shut);
			// glass: nearly black, a fresnel mirror of the night sky and the neon of the street
			float nv = abs(dot(normalize(NORMAL), normalize(VIEW)));
			float gfr = 0.05 + 0.95 * pow(1.0 - nv, 4.0);
			vec3 gl_refl = mix(vec3(0.045, 0.075, 0.120), vec3(0.100, 0.100, 0.150), smoothstep(0.4, 3.4, y)) * (0.75 + 0.5 * sn);
			gl_refl += neon * 0.09 * (0.4 + 0.6 * sn);
			float streak = exp(-pow((fract((u + y * 0.7) / (bw * 1.6) + rb0) - 0.5) * 6.5, 2.0));
			gl_refl *= 0.55 + 0.9 * streak;
			vec3 glass_s = vec3(0.005, 0.007, 0.012);
			albedo = mix(albedo, glass_s, open_shop);
			rough = mix(rough, 0.05, open_shop);
			metal = open_shop * 0.35;
			emit += gl_refl * (0.22 + 1.1 * gfr) * open_shop;                  // (was 0.30 + 1.6 * gfr: a head-on pane read as a pale grey sheet, director review 3 #4)
			// interior: one to three small practical lights per bay (about 30 percent of the glass at most)
			float open_i = open_shop * (1.0 - frame_m);
			float nfeat = floor(1.0 + hash12(bid + 37.0) * 2.99);
			float flip = step(0.5, hash12(bid + 41.0));
			float fx = mix(bf, 1.0 - bf, flip);
			float kind = hash12(bid + 31.0);
			vec3 tung = vec3(1.0, 0.60, 0.26);
			vec3 sod = vec3(1.0, 0.46, 0.12);
			vec3 ledc = kind < 0.5 ? vec3(0.55, 0.85, 1.0) : vec3(0.35, 1.0, 0.70);
			vec3 fe = vec3(0.0);
			// counter strip with a warm wash on the counter front
			fe += tung * (band(fx, 0.12, 0.84, abu) * band(y, 1.02, 1.09, abv) * 1.5 + band(fx, 0.12, 0.84, abu) * band(y, 0.66, 1.02, abv) * 0.10);
			if (nfeat > 1.5) {            // menu board: lit rectangle with text rows
				vec2 mb = vec2((fx - 0.56) / 0.30, (y - 2.0) / 0.9);
				float inb = band(mb.x, 0.0, 1.0, abu * 3.0) * band(mb.y, 0.0, 1.0, abv * 1.5);
				float rows = 0.55 + 0.45 * step(0.45, fract(mb.y * 5.0));
				fe += (kind < 0.6 ? sod : tung) * inb * rows * 1.2;
			}
			if (nfeat > 2.5) {            // vending / fridge light strip
				float vend = band(fx, 0.10, 0.24, abu) * band(y, 0.85, 2.3, abv);
				fe += ledc * vend * (0.9 + 0.3 * step(0.5, fract(y * 3.0)));
			}
			// the shop is a lit room, not a black pane: a back-wall wash in the bay's own colour that brightens toward the ceiling, a row of ceiling strip lights, and shelves of coloured goods
			vec3 wash = mix(sc, tung, 0.2) * 0.85;
			fe += wash * (0.05 + 0.16 * smoothstep(1.3, 3.1, y)) * (0.7 + 0.6 * hash12(bid + 17.0));       // (was 0.16 + 0.22: the whole glass was one flat pale wash; now the lower half is dark glass and the warmth sits under the ceiling)
			fe += mix(vec3(0.8, 0.9, 1.0), tung, step(0.5, hash12(bid + 23.0))) * band(y, 3.02, 3.14, abv) * (0.55 + 0.45 * step(0.4, fract(xm * 0.8 + rb0 * 4.0))) * 0.9;
			vec2 gcell = vec2(floor(xm * 5.0), floor(y * 3.2));
			float gitem = step(0.4, hash12(gcell + bid * 1.7)) * band(fract(y * 3.2), 0.1, 0.82, abv * 3.2) * band(fract(xm * 5.0), 0.12, 0.88, amu * 5.0);
			float gshelf = band(fx, 0.52, 0.94, abu) * band(y, 0.75, 2.6, abv);
			fe += lit_color(hash12(gcell + bid + 4.0), pal) * 0.75 * gitem * gshelf;
			float dark_bay = step(0.18, hash12(bid + 91.0));                  // some shops are closed and dark inside
			emit += (fe * 1.1 + tung * 0.018 * smoothstep(0.6, 3.3, y)) * open_i * dark_bay * (0.8 + 0.4 * hash12(bid + 3.0));
#ifndef MIRROR
			if (shop_look > 0.5 && dist < 62.0) {             // w149: near the camera the shop is a room with depth: shelves, a counter with its keeper, a window display, ceiling lights
				vec3 vds = normalize(v_loc - v_cam);
				vec3 axs = v_tan;
				vec3 rds = vec3(dot(vds, axs), vds.y, dot(vds, -nrm));
				float shk = floor(hash12(bid + 57.0) * 3.99);
				vec3 room = shop_room(vec2(xm, y), rds, bw, shk, hash12(bid + 5.0) * 37.0 + 1.0, max(amu, abv), TIME);
				vec3 before = (fe * 1.1 + tung * 0.018 * smoothstep(0.6, 3.3, y)) * (0.8 + 0.4 * hash12(bid + 3.0));
				float rk_ = (1.0 - smoothstep(44.0, 62.0, dist)) * open_i * mix(0.12, 1.0, dark_bay);
				vec3 vw_ = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
				vec3 nw_ = normalize((MODEL_MATRIX * vec4(nrm, 0.0)).xyz);
				float gfs = 0.06 + 0.94 * pow(1.0 - nv, 4.0);
				room = max(room, vec3(0.0)) * mix(0.85, 0.55, day) * (1.0 - gfs) + day_reflection(reflect(vw_, nw_), rb0, 0.0, 1.0) * gfs * 0.6 * day;
				emit = mix(emit, emit - before * open_i * dark_bay + room, rk_);
				emit = max(emit, vec3(0.0));
			}
#endif
			// roller shutters: dark ribs, a poster and grime
			float rib = 0.55 + 0.45 * step(0.5, fract(y * 5.0));
			vec3 shutc = vec3(0.06, 0.06, 0.07) * rib * (0.7 + 0.6 * hash12(vec2(bidx, 9.0))) * (0.6 + 0.6 * sn);
			float poster = band(bf, 0.2, 0.42, abu) * band(y, 1.1, 2.1, abv) * step(0.45, hash12(bid + 52.0));
			shutc = mix(shutc, sc * 0.12 * (0.5 + hash12(bid + 8.0)), poster);
			albedo = mix(albedo, shutc, shop * shut);
			rough = mix(rough, 0.45, shop * shut);
			metal = mix(metal, 0.7, shop * shut);
			// mullions and posts: dark anodised metal
			float fm = frame_m * (1.0 - riser);
			albedo = mix(albedo, vec3(0.022, 0.024, 0.028), fm);
			rough = mix(rough, 0.35, fm);
			metal = mix(metal, 0.85, fm);
			// recessed door: dark leaf behind the frame, a handle and a low warm spill on the floor
			float inset = is_door * band(bf, 0.20, 0.80, abu) * band(y, 0.0, 3.05, abv);
#ifdef SRF
			srf_n *= 1.0 - clamp(open_shop + inset + signb, 0.0, 1.0);           // w150: no brick relief on the shop glass and the sign
#endif
			float jamb = is_door * (band(bf, 0.20, 0.26, abu) + band(bf, 0.74, 0.80, abu)) * band(y, 0.0, 3.05, abv);
			albedo = mix(albedo, glass_s, inset);
			albedo = mix(albedo, vec3(0.012), jamb);
			emit += gl_refl * (0.25 + 1.2 * gfr) * inset * (1.0 - jamb);
			float handle = is_door * band(abs(bf - 0.5) * bw, 0.05, 0.09, amu) * band(y, 1.0, 1.9, abv);
			emit += tung * 0.5 * handle * dark_bay;
			emit += tung * 0.18 * door * (0.5 + 0.5 * smoothstep(0.0, 1.0, 1.0 - y)) * dark_bay;
			// pasted paper and stickers (near field only): posters across the bay joints, stickers and a spray tag on the shutters
			if (detail > 0.5 && dist < 60.0) {
				float pfade = 1.0 - smoothstep(30.0, 60.0, dist);
				float ds = xm < bw * 0.5 ? xm : xm - bw;                                     // signed metres from the bay joint
				vec2 pid = vec2(bidx + (xm < bw * 0.5 ? 0.0 : 1.0), fseed);
				float pbot = 0.85 + 0.9 * hash12(pid + 2.2);
				float phgt = 0.7 + 0.8 * hash12(pid + 5.5);
				float tear = vnoise(vec2(ds * 18.0 + pid.x * 3.0, y * 2.0));
				float pst = step(0.40, hash12(pid + 13.7)) * band(ds, -0.14, 0.14, amu) * band(y, pbot, pbot + phgt - 0.25 * tear, abv) * pfade;
				vec3 pcl = lit_color(hash12(pid + 8.8), pal) * 0.42;
				float prow = 0.55 + 0.45 * step(0.5, fract((y - pbot) * 11.0 + hash12(pid) * 5.0));
				float hdl = band(y, pbot + phgt * 0.62, pbot + phgt, abv);                      // a big headline block
				pcl = mix(pcl * prow, pcl * 1.5, hdl);
				albedo = mix(albedo, pcl, pst * 0.92);
				rough = mix(rough, 0.55, pst);
				metal = mix(metal, 0.0, pst);
				emit += pcl * 0.10 * pst * hdl;
				vec2 sq = vec2(u, y) / 0.33;
				vec2 sidc = floor(sq);
				vec2 sfc = fract(sq);
				float stick = step(0.88, hash12(sidc + fseed * 0.2 + 29.0)) * band(sfc.x, 0.22, 0.78, amu / 0.33) * band(sfc.y, 0.22, 0.78, abv / 0.33) * (shop * shut + inset) * pfade;
				vec3 stc = lit_color(hash12(sidc + 3.1), pal) * 0.45;
				albedo = mix(albedo, stc, stick);
				emit += stc * 0.05 * stick;
				float tagy = 1.55 + 0.25 * sin(u * 7.0 + rb0 * 20.0) + 0.10 * sin(u * 19.0 + rb0 * 5.0);
				float tag = line_aa_b(y - tagy, 0.028, abv) * band(bf, 0.15, 0.85, abu) * shop * shut * step(0.55, hash12(bid + 63.0)) * pfade;
				albedo = mix(albedo, sc * 0.35, tag * 0.85);
			}
			// neon sign band: a real word (shop name or Vael warning) in neon tubes, from the glyph atlas (signage.gdshaderinc)
			vec3 nc = NEON[int(mod(rb0 * 4.0 + v_data.y, 4.0))];
			float hw = hash12(bid + 91.0);
			bool warn = hw < 0.07;
			int wi = warn ? SW_WARN + int(hw / 0.07 * float(SW_N - SW_WARN)) : int(fract(hw * 13.7) * float(SW_WARN));
			if (warn) {
				nc = vec3(1.0, 0.26, 0.07);
			}
			float nlet = float(SW_LEN[wi]);
			float adv = min(5.6, bw * 10.0 * 0.86 / nlet);
			float xu = xm * 10.0 - (bw * 10.0 - nlet * adv) * 0.5;
			float yu = (y - SIGN_Y0) * 10.0;
			float dying = step(0.84, hash11(rb0 * 53.0 + bidx * 3.1 + fseed));
			vec2 cg = sign_word(wi, xu, yu, adv, max(abv, amu) * 10.0, dying, rb0, TIME) * signb;
#ifndef SIGN_TEXT
			cg = vec2(0.25, 0.0) * signb * step(0.5, fract(hw * 7.0));         // mirrored copy: a flat glow where the word is
#endif
			float tube = band(y, SIGN_Y0 - 0.08, SIGN_Y0 - 0.04, abv) * band(bf, 0.06, 0.94, abu) + band(y, SIGN_Y0 + 0.84, SIGN_Y0 + 0.88, abv) * band(bf, 0.06, 0.94, abu);
			float flick = 0.85 + 0.15 * sin(TIME * 2.0 + rb0 * 30.0);
			flick *= 1.0 - 0.9 * step(0.992, hash11(floor(TIME * 8.0) + rb0 * 77.0));       // the odd dying tube
			// about one shop sign in six is on its last legs: long dark spells that sputter back to life, with single letters failing on their own
			float cyc = fract(TIME / (9.0 + 8.0 * rb0) + rb0 * 7.0 + bidx * 0.37);
			flick *= mix(1.0, cyc < 0.6 ? 1.0 : (cyc < 0.78 ? step(0.5, hash11(floor(TIME * 12.0) + rb0 * 91.0)) : 0.04), dying);
			float lit_s = step(0.25, rb0);
			flick *= mv2_flicker(rb0 * 3.0 + bidx * 0.13, TIME);
			emit += (sign_colour(nc, cg) + nc * tube * 1.5) * flick * mix(0.03, 1.0, lit_s);
			albedo = mix(albedo, vec3(0.02), signb * 0.8);
			// grime and wet streaks run down the stone below the sign, street spill on the base of the wall
			albedo *= 1.0 - 0.35 * sn * (1.0 - open_shop) * smoothstep(3.5, 0.0, y);
			emit += neon * 0.05 * exp(-y * 0.55) * (1.0 - open_shop);
				albedo *= 1.0 - 0.3 * wbase * (1.0 - open_shop);
				rough = mix(rough, 0.2, wbase * (1.0 - open_shop));
		}

#endif
		// ---- top band: cornice / parapet ------------------------------------------------------------------------------
		if (y > ph - PARAPET_H && side_f < 0.5) {
			float k = smoothstep(ph - PARAPET_H, ph - PARAPET_H + 0.15, y);
			albedo = mix(albedo, wall * 1.05, k);
			rough = mix(rough, wrough, k);
			metal = mix(metal, wmetal, k);
			emit *= 1.0 - k;
			hf = mix(hf, 0.0, k);
			float coping = band(y, ph - 0.28, ph, am);
			albedo = mix(albedo, a_trim.rgb * 0.26, coping);
			if (detail > 0.5 && dist < 80.0) {      // dentil course under the coping: small blocks with dark gaps
				float dk_ = band(y, ph - 0.62, ph - 0.32, am) * (1.0 - smoothstep(0.08, 0.2, am));
				float dstep = step(0.5, fract(u / 0.46));
				albedo = mix(albedo, albedo * 0.62, dk_ * (1.0 - dstep));
				hf += 0.045 * dk_ * dstep + 0.03 * coping;
			}
		}

#ifndef FAR
		// ---- accents: corner light strips, horizontal bands, bounce light from the street and the roof belt --------------
		if (y > gh && y < ph - PARAPET_H && side_f < 0.5) {
			if (mod(flags, 2.0) > 0.5) {
				float cs = 1.0 - smoothstep(0.10 - am, 0.20 + am, min(u, fw - u));
				float pulse = 0.65 + 0.35 * sin(gy * 0.25 - TIME * 1.6 + bseed);
				emit += neon * cs * pulse * 2.0;
				albedo = mix(albedo, vec3(0.02), cs);
			}
			if (mod(floor(flags / 2.0), 2.0) > 0.5) {
				float ab = (mod(fi, 7.0) < 0.5) ? 1.0 - smoothstep(0.05 - am, 0.11 + am, fdist) : 0.0;
				emit += neon * ab * 1.5;
			}
			emit += neon * 0.035 * exp(-(y - gh) / 6.0) * wallmask;
		}

		// ---- big LED screen ---------------------------------------------------------------------------------------------
		if (mod(floor(flags / 8.0), 2.0) > 0.5 && fid > 1.5 && fid < 2.5 && fw > 14.0 && plain < 0.5) {
			float sy0 = max(gh + 3.0, ph * 0.34);
			float sy1 = sy0 + min(ph * 0.26, 14.0);
			vec2 suv = vec2((u - fw * 0.14) / (fw * 0.72), (y - sy0) / (sy1 - sy0));
			float inside = band(suv.x, 0.0, 1.0, am / fw) * band(suv.y, 0.0, 1.0, am / (sy1 - sy0));
			float rim = band(suv.x, -0.012, 1.012, am / fw) * band(suv.y, -0.02, 1.02, am / (sy1 - sy0)) - inside;
			emit = mix(emit, screen_content(suv, v_data.x, TIME, 0.02, fw * 0.72 / (sy1 - sy0)) * 1.5, inside);
			albedo = mix(albedo, vec3(0.01), max(inside, rim));
			metal = mix(metal, 0.0, inside);
			rough = mix(rough, 0.3, inside);
		}

#endif
		// ---- anti-aliasing: when window cells approach pixel size they melt into their average tone --------------------
		{
			float alias = max(smoothstep(0.20, 0.55, au), smoothstep(0.22, 0.6, av));
			float warea = (w1.x - w0.x) * (w1.y - w0.y);
			vec3 avg_e = mix(vec3(1.0, 0.70, 0.42), vec3(0.8, 0.9, 1.0), pal * 0.3) * lit_p * warea * 1.1;
			avg_e = mix(avg_e, avg_e * 0.10 + vec3(0.20, 0.27, 0.36) * warea * 0.55, day);
			if (y > gh && y < ph - PARAPET_H && plain < 0.5) {
				albedo = mix(albedo, mix(wall, glass, warea * 0.7), alias);
				emit = mix(emit, avg_e + emit * 0.0, alias);
				rough = mix(rough, 0.45, alias);
			}
		}

		// ---- distance: windows melt into an average tone so far towers do not shimmer -----------------------------------
		if (far_k > 0.0 && plain < 0.5) {
			float avg = lit_p * 0.42;
			vec3 avg_col = mix(vec3(0.9, 0.62, 0.42), vec3(0.5, 0.7, 1.0), pal * 0.25) * avg * 0.9;
			float cover = 0.45;
			if (far_bands > 0.5) {
				// w136: the integral of the window pattern over the pixel's footprint along the floors (av) and the columns (au): sharp strips at 150 m, the plain average where a pixel spans floors
				float avf = max(av, 0.001);
				float auf = max(au, 0.001);
				float dy = w1.y - w0.y;
				float dx = w1.x - w0.x;
				float y0 = yv - avf * 0.5;
				float y1 = yv + avf * 0.5;
				float by = ((floor(y1) * dy + clamp(fract(y1) - w0.y, 0.0, dy)) - (floor(y0) * dy + clamp(fract(y0) - w0.y, 0.0, dy))) / avf;
				float x0 = cu - auf * 0.5;
				float x1 = cu + auf * 0.5;
				float bx = ((floor(x1) * dx + clamp(fract(x1) - w0.x, 0.0, dx)) - (floor(x0) * dx + clamp(fract(x0) - w0.x, 0.0, dx))) / auf;
				float inside = smoothstep(-avf, 0.0, yv) * (1.0 - smoothstep(nfl - avf, nfl, yv));
				cover = clamp(by * mix(bx, dx, 0.35), 0.0, 1.0) * inside;
			}
			albedo = mix(albedo, mix(wall, glass, cover), far_k);
			emit = mix(emit, mix(avg_col * 1.2 * cover + neon * 0.02, avg_col * 0.12 * cover + vec3(0.20, 0.27, 0.36) * 0.55 * cover, day), far_k * step(gh, y));
		}
	}

#ifdef MIRROR
	ALBEDO = emit * emission_scale + albedo * vec3(0.05, 0.07, 0.09);
#else
	// w143: the shade of the buildings between this wall and the sun (height-map march, every tier; the real shadow map takes over near the camera on MED / HIGH)
	float hs_occ = 0.0;
	vec3 hs_k = vec3(1.0);
	if (hs_steps > 0.5) {
		vec3 hs_wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 hs_wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float hs_ndl = dot(hs_wn, city_sun.xyz);
		if (hs_ndl > 0.0) {
			hs_occ = hs_occlusion(hs_wp + hs_wn * 0.2, abs(hs_wn.y) > 0.5 ? 0.6 : 2.2, dist) * smoothstep(0.0, 0.25, hs_ndl);
		}
		hs_k = hs_light(hs_occ, hs_ndl) * (1.0 - hs_canyon_k * hs_canyon(hs_wp, hs_wn));
	}
#ifdef RELIEF
	NORMAL = NORMAL;
#endif
	ALBEDO = min(albedo * mix(1.0, 2.65, day), vec3(0.62)) * hs_k;                 // w149: the facades wear their day paint in the sun (the night albedo is 0.05 to 0.15)
	emit *= mix(vec3(1.0), mix(vec3(1.0), hs_tint, hs_occ * 0.35), day);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5 * (1.0 - 0.7 * hs_occ);
	EMISSION = emit * emission_scale;

	// ---- relief from the height field (screen-space derivative bump, no tangents needed) ------------------------------
	if (detail > 0.5 && far_k < 0.5) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 N = normalize(NORMAL);
		vec3 r1 = cross(dpdy, N);
		vec3 r2 = cross(N, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(hf) * r1 + dFdy(hf) * r2);
		NORMAL = normalize(abs(det) * N - grad * (1.25 * (1.0 - smoothstep(60.0, 150.0, dist))));
	}
	// quantum layer: thin-film sheen on the metal parts (window frames, shutters, panels), a glowing phase seam in the building's neon colour
	// (near field, full tiers only), and the rare second-state flicker of a facade patch. ALU only, nothing here samples a texture.
	if (qs_amount > 0.0 && far_k < 0.9) {
		float ndv_q = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float fk = 1.0 - far_k;
		vec3 film_q = qs_film(ndv_q, hash11(bseed * 1.9 + 4.0));
		film_q = mix(vec3(dot(film_q, vec3(0.3333))), film_q, 0.3);            // a wall seen along its face swept the whole hue wheel in vertical bands (director review 4, #3: the rainbow wall): the sheen is a tint, and it fades out at a grazing view
		EMISSION += film_q * metal * (0.03 + 0.06 * pow(1.0 - ndv_q, 2.0)) * smoothstep(0.02, 0.3, ndv_q) * (1.0 + wet) * qs_amount * fk;
		if (detail > 0.5 && far_k < 0.5) {
			vec3 wq = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
			vec2 sp = abs(nrm.x) > 0.5 ? wq.zy : wq.xy;
			float fl = qs_flicker(hash12(floor(sp / 5.0) + bseed), TIME);
			float sm = qs_seam(sp * 0.8 + bseed, 0.02) * (1.0 - clamp(dot(emit, vec3(1.0)), 0.0, 1.0)) * (1.0 - metal) * (1.0 - smoothstep(60.0, 150.0, dist));
			EMISSION += neon * sm * (0.06 + 0.9 * fl) * qs_amount * (1.0 - 0.9 * v_rk) * (1.0 - 0.8 * day);      // w150: the seam ran in pink scrawls over the new stone and brick: a rare flicker at night is what is left
		}
	}
#ifdef SRF
	if (dot(srf_n, srf_n) > 1e-6) {
		vec3 nv = (VIEW_MATRIX * MODEL_MATRIX * vec4(srf_n, 0.0)).xyz;
		NORMAL = normalize(NORMAL + normalize(nv + vec3(1e-6)) * length(srf_n));
	}
#endif
#endif
}
