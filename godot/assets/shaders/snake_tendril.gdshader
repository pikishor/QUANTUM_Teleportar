shader_type spatial;
// QUANTUM SNAKE tendril (scripts/quantum/snake_tendril.gd, snake_tendril_pool.gd). ONE MultiMesh draws every live tendril: each instance is a short tube mesh whose
// vertices are moved onto a spline through the control points the pool writes into `path_tex` (row = INSTANCE_CUSTOM.x, one RGBA32F texel per control point, xyz in
// world metres). Nothing here is lit by scene lights: the body is a dark scaled hide whose scale seams glow, with an energy pulse running to the head, a rim glow and a
// viper head with two lit eyes. The brightest channel stays under about 1.1 so the screen bloom gives a halo, not a white bar.
//   COLOR (the MultiMesh instance colour)  rgb = core colour, a = head scale (0 = plain rope, 1 = full head)
//   INSTANCE_CUSTOM x = row + 64 * strand, y = body radius (m), z = tension 0..1 (slack .. taut), w = visible length (m)
// w139-snakes (audit_w137 snakes_spec row 1): the stride was 16, so free snake 17 and up (MED 28, HIGH 44 bodies) decoded as a rope strand on another body's path. 64 > every cap.
//   the alpha of texels 5, 6 and 7 of a row (any row: the plait only uses 0..4): 5 = MOUTH 0..1 (the jaw opens: strike, hiss, the rope's bite), 6 = TONGUE 0..1 (the forked flick),
//   7 = RIPPLE 0/1 (the rectilinear gait of the GRAVITY python: a slow radius wave instead of a lateral one). SnakeSwarm.head_offset() is the CPU mirror of the head profile (tests).
// w139: THE WEAVER. A flat wedge head (1.6 x wide, 0.7 x high) on a narrow neck (0.7 x), two swept light fins on the crown, a jaw that parts, two fangs, a forked tongue; the light runs
// along the spine as one ribbon (the scale seams are dim), a pale belly band, and a cheap two-tone light from `sun_dir` so the body has a top and a bottom in the city.
// Wave 117, THE ROPE OF SNAKES: strand 1..4 = one body of a braided rope (0 = a plain snake). All strands of a rope read the same row; the plait rides in the alpha of the row's first
// texels (0: radius in metres, 1: radians a metre, 2..4: a vector across the rope carried from frame to frame). A strand is moved off the rope's axis on a three-strand plait
// (sideways sin a, in depth sin 2a, a third of a turn apart), spreads before the anchor and closes on it, so every head bites the same spot from its own side.
render_mode depth_draw_opaque, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D path_tex : filter_nearest, repeat_disable;
uniform int n_pts = 24;
uniform float glow = 1.0;
uniform float pulse_speed = 9.0;
uniform float scale_cells = 0.16;
uniform float body_split = 0.78;   // share of the mesh rings that make the body; the rest are packed into the head so a long snake keeps a round head
uniform float ring_n = 18.0;       // w149: mesh rings along the snake (a species' silhouette is cut ring by ring, so it is as sharp on LOW as on HIGH)
uniform vec3 sun_dir = vec3(0.36, 0.84, 0.4);   // w139: the two-tone light (no scene light is read: still unshaded, no extra pass)

varying vec4 v_col;
varying vec4 v_info;      // x = u along the body (0 hand .. 1 head), y = angle 0..1, z = metres from the tip, w = tension
varying float v_len;
varying float v_thick;
varying float v_hk;       // 0.42 / head length: the head's markings are laid out for a 0.42 m head
varying float v_strand;   // 1 on a strand of a braided rope
varying vec3 v_out;       // braid: from the rope's axis out to this strand (world)
varying vec3 v_nrm;       // the surface normal (world)
varying float v_up;       // w139: -1 belly .. 1 spine
varying float v_hd;       // w139: 0 at the snout .. 1 at the back of the head (2 = body)

vec3 pt(int i, int row) {
	return texelFetch(path_tex, ivec2(clamp(i, 0, n_pts - 1), row), 0).xyz;
}

