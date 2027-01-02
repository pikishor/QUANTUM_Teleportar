shader_type spatial;
// w150-fire: a burnt-out wreck (scripts/damage/damage_keeper.gd): charred black paint, pale ash on top, orange rust where the fire burnt the paint off, the panels warped.
varying vec3 v_p;
varying float v_up;
varying float v_lump;                     // 1 = a lump of rubble baked into the same mesh on LOW (its own colour)
uniform float joined = 0.0;               // 1 = several wrecks in one mesh (DamageKeeper._join): CUSTOM0 is the place on the own wreck, w = lump

float h31(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	v_p = joined > 0.5 ? CUSTOM0.xyz : VERTEX;
	v_lump = joined * CUSTOM0.w;
	float w = smoothstep(0.55, 1.4, v_p.y) * (1.0 - v_lump);         // the roof and the hood sag and buckle
	VERTEX.y -= w * (0.1 + 0.14 * n3(v_p * 2.3));
	VERTEX.x += (n3(v_p * 3.1 + 7.0) - 0.5) * 0.09 * (1.0 - v_lump);
	v_up = NORMAL.y;
}

void fragment() {
	float a = n3(v_p * 2.4);
	float b = n3(v_p * 7.0 + 3.0);
	float c = n3(v_p * 19.0);
	vec3 soot = vec3(0.035, 0.032, 0.03) + vec3(0.05) * c;
	vec3 rust = mix(vec3(0.115, 0.06, 0.04), vec3(0.2, 0.115, 0.07), c);
	vec3 ash = vec3(0.2, 0.195, 0.185) * (0.7 + 0.6 * c);
	vec3 col = mix(soot, rust, smoothstep(0.4, 0.8, a * 0.55 + b * 0.25 + c * 0.2));
	col = mix(col, ash, smoothstep(0.45, 0.85, b) * smoothstep(0.4, 0.9, v_up));
	col = mix(col, vec3(0.006), 1.0 - smoothstep(0.1, 0.3, v_p.y));        // burnt tyres
	ALBEDO = col;
	ROUGHNESS = 0.78 - 0.3 * c;
	METALLIC = 0.35;
	if (v_lump > 0.5) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.95;
		METALLIC = 0.0;
	}
}
