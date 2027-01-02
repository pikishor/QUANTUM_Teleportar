// Shared by the Cars v2 shaders (car_paint, car_details, car_glass, car_wheel, car_lod).
//  * GPU damage: up to six dents (vertex displacement with a tilted normal) and a bitmask of torn-off parts (bumpers, hood, trunk, doors),
//    the same on every surface of a car so the paint, the trim and the glass move together;
//  * street_env(): a cheap procedural street at night / sky by day that the paint and the glass reflect (no reflection probe, no texture).

#include "res://assets/shaders/car_env.gdshaderinc"

uniform vec4 dent_a[6];                 // xyz = centre of the dent (model space), w = radius
uniform vec4 dent_b[6];                 // xyz = the way the panel is pushed (into the car), w = depth
uniform int dent_n = 0;
uniform vec4 hole_a[8];                 // wave 113: bullet holes. xyz = the hole (model space), w = radius
uniform vec4 hole_b[8];                 // xyz = the surface normal there (model space), w = seed 0..1
uniform int hole_n = 0;
uniform float hood_pop = 0.0;           // 0 .. 1: the hood lifted on its hinge (a hurt engine: the lid stands open, smoke and fire come out)
uniform vec4 hood_hinge = vec4(0.0, 0.95, -0.45, 0.0);   // y and z of the hinge line (model space, the rear edge of the hood), w unused
uniform float part_lost = 0.0;          // bit k set = body part k is gone (1 front bumper, 2 rear bumper, 3 hood, 4 trunk, 5 door FL, 6 door FR, 7 door RL, 8 door RR)

uniform float crumple = 0.0;            // w148: 1 = a deep dent folds the sheet metal (creases) and scrapes the paint to primer and steel; 0 = the smooth bowl of wave 147

uniform float hang_mask = 0.0;          // w150-fire: bit k = part k hangs by one end (same numbers as part_lost)
uniform float hang_z = 0.0;             // w150-fire: the hinge line of a sprung door (model z)
uniform vec4 lamp_out = vec4(0.0);      // w150-fire: broken lamps: front left, front right, rear left, rear right

varying vec3 v_obj;                     // model space position (after the dents)
varying vec3 v_nobj;                    // model space normal
varying float v_dent;                   // 0 .. 1 how much a dent pushed this vertex


float car_vertex(inout vec3 vtx, inout vec3 nrm, float part_id) {
	float dent = 0.0;
	for (int i = 0; i < 6; i++) {
		if (i >= dent_n) {
			break;
		}
		vec3 rel = vtx - dent_a[i].xyz;
		float r = dent_a[i].w;
		float q = dot(rel, rel) / (r * r);
		if (q < 1.0) {
			vec3 d = dent_b[i].xyz;
			float face = smoothstep(-0.15, 0.45, -dot(nrm, d));
			float w = (1.0 - q) * (1.0 - q) * face;
			vtx += d * (dent_b[i].w * w);
			if (crumple > 0.5 && dent_b[i].w > 0.09) {
				// folds: the panel buckles into ridges round the point of impact, sharper towards its middle
				vec3 rr = rel - d * dot(rel, d);
				float ph = length(rr) * 17.0 + rel.y * 9.0 + sin(rel.x * 13.0 + rel.z * 11.0) * 1.7;
				float am = (dent_b[i].w - 0.06) * 0.30 * w * 1.6;
				vtx -= d * (abs(sin(ph)) * 2.0 - 1.0) * am;
				vtx += vec3(sin(rel.y * 21.0), sin(rel.z * 19.0 + rel.x * 15.0) * 0.8, 0.0) * am * 0.6;
				nrm = normalize(nrm + normalize(rr + vec3(0.001)) * cos(ph) * sign(sin(ph)) * 0.9 * w);
			}
			vec3 radial = rel - d * dot(rel, d);
			nrm = normalize(nrm - radial * (dent_b[i].w * 4.0 * (1.0 - q) * face / (r * r)));
			dent = max(dent, w);
		}
	}
	if (hood_pop > 0.001 && part_id > 2.5 && part_id < 3.5) {
		// the hood (part 3) turns up about its hinge: the front edge (z < hinge) rises
		float a = hood_pop * 0.8;
		vec3 rel2 = vtx - vec3(0.0, hood_hinge.x, hood_hinge.y);
		float ca = cos(a);
		float sa = sin(a);
		vtx = vec3(rel2.x, rel2.y * ca - rel2.z * sa, rel2.y * sa + rel2.z * ca) + vec3(0.0, hood_hinge.x, hood_hinge.y);
		nrm = vec3(nrm.x, nrm.y * ca - nrm.z * sa, nrm.y * sa + nrm.z * ca);
	}
	if (hang_mask > 0.5 && part_id > 0.5 && (((int(hang_mask + 0.5) >> int(part_id + 0.5)) & 1) == 1)) {
		if (part_id < 2.5) {                 // a bumper: one end has come down to the road
			float k = clamp(vtx.x * (part_id < 1.5 ? 1.0 : -1.0) + 0.85, 0.0, 1.9);
			vtx.y -= k * k * 0.085;
			vtx.z += (part_id < 1.5 ? -0.07 : 0.07) * k;
		} else if (part_id > 4.5) {          // a door: sprung open about its front edge, sagging
			float k = max(vtx.z - hang_z, 0.0);
			vtx.x += sign(vtx.x) * k * 0.46;
			vtx.y -= k * 0.06;
		}
	}
	if (part_lost > 0.5 && part_id > 0.5) {
		int mask = int(part_lost + 0.5);
		if (((mask >> int(part_id + 0.5)) & 1) == 1) {
			vtx = vec3(vtx.x * 0.02, vtx.y * 0.02 + 0.3, vtx.z * 0.02);     // gone: collapsed into a speck inside the car
		}
	}
	return dent;
}


