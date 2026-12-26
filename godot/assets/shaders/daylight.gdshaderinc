// w149-look: day light of the city surfaces. `day_look` (DaylightW149, scripts/world/daylight_w149.gd): 0 at night .. 1 at a clear noon. The surfaces were painted for the night (dark albedo, a
// constant blue lift): these helpers give them their day paint and put the sky into the glass. ALU only.
#ifndef DAYLIGHT_INCLUDED
#define DAYLIGHT_INCLUDED
global uniform float day_look;

// What a pane or a polished panel sees by day along a world space reflection vector: blue sky, bright clouds, the sunlit skyline across the street with a hard edge, the grey road below.
// `pane` 0..1 per pane (every pane sits a little differently in its frame), `high` 0..1 how far over the street (the skyline sinks as you go up).
// `floors` 1 = the far houses show their window rows (flat panes), 0 = plain walls: on a curved car coat or an armour plate the rows alias into a brick pattern stuck on the body.
vec3 day_reflection(vec3 r, float pane, float high, float floors) {
	r = normalize(r + vec3(0.0, (pane - 0.5) * 0.10, 0.0));
	float az = atan(r.x, r.z);
	vec3 sky = mix(vec3(0.60, 0.70, 0.80), vec3(0.13, 0.31, 0.64), smoothstep(0.0, 0.75, r.y));
	vec2 cq = r.xz / (max(r.y, 0.0) + 0.25);
	float cl = vnoise(cq * 1.7 + 3.0) * 0.65 + vnoise(cq * 4.1) * 0.35;
	sky = mix(sky, vec3(0.86, 0.88, 0.90), smoothstep(0.50, 0.72, cl) * 0.8);
	float cell = floor(az * 5.0 + pane * 0.4);
	float roof = (0.16 + 0.42 * hash11(cell + 3.0)) * (1.0 - 0.75 * high);
	vec3 wall = mix(vec3(0.20, 0.18, 0.165), vec3(0.34, 0.31, 0.27), hash11(cell + 9.0));
	float flo = step(0.45, fract(r.y * 26.0)) * step(0.3, fract(az * 40.0));
	wall *= mix(1.0, 0.55, flo * floors);
	vec3 c = mix(wall, sky, smoothstep(roof - 0.012, roof + 0.012, r.y));
	return mix(vec3(0.10, 0.10, 0.105), c, smoothstep(-0.12, 0.0, r.y));
}

// The shop front seen through its glass (interior mapping, no geometry): a lit room with floor, ceiling, side walls and a back wall of shelves, a counter with somebody behind it and
// a window display, all at their own depth, so it moves right as you walk by. p = metres in the bay (x from its left edge, y over the pavement), rd = view direction in the wall frame
// (x along, y up, z into the shop), bw = bay width, kind 0 food, 1 goods, 2 clothes, 3 tech / clinic, s = seed, px = metres per pixel. Returns linear light.
float sr_box(vec2 p, vec2 a, vec2 b, float px) {
	return band(p.x, a.x, b.x, px) * band(p.y, a.y, b.y, px);
}

// a person: x mask, y 0 skin / 1 clothes / 2 trousers. h = height
vec2 sr_person(vec2 p, float h, float px) {
	p /= h;
	px /= h;
	float head = 1.0 - smoothstep(1.0 - px * 12.0, 1.0 + px * 12.0, length((p - vec2(0.0, 0.925)) / vec2(0.058, 0.075)));
	float sh = mix(0.095, 0.150, smoothstep(0.48, 0.80, p.y)) * (1.0 - 0.75 * smoothstep(0.80, 0.86, p.y));
	float torso = band(abs(p.x), -1.0, sh, px) * band(p.y, 0.47, 0.86, px);
	float legs = band(abs(p.x), 0.012, 0.085, px) * band(p.y, 0.0, 0.49, px);
	float m = max(head, max(torso, legs));
	return vec2(m, head > 0.5 ? 0.0 : (torso > 0.4 ? 1.0 : 2.0));
}

vec3 sr_goods(float r) {
	return r < 0.17 ? vec3(0.75, 0.16, 0.10) : (r < 0.34 ? vec3(0.85, 0.58, 0.14) : (r < 0.50 ? vec3(0.12, 0.42, 0.52) : (r < 0.66 ? vec3(0.78, 0.74, 0.66) : (r < 0.82 ? vec3(0.24, 0.50, 0.24) : vec3(0.42, 0.22, 0.50)))));
}

