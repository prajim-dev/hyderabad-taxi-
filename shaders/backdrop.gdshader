// Story backdrop: a painted illustration of the place a scene happens in.
// Layers, far to near: a sky gradient with sun or moon, stars and birds; a
// hazy far skyline; the landmark (Charminar, the Buddha on Hussain Sagar,
// glass towers and the cable bridge, Golconda on its rock, a garage
// interior, a flyover at night, Falaknuma on its hill); a near street layer
// (lamp posts, an auto, wires). Layers drift a little apart over time, so
// the picture breathes like a slow camera move. Rain, fire glow, brush
// texture, paper grain, a vignette and letterbox bars finish it.
shader_type canvas_item;

uniform vec3 sky_top : source_color = vec3(0.2, 0.18, 0.35);
uniform vec3 sky_low : source_color = vec3(0.95, 0.6, 0.4);
uniform vec3 land : source_color = vec3(0.12, 0.1, 0.16);
// 0 old city, 1 lake, 2 towers, 3 fort, 4 interior, 5 flyover, 6 palace
uniform int skyline = 0;
uniform float rain = 0.0;
uniform float fire = 0.0;
uniform float sun_y = 0.35;
uniform float aspect = 1.7778;
uniform float letterbox = 0.06;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// soft-edged masks in "picture space": x across (0..aspect), y up (0..1)
float box(vec2 p, vec2 c, vec2 hs) {
	vec2 d = abs(p - c) - hs;
	return 1.0 - smoothstep(0.0, 0.002, max(d.x, d.y));
}
float disc(vec2 p, vec2 c, float r) {
	return 1.0 - smoothstep(r - 0.002, r, length(p - c));
}
// an onion dome sitting on (c), width w, height h
float dome(vec2 p, vec2 c, float w, float h) {
	vec2 q = (p - c) / vec2(w, h);
	if (q.y < 0.0 || q.y > 1.0) return 0.0;
	float half_w = sin(3.14159 * pow(q.y, 0.75)) * 0.55 + (1.0 - q.y) * 0.25;
	half_w *= 1.0 - smoothstep(0.85, 1.0, q.y) * 0.9;
	return 1.0 - smoothstep(half_w - 0.04, half_w, abs(q.x));
}
// a pointed (Qutb Shahi) arch opening: base centre c, half width w, height h
float arch(vec2 p, vec2 c, float w, float h) {
	vec2 q = p - c;
	if (q.y < 0.0) return 0.0;
	float straight = h * 0.6;
	if (q.y < straight) return box(p, c + vec2(0.0, straight * 0.5), vec2(w, straight * 0.5));
	float t = (q.y - straight) / (h - straight);
	float hw = w * sqrt(max(0.0, 1.0 - t * t)) * (1.0 - t * 0.35);
	return 1.0 - smoothstep(hw - 0.002, hw, abs(q.x));
}
float minaret(vec2 p, float x, float base, float top, float w) {
	float m = box(p, vec2(x, (base + top) * 0.5), vec2(w, (top - base) * 0.5));
	// balconies
	for (int i = 1; i <= 3; i++) {
		float by = base + (top - base) * (0.35 + float(i) * 0.18);
		m = max(m, box(p, vec2(x, by), vec2(w * 1.7, 0.005)));
	}
	m = max(m, dome(p, vec2(x, top), w * 2.2, w * 4.0));
	return m;
}

// the far skyline: a row of blocks, domes and the odd minaret
float far_city(vec2 p, float seed, float tall) {
	float cell = floor(p.x * 26.0);
	float r = hash(cell + seed);
	float h = 0.08 + r * 0.06 + tall * r * r * 0.25;
	float m = step(p.y, h);
	float c = fract(p.x * 26.0) - 0.5;
	if (r > 0.8) m = max(m, step(p.y, h + 0.03 * sqrt(max(0.0, 1.0 - c * c * 6.0))));
	if (r > 0.94) m = max(m, step(abs(c), 0.06) * step(p.y, h + 0.12));
	return m;
}

