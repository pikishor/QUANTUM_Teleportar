shader_type spatial;
// w149-freedom: THE EIGHT WEBS OF THE SNAKE TYPES (scripts/quantum/snake_webs.gd): one disc mesh in one MultiMesh, the threads are drawn here, one pattern a type, so a web is told by its
// SHAPE before its colour: BLAZE flame tongues, FROST a six-armed snow crystal, SHOCK broken lightning, ACID a melted sheet with holes, SWARM a honeycomb of eggs, GRAVITY spiral arms,
// VENOM the hanging orb web of a spider with drops, VOID a black hole in a cracked rim.
//   COLOR rgb = the type's colour, a = fade;  INSTANCE_CUSTOM x = the type 1..8 (SnakeBlasts pattern), y = seed, z = flash 0..1 (it caught somebody), w = radius in metres
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never, skip_vertex_transform;

varying vec4 v_col;
varying vec4 v_cd;

void vertex() {
	v_col = COLOR;
	v_cd = INSTANCE_CUSTOM;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.05;         // off the wall a hair, so a rough facade does not eat the threads
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;                 // view space (the fog reads it): a world position here is transformed twice and the street webs went black far from the origin
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float line(float d, float w) {
	return 1.0 - smoothstep(w * 0.55, w, abs(d));
}

// distance in angle units to the nearest of n spokes, scaled to a width in disc units
float spoke(float a, float r, float n) {
	float s = a * n / 6.2831853;
	return (abs(fract(s) - 0.5) - 0.5) * 6.2831853 / n * r;
}

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float a = atan(p.y, p.x) + v_cd.y;
	float t = TIME;
	float kind = v_cd.x;
	vec3 c = v_col.rgb;
	vec3 hot = mix(c, vec3(1.0), 0.55);
	float th = 0.0;         // threads
	float gl = 0.0;         // bright points
	float fill = 0.0;       // the dark sheet behind them
	vec3 body = c * 0.12;
	float rim = 1.0;
	if (kind < 1.5) {                       // BLAZE
		float w = a + 0.35 * sin(r * 9.0 - t * 5.0) * r;
		float tongue = 0.62 + 0.38 * abs(sin(w * 4.5));
		float edge = smoothstep(tongue, tongue - 0.16, r);
		th = max(line(spoke(w, r, 9.0), 0.075), line(r - tongue + 0.05, 0.07));
		th = max(th, line(r - 0.33 - 0.05 * sin(w * 6.0), 0.045));
		gl = smoothstep(0.3, 0.0, r) + 0.6 * step(0.93, hash(floor(p * 14.0) + floor(t * 6.0)));
		fill = 0.45;
		body = vec3(0.30, 0.03, 0.0);
		rim = edge;
		hot = vec3(1.0, 0.86, 0.35);
	} else if (kind < 2.5) {                // FROST
		float s = abs(fract(a * 6.0 / 6.2831853) - 0.5) * 6.2831853 / 6.0;       // 0 on an arm ... half a sector between
		float across = sin(s) * r;
		float along = cos(s) * r;
		th = line(across, 0.055);
		float br = abs(fract(along * 4.0) * 0.25 - across * 0.75);                 // the needles of an arm
		th = max(th, line(br - 0.03, 0.03) * step(across, 0.30 * (1.15 - along)));
		th = max(th, line(along - 0.42, 0.03) * 0.8);
		gl = smoothstep(0.16, 0.0, r);
		fill = 0.28;
		body = vec3(0.35, 0.62, 0.8);
		rim = smoothstep(1.0, 0.94, along + 0.10);
	} else if (kind < 3.5) {                // SHOCK
		float k = floor(t * 14.0);
		float seg = floor(r * 6.0);
		float j0 = hash(vec2(seg, k)) - 0.5;
		float j1 = hash(vec2(seg + 1.0, k)) - 0.5;
		float w = a + mix(j0, j1, fract(r * 6.0)) * 0.62;
		th = line(spoke(w, r, 7.0), 0.05);
		float poly = r * cos(mod(a, 6.2831853 / 7.0) - 3.1415926 / 7.0);
		th = max(th, line(poly - 0.52, 0.028) * step(0.35, hash(vec2(floor(a * 7.0 / 6.2831853), k))));
		th = max(th, line(poly - 0.86, 0.03));
		gl = smoothstep(0.2, 0.0, r);
		fill = 0.16;
		body = vec3(0.05, 0.08, 0.25);
		hot = vec3(0.85, 0.95, 1.0);
	} else if (kind < 4.5) {                // ACID
		vec2 q = p * 3.1 + v_cd.y;
		vec2 id = floor(q);
		float hole = 9.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 g = vec2(float(x), float(y));
				vec2 o = vec2(hash(id + g), hash(id + g + 7.7));
				hole = min(hole, length(g + o - fract(q)) - 0.20 - 0.20 * hash(id + g + 3.1) - 0.04 * sin(t * 2.0 + o.x * 9.0));
			}
		}
		float sheet = smoothstep(0.0, 0.06, hole);
		th = line(hole, 0.11) * 0.9;
		float wob = 0.86 + 0.10 * sin(a * 5.0 + 1.0) + 0.05 * sin(a * 11.0 + t);
		rim = smoothstep(wob, wob - 0.05, r) * max(sheet, th);
		fill = 0.80;
		body = c * 0.42;
		gl = step(0.9, hash(floor(p * 9.0) + floor(t * 2.0))) * 0.5;
	} else if (kind < 5.5) {                // SWARM
		vec2 q = p * 4.2;
		vec2 h = vec2(1.0, 1.7320508);
		vec2 u = mod(q, h) - h * 0.5;
		vec2 v = mod(q + h * 0.5, h) - h * 0.5;
		vec2 g = dot(u, u) < dot(v, v) ? u : v;
		vec2 cid = q - g;
		float hx = max(dot(abs(g), normalize(h)), abs(g.x));
		float inside = step(length(cid) / 4.2, 0.84);
		th = smoothstep(0.37, 0.45, hx);
		float egg = 0.16 + 0.08 * sin(t * 5.0 + hash(cid) * 6.28);
		gl = smoothstep(egg, egg - 0.07, length(g)) * step(0.35, hash(cid + 2.0));
		rim = inside;
		fill = 0.55;
		body = c * 0.2;
		hot = vec3(1.0, 0.88, 0.25);
	} else if (kind < 6.5) {                // GRAVITY
		float w = a - 3.4 * log(max(r, 0.04)) - t * 1.6;
		th = line(spoke(w, r, 5.0), 0.10 * r + 0.02);
		float ring = fract(r * 3.0 + t * 0.7);
		th = max(th, smoothstep(0.86, 0.97, ring) * 0.7 * r);
		gl = smoothstep(0.17, 0.05, r);
		fill = 0.5 * (1.0 - r * 0.6);
		body = c * 0.18;
	} else if (kind < 7.5) {                // VENOM
		float n = 12.0;
		float s = fract(a * n / 6.2831853) - 0.5;
		th = line(spoke(a, r, n), 0.026);
		float sag = r + 0.10 * (0.25 - s * s) * 4.0 * r;                             // the threads hang between the spokes
		float turns = fract(sag * 5.5);
		th = max(th, smoothstep(0.13, 0.05, abs(turns - 0.5)));
		vec2 dq = vec2(s * 6.2831853 / n * r, (turns - 0.5) / 5.5);
		gl = smoothstep(0.05, 0.02, length(dq)) * step(0.5, hash(vec2(floor(a * n / 6.2831853), floor(sag * 5.5))));
		fill = 0.2;
		body = c * 0.2;
		rim = smoothstep(0.98, 0.95, sag);
	} else {                                 // VOID
		float crack = hash(vec2(floor((a + 0.3 * r) * 2.4), 3.0));
		float lim = 0.80 + 0.2 * crack;
		float disc = smoothstep(0.60, 0.56, r);
		th = line(r - 0.60, 0.045);
		th = max(th, line(spoke(a + 0.25 * sin(r * 13.0), r, 11.0), 0.05) * step(0.6, r) * smoothstep(lim, lim - 0.08, r));
		gl = line(r - 0.60, 0.018);
		gl = max(gl, disc * step(0.985, hash(floor(p * 26.0) + floor(t * 3.0))));
		fill = max(disc * 0.97, 0.35 * smoothstep(lim, lim - 0.05, r));
		body = vec3(0.0, 0.0, 0.012);
		hot = vec3(0.85, 0.9, 1.0);
	}
	rim *= 1.0 - smoothstep(0.96, 1.0, r);
	th = clamp(th, 0.0, 1.0);
	gl = clamp(gl, 0.0, 1.0);
	float flash = v_cd.z;
	vec3 col = mix(body, c * 1.0, th);
	col = mix(col, hot, clamp(gl + flash * 0.45 * th, 0.0, 1.0));
	ALBEDO = min(col, vec3(1.15));
	ALPHA = clamp(max(max(th * 0.95, gl), fill), 0.0, 1.0) * rim * v_col.a;
}