vec3 shop_room(vec2 p, vec3 rd, float bw, float kind, float s, float px, float time) {
	const float H = 3.45;
	float D = 3.6 + 1.6 * hash11(s * 3.1 + 1.0);
	rd.z = max(rd.z, 0.06);
	vec3 ro = vec3(p, 0.0);
	float tx = rd.x > 0.0 ? (bw - p.x) / rd.x : (rd.x < 0.0 ? -p.x / rd.x : 1e4);
	float ty = rd.y > 0.0 ? (H - p.y) / rd.y : (rd.y < 0.0 ? -p.y / rd.y : 1e4);
	float tz = D / rd.z;
	float t = min(min(tx, ty), tz);
	vec3 h = ro + rd * t;
	float hw = hash11(s * 7.7 + 2.0);
	vec3 wallc = hw < 0.2 ? vec3(0.40, 0.27, 0.12) : (hw < 0.4 ? vec3(0.07, 0.17, 0.15) : (hw < 0.6 ? vec3(0.36, 0.10, 0.05) : (hw < 0.8 ? vec3(0.30, 0.29, 0.27) : vec3(0.06, 0.09, 0.20))));
	vec3 lamp = kind > 2.5 ? vec3(0.86, 0.95, 1.0) : (hash11(s * 5.1) < 0.7 ? vec3(1.0, 0.80, 0.56) : vec3(1.0, 0.92, 0.80));
	vec3 c;
	float lit = 0.42 + 0.75 * smoothstep(0.6, H, h.y);
	if (t == tz) {                                        // ---- back wall
		vec2 q = h.xy;
		c = wallc * (0.92 + 0.08 * step(0.04, fract(q.x / 0.6)));
		c = mix(c, wallc * 0.45, band(q.y, 0.0, 0.95, px) * 0.8);           // wainscot
		if (kind < 0.5) {                                 // a menu board of lit panels, a hood, bottles on a shelf
			vec2 mb = vec2(fract(q.x / 0.92), (q.y - 1.95) / 0.8);
			float pan = band(mb.x, 0.05, 0.95, px * 1.1) * band(mb.y, 0.0, 1.0, px * 1.3);
			vec3 mc = mix(vec3(0.10, 0.09, 0.08), sr_goods(hash11(floor(q.x / 0.92) + s)), band(mb.y, 0.45, 0.92, 0.03) * band(mb.x, 0.12, 0.88, 0.03));
			mc = mix(mc, vec3(0.95, 0.90, 0.75), band(mb.y, 0.08, 0.38, 0.03) * step(0.5, fract(mb.y * 11.0)) * band(mb.x, 0.12, 0.45 + 0.4 * hash11(floor(mb.y * 11.0) + s), 0.03));
			c = mix(c, mc * 1.6, pan);
			vec2 g = vec2(q.x * 9.0, (q.y - 1.35) / 0.34);
			c = mix(c, sr_goods(hash12(vec2(floor(g.x), s))) * 0.9, band(g.y, 0.0, 0.55 + 0.4 * hash12(vec2(floor(g.x), s + 4.0)), 0.05) * band(fract(g.x), 0.2, 0.8, px * 9.0));
			c = mix(c, vec3(0.16, 0.09, 0.05), band(q.y, 1.30, 1.35, px));
		} else {                                          // shelves full of goods
			float rows = 0.52;
			float ri = floor((q.y - 0.25) / rows);
			float ry = fract((q.y - 0.25) / rows);
			float on = band(q.y, 0.25, 0.25 + rows * 5.0, px) * band(q.x, 0.18, bw - 0.18, px);
			float cw = kind > 1.5 && kind < 2.5 ? 0.13 : 0.24;
			vec2 gi = vec2(floor(q.x / cw), ri);
			float gh = 0.45 + 0.42 * hash12(gi + s);
			float it = band(fract(q.x / cw), 0.10, 0.90, px / cw) * band(ry, 0.12, 0.12 + gh, px / rows) * step(0.12, hash12(gi + s * 2.0));
			vec3 gc = kind > 2.5 ? mix(vec3(0.75, 0.78, 0.80), vec3(0.15, 0.45, 0.55), step(0.6, hash12(gi + 7.0 + s))) : sr_goods(hash12(vec2(floor(gi.x / 3.0), ri) + s * 1.3)) * (0.75 + 0.5 * hash12(gi + 3.0));
			gc *= 0.8 + 0.35 * band(ry, 0.12 + gh * 0.35, 0.12 + gh * 0.62, 0.03);              // a label
			vec3 sc = mix(wallc * 0.30, gc, it);
			sc = mix(sc, vec3(0.42, 0.30, 0.19), band(ry, 0.02, 0.10, px / rows));
			sc *= 0.72 + 0.5 * ry;                                                                // each shelf has its own light strip
			c = mix(c, sc, on);
		}
	} else if (t == ty) {
		if (rd.y > 0.0) {                                 // ---- ceiling: panels of light in a dark grid
			vec2 q = vec2(h.x / 1.15 + 0.2, h.z / 1.3);
			float pan = band(fract(q.x), 0.22, 0.78, 0.03) * band(fract(q.y), 0.36, 0.64, 0.03);
			c = mix(vec3(0.30, 0.29, 0.28), vec3(3.4) * lamp, pan);
			lit = 1.0;
		} else {                                          // ---- floor: tiles with the lamps in them
			vec2 q = floor(h.xz / 0.45);
			float ch = mod(q.x + q.y, 2.0);
			c = mix(vec3(0.17, 0.15, 0.13), vec3(0.40, 0.37, 0.33), ch * step(0.35, hw) + 0.3);
			c += lamp * 0.35 * band(fract(h.x / 1.15 + 0.2), 0.25, 0.75, 0.12) * band(fract(h.z / 1.3), 0.30, 0.70, 0.12);
			lit = 0.55;
		}
	} else {                                              // ---- side wall: framed pictures / rails
		c = wallc * 0.72;
		vec2 q = vec2(h.z, h.y);
		c = mix(c, sr_goods(hash11(floor(q.x / 1.1) + s)) * 0.7, band(fract(q.x / 1.1), 0.15, 0.85, 0.02) * band(q.y, 1.45, 2.25, px));
		c = mix(c, wallc * 0.35, band(q.y, 0.0, 0.95, px) * 0.8);
	}
	c *= lamp * lit * 1.15;
	c *= mix(1.0, 0.80, smoothstep(0.0, D, h.z)) * (0.55 + 0.45 * smoothstep(0.0, 0.5, h.x) * smoothstep(0.0, 0.5, bw - h.x)) * (0.6 + 0.4 * smoothstep(0.0, 0.5, h.y));      // dark corners
	// ---- the counter (2.1 m in) and the keeper behind it
	float zc = min(2.1, D - 1.0);
	{
		vec3 k = ro + rd * ((zc + 0.45) / rd.z);
		float px2 = px * (1.0 + zc * 0.25);
		float cxk = bw * (0.32 + 0.36 * hash11(s * 9.1)) + 0.10 * sin(time * 0.35 + s * 20.0);
		vec2 pm = sr_person(k.xy - vec2(cxk, 0.0), 1.72, px2);
		vec3 kc = pm.y < 0.5 ? mix(vec3(0.62, 0.40, 0.28), vec3(0.26, 0.15, 0.10), step(0.5, hash11(s * 4.0))) : (pm.y < 1.5 ? sr_goods(hash11(s * 6.3)) * 0.8 : vec3(0.07, 0.07, 0.09));
		if (pm.y < 0.5) {
			kc = mix(kc, vec3(0.05, 0.035, 0.03), smoothstep(1.60, 1.63, k.y));                   // hair
		}
		c = mix(c, kc * lamp * 0.85, pm.x * step(0.15, hash11(s * 8.8)));
		vec3 q = ro + rd * (zc / rd.z);
		float side = step(0.5, hash11(s * 2.2));
		float ctr = band(q.x, side * bw * 0.22 - 0.1, bw * (0.78 + 0.22 * side) + 0.1, px2) * band(q.y, -0.1, 1.02, px2);
		vec3 cc = mix(wallc * 0.55, vec3(0.30, 0.17, 0.09), step(0.5, hash11(s * 1.9))) * (0.75 + 0.25 * step(0.06, fract(q.x / 0.42)));
		if (kind < 0.5) {                                 // a glass case of food under a warm strip
			float gx = floor(q.x * 5.5);
			cc = mix(cc, mix(vec3(0.35, 0.25, 0.15), sr_goods(hash11(gx + s)) * 1.3, band(fract(q.x * 5.5), 0.15, 0.85, 0.05) * band(q.y, 0.52, 0.68 + 0.1 * hash11(gx), 0.01)) * 1.5, band(q.y, 0.48, 0.92, px2));
		}
		cc = mix(cc, vec3(0.62, 0.56, 0.48), band(q.y, 0.96, 1.02, px2));
		c = mix(c, cc * lamp * 0.80, ctr);
	}
	// ---- the window display (0.55 m in): a plinth with what the shop sells
	{
		vec3 q = ro + rd * (0.55 / rd.z);
		if (kind > 1.5 && kind < 2.5) {                   // clothes: mannequins in coats
			float n = floor(bw / 1.15);
			float g = q.x / bw * n;
			float gi = clamp(floor(g), 0.0, n - 1.0);
			vec2 m = sr_person(vec2((g - gi - 0.5) * bw / n, q.y - 0.42), 1.70, px);
			float cy = q.y - 0.42;
			vec3 mc = m.y < 0.5 ? vec3(0.70, 0.66, 0.60) : (m.y < 1.5 ? sr_goods(hash11(gi + s * 3.0)) : sr_goods(hash11(gi + s * 5.0)) * 0.35);
			float coat = band(abs((g - gi - 0.5) * bw / n), -1.0, 0.22, px) * band(cy, 0.55, 1.05, px) * step(0.5, hash11(gi + s));
			mc = mix(mc, sr_goods(hash11(gi + s * 3.0)) * 0.9, coat);
			mc *= 0.72 + 0.5 * smoothstep(-0.2, 0.2, (g - gi - 0.5) * bw / n);                    // a spot from one side
			c = mix(c, mc * vec3(1.0, 0.93, 0.82), max(m.x, coat));
		} else if (kind > 0.5) {                          // goods on steps / screens on stands
			float gx = q.x / 0.52;
			float gi = floor(gx);
			float hh = 0.36 + 0.42 * hash11(gi + s * 2.0);
			float it = band(fract(gx), 0.14, 0.86, px / 0.52) * band(q.y, 0.70, 0.76 + hh, px) * step(0.22, hash11(gi + s));
			vec3 mc = sr_goods(hash11(gi + s * 3.0));
			if (kind > 2.5) {
				mc = mix(vec3(0.03), mix(vec3(0.10, 0.65, 0.85), vec3(0.85, 0.35, 0.75), hash11(gi + s)) * (0.6 + 0.6 * step(0.5, fract(q.y * 9.0 + hash11(gi) * 3.0))), band(fract(gx), 0.20, 0.80, 0.02) * band(q.y, 0.76, 0.70 + hh, px));
			}
			c = mix(c, mc * (0.75 + 0.5 * fract(gx)), it);
		} else {                                          // food: stools at a bar behind the glass, hanging lamps
			float gx = q.x / 0.75;
			float gi = floor(gx);
			float lampm = band(fract(gx), 0.36, 0.64, px / 0.75) * band(q.y, 2.35, 2.55, px);
			float cord = band(fract(gx), 0.49, 0.51, px / 0.75) * band(q.y, 2.55, 3.4, px);
			c = mix(c, vec3(0.05), cord * 0.8);
			c = mix(c, vec3(2.6, 1.7, 0.85), lampm);
			float seat = band(fract(gx), 0.28, 0.72, px / 0.75) * band(q.y, 0.78, 0.86, px) + band(fract(gx), 0.47, 0.53, px / 0.75) * band(q.y, 0.0, 0.78, px);
			c = mix(c, sr_goods(hash11(s * 2.6)) * 0.35, clamp(seat, 0.0, 1.0));
			vec2 m = sr_person(vec2((fract(gx) - 0.5) * 0.75, q.y - 0.10), 1.62, px);              // a guest seen from behind
			vec3 mc = m.y < 0.5 ? vec3(0.06, 0.045, 0.04) : (m.y < 1.5 ? sr_goods(hash11(gi + s * 7.0)) * 0.55 : vec3(0.05, 0.05, 0.07));
			c = mix(c, mc * (0.7 + 0.4 * lamp), m.x * step(0.62, hash11(gi + s * 1.7)));
		}
		float plinth = band(q.y, -0.1, 0.42 + 0.28 * step(0.5, kind) * (1.0 - step(1.5, kind) * step(kind, 2.5)), px) * step(0.5, kind);
		c = mix(c, vec3(0.34, 0.30, 0.26) * (0.8 + 0.2 * step(0.03, fract(q.x / 1.1))), plinth);
	}
	return c;
}
#endif
