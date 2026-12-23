shader_type spatial;
render_mode cull_back;
// w135-vehicles: the EXACT near car of one kind (scripts/ambient/near_traffic.gd, one MultiMesh per kind, assets/models/cv2_near_kinds.glb, tools/blender/carv2/near.py build_kind_hi).
// The body is the kind's own archetype (the shape of the real car the hero drives): it is drawn as it is, nothing is re-proportioned; only the four base wheels are placed on the
// kind's axles by the tables (prop_nearcar_tables.gdshaderinc, the same archetype numbers). The fragment stage is the shared near look (prop_nearcar_common.gdshaderinc).
#include "res://assets/shaders/prop_nearcar_common.gdshaderinc"
#include "res://assets/shaders/city_sun_shadow.gdshaderinc"

void vertex() {
	int kind = int(INSTANCE_CUSTOM.y + 0.5);
	int pi = int(INSTANCE_CUSTOM.x + 0.5);
	float aux = UV.y;
	int code = int(UV2.y + 0.5);
	int vk = code / 16 - 1;                                            // the kind this vertex belongs to in the joined HI mesh (-1: a mesh of one kind)
	int part = code - (vk + 1) * 16;
	bool fam_b = ((FAMILY_B_MASK >> kind) & 1) == 1;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	v_base = VERTEX;
	vec2 wl = vec2(0.0);
	bool sedans = vk == 12 && (kind == 0 || kind == 4 || kind == 9);       // w148: one shell for the sedan, the taxi and the patrol car
	if (sedans) {
		v.x *= C_TAB[kind * 9 + 6];                                    // (the patrol car is wider)
	}
	if (vk >= 0 && vk != kind && !sedans) {
		v = vec3(0.0, -80.0, 0.0);                                     // another kind's vertex: collapsed (a degenerate triangle is not rasterised)
	} else if (part == 6) {
		near_wheel(kind, fam_b, int(aux + 0.5) - 1, v, wl);
	}
	VERTEX = v;
	NORMAL = n;
	v_obj = v;
	v_nobj = n;
	v_tag = UV.x;
	v_ao = UV2.x;
	v_wl = wl;
	v_paint = near_paint(kind, pi);
	v_wheels = near_wheel_set(kind, fam_b);
	v_kind = float(kind);
	v_brake = INSTANCE_CUSTOM.z;
	float hq = floor(INSTANCE_CUSTOM.w * 0.5 + 0.001);
	v_lamps = INSTANCE_CUSTOM.w - 2.0 * hq;
	v_hide = hq / 15.0;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_pool = textureLod(light_map, (o.xz - light_rect.xy) / light_rect.zw, 0.0).rgb;
}

void fragment() {
	near_hide_clip(FRAGCOORD.xy, v_hide);
	vec3 alb;
	float rough;
	float metal;
	vec3 em;
	near_shade(v_tag, v_obj, v_base, v_nobj, v_ao, v_wl, v_paint, int(v_kind + 0.5), v_brake, v_lamps, v_pool, NORMAL, VIEW, INV_VIEW_MATRIX, TIME, length(VERTEX), true, alb, rough, metal, em);
	float hs_occ = 0.0;
	if (hs_steps > 0.5) {                     // w143: a car in a building's shade is shaded (the street's height-map march)
		vec3 hs_wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 hs_wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		hs_occ = hs_occlusion(hs_wp, 0.4, length(VERTEX));
		alb *= hs_light(hs_occ, dot(hs_wn, city_sun.xyz));
		em *= 1.0 - 0.35 * hs_occ;
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.7 * (1.0 - 0.6 * hs_occ);
	EMISSION = em;
}
