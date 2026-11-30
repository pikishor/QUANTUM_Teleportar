// w133-popin (owner round 8: "whenever I am roaming I see things popping up"): a distance CROSS-FADE by screen-door dither.
// The Mobile and Compatibility renderers have no visibility-range fade (FADE_SELF acts as a hard cut there), so a mesh that ends at a range edge, or a near LOD
// that hands over to a far one, cut over in one frame. With this include a mesh dissolves pixel by pixel over the last metres of its range instead:
//   pop_range = (begin, begin_width, end, end_width) in metres from the camera, per fragment (0 = no edge on that side; set per node with
//   GeometryInstance3D.set_instance_shader_parameter(&"pop_range", ...), see scripts/common/pop_fade.gd).
// A near piece with (.., .., E, W) and a far piece with (E - W, W, .., ..) are EXACT complements: every screen pixel shows one of the two, never both, never none.
// Call pop_fade_clip(FRAGCOORD.xy, length(VERTEX)) first thing in fragment().
instance uniform vec4 pop_range = vec4(0.0, 0.0, 0.0, 0.0);

float pop_bayer(vec2 fc) {
	ivec2 p = ivec2(mod(fc, 4.0));
	int i = p.x + p.y * 4;
	// 4x4 ordered dither thresholds (0..15) / 16 + 1/32
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void pop_fade_clip(vec2 fc, float d) {
	float h = pop_bayer(fc);
	if (pop_range.z > 0.0) {
		float k = 1.0 - clamp((d - (pop_range.z - pop_range.w)) / max(pop_range.w, 0.001), 0.0, 1.0);
		if (k <= h) {
			discard;
		}
	}
	if (pop_range.x > 0.0) {
		float k2 = clamp((d - pop_range.x) / max(pop_range.y, 0.001), 0.0, 1.0);
		if (k2 < 1.0 - h) {
			discard;
		}
	}
}
