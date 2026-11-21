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
		float rnd = hash(id + custom.g * 13.0);
		bool ground = v < fh;
		if (style == 2) {
			// glass curtain wall with mullions
			float mull = step(0.06, f.x) * step(0.08, f.y);
			base = mix(base * 0.6, vec3(0.32, 0.45, 0.55) + rnd * 0.08, mull);
			rough = mix(0.5, 0.12, mull);
			metal = 0.35 * mull;
			emit = vec3(1.0, 0.88, 0.62) * mull * step(0.45, rnd) * night * 0.9;
		} else if (style == 4) {
			// stone courses
			float course = step(0.94, fract(v / 0.7)) + step(0.96, fract(u / 1.3 + floor(v / 0.7) * 0.5));
			base *= 1.0 - course * 0.18 - rnd * 0.06;
		} else {
			float win = step(0.3, f.x) * step(f.x, 0.72) * step(0.25, f.y) * step(f.y, 0.78);
			if (style == 0) {
				// heritage: arched tops, coloured shutters, weathering at the base
				float arch = step(length((f - vec2(0.51, 0.78)) * vec2(1.0, 1.6)), 0.21);
				win = max(win, arch * step(0.25, f.y));
				base *= 0.92 + 0.08 * rnd - 0.12 * smoothstep(1.4, 0.0, v);
			}
			if (ground) {
				// shop fronts with shutters
				float shop = step(0.08, f.x) * step(f.x, 0.92) * step(f.y, 0.75);
				win = shop;
			}
			vec3 glass_col = mix(vec3(0.16, 0.15, 0.18), vec3(0.95, 0.75, 0.45), step(0.55, rnd) * night);
			// recessed windows: the reveal casts a shadow along the top and one
			// side, and a pale stone sill catches the light underneath
			float sill = step(0.19, f.y) * step(f.y, 0.25) * step(0.27, f.x) * step(f.x, 0.75);
			float reveal = win * max(smoothstep(0.72, 0.78, f.y) * 0.0 + step(0.7, f.y), step(f.x, 0.36));
			base = mix(base, glass_col, win * 0.9);
			base *= 1.0 - reveal * 0.45 * (1.0 - night);
			base = mix(base, base * 1.25 + vec3(0.05), sill * (ground ? 0.0 : 1.0));
			rough = mix(rough, 0.18, win * (1.0 - step(0.55, rnd) * night));
			metal = mix(metal, 0.3, win);
			emit = vec3(1.0, 0.72, 0.38) * win * step(0.55, rnd) * night * (ground ? 1.4 : 0.8);
		}
		// floor ledges, with a pale lit lip on top
		base *= 1.0 - step(0.95, fract(v / fh)) * 0.15;
		base += step(0.93, fract(v / fh)) * step(fract(v / fh), 0.95) * 0.06;
		// monsoon grime: dark streaks running down from the ledges
		float streak = smoothstep(0.55, 0.95, hash(vec2(floor(u / 0.45), custom.g * 7.0))) * (1.0 - fract(v / fh));
		base *= 1.0 - streak * 0.12 * (style == 2 ? 0.3 : 1.0);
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