// w148: the paint of a crumpled panel. Irregular flakes (value noise, stretched along the car), never regular lines: stripes a few centimetres apart turned into white
// streaks at 390 lines and read as a broken picture, not as a crash.
float dent_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float dent_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(dent_hash(i), dent_hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(dent_hash(i + vec3(0.0, 1.0, 0.0)), dent_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(dent_hash(i + vec3(0.0, 0.0, 1.0)), dent_hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(dent_hash(i + vec3(0.0, 1.0, 1.0)), dent_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// x = bare steel (the heart of the hit), y = grey primer round it, z = shadow in the deepest folds.
vec3 scrape_mask(vec3 p, float dent) {
	if (crumple < 0.5 || dent < 0.02) {
		return vec3(0.0);
	}
	float n = dent_noise(p * vec3(9.0, 12.0, 6.0)) * 0.65 + dent_noise(p * vec3(24.0, 29.0, 15.0)) * 0.35;
	float k = dent * 0.8 + (n - 0.5) * 1.5;
	float on = smoothstep(0.12, 0.3, dent);
	float steel = smoothstep(0.98, 1.08, k) * on;                              // w150-fire: bare metal only at the heart of a deep hit (it read as patchwork)
	float primer = smoothstep(0.86, 1.0, k) * on * (1.0 - steel) * 0.6;
	return vec3(steel, primer, smoothstep(0.55, 1.0, dent) * smoothstep(0.55, 0.25, n) * 0.6);
}

// The buckled sheet: flat facets about 16 cm wide with a sharp crease between them. xyz = the tilt of this facet (-0.5 .. 0.5), w = 0 on a crease .. 1 inside a facet.
vec4 crease_facet(vec3 p) {
	vec3 q = p * vec3(6.0, 7.0, 5.0);
	vec3 i = floor(q - 0.5);
	float d1 = 9.0;
	float d2 = 9.0;
	vec3 id = i;
	for (int k = 0; k < 8; k++) {
		vec3 c = i + vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1));
		vec3 pt = c + 0.15 + 0.7 * vec3(dent_hash(c), dent_hash(c + 19.1), dent_hash(c + 47.3));
		float d = distance(q, pt);
		if (d < d1) {
			d2 = d1;
			d1 = d;
			id = c;
		} else {
			d2 = min(d2, d);
		}
	}
	return vec4(dent_hash(id + 3.7) - 0.5, dent_hash(id + 11.9) - 0.5, dent_hash(id + 29.3) - 0.5, smoothstep(0.0, 0.14, d2 - d1));
}


// Bullet holes (CarV2.add_hole): hole_a = the point where the round hit the car's hull box (model space), hole_b.xyz = the axis of the round, pointing back at the shooter. The hole is a thin cylinder
// along that axis: it is drawn on the first paint surface the round meets, up to 0.65 m behind the hull box (the shell sits a few centimetres inside it), never on a surface that faces away.
// x = the pit, y = the torn edge of the metal, z = the soot round it (all 0 .. 1).
vec3 hole_mask(vec3 p, vec3 nrm) {
	vec3 r = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= hole_n) {
			break;
		}
		vec3 axis = hole_b[i].xyz;
		vec3 d = p - hole_a[i].xyz;
		float along = dot(d, axis);
		if (along > 0.15 || along < -0.65 || dot(nrm, axis) < 0.1) {
			continue;
		}
		float rad = hole_a[i].w;
		float perp = length(d - axis * along);
		if (perp < rad * 3.4) {
			float q = perp / rad;
			float pit = 1.0 - smoothstep(0.55, 0.8, q);
			float burr = smoothstep(0.7, 0.85, q) * (1.0 - smoothstep(0.95, 1.2, q));
			float halo = 1.0 - smoothstep(1.0, 3.4, q);
			r = max(r, vec3(pit, burr, halo));
		}
	}
	return r;
}