// lit windows inside a shape, in a grid
float windows(vec2 p, vec2 cells, float density, float seed) {
	vec2 g = floor(p * cells);
	vec2 f = fract(p * cells);
	float lit = step(1.0 - density, h2(g + seed));
	return lit * step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.8);
}

// ---------------------------------------------------------------- landmarks
// each returns (mask, lights) for the landmark layer

vec2 old_city(vec2 p, float mid) {
	float m = 0.0;
	// Charminar: square body, four arches, four minarets
	float bw = 0.17;
	float bx = mid;
	m = max(m, box(p, vec2(bx, 0.22), vec2(bw, 0.14)));
	m = max(m, box(p, vec2(bx, 0.375), vec2(bw * 0.92, 0.012)));   // gallery
	m = max(m, box(p, vec2(bx, 0.40), vec2(bw * 0.6, 0.02)));      // upper storey
	float holes = arch(p, vec2(bx, 0.08), 0.07, 0.24);
	float lights = 0.0;
	for (int i = 0; i < 2; i++) {
		float sx = bx + (i == 0 ? -1.0 : 1.0) * (bw - 0.01);
		m = max(m, minaret(p, sx, 0.08, 0.56, 0.016));
	}
	// small arcade of the upper floor, lit at night
	for (int i = -3; i <= 3; i++) {
		lights += arch(p, vec2(bx + float(i) * 0.04, 0.33), 0.012, 0.035);
	}
	m *= 1.0 - holes;
	// the bazaar either side: low shops with awnings
	float shops = step(p.y, 0.12 + 0.02 * step(0.5, fract(p.x * 9.0)));
	shops *= 1.0 - box(p, vec2(bx, 0.06), vec2(0.21, 0.1));
	m = max(m, shops);
	lights += shops * windows(p, vec2(80.0, 40.0), 0.25, 3.0);
	return vec2(m, lights);
}

vec2 lake(vec2 p, float mid, float horizon) {
	float m = 0.0;
	// the Buddha on his rock, in the water to the right
	float bx = mid + 0.35;
	float base = horizon;
	m = max(m, box(p, vec2(bx, base + 0.015), vec2(0.06, 0.015)));
	m = max(m, box(p, vec2(bx, base + 0.04), vec2(0.022, 0.012)));
	// standing figure: robe widening down, head, raised hand
	float fy = (p.y - base - 0.05) / 0.2;
	if (fy > 0.0 && fy < 1.0) {
		float hw = mix(0.024, 0.014, fy);
		m = max(m, 1.0 - smoothstep(hw - 0.002, hw, abs(p.x - bx)));
	}
	m = max(m, disc(p, vec2(bx, base + 0.265), 0.012));
	m = max(m, box(p, vec2(bx + 0.02, base + 0.19), vec2(0.004, 0.03)));
	// Tank Bund lamps marching away on the left
	float lights = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float lx = mid - 0.9 + fi * 0.09;
		float lh = 0.16 - fi * 0.012;
		m = max(m, box(p, vec2(lx, horizon + lh * 0.5), vec2(0.002, lh * 0.5)));
		lights += disc(p, vec2(lx, horizon + lh), 0.006);
	}
	return vec2(m, lights);
}

vec2 towers(vec2 p, float mid, float horizon) {
	float m = 0.0;
	float lights = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float x = mid - 0.85 + fi * 0.2 + hash(fi) * 0.05;
		float w = 0.04 + hash(fi + 7.0) * 0.04;
		float h = 0.3 + hash(fi + 3.0) * 0.4;
		float t = box(p, vec2(x, horizon + h * 0.5), vec2(w, h * 0.5));
		// a slanted crown on some
		if (hash(fi + 11.0) > 0.5) {
			float s = (p.x - x + w) / (2.0 * w);
			t = max(t, box(p, vec2(x, horizon + h + 0.03), vec2(w, 0.03)) * step(p.y - horizon - h, s * 0.06));
		}
		m = max(m, t);
		lights += t * windows(p - vec2(x, 0.0), vec2(70.0, 120.0), 0.45, fi);
	}
	// the cable bridge: one pylon and a fan of cables
	float px = mid + 0.45;
	m = max(m, box(p, vec2(px, horizon + 0.22), vec2(0.006, 0.22)));
	m = max(m, box(p, vec2(mid, horizon + 0.05), vec2(0.95, 0.004)));
	for (int i = 1; i <= 8; i++) {
		float fi = float(i);
		for (float sgn = -1.0; sgn <= 1.0; sgn += 2.0) {
			vec2 a = vec2(px, horizon + 0.42 - fi * 0.012);
			vec2 b = vec2(px + sgn * fi * 0.07, horizon + 0.054);
			vec2 ab = b - a;
			float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
			float d = length(p - a - ab * t);
			lights += (1.0 - smoothstep(0.0, 0.0016, d)) * 0.8;
		}
	}
	return vec2(m, lights);
}

