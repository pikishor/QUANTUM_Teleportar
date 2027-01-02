shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
// Every mark a blast leaves behind (scripts/fx/blast_marks.gd): ONE MultiMesh of quads, ONE draw call, no textures. The kind is in INSTANCE_CUSTOM.w:
//   0 liquid splat on the ground   5 liquid splat on a wall (drips run down)   6 oil (dark, rainbow film)
//   1 ripple ring of a puddle splash   2 scorch (soot, ember rim that cools)   3 cracks and pockmarks in concrete   4 cracked glass
//   STRUCTURE DAMAGE (wave 113, scripts/combat/structure_damage.gd): 7 broken window (the glass is out from the middle, ragged teeth at the frame, a dark room behind)
//   8 wall breach (an irregular hole with a pale broken rim, a spall scar, soot above, rusty rebar)   9 ground crater (a dark pit, a lit rim, rays of thrown earth)   10 spall scar (pale fresh concrete)
// INSTANCE_CUSTOM: x = birth (blast clock), y = seed 0..1, z = life in seconds, w = kind. COLOR: rgb = the fluid / glow colour, a = glow strength.
// A liquid splat spreads fast, keeps creeping a little, shines while it is wet, dulls as it dries and fades out over the last 30 % of its life.

uniform float clock = 0.0;
global uniform vec4 relief_mark;         // the camera and the radius of the real facade relief (facade_relief.gd)
uniform float dim = 1.0;                // reduce flash: lowers the glow of fresh marks

varying flat vec4 v_cu;
varying flat vec4 v_c;
varying vec3 v_cam;                     // w150-fire: the camera in the mark's own frame, metres (x right, y up, z out of the wall)
varying flat vec2 v_size;               // w150-fire: width and height of the mark, metres

float h11(float n) { return fract(sin(n * 127.1 + 3.7) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + 3.7) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(wp - CAMERA_POSITION_WORLD);
	float sc = max(length(MODEL_MATRIX[2].xyz), 0.001);
	VERTEX.z += (0.012 + 0.0009 * d) / sc;           // lift grows with the distance: no z-fighting with the street far away
	v_cu = INSTANCE_CUSTOM;
	v_c = COLOR;
	v_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * vec3(v_size, sc);
	if (v_cu.w > 6.5 && v_cu.w < 8.5 && sc > 1.02) {   // w150: a pane or a hole in a real recess (the length of the normal is 1 + its depth): it lies where the glass is, not flat across the opening
		float in_ = (sc - 1.0) * (relief_mark.w > 0.0 ? 1.0 - smoothstep(relief_mark.w * 0.80, relief_mark.w * 0.97, length(relief_mark.xyz - MODEL_MATRIX[3].xyz)) : 0.0);
		VERTEX.z -= in_ / sc;
		v_cam.z += in_;
	}
}

// boundary radius of a splat in direction a
float splat_radius(float a, float s, float g) {
	float r = 0.52 + 0.10 * sin(3.0 * a + s * 6.28) + 0.07 * sin(5.0 * a + h11(s) * 6.28) + 0.04 * sin(9.0 * a + h11(s + 2.0) * 6.28);
	for (int i = 0; i < 5; i++) {                      // splash arms: long at first, shorter once the pool has settled
		float fi = float(i);
		float aa = h11(s * 7.0 + fi) * 6.2832;
		float dl = abs(mod(a - aa + 3.1416, 6.2832) - 3.1416);
		r += exp(-dl * dl * 40.0) * (0.1 + 0.2 * h11(s + fi * 3.1)) * (1.0 - 0.45 * g);
	}
	return r;
}

