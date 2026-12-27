// Pedestrian crowd: ONE MultiMesh of ONE low-poly citizen mesh (assets/models/citizen.glb, tools/blender/model_citizen.py, about 850 triangles near, 330 far) that carries every
// optional piece of the thirteen archetypes; the vertex stage shows the pieces an archetype wears (hood or helmet, cowl, long coat tail, backpack, swept crest and visor, scarf, umbrella,
// mantle, cap peak, wide hat, vendor tray, pauldrons, antennae), proportions the body (height, width, depth, neck, head, arm length) and animates it (walk, idle, talk, flee, cower), and
// the fragment stage colours the vertex-colour surfaces from palettes (coat, skin by species, accent, eyes, hi-vis vest with reflective bands, armour).
// Mesh COLOR: r = surface (0 skin, 0.15 visor / glow, 0.3 dark, 0.5 trousers, 0.7 accent, 1.0 coat), g = piece id / 20 (see the model script), b = baked shadow (1 lit),
// a = part tag (0 body, 0.2 left leg, 0.4 right leg, 0.6 left arm, 0.8 right arm, 0.9 coat tail, 1.0 umbrella).
// MultiMesh INSTANCE_CUSTOM = (seed, walk phase, state / stride amplitude, flags):
//   seed       group = floor(seed * 6) (the crowd gives slot i the group i % 6), the fraction of seed * 6 picks the archetype inside the group (ARCH_OPT / ARCH_CUT), other digits pick palettes and habits
//   phase      walk cycle clock (advances with the walk; it stands still while a person stands)
//   z          0 idle (stand, talk, check a wrist device, hands clasped: by the seed, animated with TIME), 0.5..1.2 walking (stride amplitude), > 1.5 fleeing (running, arms up or pumping),
//              < 0 cowering (crouched, hands over the head, trembling)
//   w          bit 0 umbrella (only the human archetypes 0..5 carry one), bit 1 (w >= 2) "talking": an idle person gestures and nods (the crowd may set it for a chatting group)
// The MultiMesh also has a white instance colour: a mesh with vertex colours needs one in the Compatibility renderer. The street's lamp and neon pools (the ground light map) tint each person.

#include "res://assets/shaders/common.gdshaderinc"

global uniform float wetness;
global uniform float day_look;                             // w149 (DaylightW149)
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 light_rect = vec4(-1104.0, -1104.0, 2208.0, 2208.0);
uniform float lod_range_far = 100000.0;                // a person shrinks to nothing at this camera distance (the crowd ring is the real limit)

#ifdef SKINNED
// packed: the phone GPUs guarantee few varyings
varying flat vec4 v_p0;
varying flat vec4 v_p1;
varying flat vec4 v_p2;
varying flat vec4 v_p3;
varying flat vec4 v_p4;
varying flat vec4 v_p5;
varying flat vec4 v_p6;
varying vec4 v_p7;
varying float v_shade;
#define v_pool v_p0.xyz
#define v_tint v_p1.xyz
#define v_arch v_p1.w
#define v_skin v_p2.xyz
#define v_piece v_p2.w
#define v_eye v_p3.xyz
#define v_chide v_p3.w
#define v_accent v_p4.xyz
#define v_mark v_p4.w
#define v_pants v_p5.xyz
#define v_cut v_p5.w
#define v_shirt v_p6.xyz
#define v_woman v_p6.w
#define v_bp v_p7.xyz                                  // the vertex in the bind pose (arms out, front = -Z): seams, zip, face
#define v_ly v_p7.y
#define v_surface v_p7.w
#else
varying flat vec3 v_pool;
varying flat vec3 v_tint;
varying flat vec3 v_skin;
varying flat vec3 v_eye;
varying flat vec3 v_accent;
varying flat float v_hood;
varying flat float v_arch;
varying flat float v_piece;
varying flat float v_mark;
varying flat float v_chide;              // w133-critic: share of the pixels dissolved (INSTANCE_CUSTOM.w = flags + 8 x 15 steps of it, AmbientCrowd._fill)
varying float v_ly;
varying float v_surface;
varying float v_shade;
varying vec3 v_wn;
#endif
#ifdef SKINNED
// w147-models-anim: real people (tools/citizen/build_citizen_w147.py). The mesh carries CUSTOM0 = (surface, piece / 20, baked shade, part tag) and CUSTOM1 = (bone a, bone b, weight of a) and is
// skinned by a bone-animation texture (rows = frames, 3 texels per bone); the instance COLOR says what the person does: (clip, clip before it, blend 0..1, gait phase 0..1), chosen by the crowd
// (AmbientCrowd._anim). Gait clips are played by distance (foot locked: a planted sole does not slide), the others by TIME.
uniform sampler2D anim : filter_linear, repeat_disable;
uniform vec4 anim_clip[18];                            // (first row, frames, seconds, 1 = by gait phase)

float anim_row(int c, float t, float ph) {
	vec4 k = anim_clip[c];
	return (k.x + (k.w > 0.5 ? ph : fract(t / k.z)) * k.y + 0.5) / float(textureSize(anim, 0).y);
}

