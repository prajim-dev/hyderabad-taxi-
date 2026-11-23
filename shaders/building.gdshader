// Painted-realism buildings for MultiMesh districts. Windows, floors and
// shutters are drawn from world position, so one unit box serves every
// building. INSTANCE_CUSTOM.r = style (0 heritage, 1 colonial, 2 modern glass,
// 3 villa, 4 fort stone), .g = random seed.
shader_type spatial;

global uniform float night;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 custom;
varying vec3 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

// smooth value noise for weathering; cell ids wrapped so sin() keeps its precision
float vnoise(vec2 p) {
	vec2 i = mod(floor(p), 289.0);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(mod(i + vec2(1.0, 0.0), 289.0));
	float c = hash(mod(i + vec2(0.0, 1.0), 289.0));
	float d = hash(mod(i + vec2(1.0, 1.0), 289.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// a soft-edged band from a to b, w wide at each edge: no shimmer on window edges
float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x)); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	custom = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
}

void fragment() {
	int style = int(custom.r + 0.5);
	vec3 base = tint;
	float rough = 0.9;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	bool side = abs(wnorm.y) < 0.5;
	if (side) {
		float u = dot(wpos.xz, normalize(vec2(-wnorm.z, wnorm.x)));
		float v = wpos.y;
		float fh = style == 2 ? 3.6 : 3.2;          // floor height
		float ww = style == 2 ? 2.4 : (style == 0 ? 2.6 : 3.4);  // window spacing
		vec2 cell = vec2(u / ww, v / fh);
		vec2 f = fract(cell);
		vec2 id = floor(cell);
		// how many window cells one pixel covers: far or grazing walls fade the
		// pattern to its average instead of breaking up into dotted moire
		vec2 fw = fwidth(cell);
		float px = max(fw.x, fw.y);
		float detail = 1.0 - smoothstep(0.18, 0.45, px);
		float e = clamp(px * 0.75, 0.004, 0.08);
		float rnd = hash(id + custom.g * 13.0);
		// lit windows cluster by floor (an office floor working late, a family
		// home with every room on), and far away they blend to an even glow
		float floor_on = hash(vec2(id.y * 1.7, custom.g * 29.0));
		float lit = step(0.35, floor_on) * step(0.25, rnd) + step(floor_on, 0.35) * step(0.85, rnd);
		lit = mix(0.42, lit, detail);
		bool ground = v < fh;
		if (style == 2) {
			// glass curtain wall with mullions
			float mull = mix(0.85, smoothstep(0.06 - e, 0.06 + e, f.x) * smoothstep(0.08 - e, 0.08 + e, f.y), detail);
			base = mix(base * 0.6, vec3(0.32, 0.45, 0.55) + rnd * 0.08, mull);
			rough = mix(0.5, 0.12, mull);
			metal = 0.35 * mull;
			emit = vec3(1.0, 0.88, 0.62) * mull * lit * night * 0.9;
		} else if (style == 4) {
			// stone courses
			float course = step(0.94, fract(v / 0.7)) + step(0.96, fract(u / 1.3 + floor(v / 0.7) * 0.5));
			base *= 1.0 - course * 0.18 - rnd * 0.06;
		} else {
			float win = band(f.x, 0.3, 0.72, e) * band(f.y, 0.25, 0.78, e);
			if (style == 0) {
				// heritage: arched tops, coloured shutters, weathering at the base
				float arch = 1.0 - smoothstep(0.21 - e, 0.21 + e, length((f - vec2(0.51, 0.78)) * vec2(1.0, 1.6)));
				win = max(win, arch * smoothstep(0.25 - e, 0.25 + e, f.y));
				base *= 0.92 + 0.08 * rnd - 0.12 * smoothstep(1.4, 0.0, v);
			}
			if (ground) {
				// shop fronts with shutters
				win = band(f.x, 0.08, 0.92, e) * (1.0 - smoothstep(0.75 - e, 0.75 + e, f.y));
			}
			vec3 glass_col = mix(vec3(0.16, 0.15, 0.18), vec3(0.95, 0.75, 0.45), lit * night);
			// recessed windows: the reveal casts a shadow along the top and one
			// side, and a pale stone sill catches the light underneath
			float sill = band(f.y, 0.19, 0.25, e) * band(f.x, 0.27, 0.75, e) * detail;
			float reveal = win * max(smoothstep(0.7 - e, 0.7 + e, f.y), 1.0 - smoothstep(0.36 - e, 0.36 + e, f.x)) * detail;
			// far away: an even share of glass, so the wall keeps its tone
			win = mix(ground ? 0.55 : 0.2, win, detail);
			base = mix(base, glass_col, win * 0.9);
			if (!ground) {
				// life on the facade: window AC units, and small balconies with railings
				float ac = step(0.72, rnd) * step(rnd, 0.86) * band(f.x, 0.76, 0.96, e) * band(f.y, 0.3, 0.5, e) * detail;
				base = mix(base, vec3(0.8, 0.79, 0.75), ac);
				base *= 1.0 - ac * step(0.47, f.y) * 0.25;
				float balc = step(rnd, 0.22) * band(f.x, 0.24, 0.78, e) * band(f.y, 0.03, 0.24, e) * detail;
				float bars = band(fract(f.x * 14.0), 0.0, 0.3, min(e * 14.0, 0.2));
				float rail = band(f.y, 0.21, 0.24, e);
				base = mix(base, vec3(0.16, 0.15, 0.17), balc * max(bars, rail) * 0.85);
			} else {
				// shop signboards over the shutters, in the bazaar's colours
				vec3 sign_col = rnd < 0.25 ? vec3(0.85, 0.32, 0.2) : (rnd < 0.5 ? vec3(0.2, 0.42, 0.7) : (rnd < 0.75 ? vec3(0.95, 0.75, 0.2) : vec3(0.22, 0.55, 0.35)));
				float sgn = band(f.x, 0.06, 0.94, e) * band(f.y, 0.79, 0.95, e) * detail * (style == 3 ? 0.0 : 1.0);
				base = mix(base, sign_col, sgn * 0.9);
				emit += sign_col * sgn * night * 0.35;
			}
			base *= 1.0 - reveal * 0.45 * (1.0 - night);
			base = mix(base, base * 1.25 + vec3(0.05), sill * (ground ? 0.0 : 1.0));
			rough = mix(rough, 0.18, win * (1.0 - lit * night));
			metal = mix(metal, 0.3, win);
			emit += vec3(1.0, 0.72, 0.38) * win * lit * night * (ground ? 1.4 : 0.8);
		}
		// floor ledges, with a pale lit lip on top
		base *= 1.0 - step(0.95, fract(v / fh)) * 0.15;
		base += step(0.93, fract(v / fh)) * step(fract(v / fh), 0.95) * 0.06;
		// monsoon grime: dark streaks running down from the ledges
		float streak = smoothstep(0.55, 0.95, hash(vec2(floor(u / 0.45), custom.g * 7.0))) * (1.0 - fract(v / fh)) * detail;
		base *= 1.0 - streak * 0.12 * (style == 2 ? 0.3 : 1.0);
		// broad weathering: plaster that has seen many monsoons
		base *= 0.92 + 0.14 * vnoise(vec2(u, v) * 0.3 + custom.g * 31.0);
		// soot and shade where the wall meets the street
		base *= mix(0.62, 1.0, smoothstep(0.0, 2.2, v));
	} else {
		// roofs: water tanks and dish clutter read as patches
		base *= 0.82 + 0.1 * hash(floor(wpos.xz / 3.0));
	}
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
