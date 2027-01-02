shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;
// w121-floors: the inside of a walk-in tower (scripts/interiors/tower_floors.gd). One material: vertex colour is the albedo, vertex alpha marks a light panel.
// Unshaded, no fog: the room lights itself.
// w150-rooms: real textures with normal maps (rooms_tex.gdshaderinc) and light that comes from the ceiling lamps: each lamp lights the floor, walls and furniture round
// it, corners and the foot and head of walls fall off, floors and wood shine. A lamp shot out goes dark and so does its light.
// UV.x = surface class (0 painted, 1 floor, 2 wall, 3 ceiling, 4 stair wall, 5 concrete, 6 wood, 7 leather / fabric, 8 metal, 9 wall tile, 10 carpet, 11 marble, 12 plywood);
// UV.y = world height of the ceiling above this surface. `actors` = 1 for the people standing in the rooms.

#include "res://assets/shaders/rooms_tex.gdshaderinc"

uniform float actors = 0.0;
uniform float srgb = 0.0;                   // 1: the vertex colours are written as sRGB (the street shops)
global uniform vec4 fire_lamp;              // w150: the nearest fire (FireFx): place and flickering strength: it lights the room it burns in
uniform vec3 lamp_o = vec3(0.0);            // world position of lamp cell (0, 0)
uniform vec3 lamp_t = vec3(1.0, 0.0, 0.0);
uniform vec3 lamp_n = vec3(0.0, 0.0, 1.0);
uniform float lamp_step = 5.0;
uniform vec3 lamp_col : source_color = vec3(1.0, 0.9, 0.74);
uniform float floor_layer = 0.0;
uniform vec4 storey = vec4(-1.0);            // ceiling of the street floor, clear height of the floors above, ceiling and floor of the top one (x < 0: not a tower)
uniform vec3 dead[8];                        // cell x, cell y, ceiling height of lamps shot out (z < -100: unused)

varying vec3 wn;
varying vec3 wp;
varying float cls;
varying float ceil_y;

void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cls = UV.x;
	ceil_y = UV.y;
}

bool is_dead(vec2 c, float cy) {
	for (int i = 0; i < 8; i++) {
		if (abs(dead[i].x - c.x) < 0.5 && abs(dead[i].y - c.y) < 0.5 && abs(dead[i].z - cy) < 0.5) {
			return true;
		}
	}
	return false;
}