vec2 fort(vec2 p, float mid) {
	// the granite hill
	float hill = 0.12 + 0.32 * exp(-pow((p.x - mid) * 2.6, 2.0)) + noise(p.x * 30.0) * 0.025;
	float m = step(p.y, hill);
	// boulders on its flank
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float bx = mid - 0.4 + fi * 0.15;
		float by = 0.12 + 0.32 * exp(-pow((bx - mid) * 2.6, 2.0));
		m = max(m, disc(p, vec2(bx, by), 0.02 + hash(fi) * 0.02));
	}
	// walls with crenellations, climbing in rings
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float wy = 0.18 + fi * 0.1;
		float wx = 0.55 - fi * 0.15;
		float wall = box(p, vec2(mid, wy + 0.025), vec2(wx, 0.025));
		wall *= step(p.y, wy + 0.04 + step(0.5, fract(p.x * 90.0)) * 0.012);
		m = max(m, wall * step(hill - 0.06, p.y + 0.06));
	}
	// Bala Hissar pavilion at the top
	m = max(m, box(p, vec2(mid, 0.48), vec2(0.05, 0.035)));
	float holes = 0.0;
	for (int i = -1; i <= 1; i++) holes += arch(p, vec2(mid + float(i) * 0.032, 0.452), 0.01, 0.05);
	m = max(m, dome(p, vec2(mid, 0.515), 0.035, 0.04));
	return vec2(m * (1.0 - clamp(holes, 0.0, 1.0)), holes * 0.5);
}

vec2 palace(vec2 p, float mid) {
	float hill = 0.1 + 0.12 * exp(-pow((p.x - mid) * 1.8, 2.0));
	float m = step(p.y, hill);
	// a long white facade with columns and a portico
	float base = 0.2;
	float facade = box(p, vec2(mid, base + 0.06), vec2(0.38, 0.06));
	facade = max(facade, box(p, vec2(mid, base + 0.13), vec2(0.12, 0.035)));
	facade = max(facade, box(p, vec2(mid, base + 0.175), vec2(0.06, 0.012)));
	float cols = step(0.55, fract((p.x - mid) * 55.0)) * box(p, vec2(mid, base + 0.06), vec2(0.37, 0.045));
	m = max(m, facade);
	float lights = cols * 0.18 + facade * windows(p, vec2(60.0, 50.0), 0.2, 9.0);
	// palms
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float x = mid - 0.6 + fi * 0.3;
		m = max(m, box(p, vec2(x, base + 0.03), vec2(0.003, 0.08)));
		m = max(m, disc(p, vec2(x, base + 0.11), 0.03) * step(base + 0.1, p.y));
	}
	return vec2(m, lights);
}

vec2 flyover(vec2 p, float mid, float horizon) {
	float m = 0.0;
	float lights = 0.0;
	// the deck sweeping across, on pillars that shrink into the distance
	float deck_y = horizon + 0.2 + (p.x - mid) * 0.06;
	m = max(m, step(abs(p.y - deck_y), 0.018));
	for (int i = 0; i < 10; i++) {
		float fi = float(i);
		float x = mid - 0.9 + fi * 0.2;
		m = max(m, box(p, vec2(x, (horizon + deck_y) * 0.5), vec2(0.012, (deck_y - horizon) * 0.5)));
	}
	// streaks of headlights and tail lights on the deck
	float lane = step(abs(p.y - deck_y - 0.022), 0.003);
	lights += lane * step(0.6, fract(p.x * 14.0 - TIME * 0.6));
	return vec2(m, lights);
}

