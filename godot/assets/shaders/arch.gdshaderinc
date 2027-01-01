// w150: the building styles (scripts/world/arch_styles.gd TABLE, bound by ArchStyles.apply) and their wall textures, shared by the facade, the relief boxes and the architecture near the player.
#ifndef ARCH_INCLUDED
#define ARCH_INCLUDED
uniform vec4 arch_win[12];        // window opening in its bay (x0, y0, x1, y1)
uniform vec4 arch_geo[12];        // bay width, strong floor line every n, pier every n bays, half width of a pier
uniform vec4 arch_mat[12];        // wall layer, ground floor layer, metallic, roughness
uniform vec4 arch_mat2[12];       // depth of the glass, piers stand out, strong floor lines stand out, round-headed windows
uniform vec4 arch_span[12];       // spandrel colour, amount
uniform vec4 arch_trim[12];       // trim colour, 1 = sills
uniform float arch_tile[10];      // metres per tile of a texture layer
uniform sampler2DArray arch_a : filter_linear_mipmap_anisotropic, repeat_enable;      // rgb = modulator (median 0.5), a = roughness
uniform sampler2DArray arch_n : filter_linear_mipmap_anisotropic, repeat_enable;      // rg = tangent normal, b = cavity, a = wet roughness
uniform float arch_tex = 0.0;     // 1 = the arrays are bound
uniform float arch_nrm = 0.0;     // 1 = with the normal layer (MED and up)
uniform vec4 relief_eye = vec4(0.0);                          // the camera, w = radius of the real relief (0 = off)

// 1 = the building wears its real relief (recessed glass, boxes in front of it), 0 = flat and painted. Grows over the last fifth of the radius: nothing pops.
float relief_k(vec3 c, vec3 halfs) {
	if (relief_eye.w <= 0.0) {
		return 0.0;
	}
	float d = length(max(abs(relief_eye.xyz - c) - halfs, vec3(0.0)));
	return 1.0 - smoothstep(relief_eye.w * 0.80, relief_eye.w * 0.97, d);
}
#endif