void fragment() {
	vec3 base = mix(COLOR.rgb, pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), srgb);
	vec3 n = normalize(wn);
	float glow = COLOR.a * (1.0 - actors);
	if (actors > 0.5) {
		ALBEDO = base * (0.46 + 0.22 * n.y + 0.07 * n.x);
	} else if (glow > 0.5) {
		vec3 rel = wp - lamp_o;
		vec2 c = floor(vec2(dot(rel, lamp_t), dot(rel, lamp_n)) / lamp_step + 0.5);
		bool out_ = wp.y > ceil_y - 0.2 && is_dead(c, ceil_y);
		ALBEDO = out_ ? vec3(0.02) : base * 1.25;
		if (cls > 14.5) {                                        // a live screen: lines of text that scroll, a picture that changes, a slow sweep
			vec2 s = vec2(dot(rel, lamp_t) + dot(rel, lamp_n), wp.y);
			float row = floor(s.y * 34.0 + TIME * 1.3);
			float word = fract(sin(dot(vec2(floor(s.x * 26.0), row), vec2(12.9898, 78.233))) * 43758.5453);
			float cut = fract(sin(floor(TIME * 0.35 + s.x) * 91.7) * 437.5);
			ALBEDO *= (0.35 + 0.95 * step(0.42 + 0.2 * cut, word)) * (0.85 + 0.25 * sin(s.y * 9.0 - TIME * 2.2)) * mix(vec3(0.75, 1.0, 1.15), vec3(1.2, 0.95, 0.75), cut);
		}
	} else {
		float rough = 0.8;
		float layer = 3.0;
		float scale = 1.6;
		float ns = 0.6;
		float k = floor(cls + 0.5);
		if (k == 1.0) {
			layer = floor_layer;
			scale = layer == 4.0 ? 2.4 : (layer == 2.0 ? 1.8 : 1.6);
			rough = layer == 1.0 ? 1.0 : (layer == 4.0 ? 0.15 : 0.4);
			ns = 0.8;
		} else if (k == 3.0) {
			layer = 3.0; scale = 2.5; ns = 0.35;
		} else if (cls > 3.5 && cls < 4.5) {
			layer = 5.0; scale = 1.5; ns = 0.9;
		} else if (k == 5.0) {
			layer = 5.0; scale = 1.0;
		} else if (k == 6.0) {
			layer = 7.0; scale = 0.9; rough = 0.3; ns = 0.5;
		} else if (k == 7.0) {
			layer = 8.0; scale = 0.5; rough = 0.55; ns = 0.9;
		} else if (k == 8.0) {
			layer = 3.0; scale = 0.6; rough = 0.2; ns = 0.1;
		} else if (k == 9.0) {
			layer = 6.0; scale = 1.2; rough = 0.2; ns = 1.0;
		} else if (k == 10.0) {
			layer = 1.0; scale = 1.0; rough = 1.0; ns = 0.8;
		} else if (k == 11.0) {
			layer = 4.0; scale = 2.0; rough = 0.12; ns = 0.5;
		} else if (k == 12.0) {
			layer = 9.0; scale = 1.2; rough = 0.6;
		} else if (k == 13.0) {
			layer = 0.0; scale = 1.6; rough = 0.35; ns = 0.8;
		} else if (k == 14.0) {
			layer = 2.0; scale = 1.5; rough = 0.25; ns = 0.9;
		} else if (k == 0.0) {
			layer = 3.0; scale = 0.9; ns = 0.2; rough = 0.5;
		}
		vec3 flat_n = n;
		vec3 alb = base * rooms_surf(wp, n, layer, scale, ns) * (layer == 1.0 ? 0.72 : 1.0);
		// the scanned wood and concrete are strong pictures: seen over a whole wall at phone size they read as noise, so part of their contrast goes
		float calm = (layer == 7.0) ? 0.55 : ((layer == 5.0) ? 0.5 : ((layer == 0.0) ? 0.75 : 1.0));
		vec3 plain = base * dot(rooms_mean(layer), vec3(0.3, 0.59, 0.11));
		alb = mix(plain, mix(vec3(dot(alb, vec3(0.3, 0.59, 0.11)) * base / max(dot(base, vec3(0.3, 0.59, 0.11)), 0.01)), alb, 0.5), calm);
		if (k == 1.0 && layer == 1.0) {
			alb = mix(vec3(dot(alb, vec3(0.3, 0.55, 0.15))), alb, 0.7);         // a carpet's pile, not a red lacquer
		}
		if (k == 1.0 && layer == 0.0) {
			alb = mix(vec3(dot(alb, vec3(0.3, 0.55, 0.15))), alb, 0.75) * 0.66;        // boards, not orange plastic
		}
		// lamps: the four ceiling cells round the point
		vec3 rel = wp - lamp_o;
		vec2 q = vec2(dot(rel, lamp_t), dot(rel, lamp_n)) / lamp_step;
		vec2 c0 = floor(q);
		float ly = ceil_y - 0.12;
		float diff = 0.0;
		float spec = 0.0;
		vec3 view = normalize(CAMERA_POSITION_WORLD - wp);
		float sp_pow = mix(90.0, 6.0, rough);
		for (int i = 0; i < 4; i++) {
			vec2 c = c0 + vec2(float(i - 2 * (i / 2)), float(i / 2));
			vec3 lp = lamp_o + (lamp_t * c.x + lamp_n * c.y) * lamp_step;
			lp.y = ly;
			vec3 d = lp - wp;
			float d2 = dot(d, d);
			if (d2 > 60.0 || is_dead(c, ceil_y)) {
				continue;
			}
			vec3 ld = d * inversesqrt(d2);
			float att = 1.0 / (1.0 + d2 * 0.16);
			att *= 1.0 - smoothstep(30.0, 60.0, d2);
			float wrap = max(dot(n, ld) * 0.75 + 0.25, 0.0);
			diff += att * wrap;
			spec += att * pow(max(dot(n, normalize(ld + view)), 0.0), sp_pow);
		}
		// soft occlusion where walls meet floor and ceiling
		float ao = 1.0;
		float h_up = clamp(ceil_y - wp.y, 0.0, 6.0);
		if (abs(flat_n.y) < 0.5) {
			float fl = ceil_y < storey.x + 0.1 ? 0.0 : (ceil_y > storey.z - 0.05 ? storey.w : ceil_y - storey.y);
			float h_dn = storey.x < 0.0 ? mod(wp.y + 0.02, 3.5) : max(wp.y - fl, 0.0);          // (the shade at the foot of a wall: it was a line across the wall where a floor was not 3.5 m high)
			ao = mix(0.62, 1.0, smoothstep(0.0, 0.7, h_up)) * mix(0.68, 1.0, smoothstep(0.0, 0.55, h_dn));
		}
		float amb = 0.17 + 0.06 * n.y + 0.035 * n.x - 0.02 * n.z;
		vec3 lit = vec3(amb * 0.92, amb, amb * 1.12) + lamp_col * diff * 1.0;
		vec3 fd = fire_lamp.xyz - wp;
		float f2 = dot(fd, fd);
		lit += vec3(1.0, 0.42, 0.12) * fire_lamp.w * 0.5 * max(dot(n, fd * inversesqrt(max(f2, 0.01))) * 0.7 + 0.3, 0.0) / (1.0 + f2 * 0.22) * (1.0 - smoothstep(40.0, 90.0, f2));
		ALBEDO = alb * lit * ao + lamp_col * spec * (1.0 - rough) * 0.5 * ao;
	}
}