// a three-strand plait: sideways sin a, in depth sin 2a
vec2 plait(float a) {
	return vec2(sin(a), 0.62 * sin(2.0 * a));
}

// where a strand stands off the rope's axis `from_tip` metres before the bite: plaited along the rope, then the necks spread into a ring (a third of a turn apart) that closes on the
// anchor, so every head comes in from its own side and bites the same spot
vec2 strand_off(float ph, float ring_a, float base, float from_hand, float from_tip) {
	float ring = 1.0 - smoothstep(1.0, 2.6, from_tip);
	float bump = (from_tip - 1.1) / 0.5;                  // (squared by hand: pow() of a negative number is undefined and gave NaN here, which glued the three heads into one)
	float neck = 0.085 + 0.2 * min(max(from_tip, 0.0), 0.6) + 0.06 * exp(-bump * bump);      // the tips meet on the anchor, the necks stand apart behind them
	float r = mix(base, max(neck, base * smoothstep(0.6, 2.6, from_tip)), ring) * smoothstep(0.0, 0.9, from_hand);
	return mix(plait(ph), vec2(cos(ring_a), sin(ring_a)), ring) * r;
}

vec3 spline(float f, int row) {
	int i1 = int(floor(f));
	float t = f - float(i1);
	vec3 p0 = pt(i1 - 1, row);
	vec3 p1 = pt(i1, row);
	vec3 p2 = pt(i1 + 1, row);
	vec3 p3 = pt(i1 + 2, row);
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t);
}

