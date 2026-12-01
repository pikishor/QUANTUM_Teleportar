shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, depth_draw_opaque, cull_disabled;
// Cross-billboard impostors of the trees' far LOD (scripts/landscape/land_kit.gd: ONE mesh of two crossed quads, ONE MultiMesh for every species).
//  The instance transform scales x and z by the quad's width and y by its height (metres), INSTANCE_CUSTOM: r = random, g = dissolve (as land_tree.gdshader), b = the first cell of
//  the species in the impostor atlas (two baked side views 90 degrees apart: the quad with COLOR.r = 0 shows cell b, the other cell b + 1; cells are 192 x 256 px, 5 per row).
//  Lit with a fixed up-bent normal so the sun and the sky treat it like the bent crowns of the near LODs; the same rain / night / wind response.
#include "res://assets/shaders/land_common.gdshaderinc"
#include "res://assets/shaders/veg_fade.gdshaderinc"

uniform sampler2D imp : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 cell_px = vec2(192.0, 256.0);
uniform vec2 atlas_px = vec2(1024.0, 1024.0);
uniform float cols = 5.0;
uniform float cutoff = 0.5;
uniform float gain = 1.0;
uniform float sway = 0.006;
uniform float grow = 0.0;                  // w134-world: set by VegetationWorld (the tier's imp_grow - 1; 0 = the CPU scales them, the old way)
uniform float grow_at = 58.0;
uniform float grow_keep = 0.5;
uniform float air_k = 0.0;                 // w134-world: metres of impostor range per metre of the eye's height (0 = off)
uniform float air_max = 0.0;
uniform float top_on = 0.0;               // w134-world: 1 = the second quad lays down across the crown when seen from above (VegetationWorld; 0 = the old cross)
const float TOP_Y = 0.62;
uniform vec3 night_grade = vec3(0.55, 0.62, 0.85);
uniform float snow_start = 230.0;
uniform float snow_full = 330.0;

varying vec2 v_uv;
varying float v_rnd;
varying float v_fade;
varying float v_in;
varying vec4 v_cell;                        // w134-world: the side view's cell (offset, size in atlas UV) for the top card
varying float v_top;                        // how far the second quad has laid down (0 standing, 1 flat across the crown)
varying vec2 v_local;
varying float v_snow;

void vertex() {
	v_rnd = INSTANCE_CUSTOM.r;
	// w134-world: from the air a kept far tree (r <= grow_keep) reaches farther: its fade-out starts air_k m later per m of the eye's height (to air_max), the rarest
	// ones farthest (the forest thins out towards the horizon instead of ending in a ring). Live, so climbing or diving never pops a tree.
	float air_u = grow_keep > 0.0 ? INSTANCE_CUSTOM.r / grow_keep : 2.0;
	float air_shift = air_u <= 1.0 ? min(veg_alt() * air_k, air_max) * (1.0 - air_u) : 0.0;
	v_fade = veg_gone_s(INSTANCE_CUSTOM.g, MODEL_MATRIX[3].xyz, air_shift);
	v_in = veg_in(INSTANCE_CUSTOM.a, MODEL_MATRIX[3].xyz);
	v_top = 0.0;
	v_local = vec2(0.0);
	if (top_on > 0.5 && COLOR.r > 0.5) {
		// w134-world: seen from above (the camera high over this tree) the second quad lays down across the crown at TOP_Y of the height: from the air the cross was
		// edge-on and the far forest vanished. Same 4 triangles; it stands up again as the view comes down to the side.
		vec3 to_cam = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
		float k = smoothstep(0.45, 0.7, to_cam.y);
		v_local = vec2(VERTEX.y, VERTEX.z + 0.5);
		VERTEX = mix(VERTEX, vec3(VERTEX.y - 0.5, TOP_Y, VERTEX.z), k);
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), k));
		v_top = k;
	}
	// w134-world: a kept far tree (INSTANCE_CUSTOM.r <= grow_keep) grows SMOOTHLY into its bigger impostor over the 60 m past grow_at (the forest keeps its mass with fewer cards)
	if (grow > 0.0 && v_rnd <= grow_keep && veg_eye.w > 0.5) {
		VERTEX *= 1.0 + grow * smoothstep(grow_at, grow_at + 60.0, veg_dist(MODEL_MATRIX[3].xyz));
	}
	float idx = floor(INSTANCE_CUSTOM.b + 0.5) + floor(COLOR.r + 0.5);
	float col = mod(idx, cols);
	float row = floor(idx / cols);
	v_uv = (vec2(col, row) * cell_px + clamp(UV, vec2(0.012), vec2(0.988)) * cell_px) / atlas_px;
	v_cell = vec4(vec2(col, row) * cell_px / atlas_px, cell_px / atlas_px);
	vec3 root = MODEL_MATRIX[3].xyz;
	float lever = VERTEX.y * VERTEX.y;
	float w = wind.z;
	VERTEX.x += sway * lever * (0.2 + 0.9 * w) * lc_gust(root, v_rnd, TIME) * (wind.x * 0.7 + 0.3) * 2.0;
	v_snow = smoothstep(snow_start, snow_full, (MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
	if (veg_all_gone(v_fade, v_in)) {
		VERTEX = vec3(0.0);                                              // w134-world: nothing left to draw: collapse (no fragments)
	}
}

void fragment() {
	vec2 uv = v_uv;
	if (v_top > 0.0 && lc_ign(FRAGCOORD.xy + vec2(17.0, 5.0)) < v_top) {       // a dithered change of the mapping while the card lays down
		// the crown from above: the side view mapped radially (the middle of the card = the top of the crown, the rim = its widest part); fades in as the view looks down on it
		vec2 q = v_local - 0.5;
		float r = length(q) * 2.0;
		uv = v_cell.xy + clamp(vec2(0.5 + q.x * 0.95, 0.04 + r * 0.5), vec2(0.012), vec2(0.988)) * v_cell.zw;
	}
	vec4 t = texture(imp, uv);
	float dither = lc_ign(FRAGCOORD.xy);
	bool gone = veg_pixel_gone(v_fade, v_in, dither);                         // w134-world: live distance dissolve (veg_fade.gdshaderinc)
	if (t.a < cutoff || gone) {
		discard;
	}
	vec3 col = t.rgb * gain * (0.93 + 0.14 * v_rnd);
	col = mix(col, vec3(0.86, 0.9, 0.95), v_snow * 0.45);
	col *= mix(vec3(1.0), night_grade, night * 0.6);
	col *= lc_wet_dark(1.0);
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.45, wetness * 0.8);
	SPECULAR = 0.12;
	vec3 up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL, up_view, 0.65));
	BACKLIGHT = col * 0.4;
	EMISSION = col * 0.12;
}