// the near street: lamp posts, wires, an auto-rickshaw parked at the kerb
float street(vec2 p, float drift) {
	float m = step(p.y, 0.05);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float x = 0.15 + fi * 0.75 + drift;
		m = max(m, box(p, vec2(x, 0.3), vec2(0.005, 0.27)));
		m = max(m, box(p, vec2(x + 0.035, 0.565), vec2(0.04, 0.005)));
	}
	// a sagging wire between the posts
	float wx = fract((p.x - drift - 0.15) / 0.75);
	float wy = 0.54 - sin(wx * 3.14159) * 0.05;
	m = max(m, 1.0 - smoothstep(0.0, 0.0018, abs(p.y - wy)));
	// the auto: a rounded cab on three wheels
	vec2 a = p - vec2(1.45 + drift * 1.3, 0.05);
	float cab = box(a, vec2(0.0, 0.06), vec2(0.07, 0.045));
	cab = max(cab, disc(a, vec2(-0.02, 0.09), 0.06) * step(0.06, a.y) * step(abs(a.x), 0.07));
	cab = max(cab, disc(a, vec2(-0.045, 0.012), 0.016));
	cab = max(cab, disc(a, vec2(0.05, 0.012), 0.016));
	m = max(m, cab);
	return m;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec2 p = vec2(uv.x * aspect, 1.0 - uv.y);
	float mid = aspect * 0.5;
	// slow camera breath: layers drift apart a little
	float drift = sin(t * 0.07) * 0.02;
	float night = 1.0 - smoothstep(0.1, 0.45, dot(sky_top, vec3(0.3, 0.55, 0.15)));

	// sky
	vec3 col = mix(sky_low, sky_top, smoothstep(0.08, 0.95, p.y));
	// stars at night
	vec2 sg = floor(p * vec2(180.0, 120.0));
	float star = step(0.996, h2(sg)) * smoothstep(0.35, 0.8, p.y) * night;
	col += vec3(0.9, 0.9, 1.0) * star * (0.6 + 0.4 * sin(t * 2.0 + h2(sg) * 40.0));
	// sun or moon with a halo
	// everything stands on a ground line lifted clear of the dialogue box
	float lift = 0.3;
	vec2 sc = vec2(aspect * 0.72 + drift * 0.3, 0.38 + sun_y * 0.55);
	float d = length(p - sc);
	vec3 orb = mix(vec3(1.0, 0.86, 0.6), vec3(0.95, 0.93, 0.85), night);
	col = mix(col, orb, disc(p, sc, 0.055) * 0.9);
	col += orb * smoothstep(0.45, 0.0, d) * 0.18;
	// a wash of cloud
	float cl = noise(p.x * 3.0 + t * 0.01) * noise(p.x * 7.0 - t * 0.02 + 4.0);
	col = mix(col, mix(sky_low, vec3(1.0), 0.3), smoothstep(0.25, 0.6, cl) * smoothstep(0.45, 0.7, p.y) * smoothstep(0.95, 0.75, p.y) * 0.35);
	// birds by day (or kites over the Old City)
	if (night < 0.5) {
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			vec2 b = vec2(fract(hash(fi) + t * 0.012 * (1.0 + hash(fi + 2.0))) * (aspect + 0.4) - 0.2, 0.62 + hash(fi + 5.0) * 0.25 + sin(t + fi) * 0.01);
			vec2 q = p - b;
			float wing = abs(abs(q.x) * 0.6 - q.y + 0.004 * sin(t * 6.0 + fi)) ;
			col = mix(col, land, (1.0 - smoothstep(0.0, 0.0025, wing)) * step(abs(q.x), 0.012) * 0.8);
		}
	}

	float horizon = 0.12;
	vec3 haze = mix(sky_low, land, 0.35);
	// far skyline (hazy)
	vec2 pf = vec2(p.x + drift * 0.3, (p.y - lift) * 1.25);
	float far = far_city(pf - vec2(0.0, horizon - 0.08), 17.0, skyline == 2 ? 1.0 : 0.3);
	if (skyline != 4) {
		col = mix(col, haze, far * 0.85);
		col += vec3(1.0, 0.8, 0.5) * far * windows(pf, vec2(160.0, 90.0), 0.06, 1.0) * 0.3 * night;
	}

	// water for the lake, the towers by Durgam Cheruvu and the flyover's river
	bool water = skyline == 1 || skyline == 2;
	float gy = (p.y - lift) * 1.25;   // height above the ground line, in landmark units
	if (gy < horizon) {
		if (water) {
			float ry = lift + (horizon * 2.0 - gy) / 1.25;
			vec3 refl = mix(sky_low, sky_top, smoothstep(0.08, 0.95, ry));
			float shimmer = noise(p.x * 60.0 + t * 0.6 + gy * 200.0);
			col = mix(refl * 0.7, land, 0.25) + vec3(1.0, 0.9, 0.7) * step(0.82, shimmer) * 0.12 * clamp(1.0 - (horizon - gy) * 2.0, 0.0, 1.0);
		} else if (skyline != 4) {
			col = mix(mix(land, sky_low, 0.22), land, smoothstep(horizon, horizon - 0.4, gy));
		}
	}

	// the landmark
	vec2 pm = vec2(p.x + drift * 0.7, gy);
	vec2 lm = vec2(0.0);
	if (skyline == 0) lm = old_city(pm, mid);
	else if (skyline == 1) lm = lake(pm, mid, horizon);
	else if (skyline == 2) lm = towers(pm, mid, horizon);
	else if (skyline == 3) lm = fort(pm, mid);
	else if (skyline == 5) lm = flyover(pm, mid, horizon);
	else if (skyline == 6) lm = palace(pm, mid);
	vec3 stone = mix(land, sky_low, 0.22 + 0.12 * (1.0 - night));
	if (skyline == 2) stone = mix(stone, mix(sky_top, sky_low, 0.5), 0.35 * (1.0 - night));   // glass takes the sky
	if (skyline == 0 || skyline == 6) stone += vec3(0.32, 0.22, 0.12) * night;   // floodlit at night
	if (skyline != 4) {
		// a rim of light on the side facing the sun
		float rim = smoothstep(0.0, 0.5, pm.x - mid) * (1.0 - night) * 0.12;
		col = mix(col, stone + rim, clamp(lm.x, 0.0, 1.0));
		vec3 warm = mix(vec3(1.0, 0.85, 0.55), vec3(1.0, 0.75, 0.4), night);
		col += warm * clamp(lm.y, 0.0, 1.0) * (0.15 + 0.6 * night);
		// the landmark's reflection in the water
		if (water && gy < horizon) {
			vec2 rp = vec2(pm.x + sin(gy * 300.0 + t * 2.0) * 0.003, horizon * 2.0 - gy);
			vec2 rl = skyline == 1 ? lake(rp, mid, horizon) : towers(rp, mid, horizon);
			col = mix(col, stone * 0.8, clamp(rl.x, 0.0, 1.0) * 0.5);
			col += warm * clamp(rl.y, 0.0, 1.0) * 0.25 * night;
		}
	} else {
		// garage interior: a warm back wall, pegboard tools, tyres, a shutter
		col = mix(vec3(0.3, 0.22, 0.18), vec3(0.55, 0.4, 0.3), p.y);
		vec2 g = fract(p * vec2(60.0, 40.0)) - 0.5;
		col *= 1.0 - 0.15 * step(length(g), 0.12) * step(0.45, p.y) * step(p.x, aspect * 0.55);
		// tools on the board
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			vec2 c = vec2(0.2 + fi * 0.12, 0.66 + hash(fi) * 0.08);
			float tool = box(p, c, vec2(0.006, 0.06)) + disc(p, c + vec2(0.0, 0.065), 0.016) * (1.0 - disc(p, c + vec2(0.0, 0.075), 0.008));
			col = mix(col, vec3(0.2, 0.2, 0.22), clamp(tool, 0.0, 1.0));
		}
		// a stack of tyres
		for (int i = 0; i < 4; i++) {
			vec2 c = vec2(aspect * 0.12, 0.08 + float(i) * 0.07);
			float tyre = box(p, c, vec2(0.09, 0.03));
			col = mix(col, vec3(0.08, 0.07, 0.08), tyre);
		}
		// the shutter, half up, the street glowing outside
		vec2 sh = vec2(aspect * 0.72, 0.3);
		float opening = box(p, sh, vec2(0.28, 0.3));
		col = mix(col, mix(sky_low, sky_top, p.y), opening * step(p.y, 0.3));
		col = mix(col, vec3(0.42, 0.42, 0.45) * (0.85 + 0.15 * step(0.5, fract(p.y * 70.0))), opening * step(0.3, p.y));
		// the bulb, swinging a little
		vec2 bulb = vec2(aspect * 0.35 + sin(t * 1.2) * 0.02, 0.78);
		col = mix(col, vec3(0.1), box(p, vec2(bulb.x, 0.89), vec2(0.0015, 0.11)));
		col += vec3(1.0, 0.8, 0.5) * (disc(p, bulb, 0.018) + smoothstep(0.5, 0.0, length(p - bulb)) * 0.45);
		// the floor
		col = mix(col, vec3(0.16, 0.14, 0.14), step(p.y, 0.05));
	}

	// the near street layer, darkest
	if (skyline == 0 || skyline == 5 || skyline == 6) {
		float st = street(vec2(p.x + drift * 1.4, p.y - lift * 0.6), drift);
		col = mix(col, land * 0.7, st);
		// lamp heads glow at night
		for (int i = 0; i < 3; i++) {
			vec2 lp = vec2(0.15 + float(i) * 0.75 + drift - drift * 1.4 + 0.07, 0.556);
			vec2 pl = vec2(p.x, p.y - lift * 0.6);
			col += vec3(1.0, 0.8, 0.5) * (disc(pl, lp, 0.008) + smoothstep(0.12, 0.0, length(pl - lp)) * 0.25) * night;
		}
	}
	// ground fog
	col = mix(col, mix(sky_low, vec3(0.9), 0.2), smoothstep(0.2, 0.0, abs(gy - horizon)) * 0.18);
	// fire glow
	col += vec3(1.0, 0.4, 0.1) * fire * smoothstep(0.5, 0.0, p.y) * (0.6 + 0.4 * sin(t * 7.0 + p.x * 20.0));
	// rain: streaks and a cool tint
	float streak = step(0.985, h2(vec2(floor(uv.x * 220.0), floor((uv.y + t * 1.6) * 30.0 + uv.x * 40.0))));
	col = mix(col, vec3(0.8, 0.85, 0.95), streak * rain * 0.5);
	col = mix(col, col * vec3(0.85, 0.92, 1.05), rain * 0.4);
	// brush texture and paper grain
	vec2 bq = uv * vec2(70.0, 40.0);
	float brush = mix(mix(h2(floor(bq)), h2(floor(bq) + vec2(1.0, 0.0)), smoothstep(0.0, 1.0, fract(bq.x))),
		mix(h2(floor(bq) + vec2(0.0, 1.0)), h2(floor(bq) + vec2(1.0, 1.0)), smoothstep(0.0, 1.0, fract(bq.x))), smoothstep(0.0, 1.0, fract(bq.y)));
	col *= 0.95 + 0.05 * brush;
	col += (h2(uv * 900.0 + fract(t)) - 0.5) * 0.04;
	// vignette and letterbox
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.9;
	col = mix(col, vec3(0.02), step(uv.y, letterbox) + step(1.0 - letterbox, uv.y));
	COLOR = vec4(col, 1.0);
}
