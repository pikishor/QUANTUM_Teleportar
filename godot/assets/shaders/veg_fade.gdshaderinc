// w134-world: the vegetation's distance dissolve, worked out every frame on the GPU from the LIVE eye (owner round 9: "same appearing of cars happened with trees and shrubs").
// Before wave 134 the dissolve (INSTANCE_CUSTOM.g) was a number the CPU worked out once per refill (every 5 m of the hero), so a plant crossed its fade band in one refill: a pop.
//  veg_eye   = global vec4 published every frame by scripts/terrain/vegetation_world.gd: xyz = the point the plants are arranged around (the hero), w = 0 old static fades,
//              w = 1 + the eye's height over the ground with live fades on (the far impostors reach farther from the air: land_impostor.gdshader)
//  INSTANCE_CUSTOM.g: |g| <= 1.5 is the old static dissolve (+t: t of the pixels gone, -t: only t there); |g| >= 2 is a BAND: |g| = 2 + start (whole metres) + length / 1024,
//                     g > 0 fades OUT over [start, start + length] (gone fraction rises with distance), g < 0 fades IN over it (the next LOD, the exact complementary pixels).
//  INSTANCE_CUSTOM.a: |a| >= 1.5 is a second band, the fade IN of a LOD level that also fades out (g): veg_in() = the share of its pixels there (1 for |a| < 1.5: a pebble flag
//                     or nothing). Both bands ride with every refill, so the plant is right at ANY live distance (no band picked by the refill's distance).
// veg_gone() returns f: f < 1.5 -> the pixel is gone when dither < f; f >= 1.5 -> gone when dither >= f - 2 (a fade-in, f - 2 = the share that is there).
global uniform vec4 veg_eye;

// The eye's height over the ground (0 with the old fades).
float veg_alt() {
	return max(veg_eye.w - 1.0, 0.0);
}

// The live distance a plant's bands are measured in: along the ground, with the eye's height over the ground counted (a hero flying 20 m up is 20 m from the grass
// under him: no grass and no full-detail trees drawn from the air).
float veg_dist(vec3 root) {
	vec2 dxz = root.xz - veg_eye.xz;
	float a = veg_alt();
	return sqrt(dot(dxz, dxz) + a * a);
}

float veg_gone_s(float code, vec3 root, float shift) {
	float a = abs(code);
	if (a < 1.5) {
		return code > 0.0 ? code : (code < 0.0 ? 2.0 - code : 0.0);
	}
	float b = a - 2.0;
	float start = floor(b) + (code > 0.0 ? shift : 0.0);
	float len = max(fract(b) * 1024.0, 0.5);
	float d = veg_eye.w > 0.5 ? veg_dist(root) : start;
	float t = clamp((d - start) / len, 0.0, 1.0);
	return code > 0.0 ? t : 2.0 + t;
}

float veg_gone(float code, vec3 root) {
	return veg_gone_s(code, root, 0.0);
}

float veg_in(float code_a, vec3 root) {
	float a = abs(code_a);
	if (a < 1.5) {
		return 1.0;
	}
	float b = a - 2.0;
	float start = floor(b);
	float len = max(fract(b) * 1024.0, 0.5);
	float d = veg_eye.w > 0.5 ? veg_dist(root) : start + len;
	return clamp((d - start) / len, 0.0, 1.0);
}

// True when no pixel of the piece is left (the vertex shader collapses it: no fragment cost for the plants kept just outside their range).
bool veg_all_gone(float f, float p_in) {
	return (f < 1.5 && f >= 0.999) || (f >= 1.5 && f <= 2.001) || p_in <= 0.001;
}

bool veg_pixel_gone(float f, float p_in, float dither) {
	return (f >= 1.5 ? dither >= f - 2.0 : dither < f) || dither >= p_in;
}