void vertex() {
	int rowx = int(INSTANCE_CUSTOM.x + 0.5);
	int strand = rowx / 64;
	int row = rowx - strand * 64;
	float mouth = clamp(texelFetch(path_tex, ivec2(5, row), 0).a, 0.0, 1.0);
	float tongue = clamp(texelFetch(path_tex, ivec2(6, row), 0).a, 0.0, 1.0);
	float ripple = texelFetch(path_tex, ivec2(7, row), 0).a;
	float thick = INSTANCE_CUSTOM.y;
	float len = max(INSTANCE_CUSTOM.w, 0.05);
	float sv = clamp(UV.y, 0.0, 1.0);
	float ang = UV.x * 6.2831853;
	float head_base = strand > 0 ? 0.8 : 0.42;          // the heads of a rope are read from the street: longer and wider than a lone snake's
	float head_m = (COLOR.a > 0.01 ? max(head_base, thick * 6.5) * COLOR.a : 0.2);
	head_m = min(head_m, len * 0.45);
	float uh = 1.0 - head_m / len;                       // the body ends here, the head takes the last head_m metres
	float sb = sv / body_split;
	if (strand > 0) {
		sb = mix(sb, sb * sb, 0.6);                      // a rope is seen from the hand: more rings there, fewer at the far end
	}
	float u = sv <= body_split ? sb * uh : mix(uh, 1.0, (sv - body_split) / (1.0 - body_split));
	float fmax = float(n_pts - 1);
	float f = u * fmax;
	vec3 pos = spline(f, row);
	vec3 pa = spline(max(f - 0.6, 0.0), row);
	vec3 pb = spline(min(f + 0.6, fmax), row);
	vec3 tng = pb - pa;
	float tl = length(tng);
	tng = tl > 0.00001 ? tng / tl : vec3(0.0, 0.0, -1.0);
	vec3 refv = abs(tng.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 bn = normalize(cross(refv, tng));      // sideways
	vec3 nn = cross(tng, bn);                    // up-ish
	float d = (1.0 - u) * len;                   // metres behind the tip
	v_strand = 0.0;
	v_out = vec3(0.0);
	float near_k = mix(0.4, 1.0, smoothstep(0.7, 3.2, length(pos - CAMERA_POSITION_WORLD)));
	vec3 tint = COLOR.rgb;
	if (strand > 0) {
		float b_r = texelFetch(path_tex, ivec2(0, row), 0).a;
		float b_w = texelFetch(path_tex, ivec2(1, row), 0).a;
		vec3 cross_v = vec3(texelFetch(path_tex, ivec2(2, row), 0).a, texelFetch(path_tex, ivec2(3, row), 0).a, texelFetch(path_tex, ivec2(4, row), 0).a);
		vec3 c1 = cross(cross_v, tng);
		if (dot(c1, c1) > 0.01) {
			bn = normalize(c1);
			nn = cross(tng, bn);
		}
		float m = u * len;
		float ring_a = float(strand - 1) * 2.0943951 + 0.5;
		float ph = ring_a + b_w * m;
		float e = 0.1;
		vec2 o0 = strand_off(ph, ring_a, b_r, m, d);
		vec2 o1 = strand_off(ph + b_w * e, ring_a, b_r, m + e, d - e);
		vec2 om = strand_off(ph - b_w * e, ring_a, b_r, m - e, d + e);
		pos += (bn * o0.x + nn * o0.y) * near_k;
		vec3 out_v = bn * o0.x + nn * o0.y;
		vec3 stng = tng * (2.0 * e) + (bn * (o1.x - om.x) + nn * (o1.y - om.y)) * near_k;
		tng = normalize(stng);
		bn = normalize(cross(nn, tng));
		nn = cross(tng, bn);
		v_out = dot(out_v, out_v) > 0.000001 ? normalize(out_v) : vec3(0.0);
		v_strand = 1.0;
		// three snakes, three skins: the hero's cyan, a green one and a violet one
		if (INSTANCE_CUSTOM.z > 1.5) {                      // w149: a rope of the chosen species: three snakes of ONE type (a light one and a deep one among them), with its skin
			if (strand == 2) { tint = mix(tint, vec3(1.0), 0.3); }
			if (strand == 3) { tint *= 0.62; }
		} else {
			if (strand == 2) { tint = mix(tint, vec3(0.1, 1.0, 0.4), 0.8); }
			if (strand == 3) { tint = mix(tint, vec3(0.62, 0.3, 1.0), 0.85); }
			if (strand == 4) { tint = mix(tint, vec3(1.0, 0.8, 0.3), 0.8); }
		}
	}
	float head_len = (COLOR.a > 0.01 ? max(head_base, thick * 6.5) * COLOR.a : 0.0);
	v_hk = 0.42 / max(head_len, 0.42);
	float r = thick;
	// hand end: thin, then fills out over the first metre
	r *= mix(0.5, 1.0, smoothstep(0.0, 1.1, u * len));
	// w139: no muscle bulge (the only motion is lateral, from the spine); the GRAVITY python's rectilinear crawl is a slow radius wave
	r *= 1.0 + 0.1 * ripple * sin(u * len * 5.0 - TIME * 3.0);
	float sx = 1.0;
	float sy = 1.0;
	float a2 = ang + 1.5707963;                  // w139: a vertex on the spine, the ring is symmetric about it (jaw, fins and eyes sit on the same vertices on every snake)
	float up = sin(a2);
	float side = cos(a2);
	vec3 hoff = vec3(0.0);
	v_hd = 2.0;
	if (head_len > 0.0) {
		float dt = d / head_len;
		v_hd = min(dt, 2.0);
		float tipr = sqrt(clamp(1.0 - pow(1.0 - clamp(dt / 0.22, 0.0, 1.0), 2.0), 0.0, 1.0));
		float inhead = 1.0 - smoothstep(0.85, 1.05, dt);
		float wedge = mix(0.55, 1.0, smoothstep(0.0, 0.75, dt));                           // the snout is narrower than the jaw hinge
		float neck = 1.0 - 0.3 * smoothstep(0.95, 1.2, dt) * (1.0 - smoothstep(1.5, 2.3, dt));
		float hs = strand > 0 ? 1.55 : 1.25;                                               // a rope's heads are read from the street below
		r *= mix(neck, wedge * hs, inhead) * tipr;
		sx = mix(1.0, 1.3, inhead);                                                          // 1.25 x 1.3 = 1.6 x wide, 1.25 x 0.56 = 0.7 x high
		sy = mix(1.0, 0.56, inhead);
		float hr = thick * hs;
		float jaw = clamp((0.9 - dt) / 0.9, 0.0, 1.0) * inhead;                             // hinged at the back of the head: the snout end opens most
		if (up < -0.2) {
			hoff -= nn * mouth * jaw * hr * 1.7;                                               // the lower jaw drops
		} else if (up > 0.2) {
			hoff += nn * mouth * jaw * hr * 0.35;                                              // the upper jaw lifts a little
			float fang = smoothstep(0.1, 0.18, dt) * (1.0 - smoothstep(0.26, 0.36, dt)) * step(abs(side), 0.92) * step(0.2, abs(side));
			hoff -= nn * mouth * fang * hr * 1.5;                                              // two fangs hang from the upper jaw
			float fin = smoothstep(0.35, 0.6, dt) * (1.0 - smoothstep(0.95, 1.25, dt)) * step(0.2, abs(side));
			hoff += (nn * 1.1 + bn * sign(side) * 0.45 - tng * 0.5 * smoothstep(0.6, 1.1, dt)) * fin * hr;   // two swept light fins: a V in the species colour
		}
		if (dt < 0.06 && tongue > 0.001 && mouth < 0.3) {
			hoff += tng * tongue * head_len * 0.75 + bn * sign(side) * tongue * hr * 0.4;     // the forked tongue: the snout tip flicks out and splits
			r *= mix(1.0, 0.2, tongue);
		}
	} else {
		r *= sqrt(clamp(d / (thick * 2.0), 0.0, 1.0));
	}
	// wave 115 look critic: a body close to the lens was a screen-filling band (the rope that passes the camera in every swing, the head that leaves the hand: 80 to 100 px wide in a 1200 px frame):
	// it slims down within about 3 m of the camera, to 40 % of its radius at 0.7 m.
	r *= near_k;
	// w149-freedom: THE SILHOUETTE OF A SPECIES (z = tension + 2 * pattern): each type is told by its shape in a still, not only by its colour. Not on the head's own rings.
	float vpat = floor(INSTANCE_CUSTOM.z * 0.5);
	if (vpat > 0.5 && sv <= body_split) {
		float odd = mod(floor(sv * ring_n + 0.5), 2.0);
		float mid = smoothstep(0.03, 0.12, u) * (1.0 - smoothstep(0.90, 0.99, sv / body_split));
		if (vpat < 1.5) { hoff += nn * step(0.2, up) * odd * mid * thick * (1.5 + 0.5 * sin(TIME * 11.0 + sv * 40.0)); }        // BLAZE: a crest of flame teeth along the back
		else if (vpat < 2.5) { r *= mix(1.0, mix(0.62, 1.4, odd), mid); sx *= mix(1.0, 1.25, odd * mid); }                       // FROST: a string of ice crystals
		else if (vpat < 3.5) { hoff += bn * (odd * 2.0 - 1.0) * mid * thick * 1.25; r *= mix(1.0, 0.8, mid); }                    // SHOCK: a broken zigzag
		else if (vpat < 4.5) { r *= 1.0 + mid * 0.5 * sin(sv * ring_n * 1.05 + TIME * 2.4); hoff -= nn * step(up, -0.2) * odd * mid * thick * 0.9; }   // ACID: swollen lumps that drip
		else if (vpat < 5.5) { r *= mix(1.0, mix(0.5, 1.3, odd), mid); }                                                          // SWARM: beads, a chain of small bodies
		else if (vpat < 6.5) { r *= mix(1.0, mix(0.78, 1.7, odd * step(0.5, fract(sv * ring_n * 0.25))), mid); }                   // GRAVITY: a heavy body in wide rings
		else if (vpat < 7.5) {                                                                                                     // VENOM: the flat spread hood of a cobra behind the head
			float hood = strand > 0 ? 0.0 : smoothstep(0.70, 0.84, sv / body_split) * (1.0 - smoothstep(0.94, 1.0, sv / body_split));
			sx *= 1.0 + 2.4 * hood;
			sy *= 1.0 - 0.45 * hood;
		}
		else { r *= mix(1.0, mix(0.22, 1.2, step(0.5, fract(sv * ring_n * 0.25 + 0.1))), mid); }                                   // VOID: torn into shards that hang together by a thread
	}
	vec3 radial = bn * side * sx + nn * up * sy;
	VERTEX = pos + radial * r + hoff * near_k;
	NORMAL = normalize(bn * side * sy + nn * up * sx);
	v_nrm = NORMAL;
	v_up = up;
	v_col = vec4(tint, COLOR.a);
	v_info = vec4(u, UV.x, d, INSTANCE_CUSTOM.z);
	v_len = len;
	v_thick = thick;
}

void fragment() {
	float u = v_info.x;
	float d = v_info.z * v_hk;
	float ten = v_info.w;
	float pat = floor(ten * 0.5);                        // wave 119: z = tension + 2 * pattern (SnakeSwarm Body.pattern, the snake species of scripts/quantum/snake_blasts.gd); ropes write 0..1
	ten -= pat * 2.0;
	vec3 core = v_col.rgb;
	vec3 hot = mix(core, vec3(1.0), 0.3);
	vec3 accent = vec3(0.85, 0.25, 0.95);
	// staggered scales along the body: dark plates, lit seams
	float along = u * v_len / (scale_cells * max(v_thick / 0.06, 0.6));
	float row_i = floor(along);
	float cell = fract(along);
	float around = fract(v_info.y * 7.0 + 0.5 * mod(row_i, 2.0));
	float plate = smoothstep(0.0, 0.22, min(cell, 1.0 - cell)) * smoothstep(0.0, 0.2, min(around, 1.0 - around));
	float seam = 1.0 - plate;
	float wave = 0.5 + 0.5 * sin(u * v_len * 2.2 - TIME * pulse_speed);
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.2);
	vec3 hide = vec3(0.012, 0.035, 0.06) + core * 0.05 * plate;
	vec3 emit = core * (0.16 + 0.30 * wave);
	emit += core * seam * (0.16 + 0.14 * wave);                                 // w139: dim hex seams ...
	float spine = smoothstep(0.86, 0.985, v_up);
	emit += mix(core, vec3(1.0), 0.25) * spine * (0.75 + 0.45 * wave);           // ... and ONE ribbon of light along the spine (the quantum line)
	float belly = smoothstep(-0.55, -0.85, v_up);
	hide = mix(hide, mix(core, vec3(0.9), 0.55) * 0.22, belly);                // a pale belly band (it shows when the snake rears)
	emit += hot * fres * 0.50;
	emit += accent * pow(wave, 6.0) * 0.20 * seam;
	emit *= 0.8 + 0.4 * ten;
	if (v_strand > 0.5) {
		// a rope of snakes: each body is a dark hide with lit seams and a bright back; the side that lies against the other bodies is in their shadow, so the three read apart
		float back = 0.5 + 0.5 * dot(normalize(v_nrm), v_out);
		emit = (core * (0.05 + 0.10 * wave) + core * seam * (0.55 + 0.35 * wave) + hot * fres * 0.4 + accent * pow(wave, 6.0) * 0.2 * seam) * (0.8 + 0.4 * ten);
		emit *= mix(0.12, 1.0, smoothstep(0.15, 0.85, back));
		hide *= 0.6;
	}
	if (pat > 0.5) {
		// the skin of a species: a second colour in a pattern that reads at street distance (a body is 1.5 to 3 m long)
		float m = u * v_len;
		float ar = v_info.y;
		float mk = 0.0;
		vec3 pc = vec3(1.0);
		if (pat < 1.5) { mk = step(0.62, fract(m * 2.6)); pc = vec3(1.0, 0.86, 0.22); }                                          // FIRE: hot bands
		else if (pat < 2.5) { mk = step(0.36, abs(fract(m * 3.0 + ar * 2.0) - 0.5) + abs(fract(ar * 4.0) - 0.5)); pc = vec3(0.95, 0.98, 1.0); }  // FROST: pale diamonds
		else if (pat < 3.5) { mk = step(abs(fract(ar * 2.0) - 0.5 - 0.18 * sin(m * 16.0)), 0.09); pc = vec3(0.55, 0.8, 1.0) * (0.8 + 0.4 * sin(TIME * 40.0 + m * 9.0)); }  // SHOCK: a crackling blue zigzag on a yellow body
		else if (pat < 4.5) { mk = step(length(vec2(fract(m * 4.0) - 0.5, fract(ar * 5.0 + floor(m * 4.0) * 0.5) - 0.5)), 0.24); pc = vec3(0.2, 0.3, 0.02); }  // ACID: dark blotches
		else if (pat < 5.5) { mk = step(abs(fract(ar * 2.0) - 0.5), 0.1); pc = vec3(1.0, 0.85, 0.1); }                          // SWARM: two yellow stripes
		else if (pat < 6.5) { mk = step(fract(m * 1.6 + ar), 0.22); pc = vec3(1.0, 0.85, 1.0); }                                 // GRAVITY: a spiral
		else if (pat < 7.5) { mk = step(0.62, abs(sin(m * 9.0)) * (0.55 + 0.45 * v_up)); pc = vec3(0.10, 0.0, 0.05); }           // VENOM (w149): black saddles on a pink back
		else { mk = 1.0 - 0.85 * fres; pc = vec3(0.0, 0.0, 0.03); }                                                             // VOID (w149): a black body with only its edge lit
		emit = mix(emit, pc * (pat > 3.5 && pat < 4.5 ? 0.15 : 1.1), mk * 0.85);
	}
	// head: dark plated skull with lit cheek lines and two eyes
	float head = v_col.a > 0.01 ? smoothstep(0.62, 0.0, d / max(0.4, 0.42 * v_col.a)) : 0.0;
	emit = mix(emit, core * (0.18 + 0.75 * seam) + hot * 0.04, head * (v_strand > 0.5 ? 0.3 : 0.7));       // the heads of a rope stay as bright as their bodies: they are read from far below
	float eye_zone = smoothstep(0.34, 0.26, abs(d - 0.2) * 1.6) * v_col.a;
	float s1 = abs(fract(v_info.y) - 0.25);
	float s2 = abs(fract(v_info.y) - 0.75);
	float ew = v_strand > 0.5 ? 0.5 : 1.0;                 // a rope's heads are bigger: the eyes keep their size
	eye_zone = v_strand > 0.5 ? smoothstep(0.2, 0.12, abs(d - 0.2) * 1.6) * v_col.a : eye_zone;
	float slit = smoothstep(0.34, 0.2, abs(d - 0.2) * 3.2);                     // w139: one vertical slit of light per eye (tall round the ring, thin along the head)
	float eye = eye_zone * slit * (smoothstep(0.11 * ew, 0.035 * ew, s1) + smoothstep(0.11 * ew, 0.035 * ew, s2));
	emit += vec3(1.0, 0.92, 0.7) * eye * 1.5;
	// w139: the fins on the crown glow in the species colour; the mouth is a hot slit inside
	float crown = (v_hd < 1.3 ? smoothstep(0.35, 0.6, v_hd) * (1.0 - smoothstep(0.95, 1.25, v_hd)) : 0.0) * smoothstep(0.45, 0.75, v_up) * v_col.a;
	emit = mix(emit, mix(core, vec3(1.0), 0.35) * 1.05, crown * 0.8);
	// the two-tone light: a top and a bottom in the city light
	float lam = dot(normalize(v_nrm), normalize(sun_dir));
	float shade = mix(0.5, 1.2, lam * 0.5 + 0.5);
	hide *= shade;
	emit *= mix(0.78, 1.08, lam * 0.5 + 0.5);
	float tail_fade = smoothstep(0.0, 0.45, u * v_len);
	ALBEDO = min(hide + emit * glow * (0.35 + 0.65 * tail_fade), vec3(1.1));
}
