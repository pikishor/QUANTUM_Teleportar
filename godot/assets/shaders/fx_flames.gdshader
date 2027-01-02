shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
// w150-fire: every fire of the city in one MultiMesh (scripts/fx/fire_fx.gd). INSTANCE_CUSTOM: x = seed / phase, y = kind (0 glowing bed on the ground, 1 flame tongue, 2 ember, 3 smoke),
// z = radius of the fire, w = height of the quad. COLOR.r = metres to the ceiling / 20 (1 = open sky). COLOR.a = strength of the fire (grows, burns out). All motion is from TIME.

varying flat vec4 v_cu;
varying flat float v_power;
varying float v_age;
varying float v_wy;
varying flat float v_base;
varying float v_cam;
varying float v_far;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.13 + 7.1) * 0.3 + vn(p * 4.41 + 3.3) * 0.15; }

void vertex() {
	v_cu = INSTANCE_CUSTOM;
	v_power = COLOR.a;
	float seed = v_cu.x;
	float kind = v_cu.y;
	float r = v_cu.z;
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 c = MODEL_MATRIX[3].xyz;
	v_base = c.y - (kind > 0.5 && kind < 1.5 ? s.y * 0.45 : 0.0);
	v_age = 0.0;
	float room = COLOR.r < 0.995 ? 1.0 : 0.0;       // a fire under a ceiling
	float head = COLOR.r * 20.0;
	if (kind > 2.5) {                               // smoke: climbs the column, swells, leans downwind (the city's one wind)
		float a = fract(seed + TIME * 0.13);
		v_age = a;
		float rise = (5.0 + r * 4.0) * a;
		float up = mix(rise, min(rise, max(head - 0.45, 0.2)), room);
		float ang = seed * 43.0;
		c += vec3(0.0, up, 0.0) + vec3(1.3, 0.0, 0.55) * a * a * (2.5 + r) * (1.0 - room);
		c.xz += vec2(cos(ang), sin(ang)) * (rise - up) * 0.55;      // it rolls out under the ceiling
		c.x += sin(TIME * 0.9 + seed * 30.0) * a * r * 0.5;
		s.xy *= 0.55 + a * 1.9 * (1.0 - room * 0.45);
	} else if (kind > 1.5) {                        // ember
		float a = fract(seed * 7.0 + TIME * (0.35 + 0.3 * seed));
		v_age = a;
		c += vec3(sin(TIME * 3.1 + seed * 40.0) * 0.35 * a + a * a * 1.6, min(a * (2.2 + r * 1.5), mix(100.0, max(head - 0.1, 0.1), room)), cos(TIME * 2.3 + seed * 17.0) * 0.35 * a);
		s.xy *= 1.0 - a * 0.6;
	}
	if (kind < 0.5) {                               // the bed lies flat on the ground
		VERTEX = vec3(VERTEX.x * s.x, 0.0, -VERTEX.y * s.y) + c;
		v_wy = c.y;
		MODELVIEW_MATRIX = VIEW_MATRIX;
		v_cam = 20.0;
		v_far = 20.0;
	} else {
		mat4 bb = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(c, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * bb;
		VERTEX = vec3(VERTEX.x * s.x, VERTEX.y * s.y, 0.0);
		v_wy = (bb * vec4(VERTEX, 1.0)).y;
		v_cam = length((VIEW_MATRIX * vec4(c, 1.0)).xyz) / max(s.x, 0.5);
		v_far = length((VIEW_MATRIX * vec4(c, 1.0)).xyz);
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

vec3 blackbody(float h) {
	vec3 c = mix(vec3(0.35, 0.02, 0.0), vec3(1.0, 0.24, 0.02), smoothstep(0.0, 0.35, h));
	c = mix(c, vec3(1.0, 0.62, 0.08), smoothstep(0.3, 0.62, h));
	return mix(c, vec3(1.0, 0.93, 0.62), smoothstep(0.62, 1.0, h));
}

void fragment() {
	float seed = v_cu.x;
	float kind = v_cu.y;
	vec2 p = UV * 2.0 - 1.0;
	vec3 col = vec3(0.0);
	float a = 0.0;          // coverage
	float add = 0.0;        // light added (premultiplied: rgb without alpha)
	if (kind < 0.5) {
		float n = fbm(p * 3.5 + vec2(seed * 40.0, TIME * 0.35));
		float edge = smoothstep(1.0, 0.35, length(p) + (n - 0.5) * 0.6);
		float hot = smoothstep(0.45, 0.78, fbm(p * 6.0 + vec2(TIME * 0.5, seed * 9.0))) * edge;
		col = vec3(0.012, 0.01, 0.009) * (1.0 - hot) + blackbody(0.35 + 0.4 * n) * hot * 1.6;
		a = edge * 0.75;
		col = col * a + vec3(1.0, 0.35, 0.05) * edge * edge * 0.45 * v_power;
		ALBEDO = col;
		ALPHA = a * min(v_power * 2.0, 1.0);
	} else if (kind < 1.5) {
		float y = 1.0 - UV.y;                                       // 0 foot .. 1 tip
		float t = TIME * (1.7 + seed * 0.9);
		vec2 w = vec2(fbm(vec2(p.x * 1.7 + seed * 19.0, y * 2.2 - t)), fbm(vec2(p.x * 2.3 - seed * 7.0, y * 3.1 - t * 1.5))) - 0.5;     // turbulence
		float x = p.x + w.x * (0.25 + y * 0.95) + 0.14 * sin(y * 4.0 - t * 2.6 + seed * 20.0) * y;
		float width = mix(0.78, 0.04, pow(y, 0.85)) * smoothstep(0.0, 0.16, y + 0.03);
		float body = smoothstep(width, width * 0.25, abs(x));
		float tear = fbm(vec2(x * 2.6 + seed * 3.0, y * 3.4 - t * 2.2));
		body *= smoothstep(y * 0.75 - 0.12, y * 0.75 + 0.2, tear + 0.16);          // the top breaks into loose licks
		float core = smoothstep(width * 0.75, 0.0, abs(x)) * smoothstep(0.55, 0.05, y);
		float heat = clamp(body * (1.05 - y * 0.85) + core * 0.55 + w.y * 0.25, 0.0, 1.0);
		float ground = smoothstep(v_base - 0.05, v_base + 0.3, v_wy);               // soft where it meets the ground
		body *= ground * v_power * smoothstep(0.3, 1.1, v_cam) * mix(0.4, 1.0, smoothstep(2.0, 8.0, v_far));      // a fire a few metres from the lens stays see-through
		col = blackbody(heat);
		a = body * 0.74;
		ALBEDO = col * body * (0.62 + heat * 0.36);                                  // (layered tongues added up to a white wall when the fire was near)
		ALPHA = a;
	} else if (kind < 2.5) {
		float d = length(p);
		float blink = 0.6 + 0.4 * sin(TIME * 19.0 + seed * 60.0);
		float g = smoothstep(1.0, 0.1, d) * (1.0 - v_age) * v_power * blink;
		ALBEDO = vec3(1.0, 0.55, 0.14) * g * 3.0;
		ALPHA = 0.0;
	} else {
		vec2 q = p * 1.35 + vec2(seed * 11.0, -TIME * 0.22);
		float n = fbm(q * 1.6);
		float n2 = fbm(q * 3.7 + n);
		float d = length(p) + (n - 0.5) * 0.75 + (n2 - 0.5) * 0.3;
		a = smoothstep(1.0, 0.4, d) * smoothstep(0.0, 0.12, v_age) * (1.0 - smoothstep(0.55, 1.0, v_age)) * 0.82 * v_power;
		a *= smoothstep(0.35, 1.2, v_cam);
		float lit = smoothstep(0.34, 0.0, v_age) * smoothstep(-0.5, 0.9, p.y);          // the fire lights the foot of the column from below (p.y down = +1)
		float top = smoothstep(0.3, -0.8, p.y + (n2 - 0.5));
		col = mix(vec3(0.085, 0.075, 0.07), vec3(0.016, 0.014, 0.014), smoothstep(0.05, 0.5, v_age));        // it darkens as it climbs
		col += vec3(0.1, 0.1, 0.11) * top * (0.4 + n2);
		col += vec3(0.95, 0.34, 0.05) * lit * (0.5 + n2) * 0.8;
		ALBEDO = col * a;
		ALPHA = a;
	}
}