mat4 bone_mat(int b, float row) {                      // transposed rows of the 3x4 matrix
	float w = float(textureSize(anim, 0).x);
	float x = float(b) * 3.0;
	return mat4(textureLod(anim, vec2((x + 0.5) / w, row), 0.0), textureLod(anim, vec2((x + 1.5) / w, row), 0.0), textureLod(anim, vec2((x + 2.5) / w, row), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

mat4 skin_mat(int a, int b, float wa, float row) {
	mat4 m = bone_mat(a, row);
	return wa > 0.995 ? m : m * wa + bone_mat(b, row) * (1.0 - wa);
}

const vec3 PANTS[8] = vec3[8](vec3(0.045, 0.075, 0.135), vec3(0.028, 0.030, 0.036), vec3(0.165, 0.130, 0.085), vec3(0.085, 0.090, 0.100), vec3(0.075, 0.115, 0.175), vec3(0.060, 0.070, 0.045),
		vec3(0.110, 0.060, 0.045), vec3(0.030, 0.040, 0.075));
const vec3 PEOPLE[6] = vec3[6](vec3(0.50, 0.310, 0.225), vec3(0.36, 0.205, 0.135), vec3(0.135, 0.075, 0.050), vec3(0.56, 0.375, 0.285), vec3(0.24, 0.135, 0.085), vec3(0.43, 0.270, 0.170));
const vec3 SHIRTS[5] = vec3[5](vec3(0.62, 0.62, 0.60), vec3(0.05, 0.05, 0.06), vec3(0.42, 0.20, 0.12), vec3(0.16, 0.32, 0.40), vec3(0.55, 0.48, 0.30));
// everyday coat colours of the ordinary people (the archetype palette COATS stays with the robes, vendors and couriers)
const vec3 WEARS[10] = vec3[10](vec3(0.075, 0.090, 0.125), vec3(0.215, 0.115, 0.055), vec3(0.120, 0.135, 0.075), vec3(0.260, 0.225, 0.165), vec3(0.030, 0.150, 0.175), vec3(0.300, 0.060, 0.050),
		vec3(0.130, 0.130, 0.140), vec3(0.080, 0.050, 0.150), vec3(0.330, 0.215, 0.050), vec3(0.040, 0.043, 0.052));
#endif

const vec3 COATS[12] = vec3[12](vec3(0.040, 0.045, 0.060), vec3(0.075, 0.055, 0.045), vec3(0.045, 0.065, 0.085), vec3(0.085, 0.080, 0.070),
		vec3(0.015, 0.20, 0.24), vec3(0.24, 0.035, 0.12), vec3(0.10, 0.10, 0.11), vec3(0.075, 0.045, 0.18),
		vec3(0.19, 0.13, 0.065), vec3(0.075, 0.12, 0.05), vec3(0.14, 0.02, 0.025), vec3(0.03, 0.09, 0.11));
const vec3 SKINS[10] = vec3[10](vec3(0.30, 0.20, 0.16), vec3(0.44, 0.33, 0.27), vec3(0.16, 0.12, 0.10), vec3(0.17, 0.27, 0.33), vec3(0.27, 0.20, 0.36), vec3(0.20, 0.33, 0.28),
		vec3(0.46, 0.46, 0.43), vec3(0.42, 0.27, 0.07), vec3(0.07, 0.08, 0.20), vec3(0.34, 0.09, 0.06));
const vec3 ACCENTS[4] = vec3[4](vec3(0.02, 0.30, 0.36), vec3(0.34, 0.04, 0.17), vec3(0.42, 0.22, 0.02), vec3(0.20, 0.07, 0.40));
const vec3 EYES[3] = vec3[3](vec3(0.1, 0.9, 1.0), vec3(1.0, 0.55, 0.1), vec3(1.0, 0.15, 0.55));
const vec3 HIVIS = vec3(0.95, 0.30, 0.012);
const vec3 HARDHAT = vec3(0.62, 0.50, 0.02);
const vec3 ARMOUR = vec3(0.030, 0.034, 0.042);
const vec3 ARMOUR_TRIM = vec3(0.30, 0.018, 0.035);
const vec3 GUARD_EYE = vec3(1.0, 0.10, 0.06);

// Archetypes (13): 0 commuter (long coat, scarf), 1 hoodie, 2 umbrella carrier, 3 tall hybrid (crest, visor), 4 courier (hood, backpack), 5 heavy (broad, hood, long coat),
// 6 sylph (very tall, long neck, small head, long arms, antennae), 7 stocky porter (short, wide, big head), 8 mantled monk (cape, hood, robe, elongated skull, gliding walk),
// 9 vendor (wide hat, tray of glowing wares carried in front), 10 worker (hi-vis vest with reflective bands, hard hat, tool bag), 11 guard (helmet, pauldrons, visor, armour), 12 child.
// The crowd gives slot i the group i % 6; inside a group the fraction r of seed * 6 picks the archetype: r < CUT.x -> OPT.x, r < CUT.y -> OPT.y, else OPT.z.
const ivec3 ARCH_OPT[6] = ivec3[6](ivec3(0, 9, 11), ivec3(1, 12, 12), ivec3(2, 8, 8), ivec3(3, 6, 6), ivec3(4, 10, 10), ivec3(5, 7, 7));
const vec2 ARCH_CUT[6] = vec2[6](vec2(0.52, 0.85), vec2(0.6, 1.0), vec2(0.76, 1.0), vec2(0.6, 1.0), vec2(0.55, 1.0), vec2(0.5, 1.0));
// pieces worn per archetype (bit k = piece id k: 1 hood / helmet shell, 2 coat tail, 3 backpack, 4 crest, 5 scarf, 6 visor, 7 mantle, 8 cap peak, 9 wide hat, 10 tray, 11 pauldrons, 13 antennae, 14 cowl)
const int WEAR[13] = int[13](4 | 32, 2 | 16384, 4, 4 | 16 | 32 | 64, 2 | 16384 | 8 | 32, 2 | 16384 | 4, 4 | 32 | 8192, 8 | 32, 2 | 16384 | 128 | 4, 512 | 1024 | 32, 2 | 256 | 8, 2 | 64 | 2048 | 4, 2 | 16384 | 8);
// species skins: (first palette index, count), the guard is a Vael (dark indigo)
const ivec2 SKIN_SET[13] = ivec2[13](ivec2(0, 3), ivec2(0, 4), ivec2(0, 3), ivec2(3, 3), ivec2(0, 3), ivec2(2, 2), ivec2(5, 2), ivec2(7, 3), ivec2(8, 2), ivec2(4, 3), ivec2(0, 3), ivec2(8, 1), ivec2(0, 6));
// body build (width, height, depth)
const vec3 BUILD[13] = vec3[13](vec3(1.0, 1.0, 1.0), vec3(1.0, 0.98, 1.0), vec3(1.0, 1.0, 1.0), vec3(0.92, 1.1, 0.92), vec3(0.97, 0.95, 0.97), vec3(1.2, 1.0, 1.15), vec3(0.8, 1.2, 0.82),
		vec3(1.3, 0.8, 1.25), vec3(1.0, 1.08, 1.0), vec3(1.08, 0.96, 1.12), vec3(1.08, 1.02, 1.05), vec3(1.12, 1.06, 1.12), vec3(0.62, 0.62, 0.62));
// head scale (x, y, z) and extra neck length in metres
const vec4 HEADS[13] = vec4[13](vec4(1.0, 1.0, 1.0, 0.0), vec4(1.0, 1.0, 1.0, 0.0), vec4(1.0, 1.0, 1.0, 0.0), vec4(0.95, 1.1, 0.95, 0.04), vec4(1.0, 1.0, 1.0, 0.0), vec4(1.05, 1.0, 1.05, 0.0), vec4(0.82, 0.95, 0.82, 0.3),
		vec4(1.12, 1.0, 1.1, 0.0), vec4(0.9, 1.2, 0.9, 0.05), vec4(1.05, 1.0, 1.05, 0.0), vec4(1.0, 1.0, 1.0, 0.0), vec4(1.0, 1.0, 1.0, 0.0), vec4(1.35, 1.35, 1.3, 0.0));
// limbs: arm length, leg swing, arm swing, bounce
const vec4 LIMBS[13] = vec4[13](vec4(1.0, 1.0, 1.0, 1.0), vec4(1.0, 1.0, 0.3, 0.9), vec4(1.0, 1.0, 1.0, 1.0), vec4(1.12, 1.1, 0.9, 0.8), vec4(1.0, 1.15, 1.2, 1.3), vec4(0.92, 0.9, 0.8, 0.8), vec4(1.3, 1.1, 0.7, 0.6),
		vec4(0.85, 0.8, 1.1, 1.2), vec4(1.0, 0.5, 0.35, 0.3), vec4(1.0, 0.8, 0.0, 0.8), vec4(1.0, 1.05, 1.1, 1.0), vec4(0.95, 0.95, 0.45, 0.7), vec4(1.0, 1.2, 1.3, 1.5));
// gait: stride rate (multiplies the walk phase), forward lean, side roll (waddle), shoulder twist
const vec4 GAIT[13] = vec4[13](vec4(1.0, 0.03, 0.0, 0.03), vec4(1.05, 0.12, 0.0, 0.0), vec4(0.95, 0.0, 0.0, 0.02), vec4(0.9, 0.0, 0.0, 0.05), vec4(1.25, 0.12, 0.0, 0.02), vec4(0.85, 0.02, 0.05, 0.0), vec4(0.7, 0.0, 0.02, 0.08),
		vec4(1.35, 0.0, 0.07, 0.0), vec4(0.75, 0.0, 0.0, 0.0), vec4(0.9, -0.03, 0.03, 0.0), vec4(0.95, 0.05, 0.015, 0.0), vec4(0.95, 0.0, 0.0, 0.04), vec4(1.45, 0.0, 0.05, 0.0));

#ifdef SKINNED
#define MARK_GLOW 0.14
#else
#define MARK_GLOW 0.5
#endif

int archetype_of(float seed) {
	float g = clamp(seed * 6.0, 0.0, 5.999);
	int gi = int(floor(g));
	float r = fract(g);
	return r < ARCH_CUT[gi].x ? ARCH_OPT[gi].x : (r < ARCH_CUT[gi].y ? ARCH_OPT[gi].y : ARCH_OPT[gi].z);
}

vec3 rot_yz(vec3 v, float py, float a) {                // pitch about the x axis through height py (positive = backward at the top)
	float c = cos(a);
	float s = sin(a);
	float y = v.y - py;
	return vec3(v.x, y * c - v.z * s + py, y * s + v.z * c);
}

vec3 rot_xz(vec3 v, float a) {                          // yaw about the vertical axis through the origin
	float c = cos(a);
	float s = sin(a);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

#ifdef SKINNED
uniform float live_look = 1.0;                          // w149: 1 = the standing and seated people look round, lean, nod and gesture on top of their clips, 0 = the clips alone (W149_OLD=1)

// 0..1: a value that rests for most of `per` seconds and then moves to the next one
float live_hold(float t, float per, float s) {
	float k = floor(t / per);
	float f = smoothstep(0.0, 0.7 / per, fract(t / per));
	return mix(fract(sin((k - 1.0) * 12.9898 + s * 78.233) * 43758.5453), fract(sin(k * 12.9898 + s * 78.233) * 43758.5453), f);
}

// w148: the skinned people. The bone clips sit the pelvis SIT_PELVIS over the floor (tools/citizen/build_citizen_w147.py SEAT_Y): a small or a tall build is brought back to that height
// on a chair (a short leg hangs SIT_HANG free of the floor at most). NECK: the sylph's 0.3 m of extra neck stretched an 8 cm band of the mesh into a bare post with the head on top,
// so the neck takes NECK_MAX of it over NECK_RAMP and the rest makes the whole figure taller.
const float SIT_PELVIS = 0.555;
const float SIT_HANG = 0.12;
const float NECK_MAX = 0.1;
const vec2 NECK_RAMP = vec2(1.44, 1.60);
float bump(float x, float c, float w) {
	float t = clamp(1.0 - abs(x - c) / w, 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float chq = floor(INSTANCE_CUSTOM.w / 8.0 + 0.001);
	float flags = INSTANCE_CUSTOM.w - 8.0 * chq;
	v_chide = chq / 15.0;
	int arch = archetype_of(seed);
	float h1 = fract(seed * 37.17 + 0.13);
	float h2 = fract(seed * 91.71 + 0.37);
	float h3 = fract(seed * 13.31 + 0.71);
	float h4 = fract(seed * 53.7 + 0.29);
	float h5 = fract(seed * 23.9 + 0.57);
	float h6 = fract(seed * 71.3 + 0.11);
	v_surface = CUSTOM0.r;
	v_arch = float(arch);
	int piece = int(floor(CUSTOM0.g * 20.0 + 0.5));
	v_piece = float(piece);
	int ci = int(floor(h1 * 7.99));
	if (arch == 9 || arch == 12) {
		ci = 4 + int(floor(h1 * 3.99));
	} else if (arch == 8) {
		ci = 7 + int(floor(h1 * 4.99));
	}
	bool plain = arch <= 2 || arch == 4 || arch == 5 || arch == 7 || arch == 12;
	v_tint = plain ? WEARS[int(floor(h1 * 9.99))] : COATS[ci];
	ivec2 ss = SKIN_SET[arch];
	v_skin = SKINS[ss.x + int(floor(h2 * (float(ss.y) - 0.01)))];
	if (ss.x == 0) {
		v_skin = PEOPLE[int(floor(h2 * 5.99))];
	}
	v_eye = arch == 11 ? GUARD_EYE : EYES[int(floor(h3 * 2.99))];
	v_accent = arch == 10 ? HARDHAT : (arch == 11 ? ARMOUR_TRIM : ACCENTS[int(floor(h2 * 3.99))] * 0.75);
	v_mark = (arch == 3 || arch == 6 || arch == 8) ? 1.0 : 0.0;
	v_pants = PANTS[int(floor(h6 * 7.99))];
	v_shirt = SHIRTS[int(floor(h3 * 4.99))];
	bool woman = (arch <= 2 || arch == 4 || arch == 9 || arch == 12) && h5 > 0.5;
	v_cut = h4;
	v_woman = woman ? 1.0 : 0.0;
	int mask = WEAR[arch];
	float v_hood = (mask & 2) != 0 ? 1.0 : 0.0;
	v_shade = CUSTOM0.b;
	if (abs(CUSTOM0.b - 0.55) < 0.01 && v_hood < 0.5) {
		v_shade = 0.92;
	}
	vec3 o = MODEL_MATRIX[3].xyz;
	v_pool = textureLod(light_map, (o.xz - light_rect.xy) / light_rect.zw, 0.0).rgb;
	float tag = CUSTOM0.a;
	bool show = true;
	if (tag > 0.95) {
		show = arch <= 5 && fract(flags * 0.5) > 0.25 && flags < 3.5;
	} else if (piece == 12) {                              // the cup of the terrace drinkers, the phone of the callers
		show = int(COLOR.r + 0.5) == 16;
	} else if (piece == 17) {
		show = int(COLOR.r + 0.5) == 6 || int(COLOR.r + 0.5) == 17;
	} else if (piece >= 15) {                              // a hair cut: nobody under a hood or a helmet, the bald species, a man or a woman
		show = (mask & (2 | 16)) == 0 && arch != 6 && arch != 8 && ((piece == 16) == woman || piece == 18);
	} else if (piece == 2) {
		show = (mask & 4) != 0 && flags < 3.5;             // (the tail of a coat does not stand out of a chair)
	} else if (piece > 0) {
		show = (mask & (1 << piece)) != 0;
	}
	// ---- build, in the bind pose: head and neck, a woman's waist and hips, long or short arms
	vec3 v = VERTEX;
	int ba = int(CUSTOM1.r * 255.0 + 0.5);
	int bb = int(CUSTOM1.g * 255.0 + 0.5);
	vec4 H = HEADS[arch];
	bool on_head = ba == 5 || (ba == 4 && bb == 5);
	float hw = on_head ? smoothstep(1.50, 1.58, v.y) : 0.0;
	if (piece == 1 || piece == 4 || piece == 6 || piece == 8 || piece == 9 || piece == 13 || (piece >= 15 && piece != 17)) {
		hw = 1.0;
	}
	float neck = min(H.w, NECK_MAX);
	float tall = 1.0 + (H.w - neck) / 1.75;                // the sylph keeps its height
	if (H.w > NECK_MAX && (on_head || ba == 4) && piece == 0) {
		hw = 1.0;
		v.x *= mix(1.0, H.x, smoothstep(1.56, 1.62, v.y));      // only the head is small: the neck keeps its width
		v.z *= mix(1.0, H.z, smoothstep(1.56, 1.62, v.y));
		float up = smoothstep(NECK_RAMP.x, NECK_RAMP.y, v.y);
		v.y = mix(v.y, 1.58 + (v.y - 1.58) * H.y, smoothstep(1.56, 1.62, v.y)) + neck * up;
	} else {
		v.x *= mix(1.0, H.x, hw);
		v.z *= mix(1.0, H.z, hw);
		v.y = mix(v.y, 1.58 + (v.y - 1.58) * H.y + neck, hw);
	}
	if (woman && abs(v.x) < 0.2 && ba != 5) {
		v.x *= 1.0 - 0.13 * bump(v.y, 1.10, 0.16) + 0.05 * bump(v.y, 0.90, 0.14);
		v.z -= 0.022 * bump(v.y, 1.27, 0.09) * step(v.z, -0.02);
	}
	float armk = clamp(LIMBS[arch].x, 0.94, 1.1);
	if (ba >= 6 && ba <= 11) {
		v.x = sign(v.x) * (0.206 + (abs(v.x) - 0.206) * armk);
		if (INSTANCE_CUSTOM.z < -1.5) {                    // w149-freedom: a DANCER (InteriorPeople): both arms up, pumping to the beat (turned about the shoulder before the bones)
			float side = sign(v.x);
			float beat = 0.5 + 0.5 * sin(TIME * 7.3 + seed * 40.0 + side * 1.4);
			float lift_a = (1.05 + 1.25 * beat) * side;
			vec2 q = vec2(v.x - side * 0.206, v.y - 1.42);
			v.x = side * 0.206 + q.x * cos(lift_a) - q.y * sin(lift_a);
			v.y = 1.42 + q.x * sin(lift_a) + q.y * cos(lift_a);
		}
	}
	if (live_look > 0.5 && tag > 0.95 && VERTEX.y > 1.86) {   // w149: the umbrella is a dome over his head, not a tray
		v.y = 1.86 + (VERTEX.y - 1.86) * 2.3 - 0.05;
	}
	v_bp = VERTEX;
	// ---- w149: people who stand or sit LIVE on top of their clip: they look at each other and round the street, nod, lean in and back, and a speaker's hands talk. Rotations in the bind pose, before
	// the bones (so they add to whatever the clip does); each one runs on the person's own clock, and holds a pose for some seconds instead of swinging like a pendulum.
	vec3 bn = NORMAL;
	float live_lean = 0.0;
	float live_turn = 0.0;
	if (live_look > 0.5 && abs(INSTANCE_CUSTOM.z) < 0.05) {
		float lc = TIME + seed * 131.0;
		int cl = int(COLOR.r + 0.5);
		bool seated = flags > 3.5;
		bool chat = seated || cl == 5 || flags > 1.5;
		float speak = smoothstep(0.35, 0.65, live_hold(lc, 3.4 + h3 * 2.0, seed * 7.0 + 3.0));            // his turn to speak, or to listen
		float gz = live_hold(lc, 2.3 + h2 * 1.8, seed * 5.0) * 2.0 - 1.0;
		float gaze = gz * abs(gz) * (chat ? 0.85 : 1.15);
		float nod = -0.10 + 0.24 * live_hold(lc, 3.1, seed * 3.0 + 9.0) + (chat ? 0.09 * sin(lc * 5.2) * (1.0 - speak) * step(0.5, live_hold(lc, 1.9, seed + 4.0)) : 0.0);
		if (cl == 6 || cl == 16 || cl == 17) {              // on the phone or drinking: the head stays with the thing in the hand
			gaze *= 0.45;
			nod *= 0.3;
		}
		live_lean = seated ? (0.20 * live_hold(lc, 5.2 + h4 * 3.0, seed * 11.0) - 0.05) : 0.05 * live_hold(lc, 4.4, seed * 11.0);
		live_turn = (live_hold(lc, 4.7 + h6 * 2.0, seed * 13.0) - 0.5) * (seated ? 0.42 : 0.55) + gaze * 0.18;
		float hd = hw > 0.0 ? 1.0 : ((ba == 4 || bb == 4 || ba == 5) ? smoothstep(1.44, 1.54, VERTEX.y) : 0.0);
		if (hd > 0.0) {
			v = mix(v, rot_xz(rot_yz(v, 1.52, -nod), gaze), hd);
			bn = mix(bn, rot_xz(rot_yz(bn, 0.0, -nod), gaze), hd);
		}
		if (chat && ba >= 6 && ba <= 11 && (cl == 4 || cl == 5 || cl == 14 || cl == 15)) {
			float sd = v.x > 0.0 ? 1.0 : -1.0;
			float fw = smoothstep(0.42, 0.50, abs(v.x));
			float beat = 0.5 + 0.5 * sin(lc * (3.1 + h5) + sd * 1.1) + 0.35 * sin(lc * 5.3 + sd * 2.0);
			float flex = speak * (sd * (h1 - 0.5) > -0.2 ? 1.0 : 0.35) * (0.25 + 0.62 * beat);
			float ex = 0.46 * sd;
			float cf = cos(flex * fw);
			float sf = sin(flex * fw);
			float dx = abs(v.x) - 0.46;
			if (dx > -0.05) {
				v = vec3(ex + sd * (dx * cf + v.z * sf * 1.0), v.y + 0.10 * fw * flex * max(dx, 0.0) * 4.0, v.z * cf - dx * sf);
			}
		}
	}
	// ---- the pose: two clips blended while the person changes what he does
	float clk = TIME + seed * 97.0;
	float wa = CUSTOM1.b;
	mat4 m = skin_mat(ba, bb, wa, anim_row(int(COLOR.r + 0.5), clk, COLOR.a));
	if (COLOR.b < 0.995) {
		m = m * COLOR.b + skin_mat(ba, bb, wa, anim_row(int(COLOR.g + 0.5), clk, COLOR.a)) * (1.0 - COLOR.b);
	}
	v = (vec4(v, 1.0) * m).xyz;
	vec3 n = normalize((vec4(bn, 0.0) * m).xyz);
	if (live_lean != 0.0 || live_turn != 0.0) {
		float wy = flags > 3.5 ? 0.62 : 1.0;                // the waist of the posed body
		float wu = (ba >= 6 && ba <= 11) ? 1.0 : smoothstep(0.98, 1.22, VERTEX.y);
		v = mix(v, rot_xz(rot_yz(v, wy, -live_lean), live_turn), wu);
		n = normalize(mix(n, rot_xz(rot_yz(n, 0.0, -live_lean), live_turn), wu));
	}
	v *= BUILD[arch];
	v.y *= tall;
	if (flags > 3.5) {                                     // seated: the pelvis on the chair, whatever the build and the size of the person
		float size = max(length(MODEL_MATRIX[1].xyz), 0.001);
		float hip = SIT_PELVIS * BUILD[arch].y * tall;
		float lift = SIT_PELVIS / size - hip;
		v.y += mix(max(lift - SIT_HANG, 0.0), lift, smoothstep(0.03, hip, v.y));
	}
	VERTEX = show ? v * (1.0 - smoothstep(lod_range_far * 0.8, lod_range_far, distance(o.xz, CAMERA_POSITION_WORLD.xz))) : vec3(0.0);
	NORMAL = n;
}
#else
void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float amp = INSTANCE_CUSTOM.z;
	float chq = floor(INSTANCE_CUSTOM.w / 8.0 + 0.001);
	float flags = INSTANCE_CUSTOM.w - 8.0 * chq;
	v_chide = chq / 15.0;
	int arch = archetype_of(seed);
	float h1 = fract(seed * 37.17 + 0.13);
	float h2 = fract(seed * 91.71 + 0.37);
	float h3 = fract(seed * 13.31 + 0.71);
	float h4 = fract(seed * 53.7 + 0.29);
	float h5 = fract(seed * 23.9 + 0.57);
	v_surface = COLOR.r;
	v_arch = float(arch);
	int piece = int(floor(COLOR.g * 20.0 + 0.5));
	v_piece = float(piece);
	v_ly = VERTEX.y;
	// palettes: coats (vendors and children bright, monks in robe colours), skin by species, accent, eyes
	int ci = int(floor(h1 * 7.99));
	if (arch == 9 || arch == 12) {
		ci = 4 + int(floor(h1 * 3.99));
	} else if (arch == 8) {
		ci = 7 + int(floor(h1 * 4.99));
	}
	v_tint = COATS[ci];
	ivec2 ss = SKIN_SET[arch];
	v_skin = SKINS[ss.x + int(floor(h2 * (float(ss.y) - 0.01)))];
	v_eye = arch == 11 ? GUARD_EYE : EYES[int(floor(h3 * 2.99))];
	v_accent = arch == 10 ? HARDHAT : (arch == 11 ? ARMOUR_TRIM : ACCENTS[int(floor(h2 * 3.99))]);
	v_mark = (arch == 3 || arch == 6 || arch == 8) ? 1.0 : 0.0;
	int mask = WEAR[arch];
	v_hood = (mask & 2) != 0 ? 1.0 : 0.0;
	v_shade = COLOR.b;
	if (abs(COLOR.b - 0.55) < 0.01 && v_hood < 0.5) {
		v_shade = 0.92;                                    // the face patch is only dim under a hood
	}
	vec3 o = MODEL_MATRIX[3].xyz;
	v_pool = textureLod(light_map, (o.xz - light_rect.xy) / light_rect.zw, 0.0).rgb;
	float tag = COLOR.a;
	bool is_umb = tag > 0.95;
	bool is_tail = tag > 0.85 && !is_umb;
	bool is_arm = tag > 0.5 && tag < 0.85;
	bool is_leg = tag > 0.1 && tag < 0.5;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	bool show = true;
	if (is_umb) {
		show = arch <= 5 && fract(flags * 0.5) > 0.25 && flags < 3.5;
	} else if (piece > 0) {
		show = (mask & (1 << piece)) != 0;
	}
	vec4 H = HEADS[arch];
	vec4 L = LIMBS[arch];
	vec4 G = GAIT[arch];
	// ---- state and the pose it asks for
	bool cower = amp < -0.05;
	bool flee = amp > 1.5;
	bool idle = abs(amp) <= 0.05;
	float ph = INSTANCE_CUSTOM.y * G.x;
	float clk = TIME + seed * 97.0;
	float sw = sin(ph) * max(amp, 0.0) * 0.62;
	float aL = 0.0;                                        // arm pitch (positive = raised forward), left / right
	float aR = 0.0;
	float lgL = 0.0;                                       // leg swing
	float lgR = 0.0;
	float lean = 0.0;                                      // upper body forward lean (shear per metre above the hips)
	float roll = 0.0;                                      // upper body sideways sway
	float twist = 0.0;
	float nod = 0.0;                                       // head pitch / yaw
	float yaw = 0.0;
	float bounce = 0.0;
	float fold = 0.0;                                      // arms drawn in towards the midline (clasped hands)
	float crouch = 0.0;
	float breath = 0.0;
	if (cower) {
		crouch = 1.0;
		lean = 0.3;
		aL = 2.1 + 0.1 * sin(clk * 23.0);                  // hands pulled in over the head
		aR = 2.1 + 0.1 * sin(clk * 19.0 + 1.7);
		fold = 0.85;
		nod = 0.4;
		roll = 0.01 * sin(clk * 21.0);
	} else if (idle) {
		float kind = h4;                                   // 0 talk, 1 stand, 2 check a wrist device, 3 hands clasped
		if (arch == 11) {
			kind = h4 < 0.5 ? 0.5 : 0.9;
		}
		if (flags > 1.5 && flags < 3.5) {
			kind = 0.0;
		}
		breath = sin(clk * 1.9);
		roll = 0.012 * sin(clk * 0.6 + h5 * 6.0);
		yaw = 0.3 * sin(clk * 0.45 + h5 * 6.28) * (1.0 + step(0.4, kind));
		aL = 0.04 * sin(clk * 1.1);
		aR = -0.04 * sin(clk * 1.1);
		if (kind < 0.4) {                                  // talk: the right hand gestures, the head nods and turns, the body sways
			aR = 0.9 + 0.45 * sin(clk * 3.1) + 0.25 * sin(clk * 5.3 + 1.0);
			aL = 0.3 + 0.3 * sin(clk * 2.3 + 2.0) * step(0.5, fract(clk * 0.07 + h5));
			nod = 0.05 * sin(clk * 4.1) - 0.02;
			yaw = 0.28 * sin(clk * 0.8 + h5 * 6.0);
			roll = 0.03 * sin(clk * 1.3 + h5 * 6.0);
			twist = 0.1 * sin(clk * 1.1);
		} else if (kind < 0.65) {                          // stand: weight shifts, a slow look around
			roll = 0.02 * sin(clk * 0.5 + h5 * 6.0);
		} else if (kind < 0.85) {                          // a wrist device: the left hand up, the head down
			aL = 0.95 + 0.05 * sin(clk * 1.7);
			nod = 0.2;
			yaw = 0.0;
		} else {                                           // hands clasped in front
			aL = 0.5;
			aR = 0.5;
			fold = 0.7;
		}
	} else {
		lgL = sw * L.y;
		lgR = -sw * L.y;
		aL = -sw * 0.8 * L.z;
		aR = sw * 0.8 * L.z;
		bounce = abs(sin(ph)) * 0.035 * amp * L.w;
		lean = G.y;
		roll = sin(ph) * G.z;
		twist = sin(ph) * G.w;
		if (flee) {
			lean += 0.3;
			nod = 0.12;
			if (h5 < 0.5 || arch == 12) {                  // panic: hands up and flapping
				aL = 2.2 + 0.3 * sin(ph * 2.0);
				aR = 2.2 + 0.3 * sin(ph * 2.0 + 1.3);
			} else if (arch != 11) {                       // sprint: arms pumping wider
				aL *= 1.25;
				aR *= 1.25;
			}
		} else {
			yaw = 0.12 * sin(ph * 0.5 + h5 * 6.0);
		}
	}
	bool sit = flags > 3.5 && idle;                       // w123-life: seated on a bench (thighs forward, shins down, hands on the lap or a phone)
	if (sit) {
		lean = -0.05;
		yaw *= 0.5;
		if (h4 >= 0.65 && h4 < 0.85) {
			aL = 0.95; aR = 0.7; fold = 0.5; nod = 0.3;          // reads the phone with both hands
		} else {
			aL = 0.45; aR = 0.45; fold = 0.35;
		}
	}
	if (arch == 9 && !cower) {                             // the vendor holds the tray out in front of the body
		aL = 1.05 + 0.02 * sin(clk * 1.3);
		aR = 1.05 + 0.02 * sin(clk * 1.3 + 0.8);
		fold = 0.0;
	}
	// ---- head: proportions (scale about the neck, extra neck) and the nod / turn of the head
	float hw = (is_arm || is_umb) ? 0.0 : smoothstep(1.50, 1.58, v.y);
	if (hw > 0.0) {
		v.x *= mix(1.0, H.x, hw);
		v.z *= mix(1.0, H.z, hw);
		v.y = 1.58 + (v.y - 1.58) * mix(1.0, H.y, hw) + H.w * hw;
	}
	// ---- limbs
	vec3 piv = vec3(0.0);
	float ang = 0.0;
	if (is_umb) {
		// umbrella: no animation
	} else if (is_tail) {
		ang = -0.1 - 0.22 * abs(sw) + 0.05 * sin(INSTANCE_CUSTOM.y * 2.0) - (flee ? 0.25 : 0.0); piv = vec3(0.0, 0.93, 0.0);
		v.x += sin(INSTANCE_CUSTOM.y + v.y * 5.0) * 0.025 * (1.0 - clamp((v.y - 0.3) * 1.5, 0.0, 1.0));
		if (idle) {
			ang = -0.08 + 0.02 * sin(clk * 0.9);
		}
	} else if (is_arm) {
		float side = tag > 0.7 ? 1.0 : -1.0;
		piv = vec3(0.27 * side, 1.42, 0.0);
		v.y = piv.y + (v.y - piv.y) * L.x;
		ang = side > 0.0 ? aR : aL;
	} else if (is_leg) {
		float side = tag > 0.3 ? 1.0 : -1.0;
		piv = vec3(0.1 * side, 0.9, 0.0);
		ang = side > 0.0 ? lgR : lgL;
		if (crouch > 0.5) {
			v.y *= 0.62;
			piv.y *= 0.62;
		}
	}
	if (sit && is_leg) {
		ang = 0.0;
		if (v.y > 0.48) {                                  // thigh: from the hip forward along -Z at seat height
			v = vec3(v.x, 0.46 + v.z * 0.8, -(0.9 - v.y) - 0.04);
		} else {                                           // shin: hangs from the knee to the ground
			v = vec3(v.x, v.y - 0.02, v.z - 0.42);
		}
	}
	if (ang != 0.0) {
		float cs = cos(ang);
		float sn = sin(ang);
		v -= piv;
		v = vec3(v.x, v.y * cs - v.z * sn, v.y * sn + v.z * cs) + piv;
		n = vec3(n.x, n.y * cs - n.z * sn, n.y * sn + n.z * cs);
	}
	if (is_arm && fold > 0.0) {
		v.x *= 1.0 - 0.65 * fold;
	}
	// ---- body: crouch, lean, sway, shoulder twist, head, breath, bounce
	if (!is_leg) {
		v.y -= 0.34 * crouch + (sit ? 0.44 : 0.0);
		float h = max(VERTEX.y - 0.9, 0.0);
		v.z -= lean * h;
		v.x += roll * h;
		v.y += breath * 0.006 * smoothstep(1.2, 1.5, VERTEX.y);
		if (twist != 0.0) {
			v = rot_xz(v, twist * clamp(h * 2.5, 0.0, 1.0));
		}
		if (hw > 0.0) {
			v = mix(v, rot_xz(rot_yz(v, 1.56 - 0.34 * crouch, -nod), yaw), hw);   // nod > 0 = head forward / down
		}
	}
	v.y += bounce;
	v *= BUILD[arch];
	v.y *= tall;
	if (flags > 3.5) {                                     // seated: the pelvis on the chair, whatever the build and the size of the person
		float size = max(length(MODEL_MATRIX[1].xyz), 0.001);
		float hip = SIT_PELVIS * BUILD[arch].y * tall;
		float lift = SIT_PELVIS / size - hip;
		v.y += mix(max(lift - SIT_HANG, 0.0), lift, smoothstep(0.03, hip, v.y));
	}
	VERTEX = show ? v * (1.0 - smoothstep(lod_range_far * 0.8, lod_range_far, distance(o.xz, CAMERA_POSITION_WORLD.xz))) : vec3(0.0);
	NORMAL = n;
	v_wn = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
}
#endif

void fragment() {
	if (v_chide > 0.0) {                                    // w133-critic: screen-door dissolve (ring edge, first second of a new person)
		ivec2 cq = ivec2(mod(FRAGCOORD.xy, 4.0));
		const float cm[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if (v_chide >= (cm[cq.x + cq.y * 4] + 0.5) / 16.0) {
			discard;
		}
	}
	float s = v_surface;
	int arch = int(v_arch + 0.5);
	int piece = int(v_piece + 0.5);
	vec3 skin = v_skin;
	vec3 coat = v_tint;
	float is_coat = step(0.85, s);
	float armour = 0.0;
	float stripe = 0.0;
	if (arch == 10) {                                                      // worker: hi-vis vest and sleeves, dark work trousers, reflective bands around chest, waist and sleeves
		coat = HIVIS;
		stripe = step(abs(v_ly - 1.055), 0.03) + step(abs(v_ly - 1.30), 0.03);
	} else if (arch == 11) {                                               // guard: gunmetal armour
		coat = ARMOUR;
		armour = is_coat;
	}
	vec3 col = coat;                                                       // 1.0 coat
	col = mix(col, v_accent, step(s, 0.85));                               // 0.7 accent
#ifdef SKINNED
	vec3 p = v_bp;
	float front = step(p.z, 0.0);
	bool plain = arch <= 2 || arch == 4 || arch == 5 || arch == 7 || arch == 12;
	if (is_coat > 0.5 && piece == 0) {
		float ax = abs(p.x);
		float cut = v_cut;
		if (plain) {
			coat *= 1.0 - 0.30 * step(1.30, p.y) * step(cut, 0.35);                                      // a darker yoke
			coat *= 1.0 - 0.38 * step(0.62, cut) * step(0.5, fract(p.y * 11.0)) * step(cut, 0.8);        // a striped knit
			float vneck = (p.y - 1.27) * (0.30 + 0.35 * step(cut, 0.5));
			coat = mix(coat, v_shirt, front * step(ax, vneck) * step(cut, 0.62));                         // the shirt in the open collar
			coat *= 1.0 - 0.45 * front * step(vneck, ax) * step(ax, vneck + 0.018) * step(1.25, p.y) * step(cut, 0.62);   // lapel
		}
		coat *= 1.0 - 0.55 * front * step(ax, 0.005) * step(p.y, 1.28);                                  // zip
		coat *= 1.0 - 0.45 * front * step(abs(p.y - 1.005 - (ax - 0.12) * 0.5), 0.005) * step(abs(ax - 0.12), 0.045);   // slanted pockets
		coat *= 1.0 - 0.35 * step(abs(p.y - 0.895), 0.004) * step(ax, 0.3);                               // hem
		coat *= 1.0 - 0.40 * step(abs(ax - 0.645), 0.004);                                                // cuffs
		coat *= 1.0 - 0.35 * step(abs(ax - 0.205), 0.004);                                                // shoulder seam
		col = mix(coat, col, step(0.5, max(armour, 0.0)));
	}
	vec3 leg = arch == 10 ? vec3(0.03, 0.04, 0.06) : (arch == 11 || arch == 8 ? coat * 0.35 : v_pants);
	leg *= 1.0 - 0.35 * step(abs(p.z + 0.02), 0.004) * step(0.17, abs(p.x));                              // side seam
	leg *= 1.0 + 0.25 * smoothstep(0.62, 0.48, p.y) * front * step(p.y, 0.62) * step(0.35, p.y);           // worn knees
	col = mix(col, leg, step(s, 0.62));
#else
	col = mix(col, (arch == 10 ? vec3(0.03, 0.04, 0.06) : coat * 0.35), step(s, 0.62));   // 0.5 trousers
#endif
	col = mix(col, vec3(0.025, 0.025, 0.03), step(s, 0.4));                // 0.3 dark: hair, shoes, gloves, ribs
	col = mix(col, vec3(0.01), step(s, 0.22));                             // 0.15 visor
	col = mix(col, skin, step(s, 0.07));                                   // 0 skin
#ifdef SKINNED
	if (piece == 15 || piece == 16 || piece == 18) {                                         // hair colours
		float hc = fract(v_cut * 7.3);
		col = hc < 0.35 ? vec3(0.022, 0.018, 0.016) : (hc < 0.6 ? vec3(0.075, 0.042, 0.022) : (hc < 0.78 ? vec3(0.20, 0.125, 0.05) : (hc < 0.9 ? vec3(0.16, 0.05, 0.02) : vec3(0.26, 0.26, 0.27))));
		col *= 0.85 + 0.25 * step(0.5, fract(p.x * 90.0 + p.y * 20.0));
	}
	if (piece == 12) {
		col = vec3(0.55, 0.52, 0.47);
	}
	if (s > 0.25 && s < 0.35 && piece == 0 && p.y < 0.2) {                  // shoes: a pale sole, some white sneakers
		col = v_cut > 0.55 ? vec3(0.34, 0.34, 0.33) : col * 1.6;
		col = mix(col, vec3(0.40, 0.39, 0.36), step(p.y, 0.022));
	}
	if (s < 0.07 && piece == 0 && p.y > 1.52) {                             // the face: brows, eyes, lips, warm cheeks
		float ax = abs(p.x);
		float f = step(p.z, -0.035);
		vec2 e = vec2((ax - 0.0335) / 0.0150, (p.y - 1.6505) / 0.0070);
		float eye = f * step(dot(e, e), 1.0);
		float lid = f * step(dot(e * vec2(0.86, 0.66) - vec2(0.0, 0.16), e * vec2(0.86, 0.66) - vec2(0.0, 0.16)), 1.0);
		float iris = eye * step(abs(ax - 0.0325), 0.0062);
		col = mix(col, col * 0.35, max(lid - eye, 0.0));
		col = mix(col, v_mark > 0.5 ? v_eye * 0.5 : vec3(0.50, 0.49, 0.47), eye);
		col = mix(col, v_mark > 0.5 ? v_eye : vec3(0.03, 0.02, 0.015), iris);
		float brow = f * step(abs(p.y - 1.6725 - 0.12 * (0.034 - ax)), 0.0035) * step(0.013, ax) * step(ax, 0.052);
		col = mix(col, vec3(0.03, 0.022, 0.018), brow * 0.85);
		float lips = f * step(length(vec2(p.x / 0.023, (p.y - 1.5925) / 0.0062)), 1.0);
		col = mix(col, col * mix(vec3(0.82, 0.62, 0.60), vec3(0.95, 0.42, 0.40), v_woman), lips);
		col *= 1.0 - 0.35 * step(abs(p.y - 1.5925), 0.0012) * step(ax, 0.02) * f;
		col *= 1.0 - 0.14 * (1.0 - v_woman) * f * smoothstep(1.605, 1.575, p.y) * step(0.45, v_cut);         // a shadow of a beard
	}
#endif
	if (piece == 1 && is_coat > 0.5 && (arch == 10 || arch == 11)) {
		col = v_accent;                                                    // the hood shell is a hard hat / helmet on workers and guards
	}
	float band = stripe * is_coat * step(float(piece), 0.0);
	col = mix(col, vec3(0.55, 0.57, 0.60), band);                          // retroreflective band
	col *= v_shade;
	float wet = clamp(wetness, 0.0, 1.0);
	float skin_mask = step(s, 0.07);
	float mark = v_mark * skin_mask * step(0.35, sin(v_ly * 70.0));        // faint glowing stripes on the skin of the tall species
#ifdef MIRROR
	ALBEDO = col * vec3(0.05, 0.07, 0.09) + col * v_pool * 0.6;
#else
	ALBEDO = col;
	ROUGHNESS = mix(0.8, 0.42, wet * is_coat);
	ROUGHNESS = mix(ROUGHNESS, 0.36, armour);
	METALLIC = 0.55 * armour;
	SPECULAR = 0.4;
	// the street lights the passers-by: baked lamp and neon pools plus a cool rim, so a silhouette separates from the wet dark ground
	vec3 nv = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(nv, normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz;
	vec3 fill = vec3(0.020, 0.030, 0.042) * (0.5 + 0.5 * clamp(up.y * 0.5 + 0.5, 0.0, 1.0));
	float visor = step(0.1, s) * step(s, 0.2);
#ifdef SKINNED
	visor *= piece == 17 ? 0.25 : 1.0;
#endif
	fill *= 1.0 - 0.7 * day_look;                                          // w149: by day the sun shapes them, not the glow of the street
	rim *= 1.0 - 0.8 * day_look;
	EMISSION = col * (v_pool * 0.8 + fill * 6.0) + vec3(0.10, 0.20, 0.28) * rim * 0.55 * v_shade + v_eye * visor * 1.6 + v_eye * mark * MARK_GLOW + vec3(0.5, 0.52, 0.55) * band * 0.25;
#endif
}