// w150-fire: THE ROOM BEHIND A HOLE (interior mapping: no geometry, the ray from the eye is followed into a box behind the wall, so the room shifts as the player walks: real depth).
// ro = where the ray enters, rd = its direction (metres, z < 0 into the wall). lamp = the light of the room.
vec3 room_behind(vec3 ro, vec3 rd, vec2 half_ext, float depth, vec3 lamp, float seed) {
	rd.z = min(rd.z, -0.02);
	float tx = ((rd.x > 0.0 ? half_ext.x : -half_ext.x) - ro.x) / (abs(rd.x) < 0.001 ? 0.001 : rd.x);
	float ty = ((rd.y > 0.0 ? half_ext.y : -half_ext.y) - ro.y) / (abs(rd.y) < 0.001 ? 0.001 : rd.y);
	float tz = (-depth - ro.z) / rd.z;
	float t = min(min(tx, ty), tz);
	vec3 q = ro + rd * t;
	float back = clamp(-q.z / depth, 0.0, 1.0);
	vec3 wall = mix(vec3(0.5, 0.42, 0.33), vec3(0.3, 0.38, 0.42), h11(seed * 4.0));
	vec3 col;
	if (t == tz) {                                   // the far wall: a door, a picture, a shelf, a sofa
		vec2 u = q.xy / half_ext;
		col = wall;
		float door = step(abs(u.x - (h11(seed) > 0.5 ? 0.6 : -0.6)), 0.22) * step(u.y, 0.45);
		col = mix(col, vec3(0.12, 0.08, 0.05), door);
		vec2 pc = u - vec2(h11(seed) > 0.5 ? -0.35 : 0.35, 0.3);
		col = mix(col, vec3(0.08, 0.06, 0.05), step(abs(pc.x), 0.24) * step(abs(pc.y), 0.2));
		col = mix(col, 0.5 + 0.4 * cos(vec3(0.0, 2.1, 4.2) + seed * 6.0 + pc.x * 7.0), step(abs(pc.x), 0.19) * step(abs(pc.y), 0.15) * 0.6);
		float sofa = step(abs(u.x - (h11(seed) > 0.5 ? -0.3 : 0.3)), 0.46) * step(u.y, -0.45 - 0.12 * step(0.34, abs(u.x - (h11(seed) > 0.5 ? -0.3 : 0.3))) * -1.0);
		col = mix(col, vec3(0.16, 0.06, 0.05), sofa);
	} else if (t == ty && rd.y < 0.0) {              // the floor: boards, with fallen pieces
		col = vec3(0.24, 0.15, 0.09) * (0.75 + 0.25 * step(0.08, fract(q.x * 3.0))) * (0.8 + 0.3 * h11(floor(q.x * 3.0) + seed));
		col = mix(col, vec3(0.32, 0.3, 0.28), step(0.72, vn(q.xz * 7.0 + seed * 9.0)) * (1.0 - back));
	} else if (t == ty) {                            // the ceiling and its lamp
		col = wall * 1.15;
		col += vec3(1.0, 0.85, 0.55) * smoothstep(0.34, 0.05, length(vec2(q.x, q.z + depth * 0.5))) * step(0.45, lamp.r);
	} else {
		col = wall * 0.72;
		col = mix(col, col * 0.45, step(abs(-q.z - depth * 0.55), 0.35) * step(q.y, half_ext.y * 0.25));   // a cupboard on the side wall
	}
	float lit = mix(0.22, 0.95, step(0.45, lamp.r));
	float corner = smoothstep(0.0, 0.35, min(half_ext.x - abs(q.x), half_ext.y - abs(q.y)) + (t == tz ? 0.0 : 0.25));
	return col * lit * (1.0 - 0.5 * back * back) * (0.6 + 0.4 * corner) * (t == tz ? 0.85 : 1.0);
}

