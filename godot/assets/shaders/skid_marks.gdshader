shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// w148-look: rubber on the road (scripts/vehicles/skid_marks.gd). uv = (across the tread 0 .. 1, strength 0 .. 1), uv2 = (birth time s, 1 = laid).
uniform float now = 0.0;
uniform float life = 16.0;

varying float v_age;
varying vec3 v_w;

void vertex() {
	v_age = UV2.y > 0.5 ? clamp((now - UV2.x) / life, 0.0, 1.0) : 1.0;
	v_w = VERTEX;
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	p.z += 0.00004 * p.w + 0.00035;          // a hair in front of the asphalt (reversed z)
	POSITION = v_age >= 1.0 ? vec4(2.0, 2.0, 2.0, 0.0) : p;
}

void fragment() {
	float edge = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float ribs = 0.78 + 0.22 * smoothstep(-0.2, 0.5, sin(UV.x * 25.0));                                     // the tread grooves
	float worn = 0.75 + 0.25 * sin(v_w.x * 7.3 + v_w.z * 5.1) * sin(v_w.x * 2.7 - v_w.z * 9.7);              // the stones of the asphalt keep less
	ALBEDO = vec3(0.012, 0.012, 0.014);
	ALPHA = edge * ribs * worn * clamp(UV.y, 0.0, 1.0) * 0.82 * (1.0 - v_age * v_age);
}
