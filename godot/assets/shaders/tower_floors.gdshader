shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;
// w121-floors: the inside of a walk-in tower (scripts/interiors/tower_floors.gd). One material, one draw call: vertex colour is the albedo, vertex alpha marks a
// light panel. Unshaded, no fog, with its own soft room light: the night ambient (energy 1.9) and the street haze washed the rooms out to white.
// w122-rooms: UV.x is the surface class (0 furniture / stairs, 1 floor, 2 wall, 3 ceiling): floors get tiles or planks, walls plaster grain and a skirting band,
// ceilings a tile grid, all from the world position (no texture fetch, no extra draw). `actors` = 1 for the people standing in the rooms (their alpha is not a glow mark).

uniform float actors = 0.0;

varying vec3 wn;
varying vec3 wp;
varying float cls;

void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cls = UV.x;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float sh = 0.40 + 0.16 * wn.y + 0.06 * wn.x - 0.03 * wn.z;
	float glow = COLOR.a * (1.0 - actors);
	vec3 base = COLOR.rgb;
	float d = 1.0;
	if (cls > 0.5 && cls < 1.5) {                  // floor: 0.6 m tiles with grout and a per-tile tone
		vec2 g = wp.xz / 0.6;
		vec2 f = abs(fract(g) - 0.5);
		float grout = smoothstep(0.47, 0.49, max(f.x, f.y));
		d = (0.9 + 0.2 * h21(floor(g))) * (1.0 - 0.35 * grout);
	} else if (cls > 1.5 && cls < 2.5) {           // wall: plaster grain, a darker skirting band over each floor line
		float grain = h21(floor(wp.xz * 9.0 + wp.y * 7.0));
		float fy = fract(wp.y / 3.6 + 0.02);
		d = 0.95 + 0.07 * grain;
		d *= mix(1.0, 0.6, step(fy, 0.04));
	} else if (cls > 2.5 && cls < 3.5) {           // ceiling: 1.2 m panel grid
		vec2 f = abs(fract(wp.xz / 1.2) - 0.5);
		d = 1.0 - 0.25 * smoothstep(0.46, 0.49, max(f.x, f.y));
	} else if (cls > 3.5 && cls < 4.5) {           // w136 stairwell wall: painted concrete block (0.8 x 0.4 m courses, running bond), a darker dado and a coloured band per floor
		float along = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
		float row = floor(wp.y / 0.4);
		vec2 g = vec2(along / 0.8 + 0.5 * mod(row, 2.0), wp.y / 0.4);
		vec2 f = abs(fract(g) - 0.5);
		float mortar = max(smoothstep(0.455, 0.49, f.x), smoothstep(0.43, 0.48, f.y));
		float grain = h21(floor(vec2(along, wp.y) * 14.0));
		d = (0.93 + 0.1 * h21(floor(g) + 3.1) + 0.05 * grain) * (1.0 - 0.28 * mortar);
		float fy = fract(wp.y / 3.6 + 0.02);
		d *= mix(1.0, 0.8, step(fy, 0.3));                                   // the lower metre painted a shade darker (scuffs hide)
		float band = step(0.3, fy) * step(fy, 0.33);
		base = mix(base, vec3(0.16, 0.42, 0.62), band);                      // a blue guide band at hand height
		if (wn.y > 0.5 || wn.y < -0.5) {                                     // the top / soffit of a wall block: plain concrete
			d = 0.85 + 0.12 * grain;
		}
	} else if (cls > 4.5) {                        // w136 steps and landings: speckled concrete, the risers and sides a shade darker (each step reads on its own)
		float sp = h21(floor(wp.xz * 22.0 + wp.y * 5.0));
		d = 0.9 + 0.16 * sp;
		if (wn.y < 0.5) {
			d *= 0.74;
		}
	}
	ALBEDO = base * d * sh * (1.0 - glow) + base * glow * 1.1;
}