void fragment() {
	float birth = v_cu.x;
	float seed = v_cu.y;
	float life = max(v_cu.z, 0.1);
	float kind = v_cu.w;
	float age = clock - birth;
	if (age < 0.0) { discard; }
	vec2 p = UV * 2.0 - 1.0;                          // +y is down the wall
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 C = v_c.rgb;
	float glow = v_c.a;
	float fade = 1.0 - smoothstep(life * 0.7, life, age);
	float pop = smoothstep(0.0, 0.07, age);
	vec3 col = C;
	float alpha = 0.0;

	if (kind < 0.5 || (kind > 4.5 && kind < 6.5)) {
		// ---- liquid ----
		float g = 1.0 - exp(-age * 2.4);
		float creep = 1.0 + 0.07 * (1.0 - exp(-age * 0.12));
		float R = splat_radius(a, seed, g) * mix(0.35, 1.0, g) * creep;
		float inside = clamp((R - r) / max(R, 0.05), 0.0, 1.0);
		float pool = smoothstep(0.0, 0.05, R - r);
		float drops = 0.0;
		for (int i = 0; i < 8; i++) {
			float fi = float(i);
			float da = h11(seed * 5.0 + fi) * 6.2832;
			float dd = (0.62 + 0.34 * h11(seed + fi * 1.7)) * mix(0.3, 1.0, g);
			float dr = 0.018 + 0.04 * h11(seed * 2.0 + fi * 0.9);
			float d = length(p - vec2(cos(da), sin(da)) * dd) - dr;
			drops = max(drops, smoothstep(0.012, 0.0, d) * step(fi * 0.09, g));
		}
		float m = max(pool, drops);
		if (kind > 4.5 && kind < 5.5) {               // wall: drips run down from the lower half of the splat
			float run = 1.0 - exp(-age * 0.45);
			for (int i = 0; i < 5; i++) {
				float fi = float(i);
				float x = (h11(seed * 3.0 + fi) - 0.5) * R * 1.5;
				float w = 0.018 + 0.02 * h11(seed + fi);
				float y0 = 0.1;
				float y1 = y0 + (0.15 + 0.6 * h11(seed * 4.0 + fi * 2.3)) * run;
				float stripe = (1.0 - smoothstep(w * 0.5, w, abs(p.x - x))) * smoothstep(y0 - 0.02, y0, p.y) * (1.0 - smoothstep(y1 - 0.03, y1, p.y));
				float head = smoothstep(w * 1.7, w * 0.8, length(p - vec2(x, y1)));
				m = max(m, max(stripe, head) * step(0.0, y1 - y0));
			}
			m *= smoothstep(1.0, 0.8, r + 0.0);
		}
		float dry = smoothstep(life * 0.25, life * 0.9, age);
		float wet = 1.0 - dry;
		float edge = smoothstep(0.0, 0.12, R - r);
		vec3 deep = C * C * (0.5 + 0.35 * inside);       // squared: saturated and darker, filmic tone mapping washes bright colours out
		vec3 rim = C * 0.85;
		col = mix(rim, deep, smoothstep(0.0, 0.3, R - r));
		col += C * C * glow * (0.12 + 0.3 * inside) * wet * mix(1.0, dim, step(age, 3.0));   // the fresh fluid glows
		if (kind > 5.5) {                              // oil: black with a thin rainbow film
			vec3 film = 0.5 + 0.5 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + r * 1.4 + a * 0.12 + seed));
			col = mix(vec3(0.015, 0.014, 0.018), film * 0.35, 0.16 * smoothstep(0.1, 0.6, inside) * wet);
		}
		// wet highlights: a fake window reflection and a crescent on the rim
		float spec = smoothstep(0.24, 0.0, length((p - vec2(-0.16, -0.18) * R * 1.6) * vec2(1.0, 1.7))) * pool;
		float crescent = (smoothstep(0.0, 0.07, R - r) - smoothstep(0.07, 0.2, R - r)) * (0.5 + 0.5 * dot(normalize(p + 0.0001), vec2(-0.6, -0.8)));
		col += mix(C, vec3(1.0), 0.35) * (spec * 0.3 + crescent * 0.22) * wet;
		alpha = m * (0.82 + 0.1 * edge) * fade * pop;
	} else if (kind < 1.5) {
		// ---- ripple ring ----
		float t = clamp(age / life, 0.0, 1.0);
		float rr = 0.2 + 0.75 * t;
		float ring = exp(-pow((r - rr) / 0.06, 2.0));
		float rr2 = 0.1 + 0.6 * clamp(t * 1.2 - 0.1, 0.0, 1.0);
		ring += 0.6 * exp(-pow((r - rr2) / 0.05, 2.0));
		col = mix(vec3(0.75, 0.88, 1.0), C, 0.35) * 1.2;
		alpha = ring * pow(1.0 - t, 1.5) * 0.6 * step(r, 1.0);
	} else if (kind < 2.5) {
		// ---- scorch ----
		float Rb = 0.62 + 0.1 * sin(3.0 * a + seed * 6.28) + 0.07 * sin(7.0 * a + seed * 11.0) + 0.05 * sin(13.0 * a + seed * 3.0);
		float streak = 0.5 + 0.5 * sin(a * 23.0 + seed * 40.0) * sin(a * 9.0 + seed * 7.0);
		Rb *= 0.9 + 0.2 * streak;
		float soot = smoothstep(Rb, Rb * 0.25, r);
		col = vec3(0.012, 0.011, 0.013) + vec3(0.02) * streak * (1.0 - soot);
		// the ember rim of a fresh scorch: a narrow ring of GLITTERING orange sparks that dies in under two seconds (the first version was a solid cream plate of light on the wall: a sticker)
		float ember = (1.0 - smoothstep(0.0, 1.8, age)) * dim;
		float ringm = smoothstep(Rb * 0.4, Rb * 0.62, r) * (1.0 - smoothstep(Rb * 0.62, Rb * 0.9, r));
		float glints = smoothstep(0.38, 0.78, vn(p * 7.0 + vec2(seed * 30.0, age * 2.0)));
		vec3 hot = mix(C, vec3(1.0, 0.34, 0.06), 0.65);
		col = mix(col, hot * (0.9 + 0.7 * glow), ember * ringm * glints * 0.9);
		alpha = soot * 0.82 * fade * pop;
	} else if (kind < 4.5) {
		// ---- cracks and pockmarks (3 = concrete, 4 = glass) ----
		float glass = step(3.5, kind);
		float cr = 0.0;
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float ang = seed * 6.2832 + fi * 0.9 + h11(seed + fi) * 0.7;
			vec2 dir = vec2(cos(ang), sin(ang));
			float len = 0.5 + 0.45 * h11(seed * 3.0 + fi * 1.3);
			float q = dot(p, dir);
			float lat = abs(dot(p, vec2(-dir.y, dir.x)) + 0.035 * sin(q * 16.0 + fi * 2.0));
			float wd = 0.0025 + 0.007 * clamp(1.0 - q / len, 0.0, 1.0);
			cr = max(cr, (1.0 - smoothstep(wd * 0.6, wd * 1.5, lat)) * step(0.02, q) * (1.0 - smoothstep(len * 0.85, len, q)));
		}
		float pock = 0.0;
		float rim = 0.0;
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			float pa = h11(seed * 9.0 + fi * 2.1) * 6.2832;
			float pd = 0.12 + 0.7 * h11(seed + fi * 4.7);
			float pr = 0.012 + 0.03 * h11(seed * 6.0 + fi) * h11(seed * 6.0 + fi);
			float d = length(p - vec2(cos(pa), sin(pa)) * pd);
			pock = max(pock, 1.0 - smoothstep(pr * 0.7, pr, d));
			rim = max(rim, smoothstep(pr * 0.7, pr, d) * (1.0 - smoothstep(pr, pr * 1.4, d)));
		}
		pock *= (1.0 - glass);
		rim *= (1.0 - glass);
		float halo = (1.0 - smoothstep(0.0, 1.0, r)) * 0.14;
		if (glass > 0.5) {
			float star = exp(-r * r * 40.0);
			col = mix(vec3(0.8, 0.95, 1.0), vec3(1.0), star);
			alpha = (cr * 0.8 + star * 0.5) * fade * pop;
		} else {
			col = mix(vec3(0.02, 0.02, 0.022), vec3(0.27, 0.26, 0.24), rim * 0.7);
			col = mix(col, vec3(0.3, 0.29, 0.27), halo * (1.0 - max(cr, pock)) * 3.0);
			alpha = max(max(cr * 0.7, pock * 0.85), max(rim * 0.1, halo * 0.8)) * fade * pop;
		}
	} else if (kind < 7.5) {
		// ---- broken window: COLOR.rgb = the light of the room behind, COLOR.a = how much of the pane is gone. A dark opening with ragged glass teeth, a lamp glow low in the room, a bright rim of shards ----
		float pane = 1.0 - smoothstep(0.9, 0.96, max(abs(p.x), abs(p.y)));
		float jag = vn(vec2(a * 2.5 + seed * 20.0, seed * 5.0));
		float teeth = vn(vec2(a * 11.0 + seed * 37.0, 3.1 + seed));
		float Rh = 0.4 + 0.5 * glow + 0.22 * (jag - 0.5) + 0.1 * sin(a * 5.0 + seed * 6.28) + 0.14 * (teeth - 0.5);
		float dist = length(p * vec2(0.82, 1.0));
		float gone = smoothstep(Rh + 0.025, Rh - 0.025, dist);
		float lit_room = step(0.45, C.r);                                          // a warm room (the light of the room is the colour) or a dark one
		float lamp = smoothstep(0.6, 0.0, abs(p.x - (h11(seed * 7.0) - 0.5) * 0.9)) * smoothstep(-0.6, 0.5, p.y);      // the glow of a lamp, low in the room
		vec3 room = vec3(0.008, 0.011, 0.022) + C * (0.1 + 0.3 * lit_room) * lamp * (0.55 + 0.45 * h11(seed * 3.0 + 1.0));
		room += vec3(0.03, 0.035, 0.05) * (1.0 - smoothstep(0.0, 0.2, abs(p.x - (h11(seed * 5.0) - 0.5) * 0.7))) * smoothstep(0.7, 0.0, abs(p.y));   // a curtain or a shelf edge in the dark
		float web = 0.0;
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float ang = seed * 6.2832 + fi * 0.93 + h11(seed + fi) * 0.8;
			vec2 dir = vec2(cos(ang), sin(ang));
			float q = dot(p, dir);
			float lat = abs(dot(p, vec2(-dir.y, dir.x)) + 0.03 * sin(q * 14.0 + fi));
			web = max(web, (1.0 - smoothstep(0.008, 0.026, lat)) * step(0.03, q) * (1.0 - smoothstep(0.7, 1.0, q)));
		}
		vec3 ro = vec3(p.x * 0.5 * v_size.x, -p.y * 0.5 * v_size.y, 0.0);
		vec3 rd = normalize(ro - v_cam);
		room = room_behind(ro, rd, vec2(v_size.x * 0.62, v_size.y * 0.62), 2.6, C, seed);
		// the reveal: the thickness of the wall round the opening
		vec3 q = ro + rd * (0.22 / max(-rd.z, 0.05));
		float reveal = step(0.93, max(abs(q.x) / (v_size.x * 0.5), abs(q.y) / (v_size.y * 0.5)));
		room = mix(room, vec3(0.2, 0.18, 0.16) * (q.y < -v_size.y * 0.4 ? 1.7 : 1.0), reveal);
		vec3 glass_col = vec3(0.6, 0.74, 0.84);
		col = mix(glass_col, room, gone);
		float rim = (1.0 - smoothstep(0.0, 0.03 + 0.05 * teeth, abs(dist - Rh))) * step(0.42, vn(vec2(a * 7.0 + seed * 11.0, seed * 9.0)));          // the teeth of glass still in the frame: some of the way round, not a white line
		col = mix(col, vec3(0.36, 0.44, 0.5) * (0.7 + 0.6 * vn(p * 16.0)), rim * 0.8);
		alpha = pane * mix(0.22 + 0.5 * web, 0.97, gone);
		alpha = max(alpha, pane * rim * 0.9);
		float frame = (1.0 - smoothstep(0.0, 0.035, abs(max(abs(p.x), abs(p.y)) - 0.93))) * pane;
		col = mix(col, vec3(0.04, 0.045, 0.05), frame * 0.7);
		alpha = max(alpha, frame * 0.55);
		alpha *= fade * pop;
	} else if (kind < 8.5) {
		// ---- wall breach: crumbling edge, exposed brick that sinks into a dark void, a pale broken rim, a spall scar round it, soot above (up the wall is -y), rusty rebar stubs ----
		vec2 dr = p / max(r, 0.001);                                              // (noise round the circle: no seam, no petals)
		float Rb = 0.47 + 0.05 * sin(2.0 * a + seed * 6.28) + 0.26 * (vn(dr * 1.9 + seed * 9.0) - 0.5) + 0.16 * (vn(dr * 5.3 + seed * 23.0) - 0.5);
		float nz = 0.6 * vn(p * 9.0 + vec2(seed * 20.0, seed * 7.0)) + 0.4 * vn(p * 21.0 + vec2(seed * 5.0, seed * 31.0));
		float rr = r + (nz - 0.5) * 0.24;
		float hole = smoothstep(Rb + 0.03, Rb - 0.03, rr);
		float rimz = smoothstep(Rb + 0.075, Rb, rr) * (1.0 - hole);
		float scar = smoothstep(1.0, Rb * 0.9, r) * (0.3 + 0.7 * vn(p * 6.0 + seed * 13.0)) * (1.0 - hole);
		float soot = smoothstep(0.15, 0.95, r) * (1.0 - smoothstep(-0.05, 0.25, p.y)) * (0.35 + 0.65 * vn(vec2(p.x * 5.0 + seed * 8.0, p.y * 1.5)));
		vec2 bp = vec2(p.x * 7.0, p.y * 11.0);
		bp.x += mod(floor(bp.y), 2.0) * 0.5;
		vec2 cell = fract(bp);
		float mortar = clamp(step(cell.x, 0.09) + step(cell.y, 0.14), 0.0, 1.0);
		vec3 brick = mix(vec3(0.36, 0.18, 0.13), vec3(0.2, 0.1, 0.08), h21(floor(bp) + seed * 10.0));
		brick = mix(brick, vec3(0.1, 0.09, 0.085), mortar);
		float depth = smoothstep(Rb, 0.0, r);
		float voidk = smoothstep(Rb * 0.6, Rb * 0.22, rr);
		vec3 inner = mix(brick, vec3(0.02, 0.018, 0.02), clamp(depth * 1.1, 0.0, 1.0));
		inner = mix(inner, vec3(0.005), voidk);
		float lit = 0.5 + 0.5 * dot(normalize(p + 0.0001), vec2(0.4, 0.9));
		float bar = 0.0;
		for (int i = 0; i < 2; i++) {
			float fi = float(i);
			float ang = 0.5 + fi * 1.7 + seed * 2.0;
			vec2 dir = vec2(cos(ang), sin(ang));
			float along = dot(p, dir);
			bar = max(bar, (1.0 - smoothstep(0.01, 0.026, abs(dot(p, vec2(-dir.y, dir.x))))) * step(0.1, along) * (1.0 - smoothstep(Rb * 0.9, Rb * 1.05, along)));
		}
		// w150-fire: through the hole: the broken thickness of the wall (brick courses), bent rebar across it, and the room beyond
		{
			vec3 ro = vec3(p.x * 0.5 * v_size.x, -p.y * 0.5 * v_size.y, 0.0);
			vec3 rd = normalize(ro - v_cam);
			float inz = max(-rd.z, 0.08);
			float R_m = Rb * 0.5 * v_size.x;
			vec3 far_p = ro + rd * (0.4 / inz);                          // where the ray leaves the wall
			if (length(far_p.xy) < R_m * 1.08) {
				inner = room_behind(ro + rd * (0.4 / inz), rd, vec2(max(v_size.x * 0.75, 1.4), max(v_size.y * 0.6, 1.25)), 3.0, vec3(h11(seed * 2.0), 0.6, 0.4), seed);
			} else {
				float lo = 0.0;
				float hi = 0.4;
				for (int i = 0; i < 5; i++) {                              // the depth at which the ray meets the ragged side of the hole
					float mid = (lo + hi) * 0.5;
					if (length((ro + rd * (mid / inz)).xy) > R_m) { hi = mid; } else { lo = mid; }
				}
				vec3 hitp = ro + rd * (hi / inz);
				float course = fract(hitp.y * 9.0);
				vec3 br = mix(vec3(0.44, 0.22, 0.14), vec3(0.26, 0.13, 0.09), h11(floor(hitp.y * 9.0) + floor((hitp.x - hitp.z) * 5.0) * 7.0 + seed));
				br = mix(br, vec3(0.36, 0.34, 0.31), step(course, 0.14));
				br = mix(vec3(0.5, 0.47, 0.43), br, smoothstep(0.02, 0.12, hi));       // plaster at the face, brick behind it
				inner = br * (1.1 - hi * 1.7) * (hitp.y < 0.0 ? 1.25 : 0.75);
			}
			vec3 bp3 = ro + rd * (0.14 / inz);
			float rb_x = abs(fract(bp3.x * 2.6 + 0.35 * sin(bp3.y * 2.0 + seed * 9.0)) - 0.5);
			float rb_y = abs(fract(bp3.y * 2.2 + seed + 0.2 * sin(bp3.x * 3.0)) - 0.5);
			float rebar = max(step(rb_x, 0.035) * step(vn(vec2(floor(bp3.x * 2.6) + seed * 7.0, bp3.y * 1.3)), 0.62), step(rb_y, 0.03) * step(vn(vec2(floor(bp3.y * 2.2) + seed * 3.0, bp3.x * 1.3)), 0.5));
			rebar *= step(R_m * 0.38, length(bp3.xy)) * step(length(bp3.xy), R_m);     // the middle is blown out: the bars that are left stick in from the edge
			inner = mix(inner, vec3(0.3, 0.13, 0.06), rebar);
		}
		col = inner;
		col = mix(col, vec3(0.15, 0.135, 0.12) * (0.45 + 0.8 * lit) * (0.5 + 1.0 * nz), rimz * 0.9);
		col = mix(col, mix(vec3(0.13, 0.12, 0.11), brick, step(0.62, vn(p * 4.0 + seed * 3.0))), scar * 0.8);
		col = mix(col, vec3(0.025), soot * 0.5);
		alpha = max(hole * 0.97, max(rimz * 0.88, max(scar * 0.5, soot * 0.4)));
		alpha *= fade * pop;
	} else if (kind < 9.5) {
		// ---- ground crater: a dark pit, a ridge lit on the sunward side, rays of thrown earth ----
		float Rc = 0.46 + 0.07 * sin(3.0 * a + seed * 6.28) + 0.05 * sin(8.0 * a + seed * 3.0);
		{                                             // w150-fire: a bowl: the view ray is followed down into it, so the pit shifts and its far side shows
			vec3 ro = vec3(p.x * 0.5 * v_size.x, -p.y * 0.5 * v_size.y, 0.0);
			vec3 rd = normalize(ro - v_cam);
			vec2 sl = rd.xy / max(-rd.z, 0.2);
			float dd = 0.16 * v_size.x * smoothstep(Rc, 0.0, r);
			vec2 pm = ro.xy + sl * dd * 0.8;
			p = vec2(pm.x / (0.5 * v_size.x), -pm.y / (0.5 * v_size.y));
			r = length(p);
			a = atan(p.y, p.x);
		}
		float depth = smoothstep(Rc, 0.0, r);
		float ridge = smoothstep(Rc + 0.12, Rc, r) - smoothstep(Rc, Rc - 0.2, r);
		float rays = pow(abs(sin(a * 9.0 + seed * 20.0)), 14.0) * smoothstep(Rc, Rc + 0.2, r) * (1.0 - smoothstep(0.7, 1.0, r));
		col = mix(vec3(0.07, 0.06, 0.055), vec3(0.012), depth);
		col = mix(col, vec3(0.38, 0.35, 0.3), clamp(ridge, 0.0, 1.0) * (0.35 + 0.5 * (0.5 + 0.5 * dot(normalize(p + 0.0001), vec2(0.5, -0.8)))));
		col = mix(col, vec3(0.22, 0.2, 0.17), rays * 0.7);
		float clods = step(0.62, vn(p * 13.0 + seed * 5.0)) * step(r, Rc * 1.15);
		col = mix(col, col * 2.4 + vec3(0.02), clods * 0.7);
		col *= 1.0 - 0.55 * smoothstep(0.05, 0.6, dot(normalize(p + 0.0001), vec2(-0.3, 0.95))) * step(r, Rc);   // the near wall of the pit in shadow
		alpha = max(smoothstep(Rc + 0.03, Rc - 0.03, r) * 0.96, max(clamp(ridge, 0.0, 1.0) * 0.7, rays * 0.55));
		alpha *= fade * pop;
	} else if (kind > 10.5) {
		// ---- w150-fire: a bullet hole that stays. COLOR.a = the surface (0 concrete, 1 metal, 2 glass, 3 wood, 4 asphalt) ----
		float jg = (vn(vec2(a * 4.0 + seed * 20.0, seed * 7.0)) - 0.5) * 0.14;
		float pit = smoothstep(0.24, 0.18, r + jg * 0.5);
		float halo = smoothstep(0.85, 0.2, r + jg) * (1.0 - pit);
		float rim = smoothstep(0.42, 0.26, r + jg) * (1.0 - pit);
		vec3 chipc = glow < 0.5 ? vec3(0.46, 0.44, 0.4) : (glow < 1.5 ? vec3(0.66, 0.68, 0.72) : (glow < 2.5 ? vec3(0.85, 0.93, 1.0) : (glow < 3.5 ? vec3(0.6, 0.42, 0.22) : vec3(0.2, 0.19, 0.18))));
		float rays = 0.0;
		if (glow > 1.5 && glow < 2.5) { rays = step(0.93, abs(sin(a * 4.0 + seed * 10.0 + vn(vec2(r * 4.0, a)) ))) * step(r, 0.95); }
		col = mix(vec3(0.03, 0.028, 0.028), chipc, rim);
		col = mix(col, vec3(0.004), pit);
		col = mix(col, chipc, rays);
		alpha = max(max(pit, rim * 0.9), max(halo * 0.45, rays * 0.8));
	} else {
		// ---- spall scar (w150-fire: it read as white flowers): ONE ragged, angular bite out of the render: grey broken concrete and brick, grit, cracks running out of it ----
		vec2 q = p * 1.15;
		float jag = vn(vec2(a * 3.0 + seed * 11.0, seed * 5.0)) * 0.6 + vn(vec2(a * 9.0 + seed * 3.0, 2.0)) * 0.3;
		float d = length(q) + (vn(p * 7.0 + seed * 13.0) - 0.5) * 0.45;
		float Rs = 0.25 + 0.5 * jag;
		float c = smoothstep(Rs + 0.03, Rs - 0.03, d);
		float grain = vn(p * 23.0 + seed * 17.0);
		float facet = h21(floor(p * 5.0 + vec2(vn(p * 3.0), vn(p * 3.0 + 4.0)) * 1.5) + seed * 9.0);
		vec3 stone = vec3(0.2, 0.185, 0.17) * (0.55 + 0.75 * facet) * (0.85 + 0.3 * grain);
		stone = mix(stone, vec3(0.25, 0.11, 0.075), step(0.7, vn(p * 2.3 + seed * 6.0)));
		stone *= 1.0 - 0.6 * smoothstep(0.15, -0.5, p.y) * c;                 // the upper lip shades the bite
		float crk = (1.0 - smoothstep(0.02, 0.05, abs(sin(a * 3.0 + seed * 9.0 + vn(vec2(r * 7.0, seed * 3.0)) * 2.2)) )) * smoothstep(1.0, Rs, r) * step(Rs, d);
		float lip = smoothstep(Rs + 0.09, Rs, d) * (1.0 - c) * smoothstep(-0.2, 0.6, p.y);
		col = mix(stone, vec3(0.42, 0.4, 0.36), lip);
		col = mix(col, vec3(0.03), crk);
		alpha = max(c * 0.93, max(lip * 0.6, crk * 0.75)) * fade * pop;
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
